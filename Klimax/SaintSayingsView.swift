import SwiftUI
import UIKit
import CoreImage

struct SaintSayingsView: View {
    var topInset: CGFloat = 90
    @AppStorage(SaintSayingFavorites.storageKey) private var favoriteData = Data()

    private var favorites: Binding<Set<String>> {
        Binding(get: { SaintSayingFavorites.decode(favoriteData) },
                set: { favoriteData = SaintSayingFavorites.encode($0) })
    }

    var body: some View {
        if let catalog = SaintSayingsCatalog.bundled {
            SaintSayingsGallery(catalog: catalog, favoriteIDs: favorites, topInset: topInset)
        } else {
            ContentUnavailableView("Οι λόγοι δεν είναι διαθέσιμοι", systemImage: "text.quote", description: Text("Δεν ήταν δυνατή η φόρτωση της συλλογής."))
        }
    }
}

private enum SayingSection: String, CaseIterable, Identifiable {
    case saint, mixed, favorites
    var id: String { rawValue }
    var title: String {
        switch self {
        case .saint: "Ανά άγιο"
        case .mixed: "Όλοι οι άγιοι"
        case .favorites: "Αγαπημένα"
        }
    }
}

private struct SayingSelection: Identifiable {
    let id: String
    let sayings: [SaintSaying]
}

/// One name picker for the portrait strip and the full-screen feed.
/// Its search stays separate from the text search inside a collection.
private struct SayingSaintDirectory: View {
    let catalog: SaintSayingsCatalog
    let section: SayingSection
    let saintID: String
    let select: (SayingSection, String?) -> Void
    @ObservedObject private var stars = SaintFavoritesStore.shared
    @State private var favoritesOnly = false
    @State private var nameQuery = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let matches = catalog.saints(matching: nameQuery).filter {
            !favoritesOnly || stars.favoriteIDs.contains($0.favoriteID)
        }
        let searching = !nameQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Προβολή Αγίων", selection: $favoritesOnly) {
                    Text("Όλοι").tag(false)
                    Text("Αγαπημένοι Άγιοι").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal).padding(.vertical, 8)
                .accessibilityIdentifier("sayings.directory.filter")

                List {
                    if !favoritesOnly && !searching && section != .mixed {
                        Button { choose(.mixed) } label: {
                            Label("Λόγοι όλων των Αγίων", systemImage: "square.grid.2x2.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("sayings.feed.section.mixed")
                    }
                    ForEach(matches) { author in
                        authorRow(author)
                    }
                }
                .listStyle(.plain)
                .overlay {
                    if matches.isEmpty {
                        if favoritesOnly && !searching {
                            ContentUnavailableView("Δεν έχεις αγαπημένους Αγίους", systemImage: "star",
                                description: Text("Πήγαινε στο «Όλοι» και πάτησε το αστέρι δίπλα στο όνομα ενός Αγίου."))
                        } else {
                            ContentUnavailableView("Δεν βρέθηκε Άγιος", systemImage: "magnifyingglass",
                                description: Text("Δοκίμασε ένα μέρος του ονόματος."))
                        }
                    }
                }
            }
            .navigationTitle("Επιλογή Αγίου").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $nameQuery, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Αναζήτηση Αγίου")
            .autocorrectionDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Κλείσιμο")
                        .accessibilityIdentifier("sayings.directory.close")
                }
            }
        }
        .tint(Gild.accentForeground)
        .presentationDragIndicator(.visible)
    }

    private func authorRow(_ author: SayingSaint) -> some View {
        let selected = section == .saint && saintID == author.id
        let starred = stars.favoriteIDs.contains(author.favoriteID)
        return HStack(spacing: 4) {
            Button { choose(.saint, id: author.id) } label: {
                HStack(spacing: 12) {
                    if let photo = catalog.photos.first(where: { $0.id == author.photoID }) {
                        SayingPortrait(photo: photo, layout: .avatar)
                            .frame(width: 44, height: 44).clipShape(Circle())
                    }
                    Text(author.name)
                        .font(.body.weight(selected ? .semibold : .regular))
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(selected ? Gild.accentForeground : Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark").font(.body.bold())
                            .foregroundStyle(Gild.accentForeground).accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("sayings.directory.\(author.id)")
            Button {
                stars.toggle(id: author.favoriteID)
            } label: {
                Image(systemName: starred ? "star.fill" : "star")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(starred ? Gild.accentForeground : Paper.inkMute)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(starred ? "Αφαίρεση από τους αγαπημένους" : "Προσθήκη στους αγαπημένους")
            .accessibilityValue(author.name)
            .accessibilityAddTraits(starred ? .isSelected : [])
            .accessibilityIdentifier("sayings.star.\(author.id)")
        }
        .buttonStyle(.plain)
    }

    private func choose(_ group: SayingSection, id: String? = nil) {
        select(group, id)
        dismiss()
    }
}

/// Keep scroll updates local to the strip instead of rebuilding the sayings grid.
private struct SayingStripIndicator: ViewModifier {
    let visible: Int
    let total: Int
    @State private var progress: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { scroll in
                let range = scroll.contentSize.width - scroll.containerSize.width
                guard range > 0 else { return 0 }
                return min(1, max(0, (scroll.contentOffset.x + scroll.contentInsets.leading) / range))
            } action: { _, value in
                progress = value
            }
            .padding(.bottom, 7)
            .overlay(alignment: .bottom) {
                if visible < total {
                    GeometryReader { bounds in
                        let track = min(156, bounds.size.width)
                        let thumb = track * CGFloat(visible) / CGFloat(total)
                        // Align the initial thumb with «Όλοι», even when the column count changes.
                        let inset = (bounds.size.width / CGFloat(visible) - thumb) / 2
                        Capsule().fill(Paper.inkMute.opacity(0.20))
                            .overlay(alignment: .leading) {
                                Capsule().fill(Gild.accentForeground.opacity(0.78))
                                    .frame(width: thumb)
                                    .offset(x: (track - thumb) * progress)
                            }
                            .frame(width: track)
                            .padding(.leading, min(inset, bounds.size.width - track))
                    }
                    .frame(height: 4)
                    .accessibilityHidden(true).allowsHitTesting(false)
                }
            }
    }
}

private struct SaintSayingsGallery: View {
    @Environment(\.locale) private var locale
    let topInset: CGFloat
    let catalog: SaintSayingsCatalog
    private let alphabeticalSaints: [SayingSaint]
    @Binding var favoriteIDs: Set<String>
    @State private var sharing: SaintSaying?
    @State private var saintID: String
    @State private var categoryID: String?
    @State private var query = ""
    @State private var section: SayingSection = .mixed
    @State private var showsSearch = false
    @FocusState private var searchFocused: Bool
    @State private var showsFeed = false
    @State private var showsDirectory = false
    @State private var selection: SayingSelection?
    @State private var day = Date()
    @State private var orderedIDs: [String]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(catalog: SaintSayingsCatalog, favoriteIDs: Binding<Set<String>>, topInset: CGFloat) {
        alphabeticalSaints = catalog.saints(matching: "")
        self.topInset = topInset
        self.catalog = catalog
        _favoriteIDs = favoriteIDs
        _saintID = State(initialValue: catalog.saints[0].id)
        // Keep one order for this visit, including when a reader or the feed closes.
        _orderedIDs = State(initialValue: catalog.sayings.map(\.id).shuffled())
    }

    private var baseCollection: [SaintSaying] {
        catalog.collection(saintID: section == .saint ? saintID : nil,
                           favoriteIDs: section == .favorites ? favoriteIDs : nil)
    }
    private var saintCategories: [SayingCategory] {
        let ids = Set(baseCollection.map(\.categoryID))
        return catalog.categories.filter { ids.contains($0.id) }
    }
    private var isBrowsing: Bool { !showsSearch && query.isEmpty && categoryID == nil && section != .favorites }

    private func collection(on date: Date) -> [SaintSaying] {
        var results = catalog.collection(saintID: section == .saint ? saintID : nil,
                                         categoryID: categoryID, query: query,
                                         favoriteIDs: section == .favorites ? favoriteIDs : nil,
                                         order: orderedIDs)
        guard isBrowsing else { return results }
        let lead = section == .mixed
            ? catalog.dailySayings(on: date, limit: 1).first
            : results.first { $0.text.count <= 105 }
        if let lead, let index = results.firstIndex(where: { $0.id == lead.id }), index > 0 {
            results.insert(results.remove(at: index), at: 0)
        }
        return results
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, min(680, geometry.size.width - 32))
            let sayings = collection(on: day)
            let lead = isBrowsing ? sayings.first : nil
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    viewingModes(hasResults: !sayings.isEmpty)
                    collections(width: width)
                    if let lead {
                        feature(lead, width: width, sayings: sayings)
                            .id(lead.id)
                            .transition(.opacity)
                    }
                    controls(count: sayings.count)
                    if showsSearch {
                        search.onAppear { searchFocused = true }
                            .transition(.opacity)
                    }
                    if sayings.isEmpty {
                        if section == .favorites && baseCollection.isEmpty {
                            ContentUnavailableView("Δεν έχεις αγαπημένα", systemImage: "heart",
                                description: Text("Πάτησε την καρδιά σε έναν λόγο για να τον βρίσκεις εδώ."))
                        } else {
                            ContentUnavailableView("Δεν βρέθηκαν λόγοι", systemImage: "magnifyingglass",
                                description: Text("Δοκίμασε άλλη λέξη ή άλλαξε το θέμα."))
                        }
                    } else {
                        let columns = typeSize.isAccessibilitySize || width < 295 ? 1 : width > 560 ? 3 : 2
                        let side = (width - CGFloat(columns - 1) * 12) / CGFloat(columns)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
                            ForEach(sayings.dropFirst(lead == nil ? 0 : 1)) { saying in
                                tile(saying, width: side, sayings: sayings)
                            }
                        }
                    }
                }
                .frame(width: width)
                .padding(.top, topInset).padding(.bottom, 110)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in day = Date() }
            .fullScreenCover(item: $selection) { selected in
                SaintSayingReader(catalog: catalog, sayings: selected.sayings, initialID: selected.id,
                                  favoriteIDs: $favoriteIDs)
                    .presentationBackground(.clear)
            }
            .fullScreenCover(isPresented: $showsFeed) {
                SaintSayingsFeed(catalog: catalog, favoriteIDs: $favoriteIDs, orderedIDs: $orderedIDs,
                    firstID: sayings.first?.id, section: $section, saintID: $saintID,
                    categoryID: $categoryID, query: $query) { showsFeed = false }
            }
            .sheet(item: $sharing) { saying in
                SaintSayingSharePreview(catalog: catalog, saying: saying)
            }
            .sheet(isPresented: $showsDirectory) {
                SayingSaintDirectory(catalog: catalog, section: section, saintID: saintID) { group, id in
                    if let id { saintID = id }
                    section = group
                    categoryID = nil
                    query = ""
                    showsSearch = false
                }
            }
        }
        .containerRelativeFrame(.horizontal)
        .onChange(of: favoriteIDs) { _, _ in
            if let id = categoryID, !saintCategories.contains(where: { $0.id == id }) { categoryID = nil }
        }
        .onChange(of: showsFeed) { _, open in
            if !open { showsSearch = !query.isEmpty }
        }
    }

    private var motion: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.22) }

    private func viewingModes(hasResults: Bool) -> some View {
        SayingViewingModes(hasResults: hasResults) {
            searchFocused = false
            showsFeed = true
        }
    }

    private func collections(width: CGFloat) -> some View {
        let finderWidth: CGFloat = typeSize.isAccessibilitySize ? 108 : 68
        let stripWidth = max(1, width - finderWidth)
        let minimumWidth: CGFloat = typeSize.isAccessibilitySize ? 116 : 66
        let columns = max(1, Int(stripWidth / minimumWidth))
        let itemWidth = stripWidth / CGFloat(columns)
        let selectedID = section == .saint ? saintID : section.id
        return HStack(alignment: .top, spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 0) {
                        collectionButton(.mixed, name: locale.orthodox("Όλοι"), width: itemWidth)
                            .id(SayingSection.mixed.id)
                        collectionButton(.favorites, name: locale.orthodox("Αγαπημένα"), width: itemWidth)
                            .id(SayingSection.favorites.id)
                        ForEach(alphabeticalSaints) { author in
                            collectionButton(.saint, name: author.browsingName, width: itemWidth, author: author)
                                .id(author.id)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.paging)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .accessibilityIdentifier("sayings.section")
                .accessibilityHint("Σύρε οριζόντια για περισσότερους Αγίους.")
                .modifier(SayingStripIndicator(visible: columns, total: alphabeticalSaints.count + 2))
                .onChange(of: selectedID) { _, id in
                    // Centre on a whole portrait even when an even number fit.
                    let slot = CGFloat((columns - 1) / 2) / CGFloat(max(1, columns - 1))
                    withAnimation(motion) { proxy.scrollTo(id, anchor: UnitPoint(x: slot, y: 0.5)) }
                }
            }
            Button {
                searchFocused = false
                showsDirectory = true
            } label: {
                VStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 46, height: 46)
                        .glassCircleFallback(shape: Circle())
                        .padding(.top, 5).padding(.bottom, 1)
                    Text("Βρες Άγιο").font(.caption.weight(.semibold))
                        .lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
                }
                .foregroundStyle(Gild.accentForeground)
                .frame(width: finderWidth).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Αναζήτηση με όνομα ή επιλογή από αλφαβητική λίστα.")
            .accessibilityIdentifier("sayings.openDirectory")
        }
    }

    private func collectionButton(_ group: SayingSection, name: String, width: CGFloat,
                                  author: SayingSaint? = nil) -> some View {
        let selected = section == group && (author == nil || author?.id == saintID)
        let side = min(width - 10, 48)

        return Button {
            guard !selected else { return }
            withAnimation(motion) {
                if let author { saintID = author.id }
                categoryID = nil
                section = group
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle().fill(selected ? Paper.gold : Paper.hairline)
                    if let author, let photo = catalog.photos.first(where: { $0.id == author.photoID }) {
                        SayingPortrait(photo: photo, layout: .avatar)
                    } else {
                        Image(systemName: group == .favorites ? "heart.fill" : "square.grid.2x2.fill")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(selected ? Gild.onGold : Gild.accentForeground)
                    }
                }
                .frame(width: side, height: side)
                .clipShape(Circle())
                .overlay(Circle().inset(by: -2.5).stroke(selected ? Gild.goldBright : Color.clear, lineWidth: 1.5))
                .padding(.top, 4)
                Text(name).font(.caption.weight(selected ? .bold : .medium))
                    .foregroundStyle(selected ? Gild.accentForeground : Paper.inkSoft)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true).minimumScaleFactor(0.76)
            }
            .frame(width: width).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(author?.name ?? locale.orthodox(group.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("sayings.collection.\(author?.id ?? group.rawValue)")
    }

    private func controls(count: Int) -> some View {
        HStack(spacing: 8) {
            categories
            if categoryID != nil {
                Button { withAnimation(motion) { categoryID = nil } } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Paper.inkSoft)
                        .frame(width: 32, height: 44)
                }.accessibilityLabel("Όλα τα θέματα")
            } else {
                Text("\(count)").font(.caption.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Paper.inkSoft).contentTransition(.numericText())
                    .accessibilityLabel("\(count) αποτελέσματα")
            }
            Spacer(minLength: 0)
            Button {
                if showsSearch { searchFocused = false }
                withAnimation(motion) {
                    showsSearch.toggle()
                    if !showsSearch { query = "" }
                }
            } label: {
                Image(systemName: showsSearch ? "xmark" : "magnifyingglass")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 42, height: 42).background(Paper.hairline, in: Circle())
            }
            .accessibilityLabel(locale.orthodox(showsSearch ? "Κλείσιμο αναζήτησης" : "Αναζήτηση λόγου"))
            .accessibilityIdentifier("sayings.toggleSearch")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Paper.ink)
    }

    private var categories: some View {
        let topics = saintCategories
        let selected = topics.first { $0.id == categoryID }
        return Menu {
            Picker("Θέμα", selection: $categoryID) {
                Text("Όλα τα θέματα").tag(nil as String?)
                ForEach(topics) { category in Text(LocalizedStringKey(category.title)).tag(Optional(category.id)) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(locale.orthodox(selected?.title ?? "Όλα τα θέματα"))
                    .font(.system(selected == nil ? .headline : .subheadline, design: .serif, weight: .bold))
                    .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.8)
                Image(systemName: "chevron.down").font(.caption.bold())
            }.frame(minHeight: 44)
        }
        .disabled(topics.isEmpty)
        .accessibilityLabel("Φίλτρο θέματος")
        .accessibilityValue(locale.orthodox(selected?.title ?? "Όλα τα θέματα"))
        .accessibilityIdentifier("sayings.category.menu")
    }

    private var search: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass").foregroundStyle(Paper.inkMute)
            TextField("Βρες έναν λόγο…", text: $query)
                .autocorrectionDisabled().focused($searchFocused)
                .submitLabel(.search).onSubmit { searchFocused = false }
                .frame(minHeight: 44)
                .accessibilityIdentifier("sayings.search")
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .accessibilityLabel("Καθαρισμός αναζήτησης")
            }
        }
        .font(.subheadline).padding(.horizontal, 13)
        .background(Paper.hairline, in: RoundedRectangle(cornerRadius: 16))
    }

    private func feature(_ saying: SaintSaying, width: CGFloat, sayings: [SaintSaying]) -> some View {
        let photo = catalog.photo(for: saying)
        let author = catalog.saint(for: saying)
        let category = catalog.category(for: saying)
        let paper = Color.adaptive(Color(red: 0.964, green: 0.932, blue: 0.878),
                                   Color(red: 0.17, green: 0.155, blue: 0.15))
        return ZStack(alignment: .bottomTrailing) {
            Button { selection = SayingSelection(id: saying.id, sayings: sayings) } label: {
                VStack(alignment: .leading, spacing: 14) {
                    Label(locale.orthodox(section == .mixed ? "Λόγος της ημέρας" : category.shortTitle),
                          systemImage: section == .mixed ? "quote.opening" : category.symbol)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Gild.accentForeground)
                    Text(saying.text)
                        .font(.system(.title3, design: .serif, weight: .semibold))
                        .lineSpacing(3).lineLimit(6).minimumScaleFactor(0.86)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(Paper.ink)
                    Text(author.shortName)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.inkSoft)
                }
                .frame(width: width * 0.53, alignment: .leading)
                .padding(18)
                .frame(width: width, alignment: .leading)
                .frame(minHeight: min(265, width * 0.56), alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(author.shortName). \(saying.text)")
            .accessibilityIdentifier("sayings.card.\(saying.id)")
            HStack(spacing: 7) {
                SayingShareButton(id: saying.id) { sharing = saying }
                SayingFavoriteButton(id: saying.id, favoriteIDs: $favoriteIDs)
            }.padding(12)
        }
        .buttonStyle(.plain)
        .background(alignment: .trailing) {
            SayingPortrait(photo: photo, layout: .feature)
                .frame(width: width * 0.60)
                .saturation(0.66)
                .mask(LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.10), location: 0.27),
                    .init(color: .black, location: 0.60)
                ], startPoint: .leading, endPoint: .trailing))
                .allowsHitTesting(false)
        }
        .background(paper)
        .clipShape(RoundedRectangle(cornerRadius: 23))
        .overlay(RoundedRectangle(cornerRadius: 23).strokeBorder(Paper.hairline, lineWidth: 0.7).allowsHitTesting(false))
        .contentShape(Rectangle())
    }

    private func tile(_ saying: SaintSaying, width: CGFloat, sayings: [SaintSaying]) -> some View {
        let photo = catalog.photo(for: saying)
        let author = catalog.saint(for: saying)
        return ZStack(alignment: .bottomTrailing) {
            Button { selection = SayingSelection(id: saying.id, sayings: sayings) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Spacer(minLength: width * 0.77)
                    Text(saying.text)
                        .font(.system(.body, design: .serif, weight: .semibold))
                        .lineLimit(3, reservesSpace: true).lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(author.shortName)
                        .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.9))
                        .lineLimit(2).minimumScaleFactor(0.84)
                        .padding(.trailing, 38)
                        .frame(minHeight: 42, alignment: .leading)
                }
                .padding(.horizontal, 14).padding(.bottom, 9)
                .frame(width: width, alignment: .leading)
                .contentShape(Rectangle())
            }
            .foregroundStyle(.white)
            .accessibilityLabel("\(author.shortName). \(saying.text)")
            .accessibilityIdentifier("sayings.card.\(saying.id)")
            SayingFavoriteButton(id: saying.id, favoriteIDs: $favoriteIDs)
                .padding(.trailing, 8).padding(.bottom, 9)
        }
        .buttonStyle(.plain)
        .background {
            SayingPortrait(photo: photo, layout: .tile)
                .overlay(LinearGradient(stops: [
                    .init(color: .clear, location: 0.20),
                    .init(color: .black.opacity(0.32), location: 0.39),
                    .init(color: .black.opacity(0.75), location: 0.56),
                    .init(color: .black.opacity(0.88), location: 1)
                ], startPoint: .top, endPoint: .bottom))
                .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 19))
        .contentShape(Rectangle())
        .contextMenu {
            Button { sharing = saying } label: { Label("Κοινοποίηση", systemImage: "square.and.arrow.up") }
        }
    }
}

struct SayingViewingModes: View {
    @Environment(\.guidedSaying) private var tour
    let hasResults: Bool
    let openFeed: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Label("Κάρτες", systemImage: "square.grid.2x2.fill")
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Gild.accentForeground)
                .glassCircleFallback(shape: Capsule(), interactive: false)
                .accessibilityAddTraits(.isSelected)
                .accessibilityIdentifier("sayings.gallery")
            Button {
                openFeed()
            } label: {
                Label("Κάθετη ροή", systemImage: "arrow.up.and.down")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Paper.ink)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!hasResults).opacity(hasResults ? 1 : 0.45)
            .accessibilityHint("Πλήρης οθόνη. Σύρε προς τα πάνω για τον επόμενο λόγο.")
            .accessibilityIdentifier("sayings.openFeed")
            .guideFocus(tour != nil && tour?.saved == nil, radius: 25)
            .guideCue(tour != nil && tour?.saved == nil ? "Πάτησε «Κάθετη ροή» για να δεις τους λόγους έναν έναν." : nil)
        }
        .font(.subheadline.weight(.semibold))
        .lineLimit(1).minimumScaleFactor(0.75)
        .padding(3)
        .background(Paper.hairline, in: Capsule())
    }
}

/// Frame the same photograph for a small circular portrait, a wide feature or
/// a tall tile. Each crop uses the original source coordinates.
private struct SayingPortrait: View {
    let photo: SayingPhoto
    let layout: SayingPhoto.GalleryLayout

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let crop = photo.galleryRect(in: size, layout: layout)
            PreparedCardArtwork(photo.asset) { image in
                image.resizable().frame(width: crop.width, height: crop.height)
            }
            .position(x: crop.midX, y: crop.midY)
        }
        // Oversized image frames can intercept taps outside a clipped crop.
        .clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct SayingFavoriteButton: View {
    let id: String
    @Binding var favoriteIDs: Set<String>
    var liked: (() -> Void)? = nil
    private var isFavorite: Bool { favoriteIDs.contains(id) }
    var body: some View {
        Button {
            if isFavorite { favoriteIDs.remove(id) }
            else { favoriteIDs.insert(id); liked?() }
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.system(size: 19, weight: .medium)).foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(isFavorite ? Paper.gold : Color.black.opacity(0.45), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LocalizedStringKey(isFavorite ? "Αφαίρεση από τα αγαπημένα" : "Προσθήκη στα αγαπημένα"))
        .accessibilityValue(LocalizedStringKey(isFavorite ? "Αποθηκευμένο" : "Μη αποθηκευμένο"))
        .accessibilityIdentifier("sayings.favorite.\(id)")
    }
}

/// One edge-to-edge photograph shared by the reader and the vertical feed.
/// A translucent scrim keeps text legible without replacing any image area.
struct SayingArtwork: View {
    let photo: SayingPhoto

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let rect = photo.immersiveImageRect(in: size)
            ZStack {
                PreparedCardArtwork(photo.asset) { $0.resizable().scaledToFill() }
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }
            .frame(width: size.width, height: size.height).clipped()
            .overlay(LinearGradient(stops: [
                .init(color: .black.opacity(0.35), location: 0),
                .init(color: .clear, location: 0.25),
                .init(color: .black.opacity(0.22), location: 0.45),
                .init(color: .black.opacity(0.60), location: 0.60),
                .init(color: .black.opacity(0.76), location: 0.8),
                .init(color: .black.opacity(0.84), location: 1)
            ], startPoint: .top, endPoint: .bottom))
        }.accessibilityHidden(true)
    }
}

struct SaintSayingReader: View {
    let catalog: SaintSayingsCatalog
    let sayings: [SaintSaying]
    let fillsPage: Bool
    @State private var currentID: String
    @Binding var favoriteIDs: Set<String>
    @State private var sharing: SaintSaying?
    @State private var dragDown: CGFloat = 0
    @State private var textAtTop = true
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(catalog: SaintSayingsCatalog, sayings: [SaintSaying], initialID: String,
         favoriteIDs: Binding<Set<String>>, fillsPage: Bool = false) {
        self.catalog = catalog
        self.sayings = sayings
        self.fillsPage = fillsPage
        _favoriteIDs = favoriteIDs
        _currentID = State(initialValue: initialID)
    }

    private var index: Int { sayings.firstIndex { $0.id == currentID } ?? 0 }
    private var current: SaintSaying { sayings[index] }
    private var glass: Bool { if #available(iOS 26.0, *) { return true }; return false }

    var body: some View {
        GeometryReader { geometry in
            let viewport = CGSize(width: geometry.size.width, height: geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom)
            ZStack(alignment: .top) {
                if fillsPage {
                    Color.black
                    card(size: viewport, insets: geometry.safeAreaInsets)
                        .offset(y: dragDown)
                } else {
                    let frame = PrayerInvitationCardLayout(viewport: viewport, safeAreaTop: geometry.safeAreaInsets.top, safeAreaBottom: geometry.safeAreaInsets.bottom, isLiquidGlass: glass).frame
                    Color.black.opacity(0.22 * max(0.35, 1 - dragDown / 500))
                        .contentShape(Rectangle()).onTapGesture { dismiss() }.accessibilityHidden(true)
                    card(size: frame.size)
                        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 34).strokeBorder(.white.opacity(0.2), lineWidth: 0.5).allowsHitTesting(false))
                        .shadow(color: .black.opacity(0.24), radius: 22, y: 12)
                        .offset(y: dragDown)
                        .padding(.top, frame.minY)
                }
            }
            .frame(width: viewport.width, height: viewport.height)
            .offset(y: -geometry.safeAreaInsets.top)
        }
        .sheet(item: $sharing) { saying in
            SaintSayingSharePreview(catalog: catalog, saying: saying)
        }
    }

    private func card(size: CGSize, insets: EdgeInsets = EdgeInsets()) -> some View {
        TabView(selection: $currentID) {
            // Native left-to-right paging: swipe left for the next saying.
            // The next button updates this same selection, in the same order.
            ForEach(sayings) { saying in
                readerPage(saying, size: size, bottomInset: insets.bottom).tag(saying.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(width: size.width, height: size.height)
        .overlay(alignment: .top) {
            if fillsPage {
                LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: insets.top + 80).allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            HStack {
                Text(catalog.saint(for: current).shortName)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.84)
                    .padding(.horizontal, 13).padding(.vertical, 10)
                    .background(.black.opacity(0.52), in: Capsule())
                Spacer()
                SaintSayingNoteButton(saying: current, catalog: catalog)
                SayingShareButton(id: current.id) { sharing = current }
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .semibold))
                        .frame(width: 44, height: 44).foregroundStyle(.white)
                        .background(.black.opacity(0.52), in: Circle())
                }.accessibilityLabel("Κλείσιμο").accessibilityIdentifier("sayings.reader.close")
            }.padding(.horizontal, 16).padding(.top, 16 + insets.top)
                .environment(\.colorScheme, .dark)
        }
        .overlay(alignment: .bottom) {
            HStack {
                SayingFavoriteButton(id: current.id, favoriteIDs: $favoriteIDs)
                Spacer(minLength: 4)
                Text("\(index + 1) / \(sayings.count)").font(.system(size: 11, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(.white.opacity(0.9)).lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.horizontal, 5)
                Button { advance() } label: {
                    Image(systemName: "arrow.right").font(.system(size: 16, weight: .semibold))
                        .frame(width: 44, height: 44).foregroundStyle(.white).glassCircleFallback(shape: Circle())
                }.disabled(index == sayings.count - 1).opacity(index == sayings.count - 1 ? 0.4 : 1)
                    .accessibilityLabel("Επόμενος λόγος").accessibilityIdentifier("sayings.reader.next")
            }.tint(.white).padding(16).padding(.bottom, insets.bottom).environment(\.colorScheme, .dark)
        }
        .simultaneousGesture(DragGesture(minimumDistance: 18).onChanged { value in
            guard textAtTop, value.translation.height > abs(value.translation.width) * 1.5 else { return }
            dragDown = max(0, value.translation.height)
        }.onEnded { value in
            if dragDown > 90 || (dragDown > 25 && value.predictedEndTranslation.height > 180) {
                dismiss()
            } else {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { dragDown = 0 }
            }
        })
        .onChange(of: currentID) { _, _ in textAtTop = true }
        .accessibilityAction(named: "Επόμενος λόγος") { advance() }
        .accessibilityAction(.escape) { dismiss() }
    }

    private func readerPage(_ saying: SaintSaying, size: CGSize, bottomInset: CGFloat) -> some View {
        let photo = catalog.photo(for: saying)
        let layout = SaintSayingReaderLayout(height: size.height, bottomInset: bottomInset)
        return ZStack(alignment: .top) {
            SayingArtwork(photo: photo)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Label(LocalizedStringKey(catalog.category(for: saying).title), systemImage: catalog.category(for: saying).symbol)
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
                    Text(saying.text)
                        .font(.system(.title2, design: .serif, weight: .medium)).lineSpacing(5).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("sayings.reader.text")
                    ActivityReadButton(kind: .sayings, itemID: saying.id, onImage: true)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 25).padding(.bottom, 30)
            }
            .scrollIndicators(.visible)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y <= 0 } action: { _, atTop in
                if saying.id == currentID { textAtTop = atTop }
            }
            .frame(height: layout.readingHeight)
            .mask(LinearGradient(stops: [
                .init(color: .black, location: 0.92), .init(color: .clear, location: 1)
            ], startPoint: .top, endPoint: .bottom))
            .padding(.top, layout.top)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private func advance() {
        guard index + 1 < sayings.count else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { currentID = sayings[index + 1].id }
    }
}

/// Collection and presentation are independent. The same pager works for one
/// saint, the entire catalog, or favourites without dismissing/reopening itself.
/// Native glass controls keep their identity while opening and closing.
private enum SayingFilterAction {
    case dismiss
    case category(String?)
    case shuffle
}

private struct SaintSayingsFeed: View {
    @State private var guidedDraft: NotebookSourceNoteDraft?
    @Environment(\.guidedSaying) private var tour
    @Environment(\.locale) private var locale
    let catalog: SaintSayingsCatalog
    @Binding var favoriteIDs: Set<String>
    @State private var sharing: SaintSaying?
    @Binding var section: SayingSection
    @Binding var saintID: String
    @Binding var categoryID: String?
    @Binding var query: String
    let leave: () -> Void
    @Binding var orderedIDs: [String]
    @State private var openingID: String?
    @State private var currentID: String?
    @State private var showsFilters = false
    @State private var showsDirectory = false
    @State private var showsCategories = false
    @State private var isClosingFilters = false
    @State private var filterTask: Task<Void, Never>?
    @State private var feedOpacity = 1.0
    @FocusState private var searchFocused: Bool
    @AccessibilityFocusState private var filterAccessibilityFocus: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(catalog: SaintSayingsCatalog, favoriteIDs: Binding<Set<String>>, orderedIDs: Binding<[String]>,
         firstID: String?, section: Binding<SayingSection>,
         saintID: Binding<String>, categoryID: Binding<String?>, query: Binding<String>, leave: @escaping () -> Void) {
        self.catalog = catalog
        _favoriteIDs = favoriteIDs
        _section = section; _saintID = saintID; _categoryID = categoryID; _query = query
        self.leave = leave
        _orderedIDs = orderedIDs
        _openingID = State(initialValue: firstID)
        _currentID = State(initialValue: firstID)
    }

    private var displayed: [SaintSaying] {
        var feed = catalog.collection(saintID: section == .saint ? saintID : nil, categoryID: categoryID, query: query,
            favoriteIDs: section == .favorites ? favoriteIDs : nil, order: orderedIDs)
        // Keep the gallery's featured saying first without disturbing the visit's shuffle.
        if let openingID, let index = feed.firstIndex(where: { $0.id == openingID }), index > 0 {
            feed.insert(feed.remove(at: index), at: 0)
        }
        return feed
    }
    private var availableCategories: [SayingCategory] {
        let ids = Set(catalog.collection(saintID: section == .saint ? saintID : nil,
            favoriteIDs: section == .favorites ? favoriteIDs : nil).map(\.categoryID))
        return catalog.categories.filter { ids.contains($0.id) }
    }
    private var collectionKey: String { section.rawValue + (section == .saint ? saintID : "") }
    private var filterMotion: Animation { .timingCurve(0.22, 0.75, 0.22, 1, duration: 0.3) }

    var body: some View {
        GeometryReader { geometry in
            let top = max(geometry.safeAreaInsets.top, 54)
            let bottom = max(geometry.safeAreaInsets.bottom, 24)
            ZStack(alignment: .top) {
                Color.black
                pages(size: geometry.size, safeTop: top, safeBottom: bottom)
                    .id(collectionKey).transition(.opacity)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: collectionKey)
                    .opacity(feedOpacity)
                if showsFilters {
                    Button { dismissFilters() } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Κλείσιμο φίλτρων")
                    .accessibilityIdentifier("sayings.feed.dismissFilters")
                    .transition(.opacity)
                }
                controls(menuHeight: max(120, min(480, geometry.size.height - top - bottom - 270)))
                    .padding(.horizontal, 14).padding(.top, top + 8)
            }
        }
        .ignoresSafeArea()
        .guideCue(tour.map { $0.saved == nil
            ? "Πάτησε το μολύβι για να κρατήσεις αυτόν τον λόγο σε μια σημείωση."
            : "Η σημείωση αποθηκεύτηκε. Πάτησε το βέλος για να γυρίσεις στις κάρτες."
        })
        .guideCanvas(enabled: tour != nil)
        .sheet(item: $guidedDraft) { draft in
            NotebookSourceNoteSheet(draft: draft) { saved in tour?.saved = saved }
        }
        // Keep the gallery’s appearance unchanged as the cover moves in and out.
        .environment(\.colorScheme, .dark)
        .sheet(item: $sharing) { saying in
            SaintSayingSharePreview(catalog: catalog, saying: saying)
        }
        .sheet(isPresented: $showsDirectory) {
            SayingSaintDirectory(catalog: catalog, section: section, saintID: saintID) { group, id in
                if let id { saintID = id }
                section = group
            }
        }
        .onChange(of: query) { _, _ in openingID = nil; currentID = displayed.first?.id }
        .onChange(of: categoryID) { _, _ in openingID = nil; currentID = displayed.first?.id }
        .onChange(of: collectionKey) { _, _ in
            openingID = nil
            categoryID = nil; query = ""; currentID = displayed.first?.id
            showsCategories = false; showsFilters = false
        }
        .onChange(of: favoriteIDs) { _, _ in
            if section == .favorites, !displayed.contains(where: { $0.id == currentID }) { currentID = displayed.first?.id }
        }
        .onDisappear { filterTask?.cancel(); searchFocused = false }
        .accessibilityAction(named: "Επόμενος λόγος") { advance(1) }
        .accessibilityAction(named: "Προηγούμενος λόγος") { advance(-1) }
    }

    @ViewBuilder private func pages(size: CGSize, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        let feed = displayed
        if feed.isEmpty {
            if section == .favorites && query.isEmpty && categoryID == nil {
                ContentUnavailableView("Αγαπημένα αποφθέγματα", systemImage: "heart",
                    description: Text("Πάτησε την καρδιά σε έναν λόγο για να τον βρίσκεις εδώ."))
            } else { ContentUnavailableView.search(text: query).foregroundStyle(.white) }
        } else {
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(feed.enumerated()), id: \.element.id) { index, saying in
                        SaintSayingReel(openNote: tour != nil && tour?.saved == nil && saying.id == currentID
                            ? { guidedDraft = $0 } : nil, catalog: catalog, saying: saying, favoriteIDs: $favoriteIDs,
                            position: index + 1,
                            count: feed.count, safeTop: safeTop, safeBottom: safeBottom,
                            showShare: { sharing = saying })
                            .frame(width: size.width, height: size.height).id(saying.id)
                    }
                }.scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $currentID)
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .accessibilityIdentifier("sayings.feed")
        }
    }

    private var collectionPicker: some View {
        let selected = section == .saint ? catalog.saints.first { $0.id == saintID } : nil
        return Button {
            searchFocused = false
            showsDirectory = true
        } label: {
            HStack(spacing: 6) {
                Text(selected?.shortName ?? locale.orthodox(section.title))
                    .font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                Image(systemName: "chevron.down").font(.caption2.bold())
            }
            .padding(.horizontal, 12).frame(height: 44)
        }
        .background(.black.opacity(0.48), in: Capsule())
        .accessibilityHint("Επιλογή ή αναζήτηση Αγίου.")
        .accessibilityIdentifier("sayings.feed.saint")
    }

    private func controls(menuHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button(action: leave) {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .background(.black.opacity(0.48), in: Circle())
                .accessibilityLabel("Έξοδος από την προβολή πλήρους οθόνης")
                .accessibilityIdentifier("sayings.feed.close")
                .guideFocus(tour != nil, radius: 25)
                collectionPicker
                Spacer(minLength: 0)
                Button {
                    if showsFilters { dismissFilters() }
                    else { withAnimation(reduceMotion ? nil : filterMotion) { showsFilters = true } }
                } label: {
                    Image(systemName: showsFilters ? "xmark" : "line.3.horizontal.decrease")
                        .frame(width: 44, height: 44)
                        .overlay(alignment: .topTrailing) {
                            if !showsFilters && (categoryID != nil || !query.isEmpty) {
                                Circle().fill(Gild.parchment).frame(width: 7, height: 7).padding(3)
                            }
                        }
                }
                .background(.black.opacity(0.48), in: Circle())
                .accessibilityLabel("Φίλτρα και αναζήτηση")
                .accessibilityValue(locale.orthodox(showsFilters ? "Αναπτυγμένο" : "Συμπτυγμένο"))
                .accessibilityFocused($filterAccessibilityFocus)
                .accessibilityIdentifier("sayings.feed.filters")
                .disabled(isClosingFilters)
                Button {
                    if showsFilters { dismissFilters(.shuffle) } else { applyFilterAction(.shuffle) }
                } label: {
                    Image(systemName: "shuffle").frame(width: 44, height: 44)
                }
                .background(.black.opacity(0.48), in: Circle())
                .accessibilityLabel("Ανακάτεμα αποφθεγμάτων")
                .accessibilityIdentifier("sayings.feed.shuffle").disabled(isClosingFilters)
            }
            .buttonStyle(.plain).font(.body.weight(.medium))
            if showsFilters {
                VStack(spacing: 8) {
                    filterPanel
                    if showsCategories {
                        categoryList(height: menuHeight)
                            .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .topLeading)))
                    }
                }
                .allowsHitTesting(!isClosingFilters)
                .transition(.opacity.combined(with: .offset(y: -6)))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.19), value: showsFilters)
            }
        }.foregroundStyle(.white).tint(.white)
    }

    private var filterPanel: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.85))
                TextField("", text: $query, prompt: Text("Βρες έναν λόγο…").foregroundStyle(.white.opacity(0.9)))
                    .autocorrectionDisabled().textInputAutocapitalization(.never).focused($searchFocused)
                    .accessibilityLabel("Αναζήτηση αποφθεγμάτων")
                    .accessibilityIdentifier("sayings.feed.search")
            }
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(.black.opacity(0.3), in: RoundedRectangle(cornerRadius: 13))
            Button {
                searchFocused = false
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { showsCategories.toggle() }
            } label: {
                HStack {
                    Text(locale.orthodox(catalog.categories.first { $0.id == categoryID }?.title ?? "Όλες οι κατηγορίες"))
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                }.padding(.horizontal, 12).frame(minHeight: 44)
            }
            .buttonStyle(.plain).background(.black.opacity(0.3), in: RoundedRectangle(cornerRadius: 13))
            .accessibilityLabel("Κατηγορία")
            .accessibilityIdentifier("sayings.feed.category")
        }
        .font(.subheadline).padding(12)
        .athosGlass(in: RoundedRectangle(cornerRadius: 20), interactive: false)
    }

    private func categoryList(height: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                categoryRow(nil, title: "Όλες οι κατηγορίες")
                ForEach(availableCategories) { category in categoryRow(category.id, title: category.title) }
            }
        }
        .scrollBounceBehavior(.basedOnSize).frame(height: height)
        .athosGlass(in: RoundedRectangle(cornerRadius: 18), interactive: false)
        .accessibilityIdentifier("sayings.feed.categoryList")
    }

    private func categoryRow(_ id: String?, title: String) -> some View {
        Button { dismissFilters(.category(id)) } label: {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold))
                    .opacity(categoryID == id ? 1 : 0).frame(width: 20)
                Text(LocalizedStringKey(title)).font(.subheadline).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 12).frame(minHeight: 44)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(categoryID == id ? 0.07 : 0))
            .overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.09)).frame(height: 0.5) }
        }
        .buttonStyle(.plain).disabled(isClosingFilters)
        .accessibilityAddTraits(categoryID == id ? .isSelected : [])
        .accessibilityIdentifier("sayings.feed.category.\(id ?? "all")")
    }

    private func dismissFilters(_ action: SayingFilterAction = .dismiss) {
        guard !isClosingFilters else { return }
        searchFocused = false
        if reduceMotion || !showsFilters {
            showsCategories = false; showsFilters = false
            applyFilterAction(action); filterAccessibilityFocus = true
            return
        }
        isClosingFilters = true
        filterTask?.cancel()
        filterTask = Task { @MainActor in
            // Wait for SwiftUI's actual animation completion before changing the feed.
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                withAnimation(filterMotion, completionCriteria: .logicallyComplete) {
                    showsCategories = false; showsFilters = false
                } completion: { continuation.resume() }
            }
            guard !Task.isCancelled else { return }
            let changesResults: Bool
            switch action { case .dismiss: changesResults = false; default: changesResults = true }
            if changesResults { feedOpacity = 0.65 }
            applyFilterAction(action)
            if changesResults {
                // Give the new content one frame before its short opacity animation.
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.16)) { feedOpacity = 1 }
            }
            isClosingFilters = false; filterAccessibilityFocus = true
        }
    }

    private func applyFilterAction(_ action: SayingFilterAction) {
        switch action {
        case .dismiss: break
        case .category(let id): categoryID = id; currentID = displayed.first?.id
        case .shuffle: openingID = nil; orderedIDs.shuffle(); currentID = displayed.first?.id
        }
    }

    private func advance(_ direction: Int) {
        guard let id = currentID, let index = displayed.firstIndex(where: { $0.id == id }),
              displayed.indices.contains(index + direction) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { currentID = displayed[index + direction].id }
    }
}

private struct SaintSayingReel: View {
    var openNote: ((NotebookSourceNoteDraft) -> Void)?
    let catalog: SaintSayingsCatalog
    let saying: SaintSaying
    @Binding var favoriteIDs: Set<String>
    let position: Int
    let count: Int
    let safeTop: CGFloat
    let safeBottom: CGFloat
    let showShare: () -> Void
    @State private var textExpanded = false
    @State private var showsHeart = false
    @State private var heartTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title2) private var textSize = 25.0

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let photo = catalog.photo(for: saying)
            let textWidth = max(120, size.width - 94)
            let topClearance = safeTop + 105
            let available = max(100, size.height - topClearance - safeBottom - 150)
            let textLayout = SaintSayingTextLayout(naturalHeight: measuredTextHeight(width: textWidth),
                availableHeight: available, lineHeight: textSize * 1.35)
            ZStack {
                Color.black
                SayingArtwork(photo: photo)
                    .overlay(Color.black.opacity(textExpanded && textLayout.needsExpansion ? 0.22 : 0))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: textExpanded)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { like() }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 10) {
                    Spacer(minLength: topClearance)
                    Text(catalog.saint(for: saying).shortName)
                        .font(.system(size: 12)).foregroundStyle(.white.opacity(0.75))
                    completeText(layout: textLayout)
                    ActivityReadButton(kind: .sayings, itemID: saying.id, onImage: true)
                    Label(LocalizedStringKey(catalog.category(for: saying).title), systemImage: catalog.category(for: saying).symbol)
                        .font(.system(size: 12)).foregroundStyle(.white.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 23).padding(.trailing, 70).padding(.bottom, safeBottom + 12)
                .frame(width: size.width, height: size.height, alignment: .bottomLeading)

                VStack {
                    HStack {
                        Text("\(position) / \(count)").font(.system(size: 10, weight: .medium)).monospacedDigit()
                            .padding(8).background(.black.opacity(0.4), in: Capsule())
                        Spacer()
                    }.padding(.top, safeTop + 62)
                    Spacer()
                    HStack {
                        Spacer()
                        SayingFavoriteButton(id: saying.id, favoriteIDs: $favoriteIDs, liked: burst)
                    }.padding(.bottom, safeBottom + 160)
                }.foregroundStyle(.white).padding(.horizontal, 15)

                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        SayingShareButton(id: saying.id, action: showShare)
                    }.padding(.bottom, safeBottom + 110)
                }.padding(.horizontal, 15)

                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        SaintSayingNoteButton(saying: saying, catalog: catalog, open: openNote)
                            .guideFocus(openNote != nil, radius: 25)
                    }.padding(.bottom, safeBottom + 60)
                }.padding(.horizontal, 15)

                Image(systemName: "heart.fill")
                    .font(.system(size: 96)).foregroundStyle(.white.opacity(0.65))
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 3)
                    .scaleEffect(showsHeart ? 1 : (reduceMotion ? 1 : 0.4))
                    .opacity(showsHeart ? 1 : 0)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
            .frame(width: size.width, height: size.height).clipped()
        }
        .accessibilityIdentifier("sayings.reel.\(saying.id)")
        .accessibilityAction(named: "Προσθήκη στα αγαπημένα") { like() }
        .onDisappear { heartTask?.cancel(); showsHeart = false }
    }

    private func completeText(layout: SaintSayingTextLayout) -> some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 4) {
                ScrollView(.vertical) {
                    quoteText.id("quote-start-" + saying.id)
                        .simultaneousGesture(TapGesture(count: 2).onEnded { like() })
                }
                .scrollDisabled(!layout.needsExpansion || !textExpanded)
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .frame(height: layout.height(expanded: textExpanded))
                .clipped()
                .mask {
                    if layout.needsExpansion && !textExpanded {
                        LinearGradient(stops: [.init(color: .black, location: 0),
                            .init(color: .black, location: 0.90), .init(color: .clear, location: 1)],
                            startPoint: .top, endPoint: .bottom)
                    } else { Rectangle() }
                }
                .overlay {
                    if layout.needsExpansion && !textExpanded {
                        Button { expandText() } label: { Color.clear.contentShape(Rectangle()) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Εμφάνιση ολόκληρου του λόγου")
                    }
                }
                if layout.needsExpansion {
                    Button {
                        if textExpanded {
                            var transaction = Transaction(); transaction.disablesAnimations = true
                            withTransaction(transaction) { proxy.scrollTo("quote-start-" + saying.id, anchor: .top) }
                        }
                        withAnimation(reduceMotion ? nil : .timingCurve(0.22, 0.75, 0.22, 1, duration: 0.42)) {
                            textExpanded.toggle()
                        }
                    } label: {
                        Text(LocalizedStringKey(textExpanded ? "Λιγότερα" : "Περισσότερα"))
                            .font(.system(size: 13, weight: .semibold))
                            .frame(minHeight: 36, alignment: .leading)
                    }
                    .buttonStyle(.plain).foregroundStyle(.white)
                    .accessibilityValue(LocalizedStringKey(textExpanded ? "Αναπτυγμένο" : "Συμπτυγμένο"))
                    .accessibilityIdentifier("sayings.reel.expand.\(saying.id)")
                }
            }
        }
    }

    private func expandText() {
        withAnimation(reduceMotion ? nil : .timingCurve(0.22, 0.75, 0.22, 1, duration: 0.42)) { textExpanded = true }
    }

    private var quoteText: some View {
        Text(saying.text)
            .font(.system(size: textSize, weight: .medium, design: .serif))
            .lineSpacing(5).foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("sayings.reel.text.\(saying.id)")
    }

    private func measuredTextHeight(width: CGFloat) -> CGFloat {
        // Reserve a little extra space for serif glyph metrics and Dynamic Type.
        let paragraph = NSMutableParagraphStyle(); paragraph.lineSpacing = 5
        let base = UIFont.systemFont(ofSize: textSize, weight: .medium)
        let font = base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: textSize) } ?? base
        return ceil((saying.text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font, .paragraphStyle: paragraph], context: nil).height) + 12
    }

    private func like() {
        // Double-tap is idempotent; only the explicit heart button can unlike.
        favoriteIDs.insert(saying.id)
        burst()
    }

    private func burst() {
        heartTask?.cancel()
        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.6)) { showsHeart = true }
        heartTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { showsHeart = false }
        }
    }
}

// MARK: - Quote image sharing (isolated from catalog and favorite persistence)

private struct SayingShareButton: View {
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 19, weight: .medium)).foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .contentShape(Rectangle())
                .background(Color.black.opacity(0.45), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Κοινοποίηση αποφθέγματος")
        .accessibilityIdentifier("sayings.share.\(id)")
    }
}

private enum SayingShareFormat: String, CaseIterable, Identifiable {
    case story, image
    var id: String { rawValue }
    var title: String { self == .story ? "Story" : "Εικόνα" }
    var size: CGSize { CGSize(width: 1080, height: self == .story ? 1920 : 1776) }
}

private struct SayingSharePayload: Identifiable {
    let id = UUID()
    let url: URL
}

private struct SaintSayingSharePreview: View {
    let catalog: SaintSayingsCatalog
    let saying: SaintSaying
    @State private var format: SayingShareFormat = .story
    @State private var image: UIImage?
    @State private var failure = false
    @State private var enlarged = false
    @State private var payload: SayingSharePayload?
    @State private var temporaryURL: URL?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Picker("Μορφή εικόνας", selection: $format) {
                        ForEach(SayingShareFormat.allCases) { item in Text(LocalizedStringKey(item.title)).tag(item) }
                    }.pickerStyle(.segmented).accessibilityIdentifier("sayings.share.format")
                    if let image {
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { enlarged.toggle() }
                        } label: {
                            Image(uiImage: image).resizable().scaledToFit()
                                .frame(maxWidth: enlarged ? .infinity : 280)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }.buttonStyle(.plain)
                            .accessibilityLabel("\(catalog.saint(for: saying).shortName). \(saying.text)")
                            .accessibilityHint("Πάτησε για αλλαγή μεγέθους προεπισκόπησης")
                            .accessibilityIdentifier("sayings.share.image")
                    } else if !failure {
                        ProgressView("Προετοιμασία εικόνας…").frame(minHeight: 180)
                    }
                    if failure {
                        Text("Δεν ήταν δυνατή η προετοιμασία της εικόνας. Προσπάθησε ξανά.")
                            .font(.subheadline).foregroundStyle(Paper.inkSoft)
                        Button("Δοκιμή ξανά") { prepareImage() }.buttonStyle(.bordered)
                    }
                }.frame(maxWidth: .infinity).padding(20)
            }
            .background(Paper.bg)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button(action: shareImage) {
                    Label("Κοινοποίηση εικόνας", systemImage: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity).frame(minHeight: 50)
                        .foregroundStyle(.white)
                        .background(Paper.gold.opacity(image == nil ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 16))
                }.buttonStyle(.plain).disabled(image == nil)
                    .accessibilityIdentifier("sayings.share.openSystemSheet")
                    .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 12).background(Paper.bg)
            }
            .navigationTitle("Κοινοποίηση").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Κλείσιμο", systemImage: "xmark") { dismiss() }
                        .accessibilityIdentifier("sayings.share.close")
                }
            }
            .task(id: format) { prepareImage() }
            .sheet(item: $payload, onDismiss: removeTemporaryImage) { item in
                SayingImageActivitySheet(url: item.url) { payload = nil }
            }
            .onDisappear { if payload == nil { removeTemporaryImage() } }
        }.presentationDetents([.large]).presentationDragIndicator(.visible)
    }

    @MainActor private func prepareImage() {
        image = nil; failure = false
        do { image = try SayingShareRenderer.render(saying, catalog: catalog, format: format) }
        catch { failure = true }
    }

    private func shareImage() {
        guard payload == nil, let data = image?.pngData() else { return }
        removeTemporaryImage()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("OrthodoxPlus-quote-\(UUID().uuidString).png")
        do {
            try data.write(to: url, options: [.atomic])
            temporaryURL = url; payload = SayingSharePayload(url: url)
        } catch { failure = true }
    }

    private func removeTemporaryImage() {
        if let url = temporaryURL { try? FileManager.default.removeItem(at: url) }
        temporaryURL = nil
    }
}

private struct SayingImageActivitySheet: UIViewControllerRepresentable {
    let url: URL
    let finished: () -> Void
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        // Save to Files and compatible installed extensions remain available.
        // Do not invoke Photos without a separately approved privacy declaration.
        if Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription") == nil &&
            Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription") == nil {
            controller.excludedActivityTypes = [.saveToCameraRoll]
        }
        if let popover = controller.popoverPresentationController {
            popover.sourceView = controller.view
            popover.sourceRect = CGRect(x: 0, y: 0, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        controller.completionWithItemsHandler = { _, _, _, _ in finished() }
        return controller
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

@MainActor private enum SayingShareRenderer {
    enum RenderError: Error { case missingImage, missingBrand, textDoesNotFit }

    static func render(_ saying: SaintSaying, catalog: SaintSayingsCatalog,
                       format: SayingShareFormat) throws -> UIImage {
        let photo = catalog.photo(for: saying)
        guard let portrait = UIImage(named: photo.asset) else { throw RenderError.missingImage }
        guard let brand = UIImage(named: "SaintSayingShareBrand")?.cgImage,
              let croppedBrand = brand.cropping(to: CGRect(x: 420, y: 216, width: 697, height: 566))
        else { throw RenderError.missingBrand }
        let size = format.size
        let card = format == .story ? CGRect(x: 98, y: 232, width: 884, height: 1456)
            : CGRect(origin: .zero, size: size)
        let scale = card.width / 884
        let inset = 64 * scale, textWidth = card.width - 128 * scale
        let brandWidth = 98 * scale
        let brandHeight = brandWidth * 566 / 697
        let brandBottom = card.maxY - 64 * scale
        let brandTop = brandBottom - max(74 * scale, brandHeight)
        let textBottom = brandTop - 155 * scale
        let minimumTop = card.minY + 155 * scale
        let layout = try textLayout(saying.text, width: textWidth, height: textBottom - minimumTop, scale: scale)
        let textTop = min(card.minY + card.height * 0.615, textBottom - layout.height)
        let rendererFormat = UIGraphicsImageRendererFormat(); rendererFormat.scale = 1; rendererFormat.opaque = true
        return UIGraphicsImageRenderer(size: size, format: rendererFormat).image { output in
            let ctx = output.cgContext
            UIColor(white: 0.06, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            if format == .story {
                let source = CIImage(image: portrait)
                if let source {
                    let processed = source.clampedToExtent()
                        .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 40])
                        .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.4])
                        .cropped(to: source.extent)
                    if let cg = CIContext().createCGImage(processed, from: source.extent) {
                        draw(UIImage(cgImage: cg), photo: photo, in: CGRect(origin: .zero, size: size))
                    }
                }
                UIColor(white: 0.025, alpha: 0.83).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
                ctx.saveGState(); ctx.setShadow(offset: CGSize(width: 0, height: 25), blur: 55,
                                               color: UIColor.black.withAlphaComponent(0.55).cgColor)
                UIColor.black.setFill(); UIBezierPath(roundedRect: card, cornerRadius: 62).fill(); ctx.restoreGState()
            }
            ctx.saveGState()
            UIBezierPath(roundedRect: card, cornerRadius: format == .story ? 62 : 0).addClip()
            draw(portrait, photo: photo, in: card)
            let opacity: [CGFloat] = [0.25, 0, 0.19, 0.73, 1]
            let colors = opacity.map { UIColor.black.withAlphaComponent($0).cgColor }
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray,
                                         locations: [0, 0.35, 0.55, 0.75, 1]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: card.minY),
                                       end: CGPoint(x: 0, y: card.maxY), options: [])
            }
            if textTop < card.minY + card.height * 0.52 {
                let fadeStart = max(card.minY, textTop - 200 * scale)
                let fadeEnd = min(card.maxY, textTop + 140 * scale)
                let opacity: [CGFloat] = [0, 0.04, 0.12, 0.24, 0.35]
                let colors = opacity.map { UIColor.black.withAlphaComponent($0).cgColor }
                if let fade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray,
                                         locations: [0, 0.25, 0.5, 0.75, 1]) {
                    ctx.drawLinearGradient(fade, start: CGPoint(x: 0, y: fadeStart),
                                           end: CGPoint(x: 0, y: fadeEnd), options: [.drawsAfterEndLocation])
                }
            }
            let nameAttributes: [NSAttributedString.Key: Any] = [.font: serif(34 * scale), .foregroundColor: UIColor.white]
            (catalog.saint(for: saying).shortName as NSString).draw(
                in: CGRect(x: card.minX + 46 * scale, y: card.minY + 65 * scale,
                           width: card.width - 92 * scale, height: 60 * scale), withAttributes: nameAttributes)
            (saying.text as NSString).draw(with: CGRect(x: card.minX + inset, y: textTop, width: textWidth, height: layout.height + 2),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: layout.attributes, context: nil)
            ctx.saveGState(); ctx.setBlendMode(.screen)
            UIImage(cgImage: croppedBrand).draw(in: CGRect(x: card.midX - brandWidth / 2,
                y: brandBottom - brandHeight, width: brandWidth, height: brandHeight))
            ctx.restoreGState(); ctx.restoreGState()
        }
    }

    private static func serif(_ size: CGFloat) -> UIFont {
        UIFont(name: "GFSDidot-Regular", size: size) ?? UIFont(descriptor:
            UIFont.systemFont(ofSize: size, weight: .medium).fontDescriptor.withDesign(.serif)
                ?? UIFont.systemFont(ofSize: size).fontDescriptor, size: size)
    }

    private static func textLayout(_ text: String, width: CGFloat, height: CGFloat, scale: CGFloat)
        throws -> (height: CGFloat, attributes: [NSAttributedString.Key: Any]) {
        for pointSize in stride(from: 48, through: 28, by: -1) {
            let size = CGFloat(pointSize) * scale
            let paragraph = NSMutableParagraphStyle(); paragraph.lineBreakMode = .byWordWrapping
            paragraph.minimumLineHeight = size * 1.35; paragraph.maximumLineHeight = size * 1.35
            let attributes: [NSAttributedString.Key: Any] = [.font: serif(size), .paragraphStyle: paragraph,
                                                            .foregroundColor: UIColor.white]
            let measured = ceil((text as NSString).boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes, context: nil).height)
            if measured <= height { return (measured, attributes) }
        }
        throw RenderError.textDoesNotFit
    }

    private static func draw(_ image: UIImage, photo: SayingPhoto, in frame: CGRect) {
        let rect = photo.immersiveImageRect(in: frame.size).offsetBy(dx: frame.minX, dy: frame.minY)
        image.draw(in: rect)
    }
}
