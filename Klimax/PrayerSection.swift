//
//  PrayerSection.swift  ·  Klimax — Προσευχή / Prayer
//  ───────────────────────────────────────────────────────────────────────────
//  THE WHOLE PRAYER SCREEN, IN ONE FILE.
//
//  Ecclesiastical-safety policy (2026-11-18): liturgical texts are loaded from
//  the versioned app resources only. Unreviewed CMS/cache updates must NEVER
//  silently replace a prayer, office, sacrament, or psalm. Annual and textual
//  changes require an editorially reviewed, versioned app data release.
//  Presence in prayers.json is NOT proof of ecclesiastical certification.
//
//  IN-TEXT LINKS (new): any paragraph in a prayer's body written as
//      @link:TARGET_ID|Visible label
//  is shown as a tappable gold panel that opens the prayer whose id is
//  TARGET_ID (e.g. @link:chairetismoi-theotokou|Χαιρετισμοὶ τῆς Θεοτόκου).
//  This is how the Μικρὸν Ἀπόδειπνον jumps to the Χαιρετισμοί and back.
//

import SwiftUI
import Observation

// ===========================================================================
// MARK: - Models  (match prayers.json and the Sanity result shape)
// ===========================================================================

struct PrayerData: Codable {
    let schemaVersion: Int?
    let language: String?
    let categories: [PrayerCategory]
}

struct PrayerCategory: Codable, Identifiable, Hashable {
    let id: String
    let titleGreek: String
    let titleEnglish: String?
    let subtitle: String?
    let prayers: [Prayer]
    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

struct Prayer: Codable, Identifiable, Hashable {
    let id: String
    let titleGreek: String
    let titleEnglish: String?
    let attribution: String?
    let rubric: String?
    let season: String?
    let source: String?
    let sourceUrl: String?
    let scriptureRef: String?
    let status: String?
    let body: [String]
    let anchors: [String: Int]?
    let priestVoices: [Int: LiturgyVoice]?

    init(
        id: String,
        titleGreek: String,
        titleEnglish: String?,
        attribution: String?,
        rubric: String?,
        season: String?,
        source: String?,
        sourceUrl: String?,
        scriptureRef: String?,
        status: String?,
        body: [String],
        anchors: [String: Int]? = nil,
        priestVoices: [Int: LiturgyVoice]? = nil
    ) {
        self.id = id
        self.titleGreek = titleGreek
        self.titleEnglish = titleEnglish
        self.attribution = attribution
        self.rubric = rubric
        self.season = season
        self.source = source
        self.sourceUrl = sourceUrl
        self.scriptureRef = scriptureRef
        self.status = status
        self.body = body
        self.anchors = anchors
        self.priestVoices = priestVoices
    }
    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var state: String { status ?? "complete" }
    var isReadable: Bool { state == "complete" && !body.isEmpty }
    var spokenExcerpt: String? {
        for line in body where !line.hasPrefix("@") || line.hasPrefix("@s:") {
            if let words = PrayerReaderSearch.visibleText(in: line), !words.isEmpty { return words }
        }
        return nil
    }
    var visibleAttribution: String? {
        guard let attribution, !attribution.isEmpty,
              !attribution.localizedCaseInsensitiveContains("orthodox-prayer-book.org") else {
            return nil
        }
        return attribution
    }
    var visibleSource: String? {
        guard let source, !source.isEmpty,
              !source.localizedCaseInsensitiveContains("orthodox-prayer-book.org") else {
            return nil
        }
        return source
    }
}

extension EnglishServiceBook.Reading {
    func standalonePrayer(id: String) -> Prayer? {
        guard let title, !body.isEmpty else { return nil }
        return Prayer(id: id, titleGreek: title, titleEnglish: title, attribution: nil,
                      rubric: nil, season: nil, source: source, sourceUrl: nil,
                      scriptureRef: nil, status: "complete", body: body)
    }

    func applying(to original: Prayer) -> Prayer {
        Prayer(id: selectionID ?? original.id, titleGreek: original.titleGreek, titleEnglish: original.titleEnglish,
               attribution: nil, rubric: nil, season: nil, source: source, sourceUrl: nil,
               scriptureRef: nil, status: "complete", body: body, anchors: anchors)
    }
}

struct PrayerRoute: Hashable { let category: PrayerCategory; let prayer: Prayer }

private struct SundayOfficeCorpus: Decodable {
    let year: Int
    let strings: [String]
    let entries: [SundayOfficeEntry]

    static func loadAvailable() throws -> [Int: SundayOfficeCorpus] {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        let corpora = try urls
            .filter { $0.deletingPathExtension().lastPathComponent.hasPrefix("sunday-offices-") }
            .map { try JSONDecoder().decode(Self.self, from: Data(contentsOf: $0)) }
        guard !corpora.isEmpty else {
            throw NSError(domain: "Klimax", code: 22,
                userInfo: [NSLocalizedDescriptionKey: "Το ημερολόγιο Εσπερινού και Όρθρου δεν βρέθηκε."])
        }
        return Dictionary(uniqueKeysWithValues: corpora.map { ($0.year, $0) })
    }
}

private struct SundayOfficeEntry: Decodable, Identifiable {
    let date: String
    let echos: Int?
    let eothinon: Int?
    let vespers: DailyOfficeText
    let orthros: DailyOfficeText

    var id: String { date }
}

private struct DailyOfficeText: Decodable {
    let code: String
    let sourceDate: String
    let title: String
    let body: [Int]
    let priestVoices: [Int: LiturgyVoice]?

    enum CodingKeys: String, CodingKey {
        case code, title, body, priestVoices
        case sourceDate = "source_date"
    }
}

private enum SundayOfficeKind {
    case vespers, orthros

    init?(prayerID: String) {
        switch prayerID {
        case "goarch-vespers-ordinary": self = .vespers
        case "goarch-matins-ordinary": self = .orthros
        default: return nil
        }
    }

    func service(from entry: SundayOfficeEntry) -> DailyOfficeText {
        switch self { case .vespers: entry.vespers; case .orthros: entry.orthros }
    }

    func body(from entry: SundayOfficeEntry, corpus: SundayOfficeCorpus) -> [String] {
        service(from: entry).body.compactMap { corpus.strings.indices.contains($0) ? corpus.strings[$0] : nil }
    }

    var scheduledKind: ScheduledServiceKind {
        switch self { case .vespers: .vespers; case .orthros: .orthros }
    }
}

// A lazy reader must first realize a paragraph, then navigate to the match's
// measured anchor. Layout readiness (not a guessed delay) drives that second step.
struct ReaderMatchReadyKey: PreferenceKey {
    static let defaultValue: Set<String> = []
    static func reduce(value: inout Set<String>, nextValue: () -> Set<String>) {
        value.formUnion(nextValue())
    }
}

struct ReaderSearchScroll: ViewModifier {
    let proxy: ScrollViewProxy
    let matchID: String?
    let rowID: String?
    @State private var ready: Set<String> = []
    @State private var refined: String?
    @State private var positioning: String?

    func body(content: Content) -> some View {
        content
            .onChange(of: matchID) { _, id in
                refined = nil
                positioning = nil
                guard let id else { return }
                if ready.contains(id) { refine(id) }
                else if let rowID {
                    positioning = id
                    withAnimation(.easeInOut(duration: 0.24), completionCriteria: .removed) {
                        proxy.scrollTo(rowID, anchor: .center)
                    } completion: {
                        guard matchID == id, positioning == id else { return }
                        positioning = nil
                        if ready.contains(id) { refine(id) }
                    }
                }
            }
            .onPreferenceChange(ReaderMatchReadyKey.self) { ids in
                ready = ids
                if positioning == nil, let matchID, ids.contains(matchID) { refine(matchID) }
            }
    }

    private func refine(_ id: String) {
        guard refined != id else { return }
        refined = id
        withAnimation(.easeInOut(duration: 0.24)) {
            proxy.scrollTo(id, anchor: .center)
        }
    }
}

private struct PrayerSearchResult: Identifiable, Hashable {
    let paragraphIndex: Int
    let startOffset: Int
    let endOffset: Int
    let ordinal: Int

    var id: String { "prayer-match-\(paragraphIndex)-\(startOffset)-\(ordinal)" }
}

private enum PrayerReaderSearch {
    static func visibleText(in paragraph: String) -> String? {
        if paragraph.hasPrefix("@link:") { return nil }
        if paragraph.hasPrefix("@s:") {
            let parts = paragraph.dropFirst(3).split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            if parts.count == 2, !parts[0].trimmingCharacters(in: .whitespaces).isEmpty,
               !parts[1].trimmingCharacters(in: .whitespaces).isEmpty {
                return parts[1].trimmingCharacters(in: .whitespaces)
            }
        }
        if ["@h:", "@m:", "@r:"].contains(where: paragraph.hasPrefix) {
            return String(paragraph.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        }
        return paragraph
    }

    static func search(_ body: [String], query: String) -> [PrayerSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var results: [PrayerSearchResult] = []
        for (paragraphIndex, paragraph) in body.enumerated() {
            guard !Task.isCancelled else { return [] }
            guard let text = visibleText(in: paragraph), !text.isEmpty else { continue }
            var searchStart = text.startIndex
            var ordinal = 0
            while searchStart < text.endIndex,
                  let range = text.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive],
                                         range: searchStart..<text.endIndex) {
                guard !Task.isCancelled else { return [] }
                results.append(.init(paragraphIndex: paragraphIndex,
                    startOffset: text.distance(from: text.startIndex, to: range.lowerBound),
                    endOffset: text.distance(from: text.startIndex, to: range.upperBound), ordinal: ordinal))
                ordinal += 1
                searchStart = range.upperBound
            }
        }
        return results
    }
}

// ===========================================================================
// MARK: - Store  (bundled seed → cache → optional Sanity refresh)
// ===========================================================================

@Observable
final class PrayerStore {
    static let personalPrayerIDs: Set<String> = [
        "enarxi", "euches-trapezis", "akolouthiai", "theia-metalipsi"
    ]
    private(set) var categories: [PrayerCategory] = []
    private(set) var isLoading = false
    private(set) var loadError: String?

    private static let projectID = "uqaka7yh"      // Klimax Sanity project
    private static let dataset   = "production"
    // Texts suppressed either for rights review or because they duplicate the
    // single Akathist text already included in the Salutations collection.
    private static let suppressedPrayerIDs: Set<String> = [
        "orthodox-prayer-book-paraklesis-agiou-demetriou",
        "orthodox-prayer-book-paraklesis-agiou-partheniou",
        "orthodox-prayer-book-xairetistirioi-oikoi-panagias-gorgoipikoou",
        "orthodox-prayer-book-staseis-xairetismwn"
    ]
    // These bundled records drive local calendar composition and must also
    // replace older readable copies that may remain in Sanity or the cache.
    private static let authoritativeBundledPrayerIDs: Set<String> = [
        "goarch-vespers-ordinary",
        "goarch-matins-ordinary"
    ]

    func load() async {
        guard categories.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }

        // 1) Always publish the app-bundled corpus before the first suspension
        // point. This is the clean-install, airplane-mode source of truth.
        do {
            let bundled = try Self.loadBundled()
            categories = bundled.categories
            loadError = nil
        } catch {
            loadError = "Δεν φορτώθηκαν οι προσευχές: \(error.localizedDescription)"
        }

        // NO live CMS or cached replacement while its texts lack a documented
        // primary-edition verification and an editorial release signature.
        // This deliberately prioritizes trustworthy reproducibility over
        // instantaneous unreviewed content changes.

    }

    // One GROQ query that returns prayers already shaped like PrayerData.
    private struct SanityResult: Codable { let result: PrayerData }
    private static func fetchFromSanity() async throws -> PrayerData {
        let groq = """
        {"schemaVersion":1,"language":"grc-polytonic","categories":\
        *[_type=="prayerCategory"]|order(order)\
        {"id":categoryId,titleGreek,titleEnglish,subtitle,prayers}}
        """
        let encoded = groq.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        guard let url = URL(string:
            "https://\(projectID).apicdn.sanity.io/v2021-06-07/data/query/\(dataset)?query=\(encoded)")
        else { throw URLError(.badURL) }
        var req = URLRequest(url: url); req.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200
        else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(SanityResult.self, from: data).result
    }

    static func loadBundled() throws -> PrayerData { try bundled.get() }

    // The library, calendar, Notes and prayer picker share the same index.
    // A missing supplementary office must not prevent opening the prayer book.
    private static let bundled: Result<PrayerData, Error> = Result {
        guard let url = Bundle.main.url(forResource: "prayers", withExtension: "json") else {
            throw NSError(domain: "Klimax", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "prayers.json not in the app bundle"])
        }
        let data = try JSONDecoder().decode(PrayerData.self, from: Data(contentsOf: url))
        guard let offices = try? LiturgicalRepository.bundledFeasts.get() else { return data }
        return PrayerData(schemaVersion: data.schemaVersion, language: data.language,
                          categories: data.categories.map { offices.includingHolyWeekServices(in: $0) })
    }

    private static func withBundledMissingContent(_ data: PrayerData) -> PrayerData {
        guard let bundled = try? loadBundled() else { return data }
        let bundledByID = Dictionary(uniqueKeysWithValues: bundled.categories.map { ($0.id, $0) })
        var didChange = false
        var categories = data.categories.map { category in
            let permittedPrayers = category.prayers.filter {
                !suppressedPrayerIDs.contains($0.id)
            }
            if permittedPrayers.count != category.prayers.count { didChange = true }
            guard let bundledCategory = bundledByID[category.id] else {
                return PrayerCategory(
                    id: category.id,
                    titleGreek: category.titleGreek,
                    titleEnglish: category.titleEnglish,
                    subtitle: category.subtitle,
                    prayers: permittedPrayers
                )
            }
            let bundledPrayersByID = Dictionary(
                uniqueKeysWithValues: bundledCategory.prayers.map { ($0.id, $0) }
            )
            let upgradedPrayers = permittedPrayers.map { existing in
                guard let bundledPrayer = bundledPrayersByID[existing.id],
                      bundledPrayer.isReadable else {
                    return existing
                }
                if existing.id.hasPrefix("orthodox-prayer-book-")
                    || authoritativeBundledPrayerIDs.contains(existing.id) {
                    if existing.body != bundledPrayer.body ||
                        existing.attribution != bundledPrayer.attribution ||
                        existing.rubric != bundledPrayer.rubric ||
                        existing.source != bundledPrayer.source ||
                        existing.status != bundledPrayer.status {
                        didChange = true
                    }
                    return bundledPrayer
                }
                guard !existing.isReadable else { return existing }
                didChange = true
                return bundledPrayer
            }
            let existingPrayerIDs = Set(upgradedPrayers.map(\.id))
            let missingPrayers = bundledCategory.prayers.filter { !existingPrayerIDs.contains($0.id) }
            if !missingPrayers.isEmpty { didChange = true }
            let mergedPrayers = upgradedPrayers + missingPrayers
            let mergedByID = Dictionary(uniqueKeysWithValues: mergedPrayers.map { ($0.id, $0) })
            let bundledPrayerIDs = Set(bundledCategory.prayers.map(\.id))
            let orderedPrayers = bundledCategory.prayers.compactMap { mergedByID[$0.id] }
                + mergedPrayers.filter { !bundledPrayerIDs.contains($0.id) }
            if orderedPrayers.map(\.id) != mergedPrayers.map(\.id) { didChange = true }
            if category.titleGreek != bundledCategory.titleGreek ||
                category.titleEnglish != bundledCategory.titleEnglish ||
                category.subtitle != bundledCategory.subtitle {
                didChange = true
            }
            return PrayerCategory(
                id: category.id,
                titleGreek: bundledCategory.titleGreek,
                titleEnglish: bundledCategory.titleEnglish,
                subtitle: bundledCategory.subtitle,
                prayers: orderedPrayers
            )
        }

        let existingCategoryIDs = Set(categories.map(\.id))
        let missingCategories = bundled.categories.filter { !existingCategoryIDs.contains($0.id) }
        if !missingCategories.isEmpty {
            didChange = true
            categories.append(contentsOf: missingCategories)
        }

        guard didChange else { return data }
        return PrayerData(
            schemaVersion: data.schemaVersion ?? bundled.schemaVersion,
            language: data.language ?? bundled.language,
            categories: categories
        )
    }

    private static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("prayers_cache.json")
    }
    private static func saveCache(_ d: PrayerData) {
        if let data = try? JSONEncoder().encode(d) { try? data.write(to: cacheURL) }
    }
    private static func loadCache() -> PrayerData? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(PrayerData.self, from: data)
    }
}

// ===========================================================================
// MARK: - Library (tab root)
// ===========================================================================

// Search the published service title and familiar Orthodox variants. The text
// of the service and its saved identifier are independent of these labels.
extension Prayer {
    func matchesMenuSearch(_ input: String, locale: Locale, category: PrayerCategory? = nil) -> Bool {
        let terms = input.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return true }
        let aliases: String = switch id {
        case "goarch-matins-ordinary": "Orthros"
        case "prooimiaki": "Opening Prayers"
        case "mikron-apodeipnon": "Little Compline"
        case "en-before-sleep": "Little Compline Evening Prayers"
        case "en-prayer-for-the-sick": "Sick healing ailing"
        case "en-holy-unmercenaries": "Holy Physicians healing"
        case "en-thanksgiving-after-recovery": "St. John of Kronstadt healing"
        case "en-before-scripture": "Bible Gospel study"
        case "en-before-journey": "Travel traveller traveler trip"
        case "en-hymns-thanksgiving": "Gratitude giving thanks"
        case "en-prayer-departed": "Repose remembrance memorial dead"
        case "feast-paschal-hours": "Easter Paschal Hours Bright Week"
        case "feast-paschal-compline": "Easter Bright Week Compline"
        case "orthodox-prayer-book-paraklesis-theotoko-mikri",
             "orthodox-prayer-book-paraklesis-theotoko-megali": "Supplicatory Canon Paraklisis"
        case "orthodox-prayer-book-paraklesis-panagias-gorgoepikoou": "Gorgoepikoos Paraklisis"
        case "orthodox-prayer-book-megali-paraskevi-apokathilosis": "Apokathelosis Unnailing"
        case "orthodox-prayer-book-megali-paraskevi-epitafios": "Epitaphios Enkomia"
        default: ""
        }
        let group = category?.titleGreek ?? ""
        let readings = locale.isOrthodoxEnglish ? EnglishServiceBook.ScriptureOffice(prayerID: id)?.title : nil
        let names = [titleGreek, group, locale.orthodox(titleGreek), locale.orthodox(group),
                     locale.isOrthodoxEnglish ? aliases : "", readings ?? ""].joined(separator: " ")
        return terms.allSatisfy { names.localizedStandardContains(String($0)) }
    }
}

struct PrayerLibraryView: View {
    @Environment(\.prayerGuide) private var guide
    @State private var store = PrayerStore()
    @State private var headerRaised = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var zoom

    var body: some View {
        ZStack(alignment: .top) {
            AppAtmosphere().ignoresSafeArea()
            ScrollViewReader { reader in
                library
                    .task {
                        guard guide != nil else { return }
                        await Task.yield()
                        reader.scrollTo(PrayerRootSection.komposchoini, anchor: .bottom)
                    }
            }
            HStack {
                Text("Προσευχή").rootTabTitle()
                    .padding(.leading, 12)
                Spacer()
            }
            .padding(.horizontal, KSpace.gutter).frame(height: 68)
            .background {
                if headerRaised {
                    Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .top)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: PrayerRootSection.self) { section in
            PrayerSectionDestination(section: section, store: store)
                .cardZoom(from: section, in: zoom)
        }
        .prayerReadingDestinations(store: store)
        .task { await store.load() }
    }

    private var library: some View {
            ScrollView {
                LazyVStack(spacing: 18) {
                    sectionLink(.prayers)
                    if typeSize.isAccessibilitySize {
                        sectionLink(.services)
                        sectionLink(.psalter)
                    } else {
                        HStack(alignment: .top, spacing: 14) {
                            sectionLink(.services)
                            sectionLink(.psalter)
                        }
                    }
                    sectionLink(.komposchoini)
                }
                .padding(.horizontal, KSpace.gutter)
                .padding(.top, 74).padding(.bottom, 112)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 20 } action: { _, raised in
                withAnimation(.easeInOut(duration: 0.2)) { headerRaised = raised }
            }
    }

    @ViewBuilder private func sectionLink(_ section: PrayerRootSection) -> some View {
        if let guide {
            let target = section == .komposchoini
            Button { guide.wrappedValue = .length } label: { PrayerSectionTile(section: section) }
                .buttonStyle(CalmCardStyle())
                .allowsHitTesting(target).accessibilityHidden(!target)
                .guideFocus(target, radius: 16)
                .accessibilityIdentifier("guide.prayer.\(section.id)")
                .id(section)
        } else {
            NavigationLink(value: section) { PrayerSectionTile(section: section) }
                .buttonStyle(CalmCardStyle())
                .cardZoomSource(section, in: zoom)
        }
    }
}

private extension View {
    func prayerReadingDestinations(store: PrayerStore) -> some View {
        navigationDestination(for: PrayerCategory.self) { PrayerCategoryView(category: $0) }
            .navigationDestination(for: PrayerRoute.self) {
                PrayerReadingView(route: $0, categories: store.categories)
                    .toolbar(.visible, for: .navigationBar)
            }
    }
}

/// Keep the same readers (including in-text links) when starting a practice from Today.
struct PlannerPrayerDestination: View {
    @Environment(\.locale) private var locale
    let source: GoalSource
    let allowedIDs: Set<String>
    let store: PrayerStore

    var body: some View {
        Group {
            switch source {
            case .services: PrayerSectionDestination(section: .services, store: store)
            case .psalter: PrayerSectionDestination(section: .psalter, store: store)
            case .prayerRope: PrayerSectionDestination(section: .komposchoini, store: store)
            case .prayer where !allowedIDs.isEmpty:
                selection.toolbar(.visible, for: .navigationBar)
            default: PrayerSectionDestination(section: .prayers, store: store)
            }
        }
        .prayerReadingDestinations(store: store)
        .task { if source != .prayerRope { await store.load() } }
    }

    @ViewBuilder private var selection: some View {
        let routes = store.categories.flatMap { category in
            category.prayers.filter { allowedIDs.contains($0.id) }.map {
                PrayerRoute(category: category, prayer: $0)
            }
        }
        if allowedIDs.count == 1, let route = routes.first {
            PrayerReadingView(route: route, categories: store.categories)
        } else if !routes.isEmpty {
            List(routes, id: \.self) { route in
                NavigationLink(value: route) { Text(locale.orthodox(route.prayer.titleGreek).interfaceGreek) }
            }
            .navigationTitle("Επιλεγμένες προσευχές")
            .navigationBarTitleDisplayMode(.inline)
        } else if store.isLoading {
            ProgressView()
        } else {
            ContentUnavailableView("Η προσευχή δεν είναι διαθέσιμη", systemImage: "book.closed",
                                   description: Text("Έλεγξε τις προσευχές που έχεις επιλέξει."))
        }
    }
}

private struct PrayerSectionDestination: View {
    @Environment(\.locale) private var locale
    let section: PrayerRootSection
    let store: PrayerStore
    @State private var ropeFocused = false
    @State private var prayerQuery = ""

    var body: some View {
        sectionContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppAtmosphere().ignoresSafeArea())
            .navigationTitle(locale.orthodox(section.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(ropeFocused ? .hidden : .visible, for: .navigationBar)
            .toolbar(ropeFocused ? .hidden : .automatic, for: .tabBar)
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch section {
        case .prayers:
            prayerLibrary
        case .services:
            ServicesExperienceView(categories: store.categories)
        case .komposchoini:
            PrayerRopeView(focused: $ropeFocused, topInset: 16)
        case .psalter:
            if let category = store.categories.first(where: { $0.id == "psaltirion" }) {
                PsalterLibraryView(category: category)
            } else if store.isLoading {
                ProgressView().tint(Paper.gold)
            } else {
                ContentUnavailableView("Το Ψαλτήρι δεν φορτώθηκε", systemImage: "book.closed",
                                       description: Text("Δοκίμασε ξανά σε λίγο."))
            }
        }
    }

    private func categories(withIDs ids: Set<String>) -> [PrayerCategory] {
        store.categories.filter { ids.contains($0.id) }
    }

    private var personalCategories: [PrayerCategory] {
        var result = categories(withIDs: PrayerStore.personalPrayerIDs)
        if locale.isOrthodoxEnglish {
            let rows = ["en-trisagion-prayers", "en-morning-opening", "en-st-basil-morning", "en-st-john-kronstadt-morning",
                        "en-optina-elders", "en-prayer-ephrem"].compactMap { id -> PrayerCategory? in
                guard let prayer = EnglishServiceBook.reading(id)?.standalonePrayer(id: id) else { return nil }
                return PrayerCategory(id: id, titleGreek: prayer.titleGreek, titleEnglish: prayer.titleEnglish,
                                      subtitle: nil, prayers: [prayer])
            }
            result.insert(contentsOf: rows, at: min(1, result.count))
            let groups = [
                ("en-illness", "Prayers in Illness and Recovery",
                 ["en-prayer-for-the-sick", "en-holy-unmercenaries", "en-thanksgiving-after-recovery"]),
                ("en-various-needs", "Prayers for Various Needs",
                 ["en-before-scripture", "en-before-journey", "en-hymns-thanksgiving", "en-prayer-departed"])
            ]
            for (id, title, prayerIDs) in groups {
                let prayers = prayerIDs.compactMap { EnglishServiceBook.reading($0)?.standalonePrayer(id: $0) }
                guard !prayers.isEmpty else { continue }
                result.append(PrayerCategory(id: id, titleGreek: title, titleEnglish: title,
                                             subtitle: nil, prayers: prayers))
            }
        }
        return result
    }

    private var prayerLibrary: some View {
        let categories = personalCategories
        let query = prayerQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return ScrollView {
            // The rows already form one stack. Measure it with the short
            // header and footer so scrolling never re-estimates their height.
            VStack(alignment: .leading, spacing: 28) {
                PrayerLibraryHeading(eyebrow: "Στην καθημερινότητά σου", title: "Μια στιγμή προσευχής",
                                     subtitle: locale.isOrthodoxEnglish ? "Pray without ceasing." : "Ἀδιαλείπτως προσεύχεσθε")
                PrayerLibrarySearchField(placeholder: "Βρες μια προσευχή…", text: $prayerQuery)
                if store.categories.isEmpty && store.isLoading {
                    ProgressView().tint(Paper.gold).frame(maxWidth: .infinity)
                } else if store.categories.isEmpty, let error = store.loadError {
                    Text(error).font(.subheadline).foregroundStyle(Paper.inkMute)
                } else if query.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(categories) { category in
                            if category.prayers.count == 1, let prayer = category.prayers.first {
                                NavigationLink(value: PrayerRoute(category: category, prayer: prayer)) {
                                    PrayerCategoryRow(category: category)
                                }.buttonStyle(.plain)
                            } else if !category.prayers.isEmpty {
                                NavigationLink(value: category) {
                                    PrayerCategoryRow(category: category)
                                }.buttonStyle(.plain)
                            }
                            if category.id != categories.last?.id { Divider().overlay(Paper.hairline) }
                        }
                    }
                    if let document = DeisisCatalog.document {
                        NavigationLink { DiptychaView(document: document) } label: { DiptychaFeatureRow() }
                            .buttonStyle(.plain)
                    }
                } else {
                    let matches = categories.flatMap { category in
                        category.prayers(in: locale).filter {
                            $0.matchesMenuSearch(query, locale: locale, category: category)
                        }.map { PrayerRoute(category: category, prayer: $0) }
                    }
                    if matches.isEmpty {
                        ContentUnavailableView.search(text: query)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(matches, id: \.prayer.id) { route in
                                NavigationLink(value: route) {
                                    PrayerLibraryNavigationRow(title: locale.orthodox(route.prayer.titleGreek).interfaceGreek,
                                                               subtitle: locale.orthodox(route.category.titleGreek).interfaceGreek,
                                                               icon: "text.book.closed")
                                }.buttonStyle(.plain)
                                if route.prayer.id != matches.last?.prayer.id { Divider().overlay(Paper.hairline) }
                            }
                        }
                    }
                }
            }.padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 40)
        }.scrollDismissesKeyboard(.interactively)
    }

}

private enum PrayerRootSection: String, CaseIterable, Identifiable {
    case prayers, services, psalter, komposchoini
    var id: String { rawValue }
    var title: String {
        switch self {
        case .prayers: return "Προσευχές"
        case .services: return "Ακολουθίες"
        case .komposchoini: return "Κομποσχοίνι"
        case .psalter: return "Ψαλτήρι"
        }
    }
    var icon: String {
        switch self {
        case .prayers: return "flame.fill"
        case .services: return "books.vertical.fill"
        case .komposchoini: return "circle.dotted"
        case .psalter: return "book.closed.fill"
        }
    }
}

/// Each prayer category has its own artwork. The approved prayer-rope card
/// retains its original linen surface and knot composition.
private struct PrayerSectionTile: View {
    @Environment(\.locale) private var locale
    let section: PrayerRootSection
    private var darkCover: Bool { section == .services || section == .psalter }
    private var coverInk: Color { Color(red: 0.96, green: 0.91, blue: 0.78) }
    private var ink: Color { darkCover ? coverInk : Paper.ink }
    private var secondaryInk: Color { darkCover ? coverInk.opacity(0.78) : Paper.inkSoft }
    private var detail: String {
        switch section {
        case .prayers: "Πρωί, βράδυ και κάθε στιγμή"
        case .services: "Λειτουργίες, εορτές και ακολουθίες"
        case .psalter: "Ψαλμοί και Καθίσματα"
        case .komposchoini: "Ένας κόμπος, μία ευχή"
        }
    }

    var body: some View {
        Group {
            switch section {
            case .prayers:
                VStack(spacing: 10) {
                    PreparedCardArtwork("PrayerCardVigilIllustration") { $0.resizable().scaledToFit() }
                        .frame(width: 150, height: 140).accessibilityHidden(true)
                    LibraryCardTitle(title: locale.orthodox(section.title), alignment: .center)
                        .font(.system(size: 30, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.ink)
                    Text(locale.orthodox(detail)).font(.subheadline).foregroundStyle(Paper.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(24)
                .background {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.adaptive(Color(red: 0.97, green: 0.955, blue: 0.925), Color(red: 0.15, green: 0.14, blue: 0.125)))
                        .shadow(color: .black.opacity(0.045), radius: 8, y: 4)
                }
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Paper.hairline.opacity(0.5), lineWidth: 0.7))
            case .services, .psalter:
                VStack(alignment: .leading, spacing: 14) {
                    Group {
                        if section == .psalter {
                            Text("Ψ").font(.system(size: 48, weight: .regular, design: .serif))
                                .foregroundStyle(coverInk.opacity(0.9)).accessibilityHidden(true)
                        } else {
                            // The embroidered cross is part of this card's own cloth artwork.
                            Color.clear.accessibilityHidden(true)
                        }
                    }.frame(height: 54, alignment: .leading)
                    Spacer(minLength: 12)
                    labels
                }
                .frame(maxWidth: .infinity, minHeight: 174, alignment: .leading)
                .padding(20)
                .modifier(LibraryArtworkSurface(asset: section == .psalter ? "PrayerCardPsalterBlue" : "PrayerCardVestment",
                                                cornerRadius: section == .psalter ? 16 : 12))
            case .komposchoini:
                HStack(spacing: 22) {
                    ropeEmblem
                    labels.frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 22).padding(.leading, 24).padding(.trailing, 28)
                .modifier(LogosObjectSurface(kind: .journey))
            }
        }
        .overlay(alignment: section == .services ? .topLeading : .topTrailing) {
            Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold))
                .foregroundStyle((darkCover ? coverInk : Gild.accentForeground).opacity(0.7)).padding(19)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 7) {
            LibraryCardTitle(title: locale.orthodox(section.title)).font(.system(size: 23, weight: .semibold, design: .serif))
                .foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
            Text(locale.orthodox(detail)).font(.caption).foregroundStyle(secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var ropeEmblem: some View {
        VStack(spacing: -2) {
            ForEach(0..<3) { _ in
                PreparedCardArtwork("PrayerRopeKnot") { $0.resizable().scaledToFit() }
                    .frame(width: 19, height: 19)
            }
            PreparedCardArtwork("PrayerRopeCross") { $0.resizable().scaledToFit() }
                .frame(width: 35, height: 42)
        }
        .frame(width: 42).accessibilityHidden(true)
    }
}

/// Quiet, static surfaces shared by the prayer libraries, without per-card blur.
struct PrayerLibrarySurface: ViewModifier {
    var featured = false
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Paper.card)
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [Paper.gold.opacity(featured ? 0.065 : 0.025), .clear],
                                             startPoint: .topLeading, endPoint: .bottomTrailing)))
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(featured ? Paper.gold.opacity(0.16) : Paper.hairline, lineWidth: 0.8))
    }
}

private struct PrayerFeatureRow: View {
    @Environment(\.locale) private var locale
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 15).fill(Paper.gold.opacity(0.09)).frame(width: 48, height: 48)
                Image(systemName: icon).font(.system(size: 20)).foregroundStyle(Gild.accentForeground)
            }
            VStack(alignment: .leading, spacing: 3) {
                LibraryCardTitle(title: locale.orthodox(title))
                    .font(.system(size: 19, weight: .regular, design: .serif)).foregroundStyle(Paper.ink)
                Text(locale.orthodox(subtitle)).font(.system(size: 12)).foregroundStyle(Paper.inkMute).lineLimit(2)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.6))
        }
        .padding(18)
        .modifier(PrayerLibrarySurface(featured: true))
    }
}

private struct DiptychaFeatureRow: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ΠΡΟΣΩΠΙΚΗ ΜΝΗΜΟΝΕΥΣΗ")
                .font(.system(size: 10, weight: .bold)).tracking(1.2).foregroundStyle(Gild.accentForeground)
            PrayerLibraryNavigationRow(title: "Δίπτυχα", subtitle: "Τα ονόματα που κρατάς στην προσευχή σου", icon: "person.2")
        }.padding(18).modifier(PrayerLibrarySurface(featured: true))
    }
}

private struct PrayerCategoryRow: View {
    @Environment(\.locale) private var locale
    let category: PrayerCategory
    var body: some View {
        PrayerLibraryNavigationRow(title: locale.orthodox(category.titleGreek).interfaceGreek,
                                   subtitle: category.subtitle.map { locale.orthodox($0).interfaceGreek } ?? "",
                                   icon: glyph(category.id))
            .padding(.vertical, 5)
    }
    private func glyph(_ id: String) -> String {
        switch id {
        case "enarxi": return "door.left.hand.open"
        case "en-trisagion-prayers": return "cross"
        case "en-morning-opening": return "sun.horizon.fill"
        case "en-st-basil-morning": return "sun.max"
        case "en-st-john-kronstadt-morning": return "sun.horizon"
        case "en-optina-elders": return "sunrise"
        case "en-prayer-ephrem": return "hands.sparkles"
        case "en-illness": return "heart.text.square"
        case "en-various-needs": return "book.pages"
        case "proinai": return "sunrise.fill"
        case "esperinai": return "moon.stars.fill"
        case "symbolon": return "scroll.fill"
        case "theotokos": return "sparkles"
        case "katanyktikai": return "drop.fill"
        case "ymnoi": return "music.note"
        case "trapeza": return "fork.knife"
        case "euches-trapezis": return "fork.knife"
        case "akolouthiai": return "books.vertical.fill"
        case "orologion": return "clock.fill"
        case "mystiria": return "cross.vial.fill"
        case "theia-metalipsi", "theies-litourgies": return "cross.fill"
        case "parakliseis": return "hands.sparkles.fill"
        case "megali-evdomada": return "cross.case.fill"
        case "psaltirion": return "book.closed.fill"
        default: return "flame.fill"
        }
    }
}

// ===========================================================================
// MARK: - Category (prayers inside one category)
// ===========================================================================

/// Shared editorial hierarchy for the prayer libraries.
/// Static surfaces keep long catalogues inexpensive while the header stays glass.
struct PrayerLibraryHeading: View {
    @Environment(\.locale) private var locale
    let eyebrow: String
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(locale.orthodox(eyebrow).uppercased())
                .font(.system(size: 10, weight: .bold)).tracking(1.2)
                .foregroundStyle(Gild.accentForeground)
            LibraryCardTitle(title: locale.orthodox(title))
                .font(.system(size: 32, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                Text(locale.orthodox(subtitle)).font(.system(size: 15)).foregroundStyle(Paper.inkMute)
                    .fixedSize(horizontal: false, vertical: true).lineSpacing(3)
            }
            Rectangle().fill(Paper.gold.opacity(0.55)).frame(width: 44, height: 2).padding(.top, 4)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PrayerLibrarySearchField: View {
    @Environment(\.locale) private var locale
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Paper.inkMute)
            TextField(locale.orthodox(placeholder), text: $text)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .foregroundStyle(Paper.ink)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Paper.inkMute)
                        .frame(minWidth: 28, minHeight: 28)
                }.buttonStyle(.plain).accessibilityLabel("Καθαρισμός αναζήτησης")
            }
        }
        .font(.subheadline).padding(.horizontal, 15).frame(minHeight: 50)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Paper.hairline, lineWidth: 0.7))
    }
}

struct PrayerLibraryNavigationRow: View {
    @Environment(\.locale) private var locale
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            Image(systemName: icon).font(.system(size: 22, weight: .light))
                .foregroundStyle(Gild.accentForeground).frame(width: 30, height: 36)
            VStack(alignment: .leading, spacing: 7) {
                LibraryCardTitle(title: locale.orthodox(title)).font(.system(size: 21, weight: .medium, design: .serif))
                    .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                Text(locale.orthodox(subtitle)).font(.system(size: 12)).foregroundStyle(Paper.inkMute)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.caption)
                .foregroundStyle(Paper.inkMute).padding(.top, 10)
        }.padding(.vertical, 12).contentShape(Rectangle())
    }
}

private struct PsalterLibraryView: View {
    @Environment(\.locale) private var locale
    let category: PrayerCategory

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                PrayerLibraryHeading(eyebrow: locale.isOrthodoxEnglish && EnglishServiceBook.bundled != nil
                                      ? "Coverdale Psalter" : "Κείμενο των Εβδομήκοντα", title: "Τα Καθίσματα",
                                      subtitle: "Διάλεξε από πού θέλεις να αρχίσεις την ανάγνωση.")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 12)], spacing: 12) {
                    ForEach(Array(category.prayers.enumerated()), id: \.element.id) { index, prayer in
                        NavigationLink(value: PrayerRoute(category: category, prayer: prayer)) {
                            PsalterKathismaTile(prayer: prayer, number: index + 1)
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 40)
        }
    }
}

private struct PsalterKathismaTile: View {
    @Environment(\.locale) private var locale
    let prayer: Prayer
    let number: Int
    private var title: String {
        if locale.isOrthodoxEnglish { return "Kathisma \(number)" }
        return prayer.titleGreek.components(separatedBy: " - ").last?.interfaceGreek ?? locale.orthodox(prayer.titleGreek).interfaceGreek
    }
    private var psalmRange: String? {
        let edition = locale.isOrthodoxEnglish ? EnglishServiceBook.reading(prayer.id) : nil
        let prefix = edition == nil ? "@h:Ψαλμός" : "@h:Psalm "
        let numbers = (edition?.body ?? prayer.body).filter { $0.hasPrefix(prefix) }.compactMap { line -> Int? in
            guard let range = line.range(of: #"\d+"#, options: .regularExpression) else { return nil }
            return Int(line[range])
        }
        guard let first = numbers.first, let last = numbers.last else { return nil }
        if locale.isOrthodoxEnglish { return first == last ? "Psalm \(first)" : "Psalms \(first)–\(last)" }
        return first == last ? "Ψαλμός \(first)" : "Ψαλμοί \(first)–\(last)"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(String(format: "%02d", number))
                    .font(.system(size: 28, weight: .light, design: .rounded))
                    .foregroundStyle(Gild.accentForeground)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Paper.inkMute)
            }
            VStack(alignment: .leading, spacing: 6) {
                LibraryCardTitle(title: locale.orthodox(title)).font(.system(size: 20, weight: .medium, design: .serif))
                    .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                if let psalmRange {
                    Text(psalmRange).font(.system(size: 12)).foregroundStyle(Paper.inkMute)
                }
            }
        }.frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .padding(18).modifier(PrayerLibrarySurface())
    }
}

private extension PrayerCategory {
    // Keep the navigation value language-independent, including when a
    // reader changes the language in You while this group is open.
    func prayers(in locale: Locale) -> [Prayer] {
        guard locale.isOrthodoxEnglish else { return prayers }
        let additions: [String]
        let insertion: Int
        switch id {
        case "akolouthiai":
            additions = ["en-before-sleep"]
            insertion = prayers.endIndex
        case "euches-trapezis":
            additions = ["en-psalm-before-breakfast", "en-thanksgiving-after-meals"]
            insertion = prayers.startIndex
        case "theia-metalipsi":
            additions = ["en-six-preparation", "en-immediately-before-communion"]
            insertion = prayers.firstIndex { $0.id == "orthodox-prayer-book-metalipseos-meta" } ?? prayers.endIndex
        default: return prayers
        }
        let entries = additions.compactMap {
            EnglishServiceBook.reading($0)?.standalonePrayer(id: $0)
        }
        var result = prayers
        result.insert(contentsOf: entries, at: insertion)
        return result
    }
}

struct PrayerCategoryView: View {
    @Environment(\.locale) private var locale
    let category: PrayerCategory
    @State private var query = ""
    private var availablePrayers: [Prayer] { category.prayers(in: locale) }
    private var prayers: [Prayer] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return search.isEmpty ? availablePrayers : availablePrayers.filter { $0.matchesMenuSearch(search, locale: locale) }
    }
    var body: some View {
        ZStack {
            AppAtmosphere().ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    PrayerLibraryHeading(eyebrow: locale.isOrthodoxEnglish ? "\(availablePrayers.count) texts" : "\(category.prayers.count) κείμενα", title: locale.orthodox(category.titleGreek).interfaceGreek,
                                         subtitle: category.subtitle.map { locale.orthodox($0).interfaceGreek })
                    if availablePrayers.count > 5 {
                        PrayerLibrarySearchField(placeholder: "Αναζήτηση στη συλλογή…", text: $query)
                    }
                    if prayers.isEmpty { ContentUnavailableView.search(text: query) }
                    LazyVGrid(columns: category.id == "psaltirion" ? [GridItem(.adaptive(minimum: 145), spacing: 12)] : [GridItem(.flexible())], spacing: 12) {
                        ForEach(Array(prayers.enumerated()), id: \.element.id) { index, prayer in
                            NavigationLink(value: PrayerRoute(category: category, prayer: prayer)) {
                                if category.id == "psaltirion" {
                                    PsalterKathismaTile(prayer: prayer, number: (category.prayers.firstIndex { $0.id == prayer.id } ?? index) + 1)
                                } else {
                                    PrayerRow(prayer: prayer)
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                }.padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 110)
            }.scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

private struct PrayerRow: View {
    @Environment(\.locale) private var locale
    let prayer: Prayer
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(locale.orthodox(prayer.titleGreek).interfaceGreek)
                    .font(.system(size: 20, weight: .medium, design: .serif))
                    .foregroundStyle(Paper.ink).multilineTextAlignment(.leading)
                if locale.isOrthodoxEnglish {
                    if let edition = EnglishServiceBook.reading(prayer.id) {
                        if edition.selectionID != nil, let note = edition.editionNote {
                            Text(verbatim: note).font(.caption).foregroundStyle(Paper.inkMute)
                        }
                    } else {
                        let readings = EnglishServiceBook.ScriptureOffice(prayerID: prayer.id)
                            .flatMap { EnglishServiceBook.companions[$0] }
                        let caption: String = switch readings?.office {
                        case .matins: "Sunday Matins Gospels in English · Greek service"
                        case nil: "Greek text"
                        case let office?:
                            if let title = office.directTitle { "\(title) in English" }
                            else if readings?.prayerSource == nil { "English readings · Greek service" }
                            else { "English prayers and readings · Greek service" }
                        }
                        Text(verbatim: caption)
                            .font(.caption).foregroundStyle(Paper.inkMute)
                    }
                }
                if let a = prayer.visibleAttribution, !locale.isOrthodoxEnglish || EnglishServiceBook.reading(prayer.id) == nil {
                    Text(locale.orthodox(a).interfaceGreek).font(.system(size: 12)).foregroundStyle(Paper.inkMute)
                }
            }
            Spacer()
            if prayer.state == "linked" {
                Image(systemName: "book.closed.fill").font(.system(size: 12)).foregroundStyle(Paper.gold)
            } else if prayer.state == "external" {
                HStack(spacing: 4) {
                    Text("πηγή")
                    Image(systemName: "arrow.up.right")
                }
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.4)
                .foregroundStyle(Paper.gold)
            } else if prayer.state == "tosource" {
                Text("σύντομα").font(.system(size: 10, weight: .semibold)).tracking(0.5)
                    .foregroundStyle(Paper.inkMute.opacity(0.7))
            }
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.6))
        }
        .padding(.horizontal, 18).padding(.vertical, 17)
        .modifier(PrayerLibrarySurface())
    }
}

// ===========================================================================
// MARK: - Reader
// ===========================================================================

struct PrayerReadingView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @AppStorage("scriptureFontSize") private var fontSize: Double = 21
    private var typography: LiturgicalTypography { LiturgicalTypography(bodySize: fontSize) }

    let route: PrayerRoute
    // All loaded categories — used only to resolve in-text @link: jumps.
    // Has a default so older call sites still compile.
    var categories: [PrayerCategory] = []
    private let contextualTitle: String?
    private let contextualSubtitle: String?
    private let initialOfficeDate: Date
    private let isDatedLiturgy: Bool
    @State private var prayed = false
    @State private var collectedPrayerPhoto = false
    @State private var prayerSessionID = UUID()
    @State private var isSearchExpanded = false
    @State private var query = ""
    @State private var searchResults: [PrayerSearchResult] = []
    @State private var currentMatchIndex: Int?
    @State private var selectedResult: PrayerSearchResult?
    @State private var officeCorpora: [Int: SundayOfficeCorpus] = [:]
    @State private var officeSchedules: [LiturgicalYearSchedule] = []
    @State private var selectedOfficeDate = Date()
    @State private var showOfficeDatePicker = false
    @State private var officeLoadError: String?
    @FocusState private var searchFieldFocused: Bool

    init(route: PrayerRoute, categories: [PrayerCategory] = [], date: Date = Date(),
         title: String? = nil, subtitle: String? = nil, isDatedLiturgy: Bool = false) {
        self.route = route
        self.categories = categories
        contextualTitle = title
        contextualSubtitle = subtitle
        initialOfficeDate = date
        self.isDatedLiturgy = isDatedLiturgy
        _selectedOfficeDate = State(initialValue: date)
    }

    private var edition: EnglishServiceBook.Reading? {
        locale.isOrthodoxEnglish ? EnglishServiceBook.reading(route.prayer.id) : nil
    }

    private var isDailyOffice: Bool {
        SundayOfficeKind(prayerID: route.prayer.id) != nil
    }

    private var readerTitle: String {
        if LiturgicalDate.calendar.isDate(initialOfficeDate, inSameDayAs: selectedOfficeDate), let contextualTitle { return contextualTitle }
        return prayer.titleGreek
    }

    private var officeKind: SundayOfficeKind? { SundayOfficeKind(prayerID: route.prayer.id) }
    private var availableOfficeEntries: [SundayOfficeEntry] {
        guard officeKind != nil else { return [] }
        // The daily corpus contains every date of 2026. The annual
        // typikon-services index lists selected celebrations only, and must not
        // hide ordinary daily Vespers/Orthros from the reader.
        return officeCorpora.values.flatMap(\.entries).sorted { $0.date < $1.date }
    }
    private var selectedOfficeEntry: SundayOfficeEntry? {
        let key = Self.officeKeyFormatter.string(from: selectedOfficeDate)
        return officeCorpora.values.lazy.compactMap { $0.entries.first { $0.date == key } }.first
    }
    private var selectedOfficeCorpus: SundayOfficeCorpus? {
        let year = Calendar(identifier: .gregorian).component(.year, from: selectedOfficeDate)
        return officeCorpora[year]
    }
    private var prayer: Prayer {
        if let edition { return edition.applying(to: route.prayer) }
        guard let officeKind, let selectedOfficeEntry, let selectedOfficeCorpus else { return route.prayer }
        return Prayer(
            id: route.prayer.id,
            titleGreek: route.prayer.titleGreek,
            titleEnglish: route.prayer.titleEnglish,
            attribution: route.prayer.attribution,
            rubric: route.prayer.rubric,
            season: route.prayer.season,
            source: route.prayer.source,
            sourceUrl: route.prayer.sourceUrl,
            scriptureRef: route.prayer.scriptureRef,
            status: route.prayer.status,
            body: officeKind.body(from: selectedOfficeEntry, corpus: selectedOfficeCorpus),
            anchors: route.prayer.anchors,
            priestVoices: officeKind.service(from: selectedOfficeEntry).priestVoices
        )
    }

    private var deisisInsertion: DeisisInsertion? {
        guard let document = DeisisCatalog.document else { return nil }
        return DeisisPlacementEngine.insertion(
            anchors: prayer.anchors,
            document: document,
            bodyCount: prayer.body.count
        )
    }

    var body: some View {
        if locale.isOrthodoxEnglish,
           let office = EnglishServiceBook.ScriptureOffice(prayerID: route.prayer.id), office.directTitle != nil,
           let service = EnglishServiceBook.companion(prayerID: route.prayer.id, eothinon: nil, on: selectedOfficeDate) {
            DivineLiturgyView(companion: service, completion: AnyView(markAsPrayed))
        } else {
            prayerReader
        }
    }

    private var prayerReader: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        titleBlock
                        if officeKind != nil && (officeCorpora.isEmpty || officeSchedules.isEmpty) && officeLoadError == nil {
                            ProgressView().tint(Paper.gold).frame(maxWidth: .infinity).padding(.top, 60)
                        } else if let officeLoadError, officeKind != nil {
                            ContentUnavailableView("Η ακολουθία δεν φορτώθηκε",
                                systemImage: "exclamationmark.triangle",
                                description: Text(officeLoadError))
                        } else if officeKind != nil && selectedOfficeEntry == nil {
                            ContentUnavailableView("Δεν υπάρχει διαθέσιμο κείμενο",
                                systemImage: "calendar.badge.exclamationmark",
                                description: Text("Διάλεξε άλλη ημέρα από το ημερολόγιο."))
                        } else {
                            switch prayer.state {
                            case "linked":   linkedBody
                            case "external": externalSourceBody
                            case "tosource": toSourceBody
                            default:         readableBody
                            }
                        }
                    }
                    .padding(.horizontal, 24).padding(.bottom, 40)
                }
                .modifier(ReaderSearchScroll(proxy: proxy, matchID: selectedResult?.id,
                    rowID: selectedResult.map { "prayer-paragraph-\($0.paragraphIndex)" }))
            }
        }
        .navigationTitle(edition != nil && route.category.id == "psaltirion" ? "Psalter" : locale.orthodox(readerTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if prayer.isReadable {
                ReaderToolbar(fontSize: $fontSize,
                              searchLabel: "Αναζήτηση στο κείμενο",
                              search: isSearchExpanded ? nil : expandSearch)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if prayer.isReadable && isSearchExpanded {
                inlineSearchBar
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.84), value: isSearchExpanded)
        .sheet(isPresented: $showOfficeDatePicker) {
            ScrollingCalendarSheet(title: "Επιλογή ημερομηνίας", date: selectedOfficeDate, calendar: LiturgicalDate.calendar) { selectedOfficeDate = $0 }
        }
        .task { await loadOfficeCorpusIfNeeded() }
        .onChange(of: selectedOfficeDate) { _, _ in collapseSearch() }
        .onChange(of: locale.isOrthodoxEnglish, initial: true) { previous, english in
            if previous != english {
                collapseSearch()
                if EnglishServiceBook.reading(route.prayer.id)?.selectionID != nil { prayed = false }
            }
            if !english, route.prayer.id.hasPrefix("en-") { dismiss() }
        }

    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            if officeKind != nil, !officeCorpora.isEmpty, !officeSchedules.isEmpty {
                officeDateNavigationBar.padding(.bottom, 10)

            }
            if edition != nil && route.category.id == "psaltirion" {
                Text(verbatim: "Coverdale Psalter for Orthodox Worship")
                    .font(.system(size: 14, weight: .medium, design: .serif)).foregroundStyle(Paper.inkMute)
            } else {
                Text(locale.orthodox(readerTitle))
                    .font(.system(size: 26, weight: .regular, design: .serif)).foregroundStyle(Paper.ink)
            }
            if locale.isOrthodoxEnglish && edition == nil {
                if isDatedLiturgy {
                    EnglishLiturgyLinks(date: selectedOfficeDate, typography: typography)
                }
                if let companion = EnglishServiceBook.companion(prayerID: route.prayer.id,
                                                               eothinon: selectedOfficeEntry?.eothinon, on: selectedOfficeDate) {
                    NavigationLink {
                        DivineLiturgyView(companion: companion)
                    } label: {
                        PrayerInlineLink(label: companion.linkTitle, typography: typography)
                    }.buttonStyle(.plain)
                    Text(verbatim: companion.prayerSource == nil
                         ? "English readings above · Greek service below"
                         : "English selections above · Full Greek service below")
                        .font(.caption).foregroundStyle(Paper.inkMute)
                } else {
                    Text(verbatim: "Greek text").font(.caption).foregroundStyle(Paper.inkMute)
                }
            }
            if let note = edition?.editionNote {
                Text(verbatim: note).font(.caption).foregroundStyle(Paper.inkMute)
            }
            if let a = prayer.visibleAttribution {
                Text(locale.orthodox(a)).font(.system(size: 13, design: .serif)).italic().foregroundStyle(Paper.inkMute)
            }
            if let r = prayer.rubric, !r.isEmpty {
                Text(locale.orthodox(r)).font(.system(size: typography.size(12))).foregroundStyle(Paper.gold).padding(.top, 2)
            }
            if !isDailyOffice, let contextualSubtitle {
                Text(locale.orthodox(contextualSubtitle)).font(.system(size: 13)).foregroundStyle(Paper.inkMute)
            }
            if let entry = selectedOfficeEntry, let officeKind {
                Text(locale.orthodox(LiturgicalDate.calendar.isDate(initialOfficeDate, inSameDayAs: selectedOfficeDate)
                     ? (contextualSubtitle ?? officeSubtitle(kind: officeKind, entry: entry))
                     : officeSubtitle(kind: officeKind, entry: entry)))
                    .font(.system(size: 12, design: .serif))
                    .foregroundStyle(Paper.inkMute)
                HStack(spacing: 10) {
                    if let echos = entry.echos {
                        Text("Ήχος \(locale.isOrthodoxEnglish ? String(echos) : Self.greekNumber(echos))")
                    }
                    if officeKind == .orthros, let eothinon = entry.eothinon {
                        Text("Εωθινόν \(locale.isOrthodoxEnglish ? String(eothinon) : Self.greekNumber(eothinon))")
                    }
                }
                .font(.system(size: 12, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.gold)

            }
            Rectangle().fill(Paper.gold.opacity(0.5)).frame(width: 48, height: 1.5).padding(.top, 14)
        }
        .padding(.top, 12).padding(.bottom, 20)
    }

    private var officeDateNavigationBar: some View {
        HStack(spacing: 10) {
            officeStepButton(systemName: "chevron.left", offset: -1)
            Button {
                showOfficeDatePicker = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Paper.gold)
                    Text(selectedOfficeDate.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale)))
                        .font(.system(size: 14, weight: .medium, design: .serif))
                        .foregroundStyle(Paper.ink).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity).frame(height: 40).padding(.horizontal, 14)
                .background(Paper.card, in: Capsule())
                .overlay(Capsule().stroke(Paper.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Επιλογή ημερομηνίας")
            officeStepButton(systemName: "chevron.right", offset: 1)
        }
    }

    private func officeStepButton(systemName: String, offset: Int) -> some View {
        let enabled = officeEntry(offsetFromSelection: offset) != nil
        return Button {
            if let entry = officeEntry(offsetFromSelection: offset), let date = Self.officeDate(entry.date) {
                selectedOfficeDate = date
            }
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(Paper.gold)
                .frame(width: 40, height: 40)
                .background(Paper.card, in: Circle())
                .overlay(Circle().stroke(Paper.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.35)
    }

    private func officeEntry(offsetFromSelection offset: Int) -> SundayOfficeEntry? {
        let entries = availableOfficeEntries
        guard let index = entries.firstIndex(where: { $0.date == Self.officeKeyFormatter.string(from: selectedOfficeDate) })
        else { return nil }
        let target = index + offset
        return entries.indices.contains(target) ? entries[target] : nil
    }

    private func officeSubtitle(kind: SundayOfficeKind, entry: SundayOfficeEntry) -> String {
        let service = kind.service(from: entry)
        switch service.code {
        case "ordinary": return "Εσπερινός — σταθερός κορμός"
        case "pl1": return "Εσπερινός μετά Προηγιασμένης Θείας Λειτουργίας"
        case "vl", "vl2": return "Εσπερινός μετά Θείας Λειτουργίας"
        case "co7": return "Αγρυπνία: Μέγα Απόδειπνον, Λιτή, τέλος Εσπερινού"
        case "em3": return "Όρθρος Μεγάλου Σαββάτου — Εγκώμια (το προηγούμενο εσπέρας)"
        case "em": return "Όρθρος — τελείται το προηγούμενο εσπέρας"
        default:
            return kind == .vespers
                ? "Εσπερινός της ημέρας"
                : "Όρθρος της ημέρας"
        }
    }

    private func loadOfficeCorpusIfNeeded() async {
        guard officeKind != nil, officeCorpora.isEmpty || officeSchedules.isEmpty else { return }
        do {
            let (corpora, schedules) = try await Task.detached {
                (try SundayOfficeCorpus.loadAvailable(), try LiturgicalYearSchedule.loadAvailable())
            }.value
            officeCorpora = corpora
            officeSchedules = schedules
            officeLoadError = nil
        } catch {
            officeLoadError = error.localizedDescription
        }
    }

    private static let officeKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static func officeDate(_ value: String) -> Date? { officeKeyFormatter.date(from: value) }

    private static func greekNumber(_ value: Int) -> String {
        [1: "αʹ", 2: "βʹ", 3: "γʹ", 4: "δʹ", 5: "εʹ", 6: "ϛʹ", 7: "ζʹ", 8: "ηʹ", 9: "θʹ", 10: "ιʹ", 11: "ιαʹ"][value] ?? "\(value)"
    }

    private var readableBody: some View {
        let prayer = self.prayer
        let insertion = deisisInsertion
        return LazyVStack(alignment: .leading, spacing: 18) {
            ForEach(Array(prayer.body.enumerated()), id: \.offset) { index, para in
                VStack(alignment: .leading, spacing: 18) {
                    let activeResult = selectedResult?.paragraphIndex == index ? selectedResult : nil
                    let match = activeResult.map { $0.startOffset..<$0.endOffset }
                    Group {
                        if let link = linkTarget(in: para) {
                            NavigationLink {
                                PrayerReadingView(route: link.route, categories: categories)
                            } label: {
                                PrayerInlineLink(label: locale.orthodox(link.label), typography: typography)
                            }
                            .buttonStyle(.plain)
                        } else if let h = marker("@h:", in: para) {
                            // Section title — gold, centred, spaced; clearly not prayer text.
                            typography.text(h, match: match, annotate: false)
                                .font(.system(size: typography.size(14), weight: .semibold, design: .serif))
                                .tracking(1.5)
                                .foregroundStyle(Paper.gold)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 12).padding(.bottom, 2)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if let m = marker("@m:", in: para) {
                            // Mode / ἦχος label — small gold italic, its own quiet style.
                            typography.text(m, match: match, annotate: false)
                                .font(.system(size: typography.size(12.5), weight: .medium, design: .serif)).italic()
                                .tracking(1)
                                .foregroundStyle(Paper.gold.opacity(0.8))
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.bottom, 2)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if let spoken = spokenLine(in: para, voice: prayer.priestVoices?[index]) {
                            VStack(alignment: .leading, spacing: 6) {
                                ServiceSpeakerLabel(speaker: spoken.speaker, voice: prayer.priestVoices?[index], typography: typography)
                                typography.text(spoken.text, match: match)
                                    .font(.system(size: fontSize, design: .serif))
                                    .foregroundStyle(Paper.ink)
                                    .lineSpacing(8)
                                    .textSelection(.enabled)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 5)
                        } else if let r = marker("@r:", in: para) {
                            // Rubric / instruction — italic, muted, centred.
                            typography.text(r, match: match, annotate: false)
                                .font(.system(size: typography.size(14), design: .serif)).italic()
                                .foregroundStyle(Paper.inkMute)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            typography.text(para, match: match)
                                .font(.system(size: fontSize, weight: .regular, design: .serif))
                                .foregroundStyle(Paper.ink).lineSpacing(8)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        if let activeResult {
                            searchMatchAnchor(activeResult, textLength: visibleText(in: para)?.count ?? 0)
                        }
                    }

                    if let insertion,
                       insertion.index == index + 1,
                       let document = DeisisCatalog.document {
                        DeisisSection(document: document, placement: insertion.placement,
                                      typography: typography, namesOnly: edition != nil)
                            .padding(.vertical, 8)
                            .id("deisis-section-\(insertion.placement.service)")
                    }
                }
                .id("prayer-paragraph-\(index)")
            }
            if let s = prayer.visibleSource {
                Text(s).font(.system(size: 11)).foregroundStyle(Paper.inkMute.opacity(0.7)).padding(.top, 10)
            }
            if let edition, let title = edition.title, let license = edition.license,
               let source = edition.sourceURL, let terms = edition.licenseURL {
                let credit = [edition.source, source, license, terms].joined(separator: "\n")
                DisclosureGroup(license) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(verbatim: source + "\n" + terms).textSelection(.enabled)
                        ShareLink(item: [title, edition.body.joined(separator: "\n"), credit].joined(separator: "\n\n")) {
                            Label("Share prayer", systemImage: "square.and.arrow.up")
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.caption).foregroundStyle(Paper.inkMute)
            }
            markAsPrayed
        }
    }

    private var inlineSearchBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Paper.inkMute)

            TextField("Λέξη ή φράση", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(Paper.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($searchFieldFocused)
                .task(id: query) { await updateSearch() }

            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(matchCounter)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(searchResults.isEmpty ? Paper.inkMute : Paper.inkSoft)
                    .fixedSize()

                Button { moveMatch(by: -1) } label: {
                    Image(systemName: "chevron.up")
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .disabled(searchResults.isEmpty)
                .accessibilityLabel("Προηγούμενο αποτέλεσμα")

                Button { moveMatch(by: 1) } label: {
                    Image(systemName: "chevron.down")
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .disabled(searchResults.isEmpty)
                .accessibilityLabel("Επόμενο αποτέλεσμα")
            }

            Button { collapseSearch() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 26, height: 26)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Κλείσιμο αναζήτησης")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Paper.inkSoft)
        .padding(.horizontal, 13)
        .frame(height: 44)
        .glassCircleFallback(shape: Capsule(), interactive: false)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private var matchCounter: String {
        guard !searchResults.isEmpty, let currentMatchIndex else { return "0 / 0" }
        return "\(currentMatchIndex + 1) / \(searchResults.count)"
    }

    private func expandSearch() {
        withAnimation { isSearchExpanded = true }
        DispatchQueue.main.async { searchFieldFocused = true }
    }

    private func collapseSearch() {
        searchFieldFocused = false
        query = ""
        searchResults = []
        currentMatchIndex = nil
        selectedResult = nil
        withAnimation { isSearchExpanded = false }
    }

    private func updateSearch() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        searchResults = []
        currentMatchIndex = nil
        selectedResult = nil
        guard !trimmed.isEmpty else { return }
        do { try await Task.sleep(for: .milliseconds(140)) } catch { return }
        let body = prayer.body
        let worker = Task.detached(priority: .userInitiated) {
            PrayerReaderSearch.search(body, query: trimmed)
        }
        let results = await withTaskCancellationHandler {
            await worker.value
        } onCancel: { worker.cancel() }
        guard !Task.isCancelled else { return }
        searchResults = results
        currentMatchIndex = results.isEmpty ? nil : 0
        selectedResult = results.first
    }

    private func moveMatch(by step: Int) {
        guard !searchResults.isEmpty else { return }
        let current = currentMatchIndex ?? 0
        let next = (current + step + searchResults.count) % searchResults.count
        currentMatchIndex = next
        selectedResult = searchResults[next]
    }

    private func visibleText(in paragraph: String) -> String? {
        PrayerReaderSearch.visibleText(in: paragraph)
    }

    private func searchMatchAnchor(_ result: PrayerSearchResult, textLength: Int) -> some View {
        GeometryReader { geometry in
            let fraction = textLength > 0
                ? min(1, max(0, Double(result.startOffset) / Double(textLength)))
                : 0
            VStack(spacing: 0) {
                Color.clear.frame(height: max(0, geometry.size.height * fraction - 1))
                Color.clear.frame(width: 1, height: 1).id(result.id)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .preference(key: ReaderMatchReadyKey.self,
                        value: geometry.size.height > 0 ? Set([result.id]) : [])
        }
        .allowsHitTesting(false)
    }

    // Strips a leading marker like "@h:" or "@r:" and returns the rest, or nil.
    private func marker(_ key: String, in para: String) -> String? {
        guard para.hasPrefix(key) else { return nil }
        return String(para.dropFirst(key.count)).trimmingCharacters(in: .whitespaces)
    }

    // A spoken block is encoded as @s:SPEAKER|TEXT so the content keeps the
    // same visual language as the structured Divine Liturgy.
    private func spokenLine(in para: String, voice: LiturgyVoice?) -> (speaker: String, text: String)? {
        let prefix = "@s:"
        // Some imported prayers follow a heading and have no inline speaker.
        guard para.hasPrefix(prefix) else {
            guard voice != nil else { return nil }
            return ("Ἱερεύς", marker("@r:", in: para) ?? para)
        }
        let payload = String(para.dropFirst(prefix.count))
        let parts = payload.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let speaker = parts[0].trimmingCharacters(in: .whitespaces)
        let text = parts[1].trimmingCharacters(in: .whitespaces)
        guard !speaker.isEmpty, !text.isEmpty else { return nil }
        return (speaker, text)
    }

    // Recognises a body paragraph of the form  @link:TARGET_ID|Visible label
    // and resolves it to a real route by finding TARGET_ID among all prayers.
    private func linkTarget(in para: String) -> (label: String, route: PrayerRoute)? {
        let prefix = "@link:"
        guard para.hasPrefix(prefix) else { return nil }
        let payload = String(para.dropFirst(prefix.count))
        let parts = payload.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        let targetId = parts[0].trimmingCharacters(in: .whitespaces)
        let label = parts.count > 1
            ? parts[1].trimmingCharacters(in: .whitespaces)
            : targetId
        for cat in categories {
            if let p = cat.prayers.first(where: { $0.id == targetId }) {
                return (label, PrayerRoute(category: cat, prayer: p))
            }
        }
        return nil   // unknown id → caller shows nothing odd; line is simply hidden
    }

    private var linkedBody: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Αυτή η προσευχή είναι Γραφή.")
                .font(.system(size: 17, design: .serif)).foregroundStyle(Paper.ink)
            if let ref = prayer.scriptureRef {
                Text(ref).font(.system(size: 15, design: .serif)).italic().foregroundStyle(Paper.inkMute)
            }
        }.padding(.top, 4)
    }

    private var toSourceBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Μεγάλη ακολουθία.").font(.system(size: 17, design: .serif)).foregroundStyle(Paper.ink)
            Text("Το πλήρες κείμενο προστίθεται σύντομα.")
                .font(.system(size: 14)).foregroundStyle(Paper.inkMute)
        }.padding(.top, 4)
    }

    private var externalSourceBody: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Το πλήρες κείμενο βρίσκεται στην καταγεγραμμένη εξωτερική πηγή.")
                .font(.system(size: 17, design: .serif))
                .foregroundStyle(Paper.ink)

            Text("Η εφαρμογή δεν αντιγράφει το κείμενο χωρίς τεκμηριωμένη άδεια επαναχρησιμοποίησης.")
                .font(.system(size: 14))
                .foregroundStyle(Paper.inkMute)

            if let rawURL = prayer.sourceUrl, let url = URL(string: rawURL) {
                Link(destination: url) {
                    HStack(spacing: 9) {
                        Image(systemName: "safari.fill")
                        Text("Άνοιγμα πλήρους κειμένου")
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Paper.gold)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Paper.gold.opacity(0.08))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Paper.gold.opacity(0.35), lineWidth: 1)
                            )
                    )
                }
            }

            if let source = prayer.visibleSource {
                Text(locale.orthodox(source))
                    .font(.system(size: 11))
                    .foregroundStyle(Paper.inkMute.opacity(0.7))
                    .padding(.top, 4)
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder private var markAsPrayed: some View {
        Button {
            guard !prayed else { return }
            let now = Date()
            PrayerPracticeMemory.markPrayed(prayerID: prayer.id, date: now)
            collectedPrayerPhoto = PersonalCollectionStore.shared.completePrayer(id: prayer.id, at: now)
            StreakCelebrationCenter.shared.animateProgress(.easeOut(duration: 0.25)) {
                StreakStore.shared.recordPrayer(itemID: prayer.id, categoryID: route.category.id, occurrenceID: prayerSessionID.uuidString, date: now)
                prayed = true
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: prayed ? "flame.fill" : "flame")
                Text(prayed ? "Προσευχήθηκα" : "Σημείωση προσευχής").font(.system(size: 15, weight: .medium))
            }
            .foregroundStyle(prayed ? Paper.gold : Paper.inkMute)
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(Capsule().fill(prayed ? Paper.gold.opacity(0.12) : Paper.card)
                .overlay(Capsule().stroke(Paper.hairline, lineWidth: 1)))
        }
        .buttonStyle(.plain).frame(maxWidth: .infinity).padding(.top, 24)
        if collectedPrayerPhoto {
            Label("Η εικόνα προστέθηκε στη συλλογή σου", systemImage: "photo.stack")
                .font(.footnote.weight(.medium)).foregroundStyle(Gild.accentForeground)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
        }
    }
}

enum PrayerPracticeMemory {
    private static let key = "klimax.prayer.practice.days.v1"

    static func didPray(prayerID: String, date: Date = Date()) -> Bool {
        entries().contains(entry(prayerID: prayerID, date: date))
    }

    static func markPrayed(prayerID: String, date: Date = Date()) {
        var saved = entries()
        saved.insert(entry(prayerID: prayerID, date: date))
        UserDefaults.standard.set(Array(saved), forKey: key)
    }

    private static func entries() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    private static func entry(prayerID: String, date: Date) -> String {
        "\(dayKey(date))|\(prayerID)"
    }

    private static func dayKey(_ date: Date) -> String {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }
}

// A tappable gold panel shown in place of an @link: paragraph.
struct EnglishLiturgyLinks: View {
    let date: Date
    let typography: LiturgicalTypography

    var body: some View {
        if let selection = EnglishServiceBook.selection(on: date) {
            NavigationLink { DivineLiturgyView(selection: selection) } label: {
                PrayerInlineLink(label: selection.kind.libraryTitle, typography: typography)
            }.buttonStyle(.plain)
        }
        if let blessing = EnglishServiceBook.blessingOfWaters(on: date) {
            NavigationLink { DivineLiturgyView(companion: blessing) } label: {
                PrayerInlineLink(label: blessing.linkTitle, typography: typography)
            }.buttonStyle(.plain)
        }
    }
}

private struct PrayerInlineLink: View {
    let label: String
    let typography: LiturgicalTypography
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.up.right.circle.fill")
                .font(.system(size: 18)).foregroundStyle(Paper.gold)
            Text(label)
                .font(.system(size: typography.size(18), weight: .medium, design: .serif))
                .foregroundStyle(Paper.gold)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Paper.gold.opacity(0.7))
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Paper.gold.opacity(0.08))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Paper.gold.opacity(0.35), lineWidth: 1)))
    }
}


private extension FeastOfficeBook {
    func includingHolyWeekServices(in category: PrayerCategory) -> PrayerCategory {
        guard category.id == "megali-evdomada" else { return category }
        var remaining = Dictionary(category.prayers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var ordered = Self.holyWeekOrder.compactMap { id in
            remaining.removeValue(forKey: id) ?? feastPrayer(id)
        }
        // Preserve any later additions to the prayer book until they are placed in the order.
        for prayer in category.prayers {
            if let extra = remaining.removeValue(forKey: prayer.id) { ordered.append(extra) }
        }
        return PrayerCategory(id: category.id, titleGreek: category.titleGreek, titleEnglish: category.titleEnglish,
                              subtitle: category.subtitle, prayers: ordered)
    }

    func feastPrayer(_ id: String, title: String? = nil) -> Prayer? {
        guard id.hasPrefix("feast-"), let office = offices[String(id.dropFirst(6))],
              let title = title ?? office.libraryTitle else { return nil }
        let lines = lines(for: office)
        guard !lines.isEmpty else { return nil }
        let source = id == "feast-october-doxology" ? "Δίπτυχα της Εκκλησίας της Ελλάδος 2026, σ. 296–298" :
            "Ελληνική Ορθόδοξη Αρχιεπισκοπή Αμερικής · Ψηφιακό Αναλόγιο"
        return Prayer(id: id, titleGreek: title, titleEnglish: nil, attribution: nil,
                      rubric: nil, season: nil, source: source,
                      sourceUrl: office.sources.first, scriptureRef: nil, status: "complete", body: lines,
                      priestVoices: office.priestVoices)
    }
}

private extension LiturgicalRepository {
    func feastCategory(_ prayers: [Prayer]) -> PrayerCategory {
        PrayerCategory(id: "feast-offices", titleGreek: "Εορταστικές ακολουθίες",
                       titleEnglish: nil, subtitle: "Τριώδιο, Πάσχα, Χριστούγεννα και Θεοφάνεια", prayers: prayers)
    }

    func serviceRoute(_ id: String, title: String, categories: [PrayerCategory]) -> PrayerRoute? {
        for category in categories {
            if let prayer = category.prayers.first(where: { $0.id == id }) {
                return PrayerRoute(category: category, prayer: prayer)
            }
        }
        if let prayer = feasts.feastPrayer(id, title: title) {
            return PrayerRoute(category: feastCategory([prayer]), prayer: prayer)
        }
        return nil
    }
}

/// A notification follows the same dated service as the calendar, even if opened later.
struct DatedLiturgyView: View {
    @Environment(\.locale) private var locale
    let date: Date
    @State private var destination: Destination?

    private enum Destination {
        case liturgy(Date)
        case prayer(PrayerRoute, [PrayerCategory], Date, String, String)
        case calendar([PrayerCategory], LiturgicalRepository, [LiturgicalYearSchedule])
        case failed

        static func resolve(_ date: Date) throws -> Self {
            let repository = try LiturgicalRepository.load()
            let schedules = try LiturgicalYearSchedule.loadAvailable()
            let event = LiturgicalDate.liturgyEvent(on: date, schedules: schedules, repository: repository)
            if case let .liturgy(day) = event?.destination { return .liturgy(day) }
            let categories = try PrayerStore.loadBundled().categories
            if let event, case let .prayer(id, day) = event.destination,
               let route = repository.serviceRoute(id, title: event.title, categories: categories) {
                return .prayer(route, categories, day, event.title, event.subtitle)
            }
            return .calendar(categories, repository, schedules)
        }
    }

    var body: some View {
        Group {
            switch destination {
            case .liturgy(let day):
                DivineLiturgyView(date: day)
            case let .prayer(route, categories, day, title, subtitle):
                if locale.isOrthodoxEnglish, EnglishServiceBook.hasLiturgy(on: day) {
                    DivineLiturgyView(date: day)
                } else {
                    PrayerReadingView(route: route, categories: categories, date: day, title: title,
                                      subtitle: subtitle, isDatedLiturgy: true)
                }
            case let .calendar(categories, repository, schedules):
                ServicesExperienceView(categories: categories, date: date, repository: repository, schedules: schedules)
                    .background(AppAtmosphere().ignoresSafeArea())
                    .navigationTitle(locale.orthodox(PrayerRootSection.services.title))
                    .navigationDestination(for: PrayerCategory.self) { PrayerCategoryView(category: $0) }
                    .navigationDestination(for: PrayerRoute.self) { PrayerReadingView(route: $0, categories: categories) }
            case .failed:
                Button("Επανάληψη φόρτωσης") { destination = nil }.tint(Paper.gold)
            case nil:
                ProgressView().tint(Paper.gold)
                    .task(id: date) {
                        let result = await Task.detached(priority: .userInitiated) { [date] in
                            (try? Destination.resolve(date)) ?? .failed
                        }.value
                        guard !Task.isCancelled else { return }
                        destination = result
                    }
            }
        }
        .onChange(of: date) { destination = nil }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

/// Editorial day view: a named occasion, its sequence of services, and a
/// separate searchable library. The month is a sheet, never a giant outer card.
private struct ServicesExperienceView: View {
    @Environment(\.locale) private var locale
    let categories: [PrayerCategory]
    @State private var selectedDate: Date
    @State private var showMonth = false
    @State private var libraryMode = false
    @State private var query = ""
    @State private var repository: LiturgicalRepository?
    @State private var schedules: [LiturgicalYearSchedule]
    @State private var loadError = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(categories: [PrayerCategory], date: Date = Date(), repository: LiturgicalRepository? = nil,
         schedules: [LiturgicalYearSchedule] = []) {
        self.categories = categories
        _selectedDate = State(initialValue: date)
        _repository = State(initialValue: repository)
        _schedules = State(initialValue: schedules)
    }

    private var serviceCategories: [PrayerCategory] {
        let ids = ["orologion", "mystiria", "parakliseis", "megali-evdomada", "theotokos"]
        var groups = categories.filter { ids.contains($0.id) }
        if let repository {
            let book = repository.feasts
            let listed = Set(groups.flatMap { $0.prayers.map(\.id) })
            let shared = book.offices.keys.sorted().compactMap { key -> Prayer? in
                let id = "feast-" + key
                return listed.contains(id) ? nil : book.feastPrayer(id)
            }
            if !shared.isEmpty { groups.append(repository.feastCategory(shared)) }
        }
        return groups
    }
    private var events: [LiturgicalDate.CalendarEvent] {
        guard let repository else { return [] }
        return LiturgicalDate.events(on: selectedDate, schedules: schedules, repository: repository)
    }
    private func occasion(_ date: Date) -> String? {
        guard let repository else { return nil }
        if let title = LiturgicalDate.specialTitle(on: date, repository: repository) { return title }
        return LiturgicalDate.featuredLiturgy(on: date, schedules: schedules, repository: repository)?.title
            ?? LiturgicalDate.holyWeekOffices(on: date).first?.title
    }
    private var dayTitle: String { occasion(selectedDate) ?? "Μια στιγμή προσευχής" }
    private var isPascha: Bool { LiturgicalDate.paschalOffset(on: selectedDate) == 0 }
    private var upcoming: [(date: Date, title: String)] {
        guard repository != nil else { return [] }
        var result: [(Date, String)] = []
        for offset in 1...60 {
            if let day = LiturgicalDate.calendar.date(byAdding: .day, value: offset, to: selectedDate),
               let title = occasion(day) { result.append((day, title)) }
            if result.count == 3 { break }
        }
        return result
    }
    private func matchesQuery(_ text: String) -> Bool {
        locale.orthodox(text).localizedStandardContains(query.trimmingCharacters(in: .whitespacesAndNewlines)) || text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el_GR"))
            .contains(query.trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el_GR")))
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                Picker("Προβολή ακολουθιών", selection: $libraryMode) {
                    Text("Ημερολόγιο").tag(false)
                    Text("Βιβλιοθήκη").tag(true)
                }
                .pickerStyle(.segmented)
                if libraryMode {
                    library
                } else {
                    dateControls
                    weekStrip
                    dayHero
                    if repository == nil {
                        if loadError {
                            Button("Επανάληψη φόρτωσης") { Task { await load() } }.tint(Paper.gold)
                        } else { ProgressView().frame(maxWidth: .infinity).tint(Paper.gold) }
                    } else if events.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Διάλεξε μια ακολουθία από τη βιβλιοθήκη ή εξερεύνησε τις επόμενες ημέρες.")
                                .font(.subheadline).foregroundStyle(Paper.inkMute)
                            Button { libraryMode = true } label: {
                                Label("Άνοιγμα βιβλιοθήκης", systemImage: "books.vertical")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.gold)
                            }
                        }
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                                eventLink(event, last: index == events.count - 1)
                            }
                        }
                        if (-7...0).contains(LiturgicalDate.paschalOffset(on: selectedDate)) {
                            Text("Η σειρά ακολουθεί την ημέρα τέλεσης. Οι ακριβείς ώρες ορίζονται από την ενορία.")
                                .font(.caption).foregroundStyle(Paper.inkMute)
                        }
                    }
                    if !upcoming.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            sectionTitle("Στη συνέχεια", detail: "Στο ημερολόγιο")
                            ForEach(upcoming, id: \.date) { item in
                                Button { select(item.date) } label: {
                                    HStack(spacing: 16) {
                                        VStack(spacing: 2) {
                                            Text(item.date.formatted(.dateTime.day())).font(.system(size: 25, weight: .medium, design: .rounded))
                                            Text(item.date.formatted(.dateTime.month(.abbreviated).locale(locale)))
                                                .font(.system(size: 10, weight: .semibold))
                                        }.foregroundStyle(Paper.gold).frame(width: 44)
                                        Text(locale.orthodox(item.title)).font(.system(size: 17, weight: .medium, design: .serif))
                                            .foregroundStyle(Paper.ink).frame(maxWidth: .infinity, alignment: .leading)
                                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(Paper.inkMute)
                                    }.padding(.vertical, 9).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                        }.padding(.top, 8)
                    }
                    Button { libraryMode = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "books.vertical").font(.system(size: 24)).foregroundStyle(Paper.gold)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Όλες οι ακολουθίες").font(.system(size: 19, weight: .semibold, design: .serif))
                                Text("Λειτουργίες, Χαιρετισμοί, Παρακλήσεις και άλλα")
                                    .font(.caption).foregroundStyle(Paper.inkMute)
                            }.foregroundStyle(Paper.ink)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Paper.inkMute)
                        }.padding(20).modifier(PrayerLibrarySurface())
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 40)
            .id("services-top")
        }
        .onChange(of: libraryMode) { _, _ in proxy.scrollTo("services-top", anchor: .top) }
        .onChange(of: selectedDate) { _, _ in proxy.scrollTo("services-top", anchor: .top) }
        }
        .sheet(isPresented: $showMonth) {
            ScrollingCalendarSheet(title: "Ημερολόγιο", date: selectedDate, calendar: LiturgicalDate.calendar,
                                   indicators: { day in
                occasion(day).map { [CalendarDayIndicator(color: Paper.gold, label: $0)] } ?? []
            }, detail: occasion, onSelect: select)
        }
        .task { await load() }
    }

    private var dateControls: some View {
        HStack {
            Button {
                showMonth = true
            } label: {
                HStack(spacing: 8) {
                    Text(selectedDate.formatted(.dateTime.month(.wide).year().locale(locale)))
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                }.font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
            }.accessibilityLabel("Άνοιγμα μηνιαίου ημερολογίου")
            Spacer()
            Button("Σήμερα") { select(Date()) }.font(.caption.weight(.semibold)).foregroundStyle(Paper.gold)
            Button { shift(-7) } label: { Image(systemName: "chevron.left").frame(width: 36, height: 44) }
                .accessibilityLabel("Προηγούμενη εβδομάδα")
            Button { shift(7) } label: { Image(systemName: "chevron.right").frame(width: 36, height: 44) }
                .accessibilityLabel("Επόμενη εβδομάδα")
        }.buttonStyle(.plain).foregroundStyle(Paper.gold)
    }

    private var weekStrip: some View {
        HStack(spacing: 4) {
            ForEach(LiturgicalDate.week(containing: selectedDate), id: \.self) { day in
                let chosen = LiturgicalDate.calendar.isDate(day, inSameDayAs: selectedDate)
                Button { select(day) } label: {
                    VStack(spacing: 10) {
                        Text(day.formatted(.dateTime.weekday(.narrow).locale(locale)))
                            .font(.system(size: 11, weight: .medium))
                        Text(day.formatted(.dateTime.day())).font(.system(size: 22, weight: .semibold, design: .rounded))
                        Circle().frame(width: 4, height: 4).opacity(occasion(day) == nil ? 0 : 1)
                    }
                    .foregroundStyle(chosen ? Gild.onGold : Paper.ink)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(chosen ? Paper.gold : .clear, in: Capsule())
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
                .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)))
                .accessibilityValue(occasion(day) ?? "")
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) else { return }
            shift(value.translation.width < 0 ? 7 : -7)
        })
    }

    private var dayHero: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(selectedDate.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)).uppercased())
                .font(.system(size: 11, weight: .bold)).tracking(1.2).foregroundStyle(Paper.gold)
            Text(locale.orthodox(dayTitle)).font(.system(size: 35, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
            if let note = dayNote {
                Text(locale.orthodox(note)).font(.system(size: 15)).foregroundStyle(Paper.inkMute)
                    .fixedSize(horizontal: false, vertical: true).lineSpacing(3)
            }
            Rectangle().fill(Paper.gold.opacity(0.6)).frame(width: 44, height: 2).padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .background(alignment: .topTrailing) {
            Image(systemName: isPascha ? "sun.max" : "cross")
                .font(.system(size: 90, weight: .ultraLight)).foregroundStyle(Paper.gold.opacity(0.045))
                .offset(x: -2, y: -10).accessibilityHidden(true)
        }
    }
    private var dayNote: String? {
        switch LiturgicalDate.paschalOffset(on: selectedDate) {
        case -7: "Από την είσοδο στα Ιεροσόλυμα στην ακολουθία του Νυμφίου."
        case -3: "Ο Μυστικός Δείπνος το πρωί. Η ακολουθία των Παθών το βράδυ."
        case -2: "Από τις Μεγάλες Ώρες στην Αποκαθήλωση και, το βράδυ, στον Επιτάφιο Θρήνο."
        case -1: "Η πρωινή Λειτουργία και η νύχτα της Αναστάσεως είναι δύο διαφορετικές στιγμές."
        case 0: "Χριστός Ανέστη. Από τη νύχτα της Αναστάσεως στον Εσπερινό της Αγάπης."
        default: nil
        }
    }

    @ViewBuilder
    private func eventLink(_ event: LiturgicalDate.CalendarEvent, last: Bool) -> some View {
        if locale.isOrthodoxEnglish, event.isLiturgy,
           let selection = EnglishServiceBook.selection(on: selectedDate) {
            NavigationLink { DivineLiturgyView(selection: selection) } label: {
                libraryRow(selection.kind.libraryTitle, subtitle: selection.references, icon: "book.pages")
                    .padding(.leading, 51).padding(.bottom, 14)
            }.buttonStyle(.plain)
        }
        switch event.destination {
        case .day(let date):
            Button { select(date) } label: { eventRow(event, last: last) }.buttonStyle(.plain)
        case .liturgy(let date):
            NavigationLink { DivineLiturgyView(date: date) } label: { eventRow(event, last: last) }.buttonStyle(.plain)
        case .prayer(let id, let date):
            if locale.isOrthodoxEnglish, event.isLiturgy, EnglishServiceBook.hasLiturgy(on: date) {
                NavigationLink { DivineLiturgyView(date: date) } label: { eventRow(event, last: last) }.buttonStyle(.plain)
            } else if let route = repository?.serviceRoute(id, title: event.title, categories: categories) {
                NavigationLink {
                    PrayerReadingView(route: route, categories: categories, date: date,
                                      title: event.title, subtitle: event.subtitle, isDatedLiturgy: event.isLiturgy)
                } label: { eventRow(event, last: last) }.buttonStyle(.plain)
            }
        }
        if locale.isOrthodoxEnglish, event.isLiturgy,
           let blessing = EnglishServiceBook.blessingOfWaters(on: selectedDate),
           !events.contains(where: { EnglishServiceBook.ScriptureOffice(prayerID: $0.id) == .waters }) {
            NavigationLink { DivineLiturgyView(companion: blessing) } label: {
                libraryRow(blessing.linkTitle, subtitle: "Isaiah · 1 Corinthians · Mark", icon: "drop")
                    .padding(.leading, 51).padding(.bottom, 14)
            }.buttonStyle(.plain)
        }
    }

    private func eventRow(_ event: LiturgicalDate.CalendarEvent, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 15) {
            VStack(spacing: 0) {
                Image(systemName: event.symbol).font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Paper.gold).frame(width: 36, height: 38)
                Rectangle().fill(Paper.gold.opacity(0.16)).frame(width: 1).opacity(last ? 0 : 1)
            }.frame(width: 36)
            VStack(alignment: .leading, spacing: 8) {
                Text(locale.orthodox(event.period)).font(.system(size: 10, weight: .bold)).tracking(1.1).foregroundStyle(Paper.gold)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(locale.orthodox(event.title)).font(.system(size: 22, weight: .medium, design: .serif))
                        .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Paper.gold)
                }
                Text(locale.orthodox(event.subtitle)).font(.system(size: 13)).foregroundStyle(Paper.inkMute)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18).modifier(PrayerLibrarySurface())
            .padding(.bottom, last ? 0 : 14)
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
    }

    private var library: some View {
        VStack(alignment: .leading, spacing: 22) {
            sectionTitle("Βιβλιοθήκη", detail: "Κείμενα για κάθε στιγμή")
            PrayerLibrarySearchField(placeholder: "Αναζήτηση ακολουθίας", text: $query)
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                NavigationLink { LiturgicalServicesLibraryView() } label: {
                    libraryRow("Θείες Λειτουργίες", subtitle: "Χρυσοστόμου · Βασιλείου · Προηγιασμένων", icon: "cross.fill")
                }.buttonStyle(.plain)
                ForEach(serviceCategories) { category in
                    NavigationLink(value: category) {
                        libraryRow(category.titleGreek, subtitle: category.subtitle ?? "", icon: category.id == "megali-evdomada" ? "sun.horizon" : "book.closed")
                    }.buttonStyle(.plain)
                }
            } else {
                let liturgies = [BaseLiturgyKind.chrysostom, .basil, .presanctified]
                    .filter { kind in
                        matchesQuery("Θεία Λειτουργία " + kind.libraryTitle)
                            || matchesQuery(locale.orthodox("Θεία Λειτουργία") + " " + locale.orthodox(kind.libraryTitle))
                    }
                let matches = serviceCategories.flatMap { category in
                    category.prayers(in: locale).filter { $0.matchesMenuSearch(query, locale: locale, category: category) }
                        .map { PrayerRoute(category: category, prayer: $0) }
                }
                let selections = EnglishServiceBook.Selection.Kind.allCases.compactMap { kind -> EnglishServiceBook.Selection? in
                    guard locale.isOrthodoxEnglish, matchesQuery(kind.libraryTitle) || matchesQuery(kind.title) else { return nil }
                    return EnglishServiceBook.selection(from: selectedDate, kind: kind)
                }
                if matches.isEmpty && liturgies.isEmpty && selections.isEmpty {
                    Text("Δεν βρέθηκε ακολουθία.").foregroundStyle(Paper.inkMute).font(.subheadline)
                }
                ForEach(selections) { selection in
                    NavigationLink { DivineLiturgyView(selection: selection) } label: {
                        libraryRow(selection.kind.libraryTitle, subtitle: selection.references, icon: "book.pages")
                    }.buttonStyle(.plain)
                }
                ForEach(liturgies, id: \.self) { kind in
                    let day = locale.isOrthodoxEnglish ? EnglishServiceBook.libraryDate(for: kind, from: selectedDate) : nil
                    NavigationLink { DivineLiturgyView(date: day ?? selectedDate, baseKind: day == nil ? kind : nil) } label: {
                        libraryRow(kind.libraryTitle, subtitle: day?.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale))
                                   ?? (locale.isOrthodoxEnglish ? "Greek text" : "Θεία Λειτουργία · Σταθερό κείμενο"), icon: "cross.fill")
                    }.buttonStyle(.plain)
                }
                ForEach(matches, id: \.prayer.id) { route in
                    NavigationLink(value: route) {
                        libraryRow(route.prayer.titleGreek, subtitle: route.category.titleGreek, icon: "text.book.closed")
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    private func libraryRow(_ title: String, subtitle: String, icon: String) -> some View {
        PrayerLibraryNavigationRow(title: locale.orthodox(title).interfaceGreek, subtitle: locale.orthodox(subtitle).interfaceGreek, icon: icon)
    }
    private func sectionTitle(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(locale.orthodox(detail).uppercased()).font(.system(size: 10, weight: .bold)).tracking(1.2).foregroundStyle(Paper.gold)
            Text(locale.orthodox(title)).font(.system(size: 27, weight: .semibold, design: .serif)).foregroundStyle(Paper.ink)
        }
    }
    private func select(_ date: Date) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { selectedDate = date }
    }
    private func shift(_ days: Int) {
        if let date = LiturgicalDate.calendar.date(byAdding: .day, value: days, to: selectedDate) { select(date) }
    }
    private func load() async {
        guard repository == nil else { return }
        do {
            let loaded = try await Task.detached { (try LiturgicalYearSchedule.loadAvailable(), try LiturgicalRepository.load()) }.value
            schedules = loaded.0; repository = loaded.1; loadError = false
        } catch { loadError = true }
    }
}

#if DEBUG
/// Opens the actual longest reader directly for repeatable cold-load/search QA.
/// No alternate layout, fixture content or production navigation is involved.
struct PrayerReaderPerformanceCheck: View {
    @State private var store = PrayerStore()
    @State private var route: PrayerRoute?
    var body: some View {
        NavigationStack {
            Group {
                if let route { PrayerReadingView(route: route, categories: store.categories) }
                else { ProgressView() }
            }
            .task {
                await store.load()
                route = store.categories.flatMap { category in
                    category.prayers.map { PrayerRoute(category: category, prayer: $0) }
                }.max { $0.prayer.body.count < $1.prayer.body.count }
            }
        }
    }
}
#endif
