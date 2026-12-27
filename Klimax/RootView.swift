//
//  RootView.swift
//  Klimax
//
//  The glass tab bar carries only the five top-level sections. Saved items and
//  streaks live inside You (Profile), not in the bar.
//
//  iOS 26: the native Liquid Glass tab bar minimizes into a compact glass
//  capsule when the user scrolls down, and restores on scroll up
//  (`tabBarMinimizeBehavior(.onScrollDown)`). This is the native behaviour —
//  we don't build a custom bar. It only engages when a tab's content actually
//  scrolls (ScrollView/List overlaid by the bar). On iOS < 26 there is no glass
//  bar, so the behaviour is simply skipped and nothing changes.
//

import SwiftUI

enum KlimaxTab: CaseIterable, Hashable {
    case today, athosTV, logos, prayer, profile

    var title: String {
        switch self {
        case .today: "Today"
        case .athosTV: "Athos TV"
        case .logos: "Λόγος"
        case .prayer: "Prayer"
        case .profile: "You"
        }
    }

    var icon: Image {
        switch self {
        case .today: Image(systemName: "sunrise.fill")
        case .athosTV: Image("AthosTVMark")
        case .logos: Image(systemName: "book.closed.fill")
        case .prayer: Image(systemName: "flame.fill")
        case .profile: Image(systemName: "person.fill")
        }
    }

    var label: some View { Label { Text(LocalizedStringKey(title)) } icon: { icon } }
}

private enum CollectionRoute: Hashable { case collection, saintsQuiz }

extension URL {
    var opensSaintsQuiz: Bool {
        scheme == "klimax" && host == "event" && path == "/saints-quiz"
    }
}

/// One explicit Home Screen tap replaces the previous Today destination,
/// including when the same widget is opened twice with different content.
private struct WidgetVisit: Hashable {
    enum Page: Hashable {
        case sundayLiturgy(Date), fasting(Date), feastCalendar(Date)
        case didaches(String?), audioDownloads, dailyStories(Int?), saintSayings(Int?)
        case scripture(ChapterRoute?, verse: Bool)
        case saints(String?), streaks, iconostasis
    }

    let id = UUID()
    let page: Page

    init(page: Page) { self.page = page }

    init?(url: URL, snapshot: @autoclosure () -> KlimaxWidgetSnapshot, now: Date = Date()) {
        guard url.scheme == "klimax", url.host == "widget" else { return nil }
        let parts = url.pathComponents.dropFirst()
        guard let topic = parts.first else { return nil }
        let value = parts.dropFirst().first
        let number = value.flatMap(Int.init)
        let index = number.flatMap { $0 >= 0 ? $0 : nil }
        func date(in days: [Date]) -> Date {
            days.first { Int($0.timeIntervalSince1970) == number } ?? Date()
        }

        switch topic {
        case "sundayLiturgy":
            let services = snapshot().todayCards[topic]?.liturgies ?? []
            page = .sundayLiturgy(date(in: services.map(\.date)))
        case "fasting":
            // Older widgets attached an absolute date even for an ordinary
            // tap. Only an explicit preview made today can override today.
            let offset = parts.dropFirst(2).first.flatMap(Int.init)
            let preview = FastingWidgetSelection(day: number, offset: offset)
            page = .fasting(preview?.date(on: now) ?? now)
        case "feastCalendar":
            let data = snapshot()
            let days = [data.todayCards[topic]].compactMap { $0 } + (data.upcomingFeasts ?? [])
            page = .feastCalendar(date(in: days.compactMap(\.date) + days.flatMap(\.items).compactMap(\.date)))
        case "didaches": page = value == "downloads" ? .audioDownloads : .didaches(value)
        case "audioDownloads", "downloads": page = .audioDownloads
        case "dailyStories": page = .dailyStories(index)
        case "saintSayings": page = .saintSayings(index)
        case "continueReading":
            // Older widget timelines embedded a chapter that may now be stale.
            page = .scripture(nil, verse: false)
        case "verse":
            var chapter: ChapterRoute?
            if let book = value, let raw = parts.dropFirst(2).first, let n = Int(raw), n > 0 {
                chapter = ChapterRoute(bookID: book, chapterNumber: n)
            }
            page = .scripture(chapter, verse: true)
        case "saints": page = .saints(value)
        case "streaks": page = .streaks
        case "iconostasis": page = .iconostasis
        default: return nil
        }
    }
}

struct RootView: View {
    @Environment(ScriptureStore.self) private var scripture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    // Shared with VirtueLessonsView's cards (matchedTransitionSource) and
    // the LessonContent destination below (navigationTransition) so tapping
    // a lesson zooms into it instead of a plain push.
    @Namespace private var widgetZoom
    @Namespace private var lessonZoom
    private let audio = HomilyPlayer.shared
    @State private var hasCurrentAudio = HomilyPlayer.shared.current != nil
    @State private var widgetPlayerVisible = false
    private var showsMiniPlayer: Bool { hasCurrentAudio && !widgetPlayerVisible }
    @State private var presentedHomily: Homily?
    @State private var presentedHomilyContext = ""
    @StateObject private var streakCelebrations = StreakCelebrationCenter.shared
    @StateObject private var notebookNotices = NotebookNoticeCenter.shared
    @State private var selectedTab: KlimaxTab = .today
    @State private var chapterDocks: [KlimaxTab: ScriptureChapterNavigation] = [:]
    @State private var todayPath = NavigationPath()
    @State private var logosPath = NavigationPath()
    @State private var athosPath = NavigationPath()
    @State private var athosMode: AthosMediaMode = .television
    @State private var prayerPath = NavigationPath()
    @State private var widgetVisitID: UUID?
    @State private var startOnPlanner = false
    @State private var profilePath = NavigationPath()
    @State private var showingWelcome = WelcomeProfile.shouldPresent()

    #if DEBUG
    init() {
        // Start in the real Athos navigation stack for first-play regression QA.
        if ProcessInfo.processInfo.arguments.contains("--athos-navigation-check") {
            _selectedTab = State(initialValue: .athosTV)
        }
        if ProcessInfo.processInfo.arguments.contains("--audio-downloads") {
            _athosMode = State(initialValue: .audio)
        }
        if ProcessInfo.processInfo.arguments.contains("--notebook-navigation-check") {
            _selectedTab = State(initialValue: .profile)
        }
        if ProcessInfo.processInfo.arguments.contains("--logos-navigation-check") {
            _selectedTab = State(initialValue: .logos)
        }
        if ProcessInfo.processInfo.arguments.contains("--services-navigation-check") {
            _selectedTab = State(initialValue: .prayer)
        }
    }
    #endif

    var body: some View {
        Group {
            if showingWelcome {
                WelcomeView {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.26)) {
                        showingWelcome = false
                    }
                }
            } else {
                application
            }
        }
        .onOpenURL { url in
            if url.opensSaintsQuiz {
                widgetVisitID = UUID()
                if presentedHomily != nil { audio.fullScreenHomily = nil }
                // On first launch the destination waits behind the welcome screen.
                selectedTab = .profile
                profilePath = NavigationPath([CollectionRoute.collection, .saintsQuiz])
            } else {
                openWidgetURL(url)
            }
        }
        .onReceive(NotificationManager.shared.$destination.compactMap { $0 }) { destination in
            openReminder(destination)
            // @Published sends before assignment. Clear after the publisher has returned.
            Task { @MainActor in NotificationManager.shared.destination = nil }
        }
    }

    // Mount the prayer schedule only once the reader is in the app. A long
    // introduction must neither cover a prayer nor consume its time window.
    private var application: some View {
        base
            #if DEBUG
            .task {
                if ProcessInfo.processInfo.arguments.contains("--collection-navigation-check") {
                    selectedTab = .profile
                    profilePath = NavigationPath([CollectionRoute.collection])
                }
            }
            #endif
            .fullScreenCover(item: $presentedHomily, onDismiss: {
                audio.fullScreenHomily = nil
            }) { ep in
                HomilyPlayerView(episode: ep, context: presentedHomilyContext) { page in
                    // Reveal the destination underneath the player in one dismissal.
                    athosMode = .audio
                    athosPath = NavigationPath([page])
                    selectedTab = .athosTV
                    audio.fullScreenHomily = nil
                }
                    .cardZoom(from: "didaches", in: selectedTab == .today ? widgetZoom : nil)
                    .overlay { streakOverlay }
            }
            .onReceive(audio.$current) { current in
                hasCurrentAudio = current != nil
            }
            .onReceive(audio.$fullScreenHomily) { homily in
                guard let homily else {
                    presentedHomily = nil
                    return
                }
                presentedHomilyContext = audio.contextTitle
                presentedHomily = homily
            }
            .overlay {
                if presentedHomily == nil { streakOverlay }
            }
            .alert(item: $notebookNotices.notice) { notice in
                Alert(
                    title: Text(LocalizedStringKey(notice.title)),
                    message: Text("Μπορείς να τη βρεις στο Σημειωματάριο."),
                    dismissButton: .default(Text("Τέλος"))
                )
            }
            .modifier(PrayerEntryPresentation(
                isBlocked: streakCelebrations.celebration != nil || presentedHomily != nil
                    || (selectedTab == .today && !todayPath.isEmpty) || notebookNotices.notice != nil,
                widgetVisitID: widgetVisitID
            ))
    }

    // The scrim stays edge-to-edge. Fade the composed card and backdrop
    // together, without animating the tab or sheet underneath.
    private var streakOverlay: some View {
        ZStack {
            if let celebration = streakCelebrations.celebration {
                StreakCelebrationView(celebration: celebration) {
                    streakCelebrations.dismiss(celebration.id)
                }
                .compositingGroup()
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: reduceMotion ? 0.12 : 0.18), value: streakCelebrations.celebration?.id)
    }

    // Audio keeps its place across tabs. While it is visible the reader
    // supplies its own chapter controls immediately above the player.
    @ViewBuilder private var bottomAccessory: some View {
        if showsMiniPlayer {
            HomilyMiniBar(appearance: colorScheme)
        } else if let navigation = chapterDocks[selectedTab] {
            ScriptureChapterBar(navigation: navigation)
        }
    }

    @ViewBuilder private var base: some View {
        // Playback must never choose a different TabView branch: doing so
        // destroys every NavigationStack on the first play (and on Stop).
        if #available(iOS 26.1, *) {
            tabView
                .tabBarMinimizeBehavior(.onScrollDown)
                .tabViewBottomAccessory(isEnabled: showsMiniPlayer || chapterDocks[selectedTab] != nil) { bottomAccessory }
                .environment(\.chapterDockAvailable, !showsMiniPlayer)
        } else if #available(iOS 26.0, *) {
            tabView
                .tabBarMinimizeBehavior(.onScrollDown)
                .tabViewBottomAccessory { bottomAccessory }
                .environment(\.chapterDockAvailable, !showsMiniPlayer)
        } else {
            tabView
                .safeAreaInset(edge: .bottom) {
                    if showsMiniPlayer { HomilyMiniBar(appearance: colorScheme, glassWrapped: true) }
                }
        }
    }

    private var tabView: some View {
        TabView(selection: $selectedTab) {
            // 1 · Today — the calm home
            NavigationStack(path: $todayPath) {
                TodayView(showPlanner: startOnPlanner)
                    .id(widgetVisitID)
                    .navigationDestination(for: WidgetVisit.self) { visit in
                        // Readers retain their initial chapter or page in @State.
                        // A second link to that same reader must start afresh.
                        widgetDestination(visit.page).id(visit.id)
                    }
                    .environment(\.todayWidgetZoom, widgetZoom)
                    .navigationDestination(for: AthosAudioPage.self) { AthosAudioPageView(page: $0) }
                    .navigationDestination(for: ChapterRoute.self) { ChapterReadingView(route: $0) }
            }
            .environment(\.chapterDock, $chapterDocks[.today])
            .tabItem { KlimaxTab.today.label }
            .tag(KlimaxTab.today)

            // 2 · Athos TV — bundled catalogue with foreground YouTube playback
            NavigationStack(path: $athosPath) {
                AthosTVView(mediaMode: $athosMode)
                    .navigationDestination(for: AthosAudioPage.self) { AthosAudioPageView(page: $0) }
            }
            .tabItem { KlimaxTab.athosTV.label }
            .tag(KlimaxTab.athosTV)

            // 3 · Λόγος — Scripture, Saints, Gerontikon, and Bible learning
            NavigationStack(path: $logosPath) {
                LogosLibraryView()
                    .navigationDestination(for: ChapterRoute.self) { ChapterReadingView(route: $0).navigationTransition(.automatic) }
                    .navigationDestination(for: Virtue.self) { VirtueLessonsView(virtue: $0, zoom: lessonZoom) }
                    .navigationDestination(for: LessonContent.self) { lesson in
                        LessonPlayerView(lesson: lesson)
                            .navigationTransition(.zoom(sourceID: lesson.id, in: lessonZoom))
                            .toolbar(.hidden, for: .navigationBar)
                    }
                    .navigationDestination(for: Saint.self) { SaintTeachingsView(saint: $0) }
                    .navigationDestination(for: TeachingRoute.self) {
                        LessonView(teaching: $0.teaching, saint: $0.saint)
                    }
            }
            .environment(\.chapterDock, $chapterDocks[.logos])
            .tabItem { KlimaxTab.logos.label }
            .tag(KlimaxTab.logos)

            // 4 · Προσευχή — Prayer
            NavigationStack(path: $prayerPath) {
                PrayerLibraryView()
            }
            .tabItem { KlimaxTab.prayer.label }
            .tag(KlimaxTab.prayer)

            // 5 · You — Profile: saved progress, wallet, and active character
            NavigationStack(path: $profilePath) {
                ProfileView()
                    .navigationDestination(for: CollectionRoute.self) { route in
                        switch route {
                        case .collection: PersonalCollectionView()
                        case .saintsQuiz: SaintCardGallery()
                        }
                    }
                    .navigationDestination(for: ChapterRoute.self) { ChapterReadingView(route: $0) }
            }
            .environment(\.chapterDock, $chapterDocks[.profile])
            .tabItem { KlimaxTab.profile.label }
            .tag(KlimaxTab.profile)
        }
        .tint(Gild.gold)
    }

    private func openReminder(_ destination: NotificationManager.Destination) {
        if presentedHomily != nil { audio.fullScreenHomily = nil }
        widgetVisitID = UUID()
        switch destination {
        case .prayer(let route):
            selectedTab = .prayer
            prayerPath = NavigationPath([route])
        case .goals:
            selectedTab = .today
            startOnPlanner = true
            todayPath = NavigationPath()
        case .feast(let date):
            selectedTab = .today
            startOnPlanner = false
            todayPath = NavigationPath([WidgetVisit(page: .feastCalendar(date))])
        case .fasting(let date):
            selectedTab = .today
            startOnPlanner = false
            todayPath = NavigationPath([WidgetVisit(page: .fasting(date))])
        }
    }

    private func openWidgetURL(_ url: URL) {
        if url.scheme == "klimax", url.host == "widget", url.path == "/planner" {
            showingWelcome = false
            if presentedHomily != nil { audio.fullScreenHomily = nil }
            selectedTab = .today
            startOnPlanner = true
            widgetVisitID = UUID()
            todayPath = NavigationPath()
            return
        }
        guard let visit = WidgetVisit(url: url, snapshot: WidgetSharedStore.load()) else {
            // Existing Live Activities can still link to the original tab.
            if url.absoluteString == "klimax://widget/bibleJourney" { selectedTab = .logos }
            else if url.absoluteString == "klimax://widget/nearby" { selectedTab = .today }
            else { return }
            showingWelcome = false
            widgetVisitID = UUID()
            return
        }
        showingWelcome = false
        if presentedHomily != nil { audio.fullScreenHomily = nil }
        selectedTab = .today
        startOnPlanner = false
        widgetVisitID = visit.id
        todayPath = NavigationPath([visit])
    }

    @ViewBuilder
    private func widgetDestination(_ page: WidgetVisit.Page) -> some View {
        switch page {
        case .sundayLiturgy(let date):
            DatedLiturgyView(date: date)
        case .audioDownloads:
            AthosAudioDownloadsView()
        case .didaches(let id):
            if let id, let episode = widgetEpisode(id: id) {
                HomilyPlayerView(episode: episode.item, context: episode.context) { page in
                    todayPath = NavigationPath([page])
                }
                    .toolbar(.hidden, for: .navigationBar, .tabBar)
                    .onAppear { widgetPlayerVisible = true }
                    .onDisappear { widgetPlayerVisible = false }
            } else {
                DidachesLibraryView()
            }
        case .dailyStories(let index):
            WidgetStoryDestination(index: index ?? WidgetSharedStore.storyIndex)
        case .scripture(let chapter, let verse):
            if scripture.bible == nil && scripture.loadError == nil {
                ProgressView("Φόρτωση…")
            } else if let chapter, scripture.chapter(chapter) != nil {
                ChapterReadingView(route: chapter)
            } else if verse, let reading = scripture.verseOfTheDay() {
                ChapterReadingView(route: ChapterRoute(bookID: reading.book.id, chapterNumber: reading.chapter.number))
            } else if !verse, let route = scripture.continueReading() {
                ChapterReadingView(route: route)
            } else {
                ScriptureLibraryView()
            }
        case .fasting(let date):
            FastingCalendarView(date: date)
        case .feastCalendar(let date):
            WidgetFeastCalendarDestination(date: date)
        case .saintSayings(let index):
            WidgetSayingDestination(selectedIndex: index)
        case .saints(let id):
            if let id {
                WidgetSaintDestination(id: id)
            } else {
                SaintsCatalogView()
            }
        case .streaks:
            StreakDashboardView(store: .shared)
        case .iconostasis:
            ScrollView {
                VirtualIconostasisCard()
                    .padding(.horizontal, KSpace.gutter)
                    .padding(.vertical)
            }
            .background(YouAtmosphere().ignoresSafeArea())
            .navigationTitle("Εικονοστάσι")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func widgetEpisode(id: String) -> (item: Homily, context: String)? {
        if let current = audio.current { return (current, audio.contextTitle) }
        return AthosAudioWidgetBridge.cachedEpisode(id: id)
    }
}

private struct WidgetSaintDestination: View {
    let id: String
    @State private var store = SaintsStore.shared

    var body: some View {
        Group {
            if let saint = store.saint(byId: id) {
                SaintDetailView(saint: saint).navigationBarTitleDisplayMode(.inline)
            } else if store.ranks.isEmpty && store.loadError == nil {
                ProgressView("Φόρτωση…")
            } else {
                SaintsCatalogView()
            }
        }
        .task { await store.load() }
    }
}

private struct WidgetStoryDestination: View {
    @ObservedObject private var store = ShortStoriesStore.shared
    let index: Int
    @State private var stories: [PatericStory] = []
    @State private var requestedStories = false

    var body: some View {
        Group {
            if !stories.isEmpty {
                StoryReaderView(stories: stories, startIndex: index % stories.count)
                    .toolbar(.hidden, for: .navigationBar, .tabBar)
            } else if requestedStories && store.stories.isEmpty {
                ShortStoriesSectionView(topInset: 12).navigationTitle("Γεροντικό")
            } else {
                ProgressView("Φόρτωση…")
            }
        }
        .task {
            await store.load()
            requestedStories = true
        }
        .onChange(of: store.stories.count, initial: true) { _, _ in
            // Show bundled stories immediately, then keep the reader stable
            // if a cache or network refresh arrives while the user is reading.
            if stories.isEmpty { stories = store.daily(count: 3) }
        }
    }
}

private struct WidgetSayingDestination: View {
    let selectedIndex: Int?
    @AppStorage(SaintSayingFavorites.storageKey) private var favoriteData = Data()
    @State private var day = Calendar.current.startOfDay(for: Date())

    var body: some View {
        let catalog = SaintSayingsCatalog.bundled
        let sayings = catalog?.dailySayings(on: day, limit: 3) ?? []
        if let catalog, !sayings.isEmpty {
            let index = (selectedIndex ?? WidgetSharedStore.sayingIndex(on: day, count: sayings.count)) % sayings.count
            SaintSayingReader(catalog: catalog, sayings: sayings, initialID: sayings[index].id,
                              favoriteIDs: Binding(get: { SaintSayingFavorites.decode(favoriteData) },
                                                   set: { favoriteData = SaintSayingFavorites.encode($0) }),
                              fillsPage: true)
                .toolbar(.hidden, for: .navigationBar, .tabBar)
                .preferredColorScheme(.dark)
        } else {
            SaintSayingsView()
        }
    }
}

private struct WidgetFeastCalendarDestination: View {
    let date: Date
    @State private var service = OrthodoxFeastCalendarService()

    var body: some View {
        OrthodoxFeastCalendarView(service: service, initialDate: date)
            .task { await service.loadCalendar() }
    }
}

enum LogosSection: String, CaseIterable, Identifiable {
    case scripture
    case saints
    case sayings
    case gerontikon
    case ladder

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scripture: "Αγία Γραφή"
        case .saints: "Άγιοι"
        case .sayings: "Λόγοι Αγίων"
        case .gerontikon: "Γεροντικόν"
        case .ladder: "Βιβλική Πορεία"
        }
    }

    var icon: String {
        switch self {
        case .scripture: "book.closed.fill"
        case .saints: "person.2.fill"
        case .sayings: "quote.opening"
        case .gerontikon: "text.quote"
        case .ladder: "map.fill"
        }
    }
}

struct LogosLibraryView: View {
    var guide: GuideLibrary? = nil
    @Environment(\.locale) private var locale
    private enum Route: Hashable { case search }

    @Environment(ScriptureStore.self) private var scripture
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var headerRaised = false
    @Namespace private var zoom

    var body: some View {
        ZStack(alignment: .top) {
            AppAtmosphere().ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    if scripture.lastMarkedChapter != nil, let next = scripture.continueReading(),
                       let book = scripture.book(id: next.bookID) {
                        NavigationLink(value: next) {
                            HStack(spacing: 14) {
                                Image(systemName: "bookmark.fill")
                                    .font(.system(size: 21)).foregroundStyle(Gild.accentForeground)
                                    .frame(width: 46, height: 52)
                                    .background(Gild.accentForeground.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("Συνέχισε την ανάγνωση").font(.caption).foregroundStyle(Paper.inkMute)
                                    Text("\(locale.bibleBookName(book)) \(next.chapterNumber)")
                                        .font(.system(.headline, design: .serif)).foregroundStyle(Paper.ink)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "arrow.right").foregroundStyle(Gild.accentForeground)
                            }.padding(18).modifier(YouCardSurface())
                        }.buttonStyle(CalmCardStyle())
                    }

                    sectionLink(.scripture, prominent: true)

                    if typeSize.isAccessibilitySize {
                        sectionLink(.saints)
                        sectionLink(.sayings)
                    } else {
                        HStack(alignment: .top, spacing: 14) {
                            sectionLink(.saints)
                            sectionLink(.sayings)
                        }
                    }
                    VStack(spacing: 12) {
                        sectionLink(.gerontikon, horizontal: true)
                        #if BIBLE_JOURNEY
                        sectionLink(.ladder, horizontal: true)
                        #endif
                    }
                }
                .padding(.horizontal, KSpace.gutter)
                .padding(.top, 74).padding(.bottom, 112)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 20 } action: { _, raised in
                withAnimation(.easeInOut(duration: 0.2)) { headerRaised = raised }
            }
            HStack {
                Text("Λόγος").rootTabTitle()
                    .padding(.leading, 12)
                Spacer()
                NavigationLink(value: Route.search) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Paper.ink).frame(width: 44, height: 44).logosSectionGlass()
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Αναζήτηση στον Λόγο")
                    .accessibilityIdentifier("logos.search")
            }
            .padding(.horizontal, KSpace.gutter).frame(height: 68)
            .background { if headerRaised { Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .top) } }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Route.self) { _ in LogosSearchView() }
        .navigationDestination(for: LogosSection.self) { section in
            LogosSectionDestination(section: section)
                .cardZoom(from: section, in: zoom)
        }
    }

    @ViewBuilder private func sectionLink(_ section: LogosSection, prominent: Bool = false, horizontal: Bool = false) -> some View {
        let tile = LogosLibraryTile(section: section, prominent: prominent, horizontal: horizontal)
        if let guide, let topic = GuideLibrary.topic(for: section) {
            Button { guide.select(topic) } label: { tile }
                .buttonStyle(CalmCardStyle())
                .guideTarget(topic, path: guide.path)
                .id(topic)
        } else {
            NavigationLink(value: section) { tile }
                .buttonStyle(CalmCardStyle())
                .cardZoomSource(section, in: zoom)
        }
    }
}

// Search the same local collections the readers use. Only the stores refresh
// from the network. Search terms stay on the device.
private struct LogosMatches {
    struct Request: Equatable {
        let query: String
        let ranks: Int
        let stories: Int
        let refreshing: Bool
    }

    var request: Request?
    var saints: [SaintSearchResult] = []
    var sayings: [SaintSaying] = []
    var stories: [PatericStory] = []

    var isEmpty: Bool { saints.isEmpty && sayings.isEmpty && stories.isEmpty }

    static func find(_ request: Request, ranks: [SaintRank], stories: [PatericStory],
                     catalog: SaintSayingsCatalog?) async -> Self {
        let words = saintSearchKey(request.query).split(separator: " ")
        guard !words.isEmpty else { return Self(request: request) }
        func matches(_ fields: String?...) -> Bool {
            guard !Task.isCancelled else { return false }
            let key = saintSearchKey(fields.compactMap { $0 }.joined(separator: " "))
            return words.allSatisfy { key.contains($0) }
        }
        var result = Self(request: request)
        result.saints = SaintSearchResult.find(request.query, in: ranks)
        if let catalog {
            result.sayings = catalog.sayings.filter {
                matches(catalog.saint(for: $0).name, catalog.category(for: $0).title, $0.text)
            }
        }
        result.stories = stories.filter { matches($0.theme, $0.father, $0.reference, $0.text, $0.meaning) }
        return result
    }
}

private struct LogosSearchView: View {
    @Environment(\.locale) private var locale
    @Environment(ScriptureStore.self) private var scripture
    @State private var saints = SaintsStore.shared
    @ObservedObject private var stories = ShortStoriesStore.shared
    @AppStorage(SaintSayingFavorites.storageKey) private var favoriteData = Data()
    @State private var query = ""
    @State private var matches = LogosMatches()
    @State private var bible = ScriptureSearch()
    @State private var expanded: Set<String> = []
    @FocusState private var focused: Bool

    private var sections: [LogosSection] {
        #if BIBLE_JOURNEY
        let available = LogosSection.allCases
        #else
        let available = LogosSection.allCases.filter { $0 != .ladder }
        #endif
        let key = saintSearchKey(query)
        return available.filter { key.isEmpty || saintSearchKey($0.title).contains(key) || saintSearchKey(locale.orthodox($0.title)).contains(key) }
    }

    var body: some View {
        let request = LogosMatches.Request(query: query, ranks: saints.ranks.count, stories: stories.stories.count,
                                           refreshing: saints.isLoading || stories.isLoading)
        List {
            if !sections.isEmpty {
                Section("Ενότητες") {
                    ForEach(sections) { section in
                        NavigationLink { LogosSectionDestination(section: section) } label: {
                            Label(locale.orthodox(section.title), systemImage: section.icon)
                        }
                    }
                }
            }
            if !saintSearchKey(query).isEmpty {
                results("Βιβλία", bible.books) { book in
                    NavigationLink { BookChaptersView(book: book) } label: {
                        Text(locale.bibleBookName(book))
                    }
                }
                if matches.request?.query == query { collectionResults }
                results("Χωρία", bible.verses) { hit in
                    NavigationLink { ChapterReadingView(route: hit.route, initialVerse: hit.verse) } label: {
                        row(hit.reference(bookName: locale.orthodox(hit.bookTitle)).interfaceGreek, subtitle: hit.text)
                    }
                }
                if bible.isLoading || matches.request != request {
                    ProgressView("Αναζήτηση…").listRowBackground(Color.clear)
                } else if sections.isEmpty && matches.isEmpty && bible.verses.isEmpty && bible.books.isEmpty {
                    ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollContentBackground(.hidden)
        .background(AppAtmosphere().ignoresSafeArea())
        .navigationTitle("Αναζήτηση στον Λόγο")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Βιβλίο, άγιος ή φράση")
        .searchFocused($focused)
        .onAppear { if query.isEmpty { focused = true } }
        .onChange(of: query) { expanded.removeAll() }
        .task { await saints.load() }
        .task { await stories.load() }
        .task(id: ScriptureSearch.Request(query: query, edition: scripture.bible?.version)) {
            await bible.update(query, in: scripture.bible)
        }
        .task(id: request) {
            guard matches.request != request else { return }
            try? await Task.sleep(for: .milliseconds(160))
            guard !Task.isCancelled else { return }
            let found = await LogosMatches.find(request, ranks: saints.ranks, stories: stories.stories,
                                                catalog: SaintSayingsCatalog.bundled)
            guard !Task.isCancelled else { return }
            matches = found
        }
    }

    @ViewBuilder private var collectionResults: some View {
        results(LogosSection.saints.title, matches.saints) { hit in
            NavigationLink { SaintDetailView(saint: hit.saint) } label: {
                row(locale.saintName(hit.saint).interfaceGreek, subtitle: [locale.saintRank(hit.rank), hit.saint.feast.map { locale.saintFeast($0) }]
                    .compactMap { $0 }.joined(separator: " · ").interfaceGreek)
            }
        }
        if let catalog = SaintSayingsCatalog.bundled {
            results(LogosSection.sayings.title, matches.sayings) { saying in
                NavigationLink {
                    SaintSayingReader(catalog: catalog, sayings: matches.sayings, initialID: saying.id,
                                      favoriteIDs: Binding(get: { SaintSayingFavorites.decode(favoriteData) },
                                                           set: { favoriteData = SaintSayingFavorites.encode($0) }),
                                      fillsPage: true)
                        .toolbar(.hidden, for: .navigationBar, .tabBar)
                        .preferredColorScheme(.dark)
                } label: {
                    row(catalog.saint(for: saying).name, subtitle: saying.text)
                }
            }
        }
        results(LogosSection.gerontikon.title, matches.stories) { story in
            NavigationLink {
                StoryReaderView(stories: matches.stories, startIndex: matches.stories.firstIndex(of: story) ?? 0)
                    .toolbar(.hidden, for: .navigationBar, .tabBar)
            } label: {
                row((story.theme ?? story.father ?? LogosSection.gerontikon.title).interfaceGreek, subtitle: story.text)
            }
        }
    }

    @ViewBuilder private func results<Item: Identifiable, Row: View>(
        _ title: String, _ items: [Item], @ViewBuilder row: @escaping (Item) -> Row
    ) -> some View {
        if !items.isEmpty {
            Section(locale.orthodox(title)) {
                ForEach(items.prefix(expanded.contains(title) ? items.count : 3), content: row)
                if items.count > 3 && !expanded.contains(title) {
                    Button("Περισσότερα") { expanded.insert(title) }
                }
            }
        }
    }

    private func row(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.headline).foregroundStyle(Paper.ink)
            Text(subtitle).font(.subheadline).foregroundStyle(Paper.inkMute).lineLimit(3)
        }.padding(.vertical, 4)
    }
}

struct LogosLibraryTile: View {
    @Environment(\.locale) private var locale
    let section: LogosSection
    var prominent = false
    var horizontal = false

    private var object: LogosObjectKind {
        switch section {
        case .scripture: .scripture
        case .saints: .iconPanel
        case .sayings: .quotation
        case .gerontikon: .manuscript
        case .ladder: .journey
        }
    }

    private var detail: String {
        switch section {
        case .scripture: "Παλαιά και Καινή Διαθήκη"
        case .saints: "Βίοι και εορτές"
        case .sayings: "Λόγια που μένουν"
        case .gerontikon: "Η σοφία των Πατέρων, μέσα από τις ιστορίες τους."
        case .ladder: "Από τη Γένεση στο Ευαγγέλιο, βήμα προς βήμα."
        }
    }

    var body: some View {
        if section == .ladder {
            BiblicalJourneyLibraryTile()
        } else {
            standardTile
        }
    }

    private var standardTile: some View {
        Group {
            if section == .scripture {
                VStack(spacing: 14) {
                    LogosOrthodoxCross()
                        .stroke(LogosObjectKind.foil, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 42, height: 58).padding(.top, 4)
                        .accessibilityHidden(true)
                    LibraryCardTitle(title: locale.orthodox(section.title), alignment: .center)
                        .font(.system(size: 32, weight: .semibold, design: .serif))
                        .foregroundStyle(object.ink)
                    Text(locale.orthodox(detail)).font(.subheadline).foregroundStyle(object.secondaryInk)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 176)
                .padding(.vertical, 24).padding(.leading, 30).padding(.trailing, 24)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    emblem
                    Spacer(minLength: horizontal ? 2 : 12)
                    VStack(alignment: .leading, spacing: 7) {
                        LibraryCardTitle(title: locale.orthodox(section.title))
                            .font(.system(size: 23, weight: .semibold, design: .serif))
                            .foregroundStyle(object.ink).fixedSize(horizontal: false, vertical: true)
                        Text(locale.orthodox(detail)).font(.caption).foregroundStyle(object.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: horizontal ? 106 : 160, alignment: .leading)
                .padding(20)
            }
        }
        .modifier(LogosObjectSurface(kind: object))
        .overlay(alignment: .topTrailing) {
            Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(object.accent.opacity(0.7)).padding(19)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        .contentShape(RoundedRectangle(cornerRadius: object.radius))
    }

    @ViewBuilder private var emblem: some View {
        switch section {
        case .saints:
            PreparedCardArtwork("saint-nikolaos") { image in image.resizable().scaledToFill() }
                .frame(width: 46, height: 61)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 23, bottomLeadingRadius: 4,
                    bottomTrailingRadius: 4, topTrailingRadius: 23))
                .accessibilityHidden(true)
        case .sayings:
            Text("“").font(.system(size: 62, weight: .regular, design: .serif))
                .foregroundStyle(Gild.accentForeground.opacity(0.7)).frame(height: 61, alignment: .top)
                .accessibilityHidden(true)
        case .gerontikon:
            Text("ΑΠΟ ΤΟΥΣ ΠΑΤΕΡΕΣ").font(.system(size: 9, weight: .semibold)).tracking(2)
                .foregroundStyle(LogosReadingPalette.stories)
        case .ladder:
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.system(size: 25, weight: .light)).foregroundStyle(LogosReadingPalette.journey)
                .accessibilityHidden(true)
        case .scripture: EmptyView()
        }
    }
}

private struct BiblicalJourneyLibraryTile: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ΒΗΜΑ ΠΡΟΣ ΒΗΜΑ")
                .font(.system(size: 9, weight: .semibold)).tracking(1.7)
                .foregroundStyle(LogosReadingPalette.stories)
            Spacer(minLength: 10)
            Text("Βιβλική Πορεία")
                .font(.system(size: 25, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
            Text("Από τη Γένεση στο Ευαγγέλιο.")
                .font(.caption).foregroundStyle(Paper.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
        .padding(.leading, 22).padding(.trailing, 80).padding(.vertical, 22)
        .modifier(LibraryArtworkSurface(asset: "LogosJourneyMap", dimInDark: true))
        .overlay(alignment: .topTrailing) {
            Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Gild.accentForeground.opacity(0.7)).padding(19)
                .accessibilityHidden(true).allowsHitTesting(false)
        }
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

struct LogosSectionDestination: View {
    @Environment(\.locale) private var locale
    let section: LogosSection
    @ObservedObject private var reader = ReaderPresenter.shared

    var body: some View {
        ZStack {
            AppAtmosphere().ignoresSafeArea()
            Group {
                switch section {
                case .scripture: ScriptureLibraryView(topInset: 16, showsHeading: false)
                case .saints: SaintsCatalogView(topInset: 14)
                case .sayings: SaintSayingsView(topInset: 14)
                case .gerontikon: ShortStoriesSectionView(topInset: 14)
                case .ladder: LadderView(topInset: 0, showsNavigationBar: true)
                }
            }
            StoryReaderView(stories: reader.stories, startIndex: reader.startIndex, isOpen: reader.isOpen) {
                reader.close()
            }
            .allowsHitTesting(reader.isOpen)
        }
        .navigationTitle(locale.orthodox(section.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(reader.isOpen ? .hidden : .visible, for: .navigationBar)
        .toolbar(reader.isOpen ? .hidden : .automatic, for: .tabBar)
    }
}

private struct LogosBlockRiseModifier: ViewModifier {
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSettled = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || isSettled ? 1 : 0)
            .offset(y: reduceMotion || isSettled ? 0 : 24)
            .onAppear {
                guard !isSettled else { return }
                if reduceMotion { isSettled = true; return }
                withAnimation(
                    .easeOut(duration: 0.30)
                        .delay(Double(min(order, 8)) * 0.055)
                ) {
                    isSettled = true
                }
            }
    }
}

extension View {
    func logosBlockRise(_ order: Int) -> some View {
        modifier(LogosBlockRiseModifier(order: order))
    }

    @ViewBuilder
    func logosSectionGlass() -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        if #available(iOS 26.0, *) {
            self.glassEffect(
                .regular,
                in: shape
            )
        } else {
            self
                .background(.thinMaterial, in: shape)
                .overlay(
                    shape.stroke(
                        Color.adaptive(.white.opacity(0.52), Color.white.opacity(0.10)),
                        lineWidth: 0.5
                    )
                    .allowsHitTesting(false)
                )
        }
    }
}
