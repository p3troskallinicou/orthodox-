//
//  SaintCollection.swift
//  Klimax
//
//  A private collection of remembrance cards. The catalogue itself remains
//  fully open; the quiz only reveals the companion card.
//

import SwiftUI
import UIKit

// MARK: - Collection data

struct SaintCollectionItem: Identifiable, Hashable {
    let saint: SaintEntry
    let rank: SaintRank

    var id: String { saint.id }

    // The biography catalog remains complete. Only a playable, validated
    // quiz can create a collectible, including from the portrait viewer.
    init?(saint: SaintEntry, rank: SaintRank) {
        guard SaintQuizFactory.hasQuiz(for: saint) else { return nil }
        self.saint = saint
        self.rank = rank
    }
}

extension Array where Element == SaintRank {
    var saintCollectionItems: [SaintCollectionItem] {
        var seen = Set<String>()
        return flatMap { rank in
            rank.saints.compactMap { saint -> SaintCollectionItem? in
                guard seen.insert(saint.id).inserted else { return nil }
                return SaintCollectionItem(saint: saint, rank: rank)
            }
        }
    }
}

@MainActor
final class SaintCollectionStore: ObservableObject {
    static let shared = SaintCollectionStore()

    nonisolated static var collectibleIDs: Set<String> { SaintQuizFactory.collectibleIDs }

    struct Record: Codable, Hashable {
        let saintID: String
        let collectedAt: Date
        let quizVersion: Int
    }

    @Published private(set) var records: [String: Record]

    private let storageKey = "klimax.saints.collection.v1"
    private let quizVersion = 1

    private init() {
        guard
            let data = UserDefaults.standard.data(forKey: storageKey),
            let decoded = try? JSONDecoder().decode([String: Record].self, from: data)
        else {
            records = [:]
            return
        }
        records = decoded
    }

    func contains(_ saint: SaintEntry) -> Bool {
        records[saint.id] != nil
    }

    func record(for saint: SaintEntry) -> Record? {
        records[saint.id]
    }

    @discardableResult
    func collect(_ saint: SaintEntry, at date: Date = Date()) -> Bool {
        guard SaintQuizFactory.hasQuiz(for: saint), records[saint.id] == nil else { return false }
        records[saint.id] = Record(
            saintID: saint.id,
            collectedAt: date,
            quizVersion: quizVersion
        )
        persist()
        return true
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

// MARK: - Gallery

enum CardCollectionFilter: String, CaseIterable, Identifiable {
    case all
    case collected

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "Όλες"
        case .collected: "Κρατημένες"
        }
    }
}

struct SaintCollectionView: View {
    @Environment(\.locale) private var locale
    let ranks: [SaintRank]
    let catalog: [SaintCollectionItem]
    @Binding var rankID: String?
    var showsCatalogHeader = true
    var tourOpen: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject private var collection = SaintCollectionStore.shared
    @State private var query = ""
    @State private var filter: CardCollectionFilter = .all

    private func matchingItems(in catalog: [SaintCollectionItem]) -> [SaintCollectionItem] {
        let queryKey = saintSearchKey(query)
        if filter == .all && queryKey.isEmpty { return catalog }
        return catalog.filter { item in
            let matchesFilter = filter == .all || collection.contains(item.saint)
            guard matchesFilter else { return false }
            guard !queryKey.isEmpty else { return true }

            let haystack = saintSearchKey([
                item.saint.name,
                item.saint.nameEnglish ?? "",
                item.saint.feast ?? "",
                item.saint.rankTitle ?? "",
                item.rank.titleGreek,
                item.rank.titleEnglish ?? ""
            ].joined(separator: " "))
            return haystack.contains(queryKey)
        }
    }

    @State private var searching = false

    var body: some View {
        let publishedRanks = Set(catalog.map(\.rank.id))
        let available = ranks.filter { publishedRanks.contains($0.id) }
        let categoryItems = rankID.map { id in catalog.filter { $0.rank.id == id } } ?? catalog
        let saintCount = ranks.filter { rankID == nil || $0.id == rankID }.reduce(0) { $0 + $1.saints.count }
        let moreQuizzesComing = !categoryItems.isEmpty && categoryItems.count < saintCount
        let displayedItems = matchingItems(in: categoryItems)
        let collectedCount = categoryItems.filter { collection.contains($0.saint) }.count
        return VStack(alignment: .leading, spacing: 14) {
            if !categoryItems.isEmpty {
                if showsCatalogHeader {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Οι κάρτες σου").font(.system(.title2, design: .serif, weight: .semibold))
                            if moreQuizzesComing {
                                Text("Περισσότερα κουίζ έρχονται σύντομα")
                                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                            }
                        }
                        Spacer()
                        CardCollectionCount(earned: collectedCount, total: categoryItems.count)
                    }
                }
                CardCollectionControls(filter: $filter, query: $query, searching: $searching,
                                       placeholder: "Αναζήτηση αγίου")
            }
            HStack(spacing: 8) {
                if ranks.count > 1 && !available.isEmpty {
                    categoryPicker(available, selectionID: rankID)
                }
                if !showsCatalogHeader {
                    Spacer(minLength: 0)
                    CardCollectionCount(earned: collectedCount, total: categoryItems.count)
                }
            }
            if categoryItems.isEmpty {
                upcomingQuizzes
            } else {
                ZStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 14) {
                        if !searching {
                            if filter == .collected {
                                let fraction = Double(collectedCount) / Double(categoryItems.count)
                                collectionBanner(title: "Πρόοδος συλλογής", detail: Text("\(collectedCount) από \(categoryItems.count) κάρτες"),
                                                 rank: rankID ?? categoryItems.first?.rank.id) {
                                    Text(fraction, format: .percent.precision(.fractionLength(0...1)))
                                        .font(.subheadline.weight(.semibold).monospacedDigit())
                                }
                                .accessibilityElement(children: .combine)
                            } else if let next = categoryItems.first(where: { !collection.contains($0.saint) }) {
                                NavigationLink {
                                    SaintCollectibleCardView(item: next, allItems: categoryItems, showsCatalogLink: true)
                                } label: {
                                    collectionBanner(title: "Επόμενο κουίζ", detail: Text(locale.saintName(next.saint).interfaceGreek), rank: next.rank.id) {
                                        Image(systemName: "arrow.right")
                                    }
                                }.buttonStyle(.plain)
                                    .accessibilityIdentifier("collection.saints.next")
                            }
                        }

                        if displayedItems.isEmpty {
                            emptyState
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 146, maximum: 224), spacing: 10)], spacing: 16) {
                                ForEach(displayedItems) { item in
                                    if let tourOpen, item.id == "petros" {
                                        Button(action: tourOpen) {
                                            SaintCollectionTile(item: item, isCollected: false, collectedAt: nil)
                                        }
                                        .buttonStyle(CalmCardStyle())
                                        .accessibilityIdentifier("guide.saint.tile")
                                        .guideFocus(true)
                                    } else {
                                        NavigationLink {
                                            SaintCollectibleCardView(item: item, allItems: displayedItems, showsCatalogLink: true)
                                        } label: {
                                        SaintCollectionTile(item: item, isCollected: collection.contains(item.saint),
                                                            collectedAt: collection.record(for: item.saint)?.collectedAt)
                                        }.buttonStyle(CalmCardStyle())
                                            .allowsHitTesting(tourOpen == nil)
                                            .accessibilityIdentifier("collection.saint.\(item.id)")
                                    }
                                }
                            }
                        }
                    }
                    .id(rankID)
                    .transition(.opacity)
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.19), value: rankID)
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 14).padding(.bottom, 54)
    }

    private var upcomingQuizzes: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack")
                .font(.title2)
                .foregroundStyle(Gild.accentForeground)
                .frame(width: 56, height: 56)
                .background(Gild.accentForeground.opacity(0.08), in: Circle())
                .accessibilityHidden(true)
            Text("Τα κουίζ έρχονται σύντομα")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text("Οι κάρτες των Αγίων αυτής της κατηγορίας θα εμφανιστούν εδώ μόλις προστεθούν τα κουίζ τους.")
                .font(.subheadline)
                .foregroundStyle(Paper.inkSoft)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }

    private func collectionBanner<Trailing: View>(title: LocalizedStringKey, detail: Text, rank: String?,
                                                   @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 12) {
            LogosOrthodoxCross().stroke(SaintPrint.gold, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                .frame(width: 19, height: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption).foregroundStyle(SaintPrint.gold)
                detail.font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
            }
            Spacer()
            trailing()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.vertical, 11)
        .background {
            ZStack {
                Color(red: 0.08, green: 0.19, blue: 0.20)
                if let rank {
                    SaintEditionBorder(edition: SaintEdition(rankID: rank)).opacity(0.22)
                }
            }.clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(SaintPrint.gold.opacity(0.42)) }
    }

    private func categoryPicker(_ available: [SaintRank], selectionID: String?) -> some View {
        let selection = available.first { $0.id == selectionID }
        let selectionTitle = selection.map { locale.saintRank($0) } ?? locale.orthodox("Όλες οι κατηγορίες")
        return HStack(spacing: 8) {
            Menu {
                Picker("Κατηγορία", selection: Binding(get: { selectionID }, set: { rankID = $0 })) {
                    Text("Όλες οι κατηγορίες").tag(nil as String?)
                    ForEach(available) { rank in
                        Text(locale.saintRank(rank)).tag(Optional(rank.id))
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal.decrease")
                    SaintRankLabel(title: selectionTitle)
                        .multilineTextAlignment(.leading)
                    Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                }
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12).frame(minHeight: 44)
                .background(Paper.lockedFill, in: Capsule())
            }
            .accessibilityLabel("Φίλτρο κατηγορίας")
            .accessibilityValue(selectionTitle)
            .accessibilityIdentifier("collection.saints.category")
            if selection != nil {
                Button { rankID = nil } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Καθαρισμός κατηγορίας")
            }
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: filter == .collected ? "rectangle.portrait.on.rectangle.portrait" : "magnifyingglass")
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(Paper.gold)

            Text(!saintSearchKey(query).isEmpty ? "Δεν βρέθηκε κάρτα για αυτή την αναζήτηση." :
                filter == .collected ? "Δεν έχεις κρατήσει ακόμη κάποια κάρτα εδώ." : "Δεν υπάρχουν διαθέσιμα κουίζ.")
                .font(.system(size: 16, design: .serif))
                .foregroundStyle(Paper.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
    }
}

struct CardCollectionCount: View {
    let earned: Int
    let total: Int

    var body: some View {
        Label("\(earned) / \(total)", systemImage: "rectangle.stack.fill")
            .font(.caption.monospacedDigit()).foregroundStyle(Paper.inkSoft)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityLabel("Κρατημένες κάρτες από το σύνολο")
            .accessibilityValue("\(earned) από \(total)")
    }
}

struct CardCollectionControls: View {
    @Binding var filter: CardCollectionFilter
    @Binding var query: String
    @Binding var searching: Bool
    let placeholder: LocalizedStringKey
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(CardCollectionFilter.allCases) { option in
                    Button { filter = option } label: {
                        Text(LocalizedStringKey(option.title)).font(.subheadline.weight(.semibold))
                            .foregroundStyle(filter == option ? Paper.bg : Paper.ink)
                            .padding(.horizontal, 12).frame(minHeight: 40)
                            .background(filter == option ? Paper.ink : Paper.lockedFill,
                                        in: RoundedRectangle(cornerRadius: 9))
                    }
                    .accessibilityAddTraits(filter == option ? .isSelected : [])
                    .accessibilityIdentifier("collection.filter.\(option.rawValue)")
                }
                Spacer(minLength: 0)
                Button {
                    searching.toggle()
                    searchFocused = searching
                    if !searching { query = "" }
                } label: {
                    Image(systemName: searching ? "xmark" : "magnifyingglass").frame(width: 44, height: 44)
                }
                .accessibilityLabel(searching ? "Κλείσιμο αναζήτησης" : placeholder)
                .accessibilityIdentifier("collection.search.toggle")
            }
            .buttonStyle(.plain)

            if searching {
                TextField(placeholder, text: $query)
                    .foregroundStyle(Paper.ink)
                    .focused($searchFocused).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(12).background(Paper.lockedFill, in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityIdentifier("collection.search.field")
            }
        }
    }
}

struct SaintCollectionTile: View {
    @Environment(\.locale) private var locale
    let item: SaintCollectionItem
    let isCollected: Bool
    let collectedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SaintCardFace(
                item: item,
                isCollected: isCollected,
                collectedAt: collectedAt,
                side: .front,
                compact: true
            )
            .aspectRatio(0.69, contentMode: .fit)

            Label(isCollected ? "Στη συλλογή" : "Διαθέσιμο κουίζ",
                  systemImage: isCollected ? "checkmark.seal.fill" : "questionmark.circle")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isCollected ? Gild.accentForeground : Paper.inkSoft)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(Paper.lockedFill, in: Capsule())
                .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(locale.saintName(item.saint).interfaceGreek)
        .accessibilityValue(isCollected ? "κάρτα κρατημένη" : "κάρτα κλειστή")
    }
}

// The profile opens the same cards and actions without the biography catalogue switch.
struct SaintCardGallery: View {
    @State private var store = SaintsStore.shared
    @State private var catalog: [SaintCollectionItem]?
    @State private var rankID: String?

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            if let catalog {
                ScrollView {
                    SaintCollectionView(ranks: store.ranks, catalog: catalog, rankID: $rankID, showsCatalogHeader: false)
                        .padding(.top, 14)
                }
                .scrollDismissesKeyboard(.interactively)
            } else if store.ranks.isEmpty, let error = store.loadError {
                Text(error).foregroundStyle(Paper.inkSoft)
            } else {
                ProgressView().tint(Paper.gold)
            }
        }
        .navigationTitle("Κάρτες Αγίων")
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.load() }
        .task(id: store.catalogRevision) {
            let snapshot = store.ranks
            guard !snapshot.isEmpty else { return }
            let items = await Task.detached(priority: .userInitiated) {
                snapshot.saintCollectionItems
            }.value
            guard !Task.isCancelled else { return }
            catalog = items
        }
    }
}

// MARK: - Full card

struct SaintCollectibleCardView: View {
    let item: SaintCollectionItem
    let allItems: [SaintCollectionItem]
    let showsCatalogLink: Bool
    @State private var quizItem: SaintCollectionItem?
    @ObservedObject private var collection = SaintCollectionStore.shared

    var body: some View {
        CollectibleCardDeck(item: item, allItems: allItems, aspect: 0.69, outline: AnyShape(SaintPrintOutline()),
                            canFlip: { collection.contains($0.saint) }) { entry, reversed in
            SaintCardFace(item: entry, isCollected: collection.contains(entry.saint),
                          collectedAt: collection.record(for: entry.saint)?.collectedAt,
                          side: reversed ? .back : .front, compact: false)
        } action: { entry in
            if collection.contains(entry.saint) {
                Button { quizItem = entry } label: {
                    Label("Κουίζ", systemImage: "arrow.clockwise").frame(minHeight: 46)
                }
                .buttonStyle(.bordered).tint(Gild.accentForeground)
                .accessibilityIdentifier("collection.saint.quiz")
            } else {
                Button { quizItem = entry } label: {
                    Label("Γνώρισε τον Άγιο", systemImage: "questionmark.bubble")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(Paper.bg).background(Paper.ink, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("collection.saint.quiz")
            }
        } reading: { entry in
            if showsCatalogLink || item.id != entry.id {
                NavigationLink { SaintDetailView(saint: entry.saint) } label: {
                    Label("Διάβασε τον βίο", systemImage: "book")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Paper.ink).frame(minHeight: 44)
                }.buttonStyle(.plain)
                    .accessibilityIdentifier("collection.saint.life")
            }
        }
        .background {
            Paper.bg.overlay {
                RadialGradient(colors: [Paper.gold.opacity(0.13), .clear], center: .top, startRadius: 12, endRadius: 510)
            }.ignoresSafeArea()
        }
        .navigationTitle("Συλλογή Αγίων")
        .toolbarBackground(Paper.bg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fullScreenCover(item: $quizItem) { SaintCardQuizView(item: $0) }
    }
}

/// The same card faces and gestures as the collection, without a collection record.
struct SaintPracticeDeck<Footer: View>: View {
    let item: SaintCollectionItem
    var isCollected = true
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        CollectibleCardDeck(item: item, allItems: [item], aspect: 0.69, outline: AnyShape(SaintPrintOutline()),
                            canFlip: { _ in isCollected }) { entry, reversed in
            SaintCardFace(item: entry, isCollected: isCollected, collectedAt: nil,
                          side: reversed ? .back : .front, compact: false)
        } action: { _ in
            EmptyView()
        } reading: { _ in
            footer()
        }
    }
}

/// Keep three prints visible for paging, tilting and flipping cards.
/// Keep the filtered order from opening the deck even when a reward changes the gallery.
struct CollectibleCardDeck<Item: Identifiable, Face: View, Action: View, Reading: View>: View {
    @State private var items: [Item]
    @State private var index: Int
    @State private var flippedID: Item.ID?
    private let aspect: CGFloat
    private let outline: AnyShape
    private let canFlip: (Item) -> Bool
    private let face: (Item, Bool) -> Face
    private let action: (Item) -> Action
    private let reading: (Item) -> Reading
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.34, bounce: 0.08)))
    private var drag = CGSize.zero

    init(item: Item, allItems: [Item], aspect: CGFloat, outline: AnyShape,
         canFlip: @escaping (Item) -> Bool,
         @ViewBuilder face: @escaping (Item, Bool) -> Face,
         @ViewBuilder action: @escaping (Item) -> Action,
         @ViewBuilder reading: @escaping (Item) -> Reading) {
        let start = allItems.firstIndex { $0.id == item.id }
        _items = State(initialValue: start == nil ? [item] : allItems)
        _index = State(initialValue: start ?? 0)
        self.aspect = aspect
        self.outline = outline
        self.canFlip = canFlip
        self.face = face
        self.action = action
        self.reading = reading
    }

    private var item: Item { items[index] }

    var body: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 4) {
                GeometryReader { space in
                    let width = min(360, space.size.width * 0.79, (space.size.height - 20) * aspect)
                    deck(width: width, height: width / aspect)
                }
                .frame(minHeight: 210, idealHeight: 210, maxHeight: 550)
                cardControls
            }
            GeometryReader { space in
                let width = min(270, space.size.width * 0.65)
                ScrollView {
                    VStack(spacing: 4) {
                        deck(width: width, height: width / aspect)
                            .frame(height: width / aspect + 20)
                        cardControls
                    }
                }
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 14)
        .foregroundStyle(Paper.ink)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private var cardControls: some View {
        VStack(spacing: 4) {
            if items.count > 1 {
                HStack(spacing: 12) {
                    stepButton(-1)
                    Text("\(index + 1) / \(items.count)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Paper.inkSoft)
                        .accessibilityIdentifier("collection.deck.position")
                    stepButton(1)
                }
            }
            VStack(spacing: 10) {
                if canFlip(item) {
                    HStack {
                        Button { flip() } label: {
                            Label(flippedID == item.id ? "Μπροστινή όψη" : "Πίσω όψη", systemImage: "rotate.3d")
                                .frame(maxWidth: .infinity, minHeight: 46)
                        }
                        .buttonStyle(.bordered).tint(Gild.accentForeground)
                        .accessibilityIdentifier("collection.deck.flip")
                        action(item)
                    }
                } else {
                    action(item)
                }
                reading(item)
            }
        }
        .frame(maxWidth: 360)
        .padding(.horizontal, 22)
        .fixedSize(horizontal: false, vertical: true)
    }


    private func deck(width: CGFloat, height: CGFloat) -> some View {
        let stride = width + 15
        let horizontal = abs(drag.width) > abs(drag.height) ? drag.width : 0
        let edge = (horizontal > 0 && index == 0) || (horizontal < 0 && index == items.count - 1)
        let shift = min(stride, max(-stride, horizontal * (edge ? 0.16 : 1)))
        // A full drag exposes the card beyond the next one. Mount it before the
        // drag so that it travels with the row instead of appearing on release.
        return ZStack {
            ForEach(max(0, index - 2)...min(items.count - 1, index + 2), id: \.self) { position in
                let entry = items[position]
                let current = position == index
                let reversed = flippedID == entry.id
                // Only swapping faces inside a card should trigger a flip.
                ZStack {
                    face(entry, reversed)
                        .id(reversed)
                        .transition(reduceMotion ? .opacity : .modifier(active: CardFlip(angle: reversed ? 180 : -180),
                                                                        identity: CardFlip(angle: 0)))
                }
                .frame(width: width, height: height)
                .modifier(CardTilt(drag: current ? drag : .zero, outline: outline))
                .scaleEffect(current || reduceMotion ? 1 : 0.95)
                .offset(x: CGFloat(position) * stride)
                .transition(.identity)
                .accessibilityHidden(!current)
            }
        }
        .offset(x: shift - CGFloat(index) * stride)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture { if canFlip(item) { flip() } }
        .simultaneousGesture(
            DragGesture(minimumDistance: 6, coordinateSpace: .global)
                .updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in
                    let delta = value.translation
                    guard abs(delta.width) > abs(delta.height) * 1.2,
                          abs(delta.width) > width * 0.22 || abs(value.predictedEndTranslation.width) > width * 0.50 else { return }
                    step(delta.width < 0 ? 1 : -1)
                }
        )
    }

    private func flip() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.48, bounce: 0.08)) {
            flippedID = flippedID == item.id ? nil : item.id
        }
    }

    private func step(_ direction: Int) {
        let next = index + direction
        guard items.indices.contains(next) else { return }
        withAnimation(reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.08)) {
            flippedID = nil
            index = next
        }
    }

    private func stepButton(_ direction: Int) -> some View {
        Button { step(direction) } label: {
            Image(systemName: direction < 0 ? "chevron.left" : "chevron.right")
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .disabled(!items.indices.contains(index + direction))
        .accessibilityIdentifier(direction < 0 ? "collection.deck.previous" : "collection.deck.next")
        .accessibilityLabel(direction < 0 ? "Προηγούμενη κάρτα" : "Επόμενη κάρτα")
    }
}

private struct CardTilt: ViewModifier {
    let drag: CGSize
    var outline = AnyShape(SaintPrintOutline())
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    LinearGradient(colors: [.white.opacity(0.16), .clear, .white.opacity(0.04)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .opacity(min(1, (abs(drag.width) + abs(drag.height)) / 65))
                        .clipShape(outline)
                        .allowsHitTesting(false)
                }
            }
            .shadow(color: .black.opacity(0.17), radius: 8, y: 7)
            .rotation3DEffect(.degrees(reduceMotion ? 0 : min(9, max(-9, -drag.height / 7))),
                              axis: (x: 1, y: 0, z: 0))
            .rotation3DEffect(.degrees(reduceMotion ? 0 : min(12, max(-12, drag.width / 6))),
                              axis: (x: 0, y: 1, z: 0))
    }
}

private struct CardFlip: AnimatableModifier {
    var angle: Double
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        content.opacity(abs(angle) <= 90 ? 1 : 0)
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
    }
}

private enum SaintPrint {
    static let paper = Color(red: 0.96, green: 0.89, blue: 0.74)
    static let gold = Color(red: 0.86, green: 0.68, blue: 0.38)
}

private struct SaintPrintOutline: InsettableShape {
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> Self {
        Self(insetAmount: insetAmount + amount)
    }

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let r = max(0, box.width * 0.035)
        let cut = box.width * 0.17
        var path = Path()
        path.move(to: CGPoint(x: box.minX + r, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX - r, y: box.minY))
        path.addQuadCurve(to: CGPoint(x: box.maxX, y: box.minY + r), control: CGPoint(x: box.maxX, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - cut))
        path.addLine(to: CGPoint(x: box.maxX - cut, y: box.maxY))
        path.addLine(to: CGPoint(x: box.minX + r, y: box.maxY))
        path.addQuadCurve(to: CGPoint(x: box.minX, y: box.maxY - r), control: CGPoint(x: box.minX, y: box.maxY))
        path.addLine(to: CGPoint(x: box.minX, y: box.minY + r))
        path.addQuadCurve(to: CGPoint(x: box.minX + r, y: box.minY), control: CGPoint(x: box.minX, y: box.minY))
        path.closeSubpath()
        return path
    }
}

/// The collection cover shows the backs of three prints. It can be displayed
/// even if the reader has not unlocked a single portrait yet.
struct CardAlbumArtwork: View {
    private let colors = [Color(red: 0.37, green: 0.11, blue: 0.15),
                          Color(red: 0.10, green: 0.20, blue: 0.32),
                          Color(red: 0.06, green: 0.24, blue: 0.23)]

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width * 0.25, geo.size.height * 0.55)
            ZStack {
                LinearGradient(colors: [Color(red: 0.05, green: 0.16, blue: 0.19),
                                        Color(red: 0.21, green: 0.37, blue: 0.36)],
                               startPoint: .bottomLeading, endPoint: .topTrailing)
                Image("LogosMaterialLeather").resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped().blendMode(.softLight).opacity(0.45)
                ForEach(colors.indices, id: \.self) { i in
                    let side: CGFloat = i == 0 ? -1 : i == 1 ? 1 : 0
                    ZStack {
                        colors[i]
                        SaintPrintRays().opacity(0.38)
                        SaintPrintOutline().inset(by: w * 0.055)
                            .strokeBorder(SaintPrint.gold.opacity(0.55), lineWidth: 0.75)
                        LogosOrthodoxCross()
                            .stroke(SaintPrint.paper, style: StrokeStyle(lineWidth: w * 0.027, lineCap: .round))
                            .frame(width: w * 0.23, height: w * 0.36)
                            .offset(y: -w * 0.25)
                    }
                    .frame(width: w, height: w * 1.48)
                    .clipShape(SaintPrintOutline())
                    .overlay(SaintPrintOutline().strokeBorder(SaintPrint.gold, lineWidth: 1.5))
                    .rotationEffect(.degrees(side * 17))
                    .offset(x: w * side * 0.60, y: abs(side) * w * 0.20)
                }
                .offset(x: geo.size.width * 0.155, y: -w * 0.045)
            }
            .overlay(LinearGradient(colors: [.black.opacity(0.35), .clear],
                                    startPoint: .bottomLeading, endPoint: .center))
            .frame(width: geo.size.width, height: geo.size.height).clipped()
        }
        .accessibilityHidden(true)
    }
}

private struct SaintPrintRays: View {
    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width * 0.5, y: size.height * 0.32)
            let reach = hypot(size.width, size.height)
            var engraving = Path()
            for index in 0..<32 {
                let angle = Double(index) * .pi / 16
                engraving.move(to: centre)
                for edge in [angle, angle + 0.025] {
                    engraving.addLine(to: CGPoint(x: centre.x + cos(edge) * reach,
                                                  y: centre.y + sin(edge) * reach))
                }
                engraving.closeSubpath()
            }
            context.fill(engraving, with: .color(SaintPrint.gold))
            context.stroke(engraving, with: .color(.black.opacity(0.62)), lineWidth: max(0.5, size.width * 0.003))
            for fraction in [0.37, 0.39, 0.64, 0.66] {
                let r = size.width * fraction
                let circle = Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
                context.stroke(circle, with: .color(SaintPrint.paper.opacity(0.82)), lineWidth: max(0.6, size.width * 0.004))
            }
        }
        .accessibilityHidden(true)
    }
}

// Each border is a visual interpretation of the rank, shared by the gallery, deck and quiz.
private enum SaintEdition: String {
    case apostles = "apostoloi", prophets = "profitai", hierarchs = "ierarchai"
    case martyrs = "martyres", monastics = "osioi", confessors = "omologitai"
    case healers = "anargyroi", newMartyrs = "neomartyres", righteous = "dikaioi"
    case saints = "agioi", missionaries = "isapostoloi", angels = "asomatoi"

    init(rankID: String) { self = Self(rawValue: rankID) ?? .saints }

    var illustratedPlate: String? {
        switch self {
        case .monastics: "SaintPlateHermitage"
        case .confessors: "SaintPlateWitness"
        case .healers: "SaintPlateApothecary"
        case .newMartyrs: "SaintPlateVigil"
        case .righteous: "SaintPlateOlive"
        case .saints: "SaintPlateTesserae"
        case .missionaries: "SaintPlateVoyage"
        case .angels: "SaintPlateChoir"
        case .prophets: "SaintPlateSinai"
        case .apostles, .hierarchs, .martyrs: nil
        }
    }

    var lightStock: Bool {
        switch self {
        case .healers, .righteous: true
        default: false
        }
    }

    var centeredTitle: Bool {
        switch self {
        case .hierarchs, .martyrs, .confessors, .angels, .saints: true
        default: false
        }
    }

    // The portrait sits inside the printed design; ornaments stay off the face.
    func window(in bounds: CGRect) -> Path {
        let w = bounds.width, h = bounds.height
        switch self {
        case .apostles, .missionaries, .monastics:
            return Path(bounds)
        case .angels, .martyrs, .saints:
            let oval = CGRect(x: w * 0.095, y: h * 0.055, width: w * 0.81, height: h * 0.64)
            return Path(ellipseIn: oval)
        case .hierarchs, .confessors, .newMartyrs:
            let bay = CGRect(x: w * 0.13, y: h * 0.055, width: w * 0.74, height: h * 0.64)
            return UnevenRoundedRectangle(topLeadingRadius: bay.width / 2, bottomLeadingRadius: 2,
                                          bottomTrailingRadius: 2, topTrailingRadius: bay.width / 2).path(in: bay)
        case .prophets, .healers, .righteous:
            let page = CGRect(x: w * 0.14, y: h * 0.07, width: w * 0.72, height: h * 0.62)
            return RoundedRectangle(cornerRadius: w * 0.015).path(in: page)
        }
    }

    var panoramic: Bool { self == .apostles || self == .missionaries || self == .monastics }
}

private struct SaintEditionBorder: View {
    let edition: SaintEdition

    var body: some View {
        if edition == .apostles {
            SaintPrintRays()
        } else {
            Canvas { context, size in
                context.scaleBy(x: size.width / 100, y: size.height / 145)
                // A left and right impression of the same engraving.
                drawMargin(in: context)
                context.translateBy(x: 100, y: 0)
                context.scaleBy(x: -1, y: 1)
                drawMargin(in: context)
            }.accessibilityHidden(true)
        }
    }

    private func drawMargin(in context: GraphicsContext) {
        let ink = edition.lightStock ? Color(red: 0.36, green: 0.24, blue: 0.14) : SaintPrint.gold
        var line = Path()
        var solid = Path()
        func rule(_ x: CGFloat, _ y: CGFloat, _ endX: CGFloat, _ endY: CGFloat) {
            line.move(to: CGPoint(x: x, y: y))
            line.addLine(to: CGPoint(x: endX, y: endY))
        }
        func leaf(x: CGFloat, y: CGFloat, dx: CGFloat, dy: CGFloat, breadth: CGFloat) {
            let root = CGPoint(x: x, y: y), tip = CGPoint(x: x + dx, y: y + dy)
            solid.move(to: root)
            solid.addQuadCurve(to: tip, control: CGPoint(x: x + dx * 0.4 - breadth, y: y + dy * 0.6))
            solid.addQuadCurve(to: root, control: CGPoint(x: x + dx * 0.6 + breadth, y: y + dy * 0.4))
            solid.closeSubpath()
        }
        switch edition {
        case .apostles: break
        case .prophets: // Facets cut into the Sinai enamel.
            for y in stride(from: 6.0, through: 105, by: 18) {
                line.move(to: CGPoint(x: 2, y: y + 18))
                line.addLines([CGPoint(x: 12, y: y), CGPoint(x: 8, y: y + 12), CGPoint(x: 15, y: y + 6)])
            }
        case .hierarchs: // Cross-woven bands recall the bishop's omophorion.
            rule(3, 0, 3, 145)
            rule(12, 0, 12, 145)
            for y in stride(from: 9.0, through: 139, by: 13) {
                solid.addRect(CGRect(x: 6.4, y: y - 3.4, width: 2.2, height: 6.8))
                solid.addRect(CGRect(x: 4.1, y: y - 1.1, width: 6.8, height: 2.2))
            }
        case .martyrs: // Paired palms rise like a victor's wreath.
            line.move(to: CGPoint(x: 18, y: 101))
            line.addQuadCurve(to: CGPoint(x: 12, y: 14), control: CGPoint(x: -3, y: 56))
            for i in 0..<13 {
                let t = CGFloat(i) / 12, y = 93 - t * 70, x = 7 + 34 * pow(t - 0.55, 2)
                leaf(x: x, y: y, dx: -5, dy: -12, breadth: 1.6)
                leaf(x: x, y: y, dx: 7, dy: -10, breadth: 1.6)
            }
        case .monastics: // Mountain ridges around a place of retreat.
            for i in 0..<8 {
                let y = CGFloat(i * 7)
                line.move(to: CGPoint(x: 0, y: 55 + y))
                line.addLine(to: CGPoint(x: 9, y: 39 + y))
                line.addLine(to: CGPoint(x: 15, y: 47 + y))
                line.addLine(to: CGPoint(x: 24, y: 30 + y))
                line.addLine(to: CGPoint(x: 50, y: 58 + y))
            }
        case .confessors: // Pillars stand for steadfast witness.
            line.addRect(CGRect(x: 3, y: 22, width: 10, height: 4))
            line.addRect(CGRect(x: 4, y: 95, width: 9, height: 4))
            for x in [5.0, 7.0, 9.0, 11.0] { rule(x, 26, x, 95) }
            for x in [3.0, 10.0] { line.addEllipse(in: CGRect(x: x, y: 18, width: 4, height: 4)) }
        case .healers: // Apothecary sprigs and a medicine vessel.
            rule(7, 81, 7, 19)
            for y in stride(from: 28.0, through: 72, by: 9) {
                leaf(x: 7, y: y, dx: -4, dy: -5, breadth: 2.3)
                leaf(x: 7, y: y + 3, dx: 5, dy: -5, breadth: 2.3)
            }
            line.move(to: CGPoint(x: 2, y: 83))
            line.addQuadCurve(to: CGPoint(x: 13, y: 83), control: CGPoint(x: 7, y: 100))
            rule(2, 83, 13, 83)
            rule(4, 94, 11, 94)
        case .newMartyrs: // A row of vigil lights commemorates their witness.
            for y in [22.0, 47.0, 72.0, 97.0] {
                leaf(x: 7.5, y: y, dx: 1, dy: -9, breadth: 3.5)
                rule(3, y + 2, 12, y + 2)
                line.move(to: CGPoint(x: 3, y: y + 2))
                line.addQuadCurve(to: CGPoint(x: 12, y: y + 2), control: CGPoint(x: 7.5, y: y + 14))
            }
        case .righteous: // A fruit-bearing tree, rooted at the foot of the page.
            line.move(to: CGPoint(x: 9, y: 102))
            line.addQuadCurve(to: CGPoint(x: 7, y: 17), control: CGPoint(x: 2, y: 56))
            for y in stride(from: 26.0, through: 91, by: 13) {
                rule(6, y + 2, 11, y - 5)
                leaf(x: 6, y: y, dx: -4, dy: -7, breadth: 2)
                solid.addEllipse(in: CGRect(x: 9, y: y - 8, width: 3.5, height: 4))
            }
        case .saints: // A tessellated icon frame for saints of many callings.
            for i in 0..<14 {
                let y = CGFloat(i * 8 + 4)
                line.move(to: CGPoint(x: 7, y: y))
                line.addLines([CGPoint(x: 11, y: y + 4), CGPoint(x: 7, y: y + 8), CGPoint(x: 3, y: y + 4)])
                line.closeSubpath()
                solid.addRect(CGRect(x: 6, y: y + 3, width: 2, height: 2))
            }
        case .missionaries: // Routes and waypoints evoke journeys to new communities.
            line.move(to: CGPoint(x: 12, y: 9))
            for (x, y) in [(6.0, 22.0), (14, 43), (5, 65), (16, 87), (8, 109)] {
                line.addLine(to: CGPoint(x: x, y: y))
                solid.addEllipse(in: CGRect(x: x - 1.8, y: y - 1.8, width: 3.6, height: 3.6))
            }
        case .angels: // Sweeping feather vanes form the sides of a wing.
            for i in 0..<16 {
                let y = CGFloat(i * 4 + 8)
                line.move(to: CGPoint(x: 18, y: y))
                line.addQuadCurve(to: CGPoint(x: 1, y: y + 29), control: CGPoint(x: 15, y: y + 19))
                line.addQuadCurve(to: CGPoint(x: 13, y: y + 6), control: CGPoint(x: 3, y: y + 15))
            }
        }
        context.fill(solid, with: .color(ink.opacity(0.90)))
        context.stroke(line, with: .color(ink.opacity(0.84)), style: StrokeStyle(lineWidth: 0.65, lineCap: .round, lineJoin: .round))
    }
}

private enum SaintCardSide {
    case front
    case back
}

// Blur the printed artwork as one layer, keeping the saint's name and date legible.
private struct SaintPrintVeil: ViewModifier {
    let locked: Bool
    let width: CGFloat
    var sealOffset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .compositingGroup()
            .blur(radius: locked ? width * 0.067 : 0)
            .overlay {
                if locked {
                    Color.black.opacity(0.13)
                    Image(systemName: "lock.fill")
                        .font(.system(size: width * 0.09, weight: .medium))
                        .foregroundStyle(SaintPrint.paper)
                        .frame(width: width * 0.235, height: width * 0.235)
                        .background(.black.opacity(0.46), in: Circle())
                        .overlay(Circle().strokeBorder(SaintPrint.paper.opacity(0.65), lineWidth: 0.8))
                        .offset(y: sealOffset)
                }
            }
            .accessibilityHidden(true)
    }
}

private struct SaintCardFace: View {
    @Environment(\.locale) private var locale
    let item: SaintCollectionItem
    let isCollected: Bool
    let collectedAt: Date?
    let side: SaintCardSide
    let compact: Bool

    private var palette: SaintCardPalette {
        .forRank(item.rank.id)
    }

    private var edition: SaintEdition { SaintEdition(rankID: item.rank.id) }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let depth: CGFloat = compact ? 2 : 4
            ZStack(alignment: .top) {
                SaintPrintOutline().fill(LinearGradient(colors: [palette.bottom, SaintPrint.gold, palette.top],
                                                         startPoint: .leading, endPoint: .trailing))
                ZStack {
                    if side == .front {
                        if let plate = edition.illustratedPlate {
                            illustratedFront(plate: plate, width: w, height: h - depth)
                        } else {
                            front(width: w, height: h - depth)
                        }
                    } else {
                        LinearGradient(colors: [palette.top, palette.bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                        SaintEditionBorder(edition: edition).opacity(0.24)
                        back(width: w, height: h - depth)
                    }
                }
                .frame(width: w, height: h - depth)
                .clipShape(SaintPrintOutline())
                .overlay {
                    SaintPrintOutline().strokeBorder(LinearGradient(colors: [SaintPrint.paper, SaintPrint.gold, .white.opacity(0.8), palette.rim],
                                                                    startPoint: .topLeading, endPoint: .bottomTrailing),
                                                     lineWidth: compact ? 1.15 : 2)
                }
            }
        }
    }

    private func illustratedFront(plate: String, width: CGFloat, height: CGFloat) -> some View {
        let centered = [.confessors, .newMartyrs, .angels].contains(edition)
        return ZStack {
            Image(plate).resizable().accessibilityHidden(true)
            if let icon = item.saint.icon, !icon.isEmpty {
                // A single optical centre across editions, preserving the original pose and halo.
                let artWidth = width * 0.81
                let artHeight = height * 0.65
                PreparedCardArtwork(icon) { image in
                    image.resizable().scaledToFill()
                        .frame(width: artWidth, height: artHeight, alignment: .top)
                        .clipped()
                        .mask {
                            LinearGradient(stops: [
                                .init(color: .clear, location: 0), .init(color: .black, location: 0.11),
                                .init(color: .black, location: 0.89), .init(color: .clear, location: 1)
                            ], startPoint: .leading, endPoint: .trailing)
                        }
                        .mask {
                            LinearGradient(stops: [
                                .init(color: .clear, location: 0), .init(color: .black, location: 0.075),
                                .init(color: .black, location: 0.78), .init(color: .clear, location: 1)
                            ], startPoint: .top, endPoint: .bottom)
                        }
                }
                .frame(width: artWidth, height: artHeight)
                .position(x: width / 2, y: height * 0.395)
            } else {
                if edition == .prophets {
                    LogosOrthodoxCross()
                        .stroke(Color.brown, style: StrokeStyle(lineWidth: width * 0.012, lineCap: .round))
                        .frame(width: width * 0.20, height: height * 0.22)
                        .position(x: width / 2, y: height * 0.40)
                        .accessibilityHidden(true)
                } else {
                    Image(plate.replacingOccurrences(of: "SaintPlate", with: "SaintSeal"))
                        .resizable().scaledToFit()
                        .frame(width: width * 0.65, height: height * 0.45)
                        .position(x: width / 2, y: height * 0.40)
                        .accessibilityHidden(true)
                }
            }
        }
        .modifier(SaintPrintVeil(locked: !isCollected, width: width, sealOffset: -height * 0.11))
        .overlay {
            VStack(spacing: 0) {
                HStack(spacing: width * 0.03) {
                    Text(locale.saintRank(item.rank).uppercased(with: locale))
                        .font(.system(size: width * 0.05, weight: .semibold))
                        .tracking(width * 0.005).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if isCollected {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: width * 0.055, weight: .medium))
                    }
                }
                .foregroundStyle(Color(red: 0.23, green: 0.15, blue: 0.09))
                .padding(.horizontal, width * 0.074)
                .frame(height: height * 0.106)
                Spacer(minLength: 0)
                VStack(alignment: centered ? .center : .leading, spacing: width * 0.022) {
                    Text(locale.saintName(item.saint).interfaceGreek)
                        .font(.system(size: width * (compact ? 0.117 : 0.109), weight: .medium, design: .serif))
                        .lineLimit(3).minimumScaleFactor(0.65)
                    if let feast = item.saint.feast, !feast.isEmpty {
                        Text(locale.saintFeast(feast).interfaceGreek)
                            .font(.system(size: width * 0.056, weight: .medium))
                            .lineLimit(2).minimumScaleFactor(0.8)
                            .foregroundStyle(SaintPrint.paper.opacity(0.84))
                    }
                }
                .foregroundStyle(SaintPrint.paper)
                .multilineTextAlignment(centered ? .center : .leading)
                .padding(.horizontal, width * 0.09)
                .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
                .frame(height: height * 0.295)
                .padding(.bottom, height * 0.03)
            }
        }
    }

    private func front(width: CGFloat, height: CGFloat) -> some View {
        let inset = width * 0.058
        let ink = Color(red: 0.08, green: 0.10, blue: 0.12)
        let field = edition == .apostles ? Color(red: 0.08, green: 0.36, blue: 0.40) : palette.top
        let paperFace = edition.lightStock
        let titleInk = paperFace ? ink : Color.white
        let window = edition.window(in: CGRect(x: 0, y: 0, width: width, height: height))
        let art = window.boundingRect
        return ZStack {
            LinearGradient(colors: paperFace ? [SaintPrint.paper, Color(red: 0.84, green: 0.74, blue: 0.58)] : [field, palette.bottom],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            SaintEditionBorder(edition: edition)
            if let icon = item.saint.icon, !icon.isEmpty {
                PreparedCardArtwork(icon) { image in
                    image.resizable().scaledToFill()
                        .frame(width: art.width * (edition.panoramic ? 0.92 : 1), height: art.height, alignment: .top)
                        .clipped()
                        .saturation(isCollected ? 1.08 : 0.70)
                        .mask {
                            if edition.panoramic {
                                LinearGradient(stops: [
                                    .init(color: .clear, location: 0), .init(color: .black, location: 0.17),
                                    .init(color: .black, location: 0.83), .init(color: .clear, location: 1)
                                ], startPoint: .leading, endPoint: .trailing)
                            } else { Color.black }
                        }
                        .position(x: art.midX, y: art.midY)
                        .mask(window.fill())
                }
            } else {
                LogosOrthodoxCross().stroke(paperFace ? palette.bottom : SaintPrint.paper, style: StrokeStyle(lineWidth: width * 0.012, lineCap: .round))
                    .frame(width: width * 0.25, height: height * 0.30)
                    .padding(.bottom, height * 0.18)
            }
            if edition.panoramic {
                LinearGradient(stops: [.init(color: .clear, location: 0.46),
                                       .init(color: .black.opacity(0.33), location: 0.64),
                                       .init(color: .black.opacity(0.93), location: 0.87),
                                       .init(color: .black, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            } else {
                window.stroke(paperFace ? ink.opacity(0.62) : SaintPrint.gold, lineWidth: max(0.7, width * 0.005))
            }
        }
        .modifier(SaintPrintVeil(locked: !isCollected, width: width, sealOffset: -height * 0.11))
        .overlay {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    SaintGlyph.forRank(item.rank.id, size: width * 0.075)
                        .foregroundStyle(ink)
                        .frame(width: width * 0.15, height: width * 0.18)
                        .background(SaintPrint.paper, in: UnevenRoundedRectangle(bottomTrailingRadius: width * 0.07))
                    Spacer()
                    if isCollected {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: width * 0.055, weight: .semibold)).foregroundStyle(ink)
                            .frame(width: width * 0.13, height: width * 0.18)
                            .background(SaintPrint.paper, in: UnevenRoundedRectangle(bottomLeadingRadius: width * 0.06))
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: edition.centeredTitle ? .center : .leading, spacing: width * 0.012) {
                    Text(locale.saintRank(item.rank).uppercased(with: locale))
                        .font(.system(size: width * 0.044, weight: .bold, design: .rounded))
                        .tracking(width * 0.004)
                        .foregroundStyle(paperFace ? palette.bottom : SaintPrint.paper)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(locale.saintName(item.saint).interfaceGreek)
                        .font(.system(size: width * (compact ? 0.117 : 0.104), weight: .medium, design: .serif))
                        .foregroundStyle(titleInk).lineLimit(3).minimumScaleFactor(0.63)
                    if let feast = item.saint.feast, !feast.isEmpty {
                        Text(locale.saintFeast(feast).interfaceGreek).font(.system(size: width * 0.053, weight: .medium))
                            .foregroundStyle(titleInk.opacity(0.84)).padding(.top, width * 0.012)
                    }
                }
                .frame(maxHeight: edition.panoramic ? nil : height * 0.25, alignment: .bottom)
                .multilineTextAlignment(edition.centeredTitle ? .center : .leading)
                .frame(maxWidth: .infinity, alignment: edition.centeredTitle ? .center : .leading)
                .padding(.leading, edition.panoramic ? inset : width * 0.11).padding(.trailing, width * 0.11)
                .padding(.bottom, height * 0.046)
            }
        }
    }

    private func back(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: compact ? 8 : 14) {
            Image(systemName: "cross.fill")
                .font(.system(size: compact ? width * 0.13 : width * 0.10, weight: .semibold))
                .foregroundStyle(palette.rim)

            Text("ΚΑΡΤΑ ΜΝΗΜΗΣ")
                .font(.system(size: compact ? width * 0.055 : width * 0.038, weight: .bold))
                .tracking(compact ? 1.2 : 2.2)
                .foregroundStyle(palette.rim)

            Text(locale.saintName(item.saint).interfaceGreek)
                .font(.system(
                    size: compact ? width * 0.105 : width * 0.074,
                    weight: .semibold,
                    design: .serif
                ))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(compact ? 3 : 2)
                .minimumScaleFactor(0.7)

            VStack(spacing: compact ? 3 : 6) {
                Text(item.saint.rankTitle.map { locale.orthodox($0).interfaceGreek } ?? locale.saintRank(item.rank))
                if let feast = item.saint.feast, !feast.isEmpty {
                    Text("Μνήμη \(locale.saintFeast(feast).interfaceGreek)")
                }
            }
            .font(.system(size: compact ? width * 0.06 : width * 0.043, design: .serif))
            .foregroundStyle(Color.white.opacity(0.70))
            .multilineTextAlignment(.center)

            if !compact, let remembrance = remembranceText {
                Rectangle()
                    .fill(palette.rim.opacity(0.45))
                    .frame(width: width * 0.20, height: 1)
                    .padding(.vertical, 2)

                Text(remembrance)
                    .font(.system(size: width * 0.047, design: .serif))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .lineSpacing(4)
                    .lineLimit(7)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, width * 0.07)
            }

            Spacer(minLength: 0)

            if let collectedAt {
                VStack(spacing: 3) {
                    Text("ΚΡΑΤΗΘΗΚΕ")
                        .font(.system(size: compact ? width * 0.045 : width * 0.031, weight: .bold))
                        .tracking(1.5)
                    Text(collectedAt, format: .dateTime.day().month(.wide).year())
                        .font(.system(size: compact ? width * 0.058 : width * 0.040, weight: .medium))
                }
                .foregroundStyle(palette.rim)
            }
        }
        .padding(.horizontal, width * 0.08)
        .padding(.vertical, height * 0.075)
    }

    private var remembranceText: String? {
        guard let paragraph = item.saint.bio?.first(where: { !$0.isEmpty }) else {
            return item.saint.apolytikion?.textEl
        }
        return paragraph
    }
}

private struct SaintCardPalette {
    let top: Color
    let bottom: Color
    let accent: Color
    let soft: Color
    let rim: Color

    static func forRank(_ id: String) -> SaintCardPalette {
        switch id {
        case "theotokos":
            palette(0.18, 0.31, 0.55, 0.07, 0.12, 0.25, 0.69, 0.80, 0.98)
        case "apostoloi":
            palette(0.49, 0.30, 0.09, 0.15, 0.10, 0.06, 0.86, 0.66, 0.29)
        case "profitai":
            palette(0.31, 0.24, 0.47, 0.11, 0.08, 0.20, 0.71, 0.58, 0.88)
        case "ierarchai":
            palette(0.45, 0.16, 0.23, 0.14, 0.07, 0.10, 0.86, 0.58, 0.44)
        case "martyres":
            palette(0.46, 0.12, 0.14, 0.13, 0.06, 0.08, 0.90, 0.49, 0.38)
        case "osioi":
            palette(0.26, 0.37, 0.24, 0.09, 0.14, 0.10, 0.69, 0.74, 0.43)
        case "omologitai":
            palette(0.28, 0.35, 0.45, 0.09, 0.12, 0.18, 0.63, 0.74, 0.86)
        case "anargyroi":
            palette(0.16, 0.38, 0.39, 0.06, 0.13, 0.15, 0.43, 0.78, 0.72)
        case "dikaioi":
            palette(0.39, 0.31, 0.19, 0.13, 0.10, 0.07, 0.79, 0.68, 0.43)
        case "neomartyres":
            palette(0.38, 0.20, 0.15, 0.14, 0.08, 0.11, 0.99, 0.72, 0.39)
        case "isapostoloi":
            palette(0.12, 0.32, 0.42, 0.06, 0.14, 0.22, 0.69, 0.83, 0.87)
        case "asomatoi":
            palette(0.32, 0.38, 0.58, 0.13, 0.15, 0.30, 0.83, 0.85, 0.98)
        case "myroforoi":
            palette(0.42, 0.24, 0.38, 0.14, 0.08, 0.13, 0.84, 0.62, 0.78)
        case "synaxeis":
            palette(0.30, 0.28, 0.50, 0.10, 0.09, 0.18, 0.70, 0.66, 0.91)
        default:
            palette(0.38, 0.31, 0.20, 0.12, 0.10, 0.07, 0.82, 0.68, 0.38)
        }
    }

    private static func palette(
        _ topR: Double,
        _ topG: Double,
        _ topB: Double,
        _ bottomR: Double,
        _ bottomG: Double,
        _ bottomB: Double,
        _ accentR: Double,
        _ accentG: Double,
        _ accentB: Double
    ) -> SaintCardPalette {
        let accent = Color(red: accentR, green: accentG, blue: accentB)
        return SaintCardPalette(
            top: Color(red: topR, green: topG, blue: topB),
            bottom: Color(red: bottomR, green: bottomG, blue: bottomB),
            accent: accent,
            soft: Color(red: topR, green: topG, blue: topB),
            rim: accent
        )
    }
}

// MARK: - Quiz

private struct SaintQuizQuestion: Identifiable {
    let id = UUID()
    let prompt: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
}

private enum SaintQuizFactory {
    private struct Catalog: Decodable {
        let schemaVersion: Int
        let quizzes: [CuratedQuiz]
    }

    private struct CuratedQuiz: Decodable {
        let saintID: String
        let sourceUrls: [String]
        let questions: [CuratedQuestion]
    }

    private struct CuratedQuestion: Decodable {
        let topic: String
        let prompt: String
        let correctAnswer: String
        let distractors: [String]
        let explanation: String
    }

    private static let quizzesBySaintID: [String: CuratedQuiz] = loadCatalog()
    static var collectibleIDs: Set<String> { Set(quizzesBySaintID.keys) }

    static func hasQuiz(for saint: SaintEntry) -> Bool {
        quizzesBySaintID[saint.id] != nil
    }

    static func questions(for item: SaintCollectionItem, topic: String? = nil) -> [SaintQuizQuestion] {
        guard let quiz = quizzesBySaintID[item.saint.id] else { return [] }
        return quiz.questions.filter { topic == nil || $0.topic == topic }.map { question in
            let correctIndex = Int.random(in: 0...question.distractors.count)
            var values = question.distractors.shuffled()
            values.insert(question.correctAnswer, at: correctIndex)
            return SaintQuizQuestion(
                prompt: question.prompt,
                options: values,
                correctIndex: correctIndex,
                explanation: question.explanation
            )
        }
    }

    private static func loadCatalog() -> [String: CuratedQuiz] {
        guard
            let url = Bundle.main.url(forResource: "saint-quizzes", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let catalog = try? JSONDecoder().decode(Catalog.self, from: data),
            catalog.schemaVersion == 1
        else {
            assertionFailure("The curated saint quiz catalog is missing or invalid.")
            return [:]
        }

        var result: [String: CuratedQuiz] = [:]
        for quiz in catalog.quizzes {
            guard validate(quiz) else {
                assertionFailure("Invalid curated quiz for saint ID: \(quiz.saintID)")
                continue
            }
            guard result[quiz.saintID] == nil else {
                assertionFailure("Duplicate curated quiz for saint ID: \(quiz.saintID)")
                continue
            }
            result[quiz.saintID] = quiz
        }
        return result
    }

    private static func validate(_ quiz: CuratedQuiz) -> Bool {
        guard
            !quiz.saintID.isEmpty,
            quiz.questions.count == 10,
            quiz.questions.first?.topic == "feast",
            Set(quiz.sourceUrls).count >= 2,
            quiz.sourceUrls.allSatisfy({ URL(string: $0)?.scheme == "https" }),
            Set(quiz.questions.map(\.topic)).count == quiz.questions.count
        else { return false }

        return quiz.questions.allSatisfy { question in
            let answers = [question.correctAnswer] + question.distractors
            return !question.topic.isEmpty
                && !question.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !question.explanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && question.distractors.count == 2
                && answers.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                && Set(answers.map(saintSearchKey)).count == 3
        }
    }
}

struct SaintCardQuizView: View {
    /// A tour question uses the regular answers and feedback, but has its own
    /// completion action. Only a full quiz can award a card.
    struct Practice {
        let topic: String
        let isActive: Bool
        let showPreview: () -> Void
    }

    @Environment(\.locale) private var locale
    let item: SaintCollectionItem
    private let practice: Practice?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var collection = SaintCollectionStore.shared
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.32, bounce: 0.12)))
    private var revealDrag = CGSize.zero
    @State private var questionIndex = 0
    @State private var attempts: Set<Int> = []
    @State private var firstTryCount = 0
    @State private var questions: [SaintQuizQuestion]
    @State private var awaitingReveal = false

    init(item: SaintCollectionItem, practice: Practice? = nil) {
        self.item = item
        self.practice = practice
        _questions = State(initialValue: SaintQuizFactory.questions(for: item, topic: practice?.topic))
    }

    private var current: SaintQuizQuestion? {
        questions.indices.contains(questionIndex) ? questions[questionIndex] : nil
    }

    private var solved: Bool {
        guard let current else { return false }
        return attempts.contains(current.correctIndex)
    }

    var body: some View {
        VStack(spacing: 0) {
            if practice == nil { toolbar }
            if questions.isEmpty {
                ContentUnavailableView("Το κουίζ δεν είναι διαθέσιμο", systemImage: "book.closed")
                if let practice { previewButton(practice) }
            } else if let current {
                quiz(current)
                    .id(current.id)
                    .transition(reduceMotion ? .identity : .opacity)
            } else {
                reveal
            }
        }
        .foregroundStyle(Paper.ink)
        .background {
            RadialGradient(colors: [SaintCardPalette.forRank(item.rank.id).accent.opacity(0.16), .clear],
                           center: .top, startRadius: 0, endRadius: 440)
                .background(Paper.bg)
                .ignoresSafeArea()
        }
    }

    private var toolbar: some View {
        HStack(spacing: 16) {
            if current != nil {
                HStack(spacing: 12) {
                    Text("\(questionIndex + 1) / \(questions.count)")
                        .font(.subheadline.bold().monospacedDigit())
                        .fixedSize()
                    HStack(spacing: 4) {
                        ForEach(questions.indices, id: \.self) { index in
                            Capsule()
                                .fill(Gild.accentForeground.opacity(index < questionIndex || (index == questionIndex && solved) ? 1 : index == questionIndex ? 0.55 : 0.13))
                                .frame(height: 5)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Ερώτηση \(questionIndex + 1) από \(questions.count)")
            } else {
                Spacer()
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .klimaxLiquidGlass(in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Κλείσιμο")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    private func quiz(_ question: SaintQuizQuestion) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 12) {
                        if let icon = item.saint.icon, !icon.isEmpty {
                            let width: CGFloat = solved ? 63 : 105
                            Image(icon)
                                .resizable().scaledToFill()
                                .frame(width: width, height: width * 4 / 3)
                                .clipShape(.rect(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.45)))
                                .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
                                .accessibilityHidden(true)
                        }
                        Text(locale.saintName(item.saint).interfaceGreek)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Gild.accentForeground)
                    }
                    Text(question.prompt)
                        .font(.system(.title2, design: .serif, weight: .semibold))
                        .lineSpacing(3)
                        .padding(.horizontal, 4)
                        .accessibilityAddTraits(.isHeader)
                        .guideFocus(practice?.isActive == true && !solved)
                    VStack(spacing: 12) {
                        ForEach(question.options.indices, id: \.self) { index in
                            answerButton(question, index: index)
                        }
                    }
                    .guideFocus(practice?.isActive == true && !solved)
                    .guideCue(practice?.isActive == true && !solved ? "Διάλεξε μία απάντηση." : nil)
                    if solved {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Σωστά!", systemImage: "checkmark.circle.fill")
                                .font(.headline)
                            Text(question.explanation)
                                .font(.body)
                                .lineSpacing(3)
                                .foregroundStyle(Paper.inkSoft)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .guideFocus(practice?.isActive == true)
                        .id("explanation")
                    } else if !attempts.isEmpty {
                        Text("Δοκίμασε μια άλλη απάντηση.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Paper.inkSoft)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: solved) { _, correct in
                guard correct else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
                    reader.scrollTo("explanation", anchor: .bottom)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if solved, let practice {
                previewButton(practice)
            } else if solved {
                actionButton(questionIndex + 1 == questions.count ? "Δες την κάρτα" : "Συνέχισε") {
                    guard current?.id == question.id, solved else { return }
                    let earned = questionIndex + 1 == questions.count && collection.collect(item.saint)
                    awaitingReveal = earned && !reduceMotion
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
                        attempts.removeAll()
                        questionIndex += 1
                    } completion: {
                        guard earned else { return }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.75)
                        withAnimation(reduceMotion ? nil : .spring(duration: 0.62, bounce: 0.16)) {
                            awaitingReveal = false
                        }
                    }
                }
            }
        }
    }

    private func previewButton(_ practice: Practice) -> some View {
        GuideButton(title: "Δες την κάρτα", action: practice.showPreview)
            .padding(.horizontal, 20).padding(.vertical, 10)
            .accessibilityIdentifier("guide.saint.reveal")
            .guideFocus(practice.isActive, radius: 25)
            .guideCue(practice.isActive ? "Πάτησε «Δες την κάρτα» για προεπισκόπηση." : nil)
    }

    private func answerButton(_ question: SaintQuizQuestion, index: Int) -> some View {
        let chosen = attempts.contains(index)
        let right = question.correctIndex == index
        let tint = right ? Color.green : Color.red
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button {
            guard current?.id == question.id, !solved, !chosen else { return }
            if right && attempts.isEmpty { firstTryCount += 1 }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                _ = attempts.insert(index)
            }
        } label: {
            HStack(spacing: 14) {
                Group {
                    if chosen {
                        Image(systemName: right ? "checkmark" : "xmark")
                    } else {
                        Text((locale.isOrthodoxEnglish ? ["A", "B", "C"] : ["Α", "Β", "Γ"])[index])
                    }
                }
                .font(.subheadline.bold())
                .foregroundStyle(chosen ? Paper.ink : Gild.accentForeground)
                .frame(width: 34, height: 34)
                .background(chosen ? tint.opacity(0.2) : Gild.accentForeground.opacity(0.08), in: Circle())
                .accessibilityHidden(true)
                Text(question.options[index])
                    .font(.body.weight(.medium))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(Paper.card, in: shape)
            .background(shape.fill(.black.opacity(0.05)).shadow(color: .black.opacity(0.08), radius: 7, y: 3))
            .overlay(shape.fill(chosen ? tint.opacity(0.07) : .clear))
            .overlay(shape.strokeBorder(chosen ? tint.opacity(0.7) : Paper.hairline))
            .contentShape(shape)
        }
        .buttonStyle(CalmCardStyle())
        .disabled(solved || chosen)
        .accessibilityValue(chosen ? (right ? "Σωστή απάντηση" : "Λάθος απάντηση") : "")
    }

    private func actionButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title)
                Image(systemName: current == nil ? "checkmark" : "arrow.right")
            }
            .font(.headline)
            .foregroundStyle(Paper.bg)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Paper.ink, in: Capsule())
        }
        .buttonStyle(CalmCardStyle())
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private var reveal: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("Ολοκλήρωσες το κουίζ")
                    .font(.system(.title, design: .serif, weight: .semibold))
                Text("\(firstTryCount) από \(questions.count) με την πρώτη προσπάθεια")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Paper.inkSoft)
                SaintCardFace(item: item, isCollected: !awaitingReveal || reduceMotion,
                              collectedAt: collection.record(for: item.saint)?.collectedAt,
                              side: .front, compact: false)
                    .aspectRatio(0.69, contentMode: .fit)
                    .frame(maxWidth: 310)
                    .modifier(CardTilt(drag: revealDrag))
                    .scaleEffect(awaitingReveal && !reduceMotion ? 0.9 : 1)
                    .rotation3DEffect(.degrees(awaitingReveal && !reduceMotion ? -9 : 0),
                                      axis: (x: 0, y: 1, z: 0))
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 6, coordinateSpace: .global)
                            .updating($revealDrag) { value, state, _ in state = value.translation }
                    )
                Label("Στη συλλογή σου", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(Gild.accentForeground)
            }
            .multilineTextAlignment(.center)
            .padding(20)
        }
        .safeAreaInset(edge: .bottom) { actionButton("Τέλος") { dismiss() } }
    }
}
