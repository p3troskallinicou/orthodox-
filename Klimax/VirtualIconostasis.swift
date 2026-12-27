//
//  VirtualIconostasis.swift
//  Klimax
//

import SwiftUI
import UIKit
import CryptoKit

@MainActor
final class VirtualIconostasisStore: ObservableObject {
    static let shared = VirtualIconostasisStore()

    private struct SaveData: Codable {
        var layoutCount: Int
        var selectedSaintIDs: [String]
    }

    @Published private(set) var layoutCount: Int
    @Published private(set) var selectedSaintIDs: [String]

    private let storageKey = "klimax.profile.iconostasis.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(SaveData.self, from: data) {
            let ids = Array(saved.selectedSaintIDs.uniqued().prefix(6))
            layoutCount = ids.count
            selectedSaintIDs = ids
        } else {
            layoutCount = 0
            selectedSaintIDs = []
        }
    }

    var isConfigured: Bool { !selectedSaintIDs.isEmpty }

    func configure(selectedSaintIDs: [String]) {
        let ids = Array(selectedSaintIDs.uniqued().prefix(6))
        guard !ids.isEmpty else { return }
        self.layoutCount = ids.count
        self.selectedSaintIDs = ids
        persist()
    }

    private func persist() {
        let value = SaveData(layoutCount: layoutCount, selectedSaintIDs: selectedSaintIDs)
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

struct VirtualIconostasisCard: View {
    var tour: ProfileTour?
    @Environment(\.locale) private var locale
    @State private var saints = SaintsStore.shared
    @ObservedObject private var collection = SaintCollectionStore.shared
    @ObservedObject private var iconostasis = VirtualIconostasisStore.shared
    @State private var showingEditor = false
    @State private var publishedWidgetArtwork: [IconostasisArtworkRequest]?

    private var allItems: [SaintCollectionItem] { saints.ranks.saintCollectionItems }

    private var isConfigured: Bool { tour?.previewing ?? iconostasis.isConfigured }
    private var layoutCount: Int { tour?.shelf.count ?? iconostasis.layoutCount }
    private var practicing: Bool { tour?.target == .iconostasis && !isConfigured }

    private var selectedItems: [SaintCollectionItem] {
        if let tour { return tour.shelf }
        return iconostasis.selectedSaintIDs.compactMap { id in
            allItems.first(where: { $0.saint.id == id && collection.contains($0.saint) })
        }
    }

    private var collectedCount: Int {
        if tour != nil { return 3 }
        return allItems.filter { collection.contains($0.saint) }.count
    }

    private var subtitle: LocalizedStringKey {
        guard isConfigured else { return "Ένας προσωπικός χώρος μνήμης" }
        if layoutCount == 1 { return "1 εικόνα από τη συλλογή σου" }
        return "\(layoutCount) εικόνες από τη συλλογή σου"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(Paper.gold.opacity(0.09))
                    Image(systemName: "building.columns.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Gild.accentForeground)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Το εικονοστάσι σου")
                        .font(.system(size: 20, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Paper.inkMute)
                }

                Spacer()

                Button { if tour == nil { showingEditor = true } } label: {
                    Image(systemName: isConfigured ? "pencil" : "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Paper.ink)
                        .frame(width: 44, height: 44)
                        .glassCircleFallback(shape: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(locale.orthodox(isConfigured ? "Επεξεργασία εικονοστασίου" : "Δημιουργία εικονοστασίου"))
            }

            if tour == nil && saints.ranks.isEmpty && saints.isLoading {
                ProgressView().tint(Paper.gold).frame(maxWidth: .infinity).padding(.vertical, 28)
            } else if isConfigured && selectedItems.count == layoutCount {
                VirtualIconostasisLayout(items: selectedItems, layoutCount: layoutCount)
                    .frame(height: layoutCount % 2 == 1 ? 158 : 138)

                Text("Πάτησε μία εικόνα για να ανοίξεις τον βίο του Αγίου.")
                    .font(.system(size: 11, weight: .medium, design: .serif))
                    .foregroundStyle(Paper.inkMute)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "rectangle.portrait.on.rectangle.portrait.angled")
                        .font(.system(size: 31, weight: .light))
                        .foregroundStyle(Paper.gold)
                    Text(locale.orthodox(collectedCount > 0
                         ? "Διάλεξε όσες ξεκλειδωμένες κάρτες θέλεις, από μία έως έξι."
                         : "Ξεκλείδωσε μία κάρτα Αγίου για να ξεκινήσεις."))
                        .font(.system(size: 14, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.inkMute)
                        .multilineTextAlignment(.center)

                    if collectedCount > 0 {
                        Button {
                            if let tour { tour.select(.iconostasis) } else { showingEditor = true }
                        } label: {
                            Label("Δημιουργία", systemImage: "sparkles")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 17).padding(.vertical, 11)
                                .background(Paper.gold, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .guideFocus(practicing, radius: 24)
                        .accessibilityIdentifier(practicing ? "guide.open.iconostasis" : "profile.iconostasis.create")
                    } else if !saints.ranks.isEmpty {
                        NavigationLink {
                            SaintsCatalogView(startsInCollection: true)
                        } label: {
                            Label("Άνοιγμα Συλλογής Αγίων", systemImage: "rectangle.portrait.on.rectangle.portrait")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Paper.gold)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
            }
            if isConfigured && !saints.ranks.isEmpty {
                Divider().overlay(Paper.hairline)
                NavigationLink {
                    SaintsCatalogView(startsInCollection: true)
                } label: {
                    HStack {
                        Label("Συλλογή Αγίων", systemImage: "rectangle.stack")
                        Spacer()
                        Text("\(collectedCount)")
                        Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                    }.font(.subheadline).foregroundStyle(Gild.accentForeground)
                        .padding(.vertical, 3)
                }.buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(YouCardSurface(cornerRadius: 28))
        .allowsHitTesting(tour == nil || practicing)
        .task { if tour == nil { await saints.load() } }
        .task(id: widgetArtwork) {
            guard tour == nil, !saints.ranks.isEmpty else { return }
            let requests = widgetArtwork
            guard requests != publishedWidgetArtwork else { return }
            let entries = await IconostasisArtworkExporter.shared.prepare(requests)
            guard !Task.isCancelled else { return }
            WidgetSharedStore.updateIconostasis(.init(saints: entries))
            if WidgetSharedStore.containerURL != nil,
               zip(requests, entries).allSatisfy({ $0.0.asset?.isEmpty != false || $0.1.imageFileName != nil }) {
                publishedWidgetArtwork = requests
            }
        }
        .sheet(isPresented: $showingEditor) {
            VirtualIconostasisEditor()
                .presentationDetents([.large])
        }
    }

    private var widgetArtwork: [IconostasisArtworkRequest] {
        guard tour == nil else { return [] }
        return iconostasis.selectedSaintIDs.compactMap { id in
            guard let item = allItems.first(where: { $0.saint.id == id }) else { return nil }
            return .init(id: id, name: locale.saintName(item.saint), asset: item.saint.icon)
        }
    }
}

private struct IconostasisArtworkRequest: Hashable, Sendable {
    let id: String
    let name: String
    let asset: String?
}

// Serial, off-main export. Returning from a detail view must never re-encode
// the icon PNGs on the UI thread while the navigation animation is running.
private actor IconostasisArtworkExporter {
    static let shared = IconostasisArtworkExporter()
    private var exported: [String: String] = [:]

    func prepare(_ requests: [IconostasisArtworkRequest]) -> [IconostasisWidgetSaint] {
        requests.map { request in
            .init(id: request.id, name: request.name, imageFileName: export(request))
        }
    }

    private func export(_ request: IconostasisArtworkRequest) -> String? {
        guard !Task.isCancelled, let asset = request.asset, !asset.isEmpty,
              let root = WidgetSharedStore.containerURL else { return nil }
        let key = request.id + ":" + asset
        if let filename = exported[key], FileManager.default.fileExists(atPath: root.appendingPathComponent(filename).path) {
            return filename
        }
        guard let image = UIImage(named: asset), let data = image.pngData() else { return nil }
        let safeID = request.id.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) ? Character(String(scalar)) : "-"
        }
        let revision = SHA256.hash(data: Data(key.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        let filename = "iconostasis-\(String(safeID))-\(revision).png"
        do {
            try data.write(to: root.appendingPathComponent(filename), options: .atomic)
            exported[key] = filename
            return filename
        } catch { return nil } // Retrying remains possible after a failed write.
    }
}

private struct VirtualIconostasisLayout: View {
    let items: [SaintCollectionItem]
    let layoutCount: Int

    private var proportions: [CGFloat] {
        switch layoutCount {
        case 1: [0.34]
        case 2: [0.27, 0.27]
        case 3: [0.20, 0.30, 0.20]
        case 4: [0.16, 0.23, 0.23, 0.16]
        case 5: [0.14, 0.17, 0.29, 0.17, 0.14]
        default: [0.11, 0.13, 0.20, 0.20, 0.13, 0.11]
        }
    }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: layoutCount == 6 ? 4 : 5) {
                    ForEach(Array(items.prefix(layoutCount).enumerated()), id: \.element.id) { index, item in
                        NavigationLink {
                            SaintDetailView(saint: item.saint)
                        } label: {
                            VirtualSaintIcon(item: item)
                                .frame(width: proxy.size.width * proportions[index])
                        }
                        .buttonStyle(.plain)
                    }
                }

                IconostasisShelf()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }
}

struct VirtualSaintIcon: View {
    @Environment(\.locale) private var locale
    let item: SaintCollectionItem

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.36, green: 0.20, blue: 0.08), Color(red: 0.72, green: 0.50, blue: 0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if let icon = item.saint.icon, !icon.isEmpty, UIImage(named: icon) != nil {
                SaintPortraitCanvas(icon: icon)
                    // The portrait and its blurred backing are static artwork.
                    // Composite once at the displayed size before animating the
                    // surrounding card; keep the original crop and blur intact.
                    .drawingGroup()
                    .padding(3)
            } else {
                ZStack {
                    Paper.gold.opacity(0.16)
                    SaintGlyph.forRank(item.rank.id, size: 24)
                        .foregroundStyle(Paper.gold)
                }
                .padding(3)
            }
        }
        .aspectRatio(0.68, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Paper.gold.opacity(0.92), lineWidth: 1.4)
                .padding(1)
        }
        .shadow(color: Color.black.opacity(0.24), radius: 6, y: 4)
        .accessibilityLabel(locale.saintName(item.saint))
    }
}

private struct IconostasisShelf: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.34, green: 0.18, blue: 0.08),
                            Color(red: 0.66, green: 0.42, blue: 0.16),
                            Color(red: 0.30, green: 0.15, blue: 0.06)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .overlay(alignment: .top) {
                    Rectangle().fill(Paper.gold.opacity(0.74)).frame(height: 1)
                }
                .frame(height: 9)
                .shadow(color: Color.black.opacity(0.2), radius: 5, y: 3)

            HStack {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(red: 0.34, green: 0.18, blue: 0.08))
                    .frame(width: 24, height: 5)
                Spacer()
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(red: 0.34, green: 0.18, blue: 0.08))
                    .frame(width: 24, height: 5)
            }
            .padding(.horizontal, 18)
        }
    }
}

struct VirtualIconostasisEditor: View {
    private let tour: IconostasisTour?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var saints = SaintsStore.shared
    @ObservedObject private var collection = SaintCollectionStore.shared
    @ObservedObject private var iconostasis = VirtualIconostasisStore.shared

    @State private var selectedIDs: [String]
    @State private var query = ""

    init(tour: IconostasisTour? = nil) {
        self.tour = tour
        _selectedIDs = State(initialValue: tour?.selection ?? VirtualIconostasisStore.shared.selectedSaintIDs)
    }

    private var collectedItems: [SaintCollectionItem] {
        if let tour { return tour.choices }
        return saints.ranks.saintCollectionItems.filter { collection.contains($0.saint) }
    }

    private var nextExample: SaintCollectionItem? {
        guard let tour, selectedIDs.count < 2 else { return nil }
        return tour.choices.first { !selectedIDs.contains($0.id) }
    }

    private var visibleItems: [SaintCollectionItem] {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return collectedItems }
        return collectedItems.filter {
            "\($0.saint.displayName) \($0.saint.name) \($0.saint.nameEnglish ?? "")"
                .localizedCaseInsensitiveContains(query)
        }
    }

    private var selectedItems: [SaintCollectionItem] {
        selectedIDs.compactMap { id in collectedItems.first(where: { $0.saint.id == id }) }
    }

    private var layoutCount: Int { max(selectedIDs.count, 1) }
    private var canSave: Bool { !selectedIDs.isEmpty && selectedItems.count == selectedIDs.count }

    var body: some View {
        NavigationStack {
            if let tour {
                guidedEditor(tour)
            } else {
                editor
                .navigationTitle("Εικονοστάσι")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Άκυρο") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Αποθήκευση") {
                            iconostasis.configure(selectedSaintIDs: selectedIDs)
                            dismiss()
                        }
                        .fontWeight(.bold)
                        .disabled(!canSave)
                    }
                }
                .task {
                    await saints.load()
                    let validIDs = Set(collectedItems.map(\.id))
                    selectedIDs = selectedIDs.filter(validIDs.contains)
                }
            }
        }
        .tint(Gild.accentForeground)
        .guideBack(enabled: tour != nil && !selectedIDs.isEmpty) {
            if !selectedIDs.isEmpty { selectedIDs.removeLast() }
        }
    }

    private func guidedEditor(_ tour: IconostasisTour) -> some View {
        let target = nextExample
        return VStack(spacing: 0) {
            HStack {
                Text("Άκυρο").foregroundStyle(Paper.inkMute)
                Spacer()
                Text("Εικονοστάσι").font(.headline)
                Spacer()
                Button("Αποθήκευση") { tour.save(selectedItems) }
                    .fontWeight(.bold).frame(minHeight: 44)
                    .disabled(target != nil || !canSave)
                    .accessibilityIdentifier("guide.iconostasis.save")
                    .guideFocus(target == nil)
            }
            .padding(.horizontal, 18)
            ScrollViewReader { reader in
                editor
                    .onChange(of: target?.id, initial: true) { _, id in
                        if let id { reader.scrollTo(id, anchor: .center) }
                        else { reader.scrollTo("shelf", anchor: .center) }
                    }
            }
        }
        .guideCue(target.map { "Πάτησε την εικόνα «\($0.saint.displayName.interfaceGreek)» για να τη βάλεις στο ράφι." }
            ?? "Πάτησε «Αποθήκευση» για να δεις το αποτέλεσμα της δοκιμής στο Προφίλ.")
    }

    private var editor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Το εικονοστάσι σου")
                        .font(.system(size: 32, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.ink)
                    Text("Έως έξι εικόνες, με τη δική σου σειρά. Σύρε μια εικόνα για να της αλλάξεις θέση.")
                        .font(.system(size: 14, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.inkMute)
                }

                IconostasisArrangementEditor(
                    items: selectedItems,
                    selectedIDs: $selectedIDs,
                    layoutCount: layoutCount
                )
                .frame(height: layoutCount % 2 == 1 ? 196 : 176)
                .padding(24)
                .modifier(YouCardSurface(cornerRadius: 28))
                .id("shelf")
                .allowsHitTesting(tour == nil)

                HStack {
                    Text("Από τη συλλογή σου")
                        .font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(Paper.ink)
                    Spacer()
                    Text("\(selectedIDs.count)/6")
                        .font(.system(size: 12, weight: .black)).foregroundStyle(canSave ? Gild.accentForeground : Paper.inkMute)
                }

                if collectedItems.isEmpty {
                    collectionEmptyState
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Paper.inkMute)
                        TextField("Αναζήτηση Αγίου", text: $query).disabled(tour != nil)
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .padding(13)
                    .background(Paper.card.opacity(0.72), in: RoundedRectangle(cornerRadius: 16))

                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)], spacing: 13) {
                        ForEach(visibleItems) { item in
                            iconChoice(item)
                                .id(item.id)
                                .allowsHitTesting(tour == nil || item.id == nextExample?.id)
                                .accessibilityIdentifier(tour == nil ? "iconostasis.pick.\(item.id)" : "guide.iconostasis.pick.\(item.id)")
                                .guideFocus(item.id == nextExample?.id)
                        }
                    }
                }
            }
            .padding(20).padding(.bottom, 30)
        }
        .background(YouAtmosphere().ignoresSafeArea())
    }

    @ViewBuilder
    private func iconChoice(_ item: SaintCollectionItem) -> some View {
        let selectedIndex = selectedIDs.firstIndex(of: item.id)
        let selectionIsFull = selectedIDs.count >= 6 && selectedIndex == nil

        Button {
            if let selectedIndex {
                selectedIDs.remove(at: selectedIndex)
            } else if !selectionIsFull {
                selectedIDs.append(item.id)
            }
        } label: {
            VStack(spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    VirtualSaintIcon(item: item)
                    if let selectedIndex {
                        Text("\(selectedIndex + 1)")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Paper.gold, in: Circle())
                            .padding(4)
                    }
                }
                Text(locale.saintName(item.saint))
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(Paper.ink)
                    .lineLimit(3)
                    .multilineTextAlignment(.center).frame(minHeight: 48, alignment: .top)
            }
            .opacity(selectionIsFull ? 0.38 : 1)
        }
        .buttonStyle(.plain)
        .disabled(selectionIsFull)
    }

    private var collectionEmptyState: some View {
        VStack(spacing: 13) {
            Image(systemName: "lock.rectangle.stack")
                .font(.system(size: 30, weight: .light)).foregroundStyle(Paper.gold)
            Text("Ξεκλείδωσε μία κάρτα από τη Συλλογή Αγίων για να δημιουργήσεις το εικονοστάσι σου.")
                .font(.system(size: 14, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.inkMute).multilineTextAlignment(.center)
            if !saints.ranks.isEmpty {
                NavigationLink {
                    SaintsCatalogView(startsInCollection: true)
                } label: {
                    Label("Μετάβαση στη συλλογή", systemImage: "arrow.right")
                        .font(.system(size: 14, weight: .bold)).foregroundStyle(Paper.gold)
                }
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 34)
    }
}

struct IconostasisArrangementEditor: View {
    let items: [SaintCollectionItem]
    @Binding var selectedIDs: [String]
    let layoutCount: Int

    private var proportions: [CGFloat] {
        switch layoutCount {
        case 1: [0.34]
        case 2: [0.27, 0.27]
        case 3: [0.20, 0.30, 0.20]
        case 4: [0.16, 0.23, 0.23, 0.16]
        case 5: [0.14, 0.17, 0.29, 0.17, 0.14]
        default: [0.11, 0.13, 0.20, 0.20, 0.13, 0.11]
        }
    }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: layoutCount == 6 ? 4 : 5) {
                    ForEach(0..<layoutCount, id: \.self) { index in
                        Group {
                            if index < items.count {
                                Button { selectedIDs.remove(at: index) } label: {
                                    VirtualSaintIcon(item: items[index])
                                        .overlay(alignment: .topTrailing) {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(.white, Paper.ink.opacity(0.6))
                                                .padding(3)
                                        }
                                }
                                .buttonStyle(.plain)
                                .draggable("iconostasis:\(items[index].id)")
                            } else {
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(Paper.ink.opacity(0.05))
                                    .overlay {
                                        VStack(spacing: 4) {
                                            Image(systemName: "plus")
                                            Text("\(index + 1)")
                                        }
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(Paper.inkMute)
                                    }
                                    .aspectRatio(0.68, contentMode: .fit)
                                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(Paper.hairline, style: StrokeStyle(lineWidth: 1, dash: [4])))
                            }
                        }
                        .frame(width: proxy.size.width * proportions[index])
                        .dropDestination(for: String.self) { payloads, _ in
                            guard let payload = payloads.first, payload.hasPrefix("iconostasis:"),
                                  let oldIndex = selectedIDs.firstIndex(of: String(payload.dropFirst("iconostasis:".count))),
                                  index < selectedIDs.count, oldIndex != index
                            else { return false }
                            let id = selectedIDs.remove(at: oldIndex)
                            selectedIDs.insert(id, at: min(index, selectedIDs.count))
                            return true
                        }
                    }
                }

                IconostasisShelf()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }
}
