//
//  AthosTVView.swift
//  Klimax
//
//  Athos TV reads its complete catalogue from athos_tv_page.json.
//  YouTubePlayerKit is used only while a video is visible in the foreground.
//
//  Δομικοὶ κανόνες αὐτῆς τῆς ὀθόνης:
//  1. Καμία σελίδα δὲν χρησιμοποιεῖ GeometryReader ὡς ρίζα καὶ καμία δὲν
//     κλειδώνει ὕψος. Ἔτσι τὸ περιεχόμενο φτάνει πάντα ὣς τὸ κάτω ἄκρο.
//  2. Τὰ πλωτὰ κουμπιὰ εἶναι παιδιὰ τοῦ ριζικοῦ ZStack, ποτὲ μέσα σὲ
//     κομμένη περιοχή, ὥστε τὸ ἄγγιγμα νὰ φτάνει πάντα.
//  3. Ὅπου χρειάζεται γυαλί, χρησιμοποιεῖται τὸ native liquid glass τοῦ
//     iOS 26 χωρὶς ἀδιαφανὲς χρῶμα ἀπὸ κάτω.
//

import Foundation
import Network

import Observation
import SwiftUI
import UIKit
import YouTubePlayerKit

struct AthosTVPage: Decodable, Sendable {
    let rows: [AthosTVRow]
    let reels: [String]
    let videos: [String: AthosTVVideo]

    func videos(in row: AthosTVRow) -> [AthosTVVideo] {
        row.videoIds.compactMap { videos[$0] }
    }
}

struct AthosTVRow: Decodable, Identifiable, Sendable {
    let title: String
    let videoIds: [String]

    var id: String { title }
}

struct AthosTVVideo: Decodable, Identifiable, Sendable {
    let videoId: String
    let title: String
    let description: String
    let publishedAt: String
    let durationSeconds: Int
    let type: String
    let series: String?
    let playlists: [String]?
    let thumbnail: String
    let watchUrl: String
    let speakers: [String]?

    var id: String { videoId }

    var speakerNames: [String] {
        speakers ?? []
    }

    var durationText: String {
        let hours = durationSeconds / 3600
        let minutes = (durationSeconds % 3600) / 60
        let seconds = durationSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    var publishedYear: String {
        String(publishedAt.prefix(4))
    }

    var editorialDescription: String? {
        let markers = [
            "Κάντε εγγραφή",
            "Ακολουθήστε το κανάλι",
            "Τηλέφωνο επικοινωνίας",
            "http://",
            "https://"
        ]

        let firstMarker = markers.compactMap {
            description.range(of: $0, options: .caseInsensitive)?.lowerBound
        }.min()
        let meaningfulText = firstMarker.map { String(description[..<$0]) } ?? description
        let cleaned = meaningfulText
            .replacingOccurrences(of: "\n", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")

        return cleaned.count >= 24 ? cleaned : nil
    }
}

enum AthosTVCatalogue {
    static let bundledPage: AthosTVPage? = {
        guard let url = Bundle.main.url(forResource: "athos_tv_page", withExtension: "json"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            return nil
        }
        return try? JSONDecoder().decode(AthosTVPage.self, from: data)
    }()

    static let videos: [AthosTVVideo] =
        presentation.videos

    static let presentation = AthosTVPresentation(
        page: bundledPage ?? AthosTVPage(rows: [], reels: [], videos: [:])
    )
}

private final class AthosTVSessionSelection {
    static let shared = AthosTVSessionSelection()

    private var featuredVideoIDs: [String]?

    private init() {}

    func featuredVideos(in page: AthosTVPage, presentation: AthosTVPresentation, limit: Int = 9) -> [AthosTVVideo] {
        if let featuredVideoIDs {
            let videos = featuredVideoIDs.filter { presentation.videoIDs.contains($0) }.compactMap { page.videos[$0] }
            if !videos.isEmpty {
                return videos
            }
        }

        var selectedIDs: [String] = []
        var seen = Set<String>()

        for collection in presentation.collections.shuffled() {
            let candidates = collection.videos.filter { $0.type != "reel" }.map(\.videoId).shuffled()
            guard let videoID = candidates.first(where: { seen.insert($0).inserted }) else {
                continue
            }
            selectedIDs.append(videoID)
            if selectedIDs.count == limit {
                break
            }
        }

        if selectedIDs.count < limit {
            let remaining = presentation.videos
                .filter { $0.type != "reel" && !seen.contains($0.videoId) }
                .shuffled()

            for video in remaining {
                guard seen.insert(video.videoId).inserted else { continue }
                selectedIDs.append(video.videoId)
                if selectedIDs.count == limit {
                    break
                }
            }
        }

        featuredVideoIDs = selectedIDs
        return selectedIDs.compactMap { page.videos[$0] }
    }


}

private final class AthosTVFavoritesStore: ObservableObject {
    static let shared = AthosTVFavoritesStore()

    @Published private(set) var videoIDs: [String]

    private let storageKey = "athosTV.favoriteVideoIDs"

    private init() {
        videoIDs = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
    }

    func contains(_ video: AthosTVVideo) -> Bool {
        videoIDs.contains(video.videoId)
    }

    func toggle(_ video: AthosTVVideo) {
        if let index = videoIDs.firstIndex(of: video.videoId) {
            videoIDs.remove(at: index)
        } else {
            videoIDs.insert(video.videoId, at: 0)
        }
        UserDefaults.standard.set(videoIDs, forKey: storageKey)
    }

    func videos(in page: AthosTVPage, presentation: AthosTVPresentation) -> [AthosTVVideo] {
        videoIDs.filter { presentation.videoIDs.contains($0) }.compactMap { page.videos[$0] }
    }
}

@MainActor
@Observable
private final class AthosTVStore {
    private(set) var page: AthosTVPage?
    private(set) var presentation = AthosTVPresentation(page: AthosTVPage(rows: [], reels: [], videos: [:]))
    private(set) var featuredVideos: [AthosTVVideo] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    func load() async {
        guard page == nil, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let catalogue = await Task.detached(priority: .userInitiated) {
            (AthosTVCatalogue.bundledPage, AthosTVCatalogue.presentation)
        }.value
        if let bundledPage = catalogue.0 {
            presentation = catalogue.1
            page = bundledPage
            featuredVideos = AthosTVSessionSelection.shared.featuredVideos(in: bundledPage, presentation: presentation)
            errorMessage = nil
            return
        }

        guard let url = Bundle.main.url(forResource: "athos_tv_page", withExtension: "json") else {
            errorMessage = "Δεν βρέθηκε ο κατάλογος του Athos TV."
            return
        }

        do {
            let decodedPage = try await Task.detached(priority: .userInitiated) {
                let data = try Data(contentsOf: url, options: .mappedIfSafe)
                return try JSONDecoder().decode(AthosTVPage.self, from: data)
            }.value
            page = decodedPage
            presentation = AthosTVPresentation(page: decodedPage)
            featuredVideos = AthosTVSessionSelection.shared.featuredVideos(in: decodedPage, presentation: presentation)
            errorMessage = nil
        } catch {
            errorMessage = "Δεν φορτώθηκε ο κατάλογος του Athos TV."
        }
    }
}

// MARK: - Κατάλογος

/// Gate the player and its network thumbnails, including videos opened from a speaker.
struct AthosVideoAccess: View {
    static let key = "athos.youtube.accepted.v1"
    let cancel: () -> Void
    @AppStorage(Self.key) private var allowed: Bool?
    @State private var showPolicy = false
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
                .overlay(Color.black.opacity(0.18))
                .ignoresSafeArea()
                .accessibilityHidden(true)
            ViewThatFits(in: .vertical) {
                content.fixedSize(horizontal: false, vertical: true)
                ScrollView { content }
            }
            .frame(maxWidth: 420)
            .background(Paper.card)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: .black.opacity(0.16), radius: 24, y: 10)
            .padding(20)
        }
        .foregroundStyle(Paper.ink).tint(Gild.accentForeground)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, decline)
        .onAppear { titleFocused = true }
        .sheet(isPresented: $showPolicy) {
            NavigationStack {
                OrthodoxInfoView(page: .privacy)
                    .toolbar { ToolbarItem(placement: .confirmationAction) {
                        Button("Τέλος") { showPolicy = false }
                    } }
            }
        }
    }

    private var content: some View {
        VStack(spacing: 14) {
            Image("AthosTVMark").renderingMode(.template).resizable().scaledToFit()
                .frame(width: 58, height: 36)
                .foregroundStyle(Gild.accentForeground).accessibilityHidden(true)
            Text("Βίντεο στο Athos TV")
                .font(.system(.title2, design: .serif, weight: .bold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("athos.youtube.title")
                .accessibilityFocused($titleFocused)
            Text("Το YouTube παρέχει τις εικόνες και τα βίντεο. Λαμβάνει τη διεύθυνση IP, στοιχεία της συσκευής και πληροφορίες αναπαραγωγής. Μπορεί να χρησιμοποιεί cookies και να προβάλλει διαφημίσεις.")
                .font(.subheadline).foregroundStyle(Paper.inkSoft)
            Button("Πολιτική απορρήτου του Orthodox+") { showPolicy = true }
                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
            Text("Με τη συνέχεια αποδέχεσαι την πολιτική μας και τους [όρους του YouTube](https://www.youtube.com/t/terms). Δες και την [πολιτική της Google](https://policies.google.com/privacy).")
                .font(.footnote).foregroundStyle(Paper.inkSoft)
            VStack(spacing: 4) {
                Button { allowed = true } label: {
                    Text("Συμφωνώ και συνεχίζω").font(.headline)
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(.white).background(Color(red: 0.27, green: 0.01, blue: 0.08), in: Capsule())
                }
                .buttonStyle(.plain).accessibilityIdentifier("athos.youtube.accept")
                Button("Όχι τώρα", action: decline)
                    .font(.body.weight(.medium)).frame(minHeight: 44)
                    .accessibilityIdentifier("athos.youtube.cancel")
            }
        }
        .multilineTextAlignment(.center).lineSpacing(3)
        .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 12)
    }

    private func decline() {
        allowed = false
        cancel()
    }
}

/// The catalogue is bundled, so loading it successfully says nothing about
/// connectivity. Use one system path observer without making a test request.
@MainActor
final class AthosConnection: ObservableObject {
    static let shared = AthosConnection()
    @Published private(set) var isOffline = false
    private let monitor = NWPathMonitor()

    private init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--athos-offline") {
            isOffline = true
            return
        }
        #endif
        monitor.pathUpdateHandler = { [weak self] path in
            let offline = path.status == .unsatisfied
            Task { @MainActor [weak self] in
                guard let self, self.isOffline != offline else { return }
                self.isOffline = offline
            }
        }
        monitor.start(queue: DispatchQueue(label: "Klimax.Athos.connection"))
    }
}

private struct AthosOfflineView: View {
    let mode: AthosMediaMode
    let openDownloads: () -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 23, weight: .medium))
                        .foregroundStyle(Gild.accentForeground)
                        .frame(width: 50, height: 50)
                        .background(Gild.accentForeground.opacity(0.08), in: Circle())
                        .accessibilityHidden(true)
                    Text("Εκτός σύνδεσης")
                        .font(.title2.bold())
                        .accessibilityIdentifier("athos.offline")
                    Text(LocalizedStringKey(mode == .television
                         ? "Για να δεις βίντεο χρειάζεσαι σύνδεση στο διαδίκτυο. Μπορείς να ακούσεις τις ομιλίες που έχεις κατεβάσει."
                         : "Μπορείς να ακούσεις τις ομιλίες που έχεις κατεβάσει. Ο κατάλογος θα επιστρέψει μόλις συνδεθείς."))
                        .font(.subheadline).foregroundStyle(Paper.inkSoft).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                    if mode == .television {
                        Button(action: openDownloads) {
                            Label("Λήψεις στο Athos Audio", systemImage: "arrow.down.circle")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 18).frame(minHeight: 46)
                                .background(Gild.accentForeground, in: Capsule())
                                .foregroundStyle(Paper.card)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("athos.offline.downloads")
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
                .background(Paper.card, in: RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Paper.hairline))
                .padding(.horizontal, 20)
                if mode == .audio { AthosDownloadsShelf() }
            }
            .padding(.top, 84).padding(.bottom, 110)
        }
        .scrollIndicators(.hidden)
    }
}

struct AthosTVView: View {
    @Environment(\.guidedAudio) private var tour
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Missing means no decision yet. A decline or a withdrawal leaves local
    // browsing available and defers the next prompt until an explicit Play.
    @AppStorage(AthosVideoAccess.key) private var videoConsent: Bool?
    @State private var store = AthosTVStore()
    @ObservedObject private var homilyStore = HomilyStore.shared
    @ObservedObject private var connection = AthosConnection.shared
    @ObservedObject private var audioFavorites = AthosAudioFavoritesStore.shared
    @ObservedObject private var downloads = HomilyDownloads.shared
    @StateObject private var favorites = AthosTVFavoritesStore.shared
    @State private var audioSection = "Ανακάλυψε"
    @Binding var mediaMode: AthosMediaMode
    @State private var selectedVideo: AthosTVVideo?
    @State private var isSearching = false
    @State private var searchQuery = ""
    @Namespace private var seriesZoom
    @State private var seriesSourceID = ""
    @State private var seriesPresentation: AthosTVCollection?
    @State private var selectedSpeaker: AthosAudioSpeaker?
    @State private var isShowingEntryIntro = true
    @State private var browseSection = "Ανακάλυψε"

    init(mediaMode: Binding<AthosMediaMode>) {
        _mediaMode = mediaMode
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--audio-downloads") {
            _audioSection = State(initialValue: "Λήψεις")
        }
        #endif
    }

    private var televisionSpeakers: [AthosAudioSpeaker] {
        homilyStore.audioIndex.speakers.filter { !$0.videos.isEmpty }
    }

    private var audioSections: [String] {
        ["Ανακάλυψε", "Θέματα", "Ομιλητές", "Αγαπημένα", "Λήψεις"]
    }

    private var showingIntro: Bool { tour == nil && mediaMode == .television && isShowingEntryIntro }
    private var needsVideoConsent: Bool {
        tour == nil && mediaMode == .television && !isShowingEntryIntro && !connection.isOffline && store.page != nil && videoConsent == nil
    }

    var body: some View {
        ZStack {
            Group {
                if tour != nil && mediaMode == .audio {
                    AthosAudioView(browseSection: $audioSection)
                } else if connection.isOffline {
                    AthosOfflineView(mode: mediaMode) { mediaMode = .audio }
                } else if mediaMode == .television {
                    Group {
                        if let page = store.page {
                            catalogue(page)
                        } else if store.isLoading {
                            ProgressView()
                                .tint(AthosPalette.gold)
                        } else if let errorMessage = store.errorMessage {
                            ContentUnavailableView(
                                "Athos TV",
                                systemImage: "play.tv",
                                description: Text(LocalizedStringKey(errorMessage))
                            )
                            .foregroundStyle(AthosPalette.ink)
                        }
                    }
                    .transition(.identity)

                } else {
                    AthosAudioView(browseSection: $audioSection)
                        .transition(.identity)
                }
            }
            .opacity(isSearching ? 0 : 1)
            .allowsHitTesting(tour == nil || mediaMode == .audio)
            .allowsHitTesting(!isSearching)
            .accessibilityHidden(isSearching)

            if isSearching {
                searchResults.padding(.top, 64)
                    .background(AthosPodcastStyle.background)
                    .transition(.opacity)
            }

            VStack(spacing: 0) {
                AthosNavigationHeader(mode: $mediaMode, isSearching: $isSearching, query: $searchQuery,
                                      showsSearch: !connection.isOffline || mediaMode == .audio)
                if !isSearching && (!connection.isOffline || tour != nil && mediaMode == .audio) {
                    if mediaMode == .audio {
                        AthosBrowseChips(options: audioSections, selection: $audioSection, compact: true)
                    } else {
                        AthosBrowseChips(options: ["Ανακάλυψε", "Σειρές", "Ομιλητές", "Αγαπημένα"], selection: $browseSection, compact: true)
                    }
                }
            }
            .background { Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .top) }
            .frame(maxHeight: .infinity, alignment: .top)
            .zIndex(3)
        }
        .allowsHitTesting(!showingIntro && !needsVideoConsent)
        .accessibilityHidden(showingIntro || needsVideoConsent)
        .background { AthosPodcastStyle.background.ignoresSafeArea() }
        .overlay {
            if showingIntro {
                AthosTVPlaybackIntro {
                    isShowingEntryIntro = false
                }
            }
        }
        .overlay {
            ZStack {
                if needsVideoConsent {
                    AthosVideoAccess { mediaMode = .audio }
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: needsVideoConsent)
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(needsVideoConsent ? .hidden : .automatic, for: .tabBar)
        .fullScreenCover(item: $selectedVideo) { video in
            AthosTVPlayerScreen(video: video)
        }
        .navigationDestination(item: $seriesPresentation) { presentation in
            AthosSeriesDetailView(collection: presentation)
                .cardZoom(from: seriesSourceID, in: seriesZoom)
        }
        .navigationDestination(item: $selectedSpeaker) { speaker in
            AthosAudioSpeakerProfileView(speaker: speaker, preferredMode: .television)
        }
        .onChange(of: connection.isOffline) { _, _ in
            isSearching = false
            searchQuery = ""
        }
        .task {
            await store.load()
            await homilyStore.loadLocalIfNeeded()
        }
    }

    private func catalogue(_ page: AthosTVPage) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if browseSection == "Ανακάλυψε" {
                    AthosTVHomeHero(collections: store.presentation.collections, zoom: seriesZoom,
                        onSelect: { openSeries($0, source: "hero-" + $0.id) }, onPlay: { selectedVideo = $0 })

                    AthosContinueWatchingShelf(videos: store.presentation.videos,
                        refreshToken: selectedVideo?.videoId, onPlay: { selectedVideo = $0 })

                    AthosSeriesShelf(collections: store.presentation.collections, zoom: seriesZoom,
                        onShowAll: { browseSection = "Σειρές" },
                        onSelect: { openSeries($0, source: "shelf-" + $0.id) })

                    AthosCatalogueBanner(mode: .television)

                    if !store.featuredVideos.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            AthosSectionHeading(title: "Για μια στιγμή ησυχίας").padding(.horizontal, 20)
                            AthosFeaturedCarousel(videos: store.featuredVideos,
                                isFavorite: favorites.contains,
                                onSelect: { selectedVideo = $0 }, onToggleFavorite: favorites.toggle)
                        }
                    }
                    if !televisionSpeakers.isEmpty {
                        AthosAudioSpeakersSection(speakers: televisionSpeakers,
                            onSelect: { selectedSpeaker = $0 }, onShowAll: { browseSection = "Ομιλητές" })
                    }
                } else if browseSection == "Σειρές" {
                    AthosSeriesLibrary(collections: store.presentation.collections, zoom: seriesZoom) {
                        openSeries($0, source: "library-" + $0.id)
                    }
                } else if browseSection == "Ομιλητές" {
                    AthosSpeakerGrid(speakers: televisionSpeakers) { selectedSpeaker = $0 }
                } else {
                    let saved = favorites.videos(in: page, presentation: store.presentation)
                    if saved.isEmpty {
                        ContentUnavailableView("Οι δικές σου επιλογές", systemImage: "heart",
                            description: Text("Πάτησε την καρδιά σε ένα επεισόδιο για να το βρίσκεις εδώ."))
                            .padding(.top, 48)
                    } else {
                        AthosSectionHeading(title: "Τα αγαπημένα σου").padding(.horizontal, 20)
                        ForEach(Array(saved.enumerated()), id: \.element.id) { index, video in
                            AthosEpisodeRow(index: index + 1, video: video, isFavorite: true,
                                onFavorite: { favorites.toggle(video) }) { selectedVideo = video }
                        }
                    }
                }
            }
            .padding(.top, 126).padding(.bottom, 110)
        }
        .scrollIndicators(.hidden)
        .id(browseSection)
    }

    @ViewBuilder private var searchResults: some View {
        let section = mediaMode == .television ? browseSection : audioSection
        if !connection.isOffline && section == "Ομιλητές" {
            AthosAudioSpeakerDirectoryView(
                speakers: mediaMode == .television ? televisionSpeakers : homilyStore.audioIndex.audioSpeakers,
                query: searchQuery, mode: mediaMode)
        } else if mediaMode == .television {
            AthosTVSearchView(presentation: store.presentation, query: $searchQuery,
                              favoritesOnly: browseSection == "Αγαπημένα") { video in
                isSearching = false
                searchQuery = ""
                selectedVideo = video
            }
        } else {
            let index = homilyStore.audioIndex
            let savedOnly = connection.isOffline || audioSection == "Λήψεις"
            let favoritesOnly = !savedOnly && audioSection == "Αγαπημένα"
            let episodes = savedOnly ? downloads.downloadedEpisodes(in: index.episodes)
                : favoritesOnly ? audioFavorites.episodes(in: index.episodes) : index.episodes
            let speakers = savedOnly || favoritesOnly ? [] : index.audioSpeakers
            AthosAudioSearchView(episodes: episodes, speakers: speakers, query: $searchQuery, downloadsOnly: savedOnly) { episode in
                isSearching = false
                searchQuery = ""
                HomilyPlayer.shared.present(episode, context: episode.subject)
            }
        }
    }

    private func openSeries(_ collection: AthosTVCollection, source: String) {
        seriesSourceID = source
        seriesPresentation = collection
    }


}

/// Οἱ παλιὲς ὀνομασίες, τώρα δεμένες στὴν κοινὴ παλέτα τοῦ design kit.
private enum AthosTVPalette {
    static let background = AthosPalette.background
    static let elevated = AthosPalette.elevated
    static let line = AthosPalette.hairline
    static let gold = AthosPalette.goldDeep
    static let goldBright = AthosPalette.gold
    static let secondaryText = AthosPalette.secondaryText
}

// MARK: - Ράφια καταλόγου

private extension AthosTVCollection {
    func episodeCountText(in locale: Locale) -> String {
        videos.count == 1 ? locale.orthodox(episodeCountText)
            : String(format: locale.orthodox("%lld επεισόδια"), videos.count)
    }
}

/// Portrait artwork is separate from the square library covers. All eleven
/// supplied posters are available in the carousel, without changing the catalogue.
private struct AthosTVHomeHero: View {
    @Environment(\.locale) private var locale
    let collections: [AthosTVCollection]
    var zoom: Namespace.ID? = nil
    @State private var selection: String?
    let onSelect: (AthosTVCollection) -> Void
    let onPlay: (AthosTVVideo) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = 390

    init(collections: [AthosTVCollection], zoom: Namespace.ID? = nil,
         onSelect: @escaping (AthosTVCollection) -> Void, onPlay: @escaping (AthosTVVideo) -> Void) {
        // Lead with Silouan before the first frame, without reordering the library.
        var posters = collections
        if let index = posters.firstIndex(where: { $0.id == "saint-silouan" }), index > 0 {
            let first = posters.remove(at: index)
            posters.insert(first, at: 0)
        }
        self.collections = posters
        self.zoom = zoom
        self.onSelect = onSelect
        self.onPlay = onPlay
        _selection = State(initialValue: posters.first?.id)
    }

    private var cardWidth: CGFloat { min(320, width * 0.76) }
    private var selected: AthosTVCollection? {
        collections.first { $0.id == selection } ?? collections.first
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ΙΣΤΟΡΙΕΣ ΠΙΣΤΗΣ")
                    .font(.system(size: 10, weight: .bold)).tracking(2)
                    .foregroundStyle(Gild.accentForeground)
                Spacer()
                Text("Βίντεο από το YouTube").font(.caption.weight(.medium))
                    .foregroundStyle(Paper.inkSoft)
            }.padding(.horizontal, 20)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(collections) { collection in
                        Button { onSelect(collection) } label: {
                            AthosTVHeroPoster(collection: collection)
                                .frame(width: cardWidth, height: cardWidth * 1.5)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.16), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                        .cardZoomSource("hero-" + collection.id, in: zoom)
                        .accessibilityLabel("Άνοιγμα σειράς: \(collection.title)")
                        .accessibilityIdentifier("athos.tv.hero.\(collection.id)")
                        .id(collection.id)
                    }
                }.scrollTargetLayout()
            }
            .frame(height: cardWidth * 1.5)
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $selection)
            if let selected {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: locale.isOrthodoxEnglish ? "In this series" : "Στη συλλογή")
                            .font(.system(size: 10, weight: .semibold)).foregroundStyle(Paper.inkMute)
                        Text(selected.episodeCountText(in: locale))
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(Paper.ink)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: selected.videos.count)
                    }
                    Spacer(minLength: 0)
                    if let first = selected.videos.first {
                        Button { onPlay(first) } label: {
                            Label("Αναπαραγωγή", systemImage: "play.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Paper.card)
                                .padding(.horizontal, 20).frame(height: 44)
                                .background(Paper.ink, in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 20)
            }
            HStack(spacing: 5) {
                ForEach(Array(collections.enumerated()), id: \.element.id) { index, collection in
                    Capsule().fill(selected?.id == collection.id ? Paper.ink : Paper.ink.opacity(0.15))
                        .frame(width: selected?.id == collection.id ? 18 : 4, height: 4)
                }
            }
            .frame(maxWidth: .infinity).padding(.top, 2)
            .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: selection)
            .accessibilityHidden(true)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

private struct AthosSeriesShelf: View {
    let collections: [AthosTVCollection]
    var zoom: Namespace.ID? = nil
    let onShowAll: () -> Void
    let onSelect: (AthosTVCollection) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            AthosSectionHeading(title: "Οι σειρές", action: onShowAll).padding(.horizontal, 20)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(collections) { collection in
                        Button { onSelect(collection) } label: {
                            AthosSeriesCard(collection: collection).frame(width: 166)
                        }.buttonStyle(.plain)
                            .cardZoomSource("shelf-" + collection.id, in: zoom)
                    }
                }.padding(.horizontal, 20).scrollTargetLayout()
            }.scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
        }
    }
}

/// The shelf reads progress only when returning from a player. Playback clock
/// updates stay inside each pill instead of rebuilding the complete home.
private struct AthosContinueWatchingShelf: View {
    let videos: [AthosTVVideo]
    let refreshToken: String?
    let onPlay: (AthosTVVideo) -> Void
    @State private var continuing: [AthosTVVideo] = []
    var body: some View {
        Group {
            if !continuing.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    AthosSectionHeading(title: "Συνέχισε από εκεί που έμεινες").padding(.horizontal, 20)
                    ScrollView(.horizontal) {
                        LazyHStack(alignment: .top, spacing: 14) {
                            ForEach(continuing) { video in
                                Button { onPlay(video) } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        AthosRemoteThumbnail(video: video, contentMode: .fill)
                                            .frame(width: 240, height: 135).clipShape(RoundedRectangle(cornerRadius: 16))
                                        Text(video.title).font(.system(size: 14, weight: .semibold))
                                            .lineLimit(2).frame(height: 36, alignment: .topLeading)
                                            .foregroundStyle(Paper.ink)
                                        HStack(spacing: 8) {
                                            AthosPlaybackPill(id: video.videoId, duration: Double(video.durationSeconds))
                                            Text("YouTube").font(.caption).foregroundStyle(Paper.inkSoft)
                                                .lineLimit(1).minimumScaleFactor(0.8)
                                        }
                                    }.frame(width: 240, alignment: .leading).multilineTextAlignment(.leading)
                                }.buttonStyle(.plain)
                            }
                        }.padding(.horizontal, 20)
                    }.scrollIndicators(.hidden)
                }
            }
        }
        .task(id: refreshToken) {
            continuing = Array(videos.filter { MediaProgress.shared.resumeSeconds(for: $0.videoId) > 0 }.prefix(8))
        }
    }
}

/// Keep the approved 2:3 source whole. Neither a square crop nor an aspect-fill
/// crop is needed when the container uses the poster's own aspect ratio.
private struct AthosTVHeroPoster: View {
    let collection: AthosTVCollection
    var body: some View {
        Group {
            if let asset = collection.heroAssetName {
                PreparedCardArtwork(asset) { $0.resizable().interpolation(.high).scaledToFit() }
            } else {
                AthosTVSeriesCover(collection: collection, cornerRadius: 0)
            }
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .accessibilityLabel(collection.title)
    }
}

/// Shared by home and series detail. Controls sit inside the lower poster area,
/// with no extra header or duplicated artwork above the actual poster.
private struct AthosTVPosterStage<Controls: View>: View {
    let collection: AthosTVCollection
    var onOpen: (() -> Void)? = nil
    @ViewBuilder var controls: Controls

    var body: some View {
        Group {
            if let onOpen {
                Button(action: onOpen) { AthosTVHeroPoster(collection: collection) }
                    .buttonStyle(.plain).accessibilityLabel("Άνοιγμα σειράς: \(collection.title)")
            } else {
                AthosTVHeroPoster(collection: collection)
            }
        }
        .overlay(alignment: .bottom) {
            controls
                .padding(.horizontal, 20).padding(.top, 32).padding(.bottom, 24)
                .frame(maxWidth: .infinity)
                .background {
                    LinearGradient(stops: [.init(color: .clear, location: 0),
                        .init(color: .black.opacity(0.45), location: 0.35),
                        .init(color: .black.opacity(0.72), location: 1)],
                        startPoint: .top, endPoint: .bottom)
                }
        }
    }
}

private struct AthosFeaturedCarousel: View {
    let videos: [AthosTVVideo]
    let isFavorite: (AthosTVVideo) -> Bool
    let onSelect: (AthosTVVideo) -> Void
    let onToggleFavorite: (AthosTVVideo) -> Void
    @State private var selectedVideoID: String?

    var body: some View {
        GeometryReader { proxy in
            let cardWidth = min(max(proxy.size.width * 0.86, 240), min(360, proxy.size.width - 40))
            let cardHeight = cardWidth * 9 / 16 + 108
            let sideInset = max((proxy.size.width - cardWidth) / 2, 0)

            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(videos) { video in
                        ZStack(alignment: .topTrailing) {
                            Button {
                                onSelect(video)
                            } label: {
                                AthosFeaturedPoster(
                                    video: video,
                                    cardWidth: cardWidth,
                                    cardHeight: cardHeight
                                )
                            }
                            .buttonStyle(.plain)

                            AthosFavoriteButton(
                                isFavorite: isFavorite(video),
                                action: { onToggleFavorite(video) }
                            )
                            .padding(12)
                        }
                        .frame(width: cardWidth, height: cardHeight)
                        .id(video.videoId)
                        .zIndex(selectedVideoID == video.videoId ? 2 : 1)
                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content
                                .scaleEffect(phase.isIdentity ? 1 : 0.96)
                                .opacity(phase.isIdentity ? 1 : 0.72)
                        }
                    }
                }
                .frame(height: proxy.size.height)
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, sideInset, for: .scrollContent)
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $selectedVideoID, anchor: .center)
            .onAppear {
                guard selectedVideoID == nil else { return }
                let initialIndex = 0
                selectedVideoID = videos[safe: initialIndex]?.videoId
            }

        }
        .frame(maxWidth: .infinity)
        .frame(height: 312)
    }
}

private struct AthosFeaturedPoster: View {
    @Environment(\.locale) private var locale
    let video: AthosTVVideo
    let cardWidth: CGFloat
    let cardHeight: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AthosRemoteThumbnail(video: video, contentMode: .fill)
                .frame(width: cardWidth, height: cardHeight - 108)
                .clipped()
            VStack(alignment: .leading, spacing: 7) {
                Text(video.speakerNames.first ?? locale.orthodox("ATHOS TV"))
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(AthosPalette.gold)
                    .lineLimit(1)
                Text(video.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(AthosPalette.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Label("\(video.durationText) · YouTube", systemImage: "play.fill")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(AthosPalette.secondaryText)
            }
            .padding(.horizontal, 16)
            .frame(height: 108, alignment: .center)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: cardWidth, height: cardHeight)
        .background(AthosPalette.elevated)
        .mediaProgressRow(id: video.videoId, duration: Double(video.durationSeconds))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .stroke(AthosPalette.hairline, lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.08), radius: 12, y: 5)
    }
}

struct AthosFavoriteButton: View {
    let isFavorite: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(isFavorite ? AthosPalette.gold : AthosPalette.ink)
                .frame(width: 38, height: 38)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .athosGlass(in: Circle())
        .accessibilityLabel(
            LocalizedStringKey(isFavorite ? "Αφαίρεση από τα αγαπημένα" : "Προσθήκη στα αγαπημένα")
        )
    }
}

private struct AthosFavoritesShelf: View {
    let videos: [AthosTVVideo]
    let onSelect: (AthosTVVideo) -> Void
    let onToggleFavorite: (AthosTVVideo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            AthosSectionHeading(title: "Αγαπημένα · YouTube")
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(videos) { video in
                        ZStack(alignment: .topTrailing) {
                            Button {
                                onSelect(video)
                            } label: {
                                ZStack(alignment: .bottomLeading) {
                                    AthosRemoteThumbnail(video: video, contentMode: .fill)
                                        .frame(width: 246, height: 138)

                                    LinearGradient(
                                        colors: [.clear, .black.opacity(0.92)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )

                                    Text(video.title)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(AthosPalette.ink)
                                        .lineLimit(3)
                                        .multilineTextAlignment(.leading)
                                        .padding(12)
                                        .padding(.trailing, 34)
                                }
                                .frame(width: 246, height: 138)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(AthosTVPalette.line.opacity(0.48), lineWidth: 0.7)
                                )
                            }
                            .buttonStyle(.plain)

                            AthosFavoriteButton(
                                isFavorite: true,
                                action: { onToggleFavorite(video) }
                            )
                            .padding(8)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }
}

struct AthosSeriesLibrary: View {
    let collections: [AthosTVCollection]
    var zoom: Namespace.ID? = nil
    let onSelect: (AthosTVCollection) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                AthosSectionHeading(title: "Σειρές")
                Spacer()
                Text("\(collections.count)").font(.subheadline.monospacedDigit())
                    .foregroundStyle(AthosPalette.secondaryText)
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 260 : 146,
                                            maximum: 260), spacing: 18, alignment: .top)],
                alignment: .leading, spacing: 24
            ) {
                ForEach(collections) { collection in
                    Button { onSelect(collection) } label: {
                        AthosSeriesCard(collection: collection)
                    }
                    .buttonStyle(.plain)
                    .cardZoomSource("library-" + collection.id, in: zoom)
                    .id(collection.id)
                    .accessibilityIdentifier("athos.series.\(collection.id)")
                }
            }
        }
        .padding(.horizontal, 20)
    }
}

/// Titles are embedded in the approved art: no tint, gradient, crop or text overlay.
struct AthosTVSeriesCover: View {
    let collection: AthosTVCollection
    var cornerRadius: CGFloat = 12

    var body: some View {
        Group {
            if let asset = collection.coverAssetName {
                PreparedCardArtwork(asset) { $0.resizable().interpolation(.high).scaledToFit() }
            } else if let first = collection.videos.first {
                // Kept for future reactivation of the two unmapped, hidden collections.
                AthosRemoteThumbnail(video: first, contentMode: .fit)
                    .aspectRatio(1, contentMode: .fit)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityLabel(collection.title)
    }
}

struct AthosSeriesCard: View {
    @Environment(\.locale) private var locale
    let collection: AthosTVCollection

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            AthosTVSeriesCover(collection: collection)
            HStack(spacing: 6) {
                Text("\(collection.episodeCountText(in: locale)) · YouTube").font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(AthosPalette.secondaryText)
            .padding(.horizontal, 2)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(collection.title), \(collection.episodeCountText(in: locale)) στο YouTube")
        .accessibilityHint("Άνοιγμα σειράς")
    }
}

private struct AthosRemoteThumbnail: View {
    let video: AthosTVVideo
    var contentMode: ContentMode = .fill
    @AppStorage(AthosVideoAccess.key) private var videoAllowed = false

    var body: some View {
        AsyncImage(
            url: videoAllowed ? URL(string: video.thumbnail) : nil,
            transaction: Transaction(animation: nil)
        ) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            case .failure:
                thumbnailPlaceholder
            case .empty:
                ZStack {
                    thumbnailPlaceholder
                    if videoAllowed { ProgressView().tint(AthosPalette.gold) }
                }
            @unknown default:
                thumbnailPlaceholder
            }
        }
        .background(.black)
        .clipped()
    }

    private var thumbnailPlaceholder: some View {
        ZStack {
            AthosPalette.elevated
            // Source captions stay beside the artwork even before permission.
            Image(systemName: videoAllowed ? "play.rectangle.fill" : "lock.fill")
                .font(.system(size: videoAllowed ? 30 : 18))
                .foregroundStyle(AthosTVPalette.gold.opacity(0.72))
                .accessibilityLabel(LocalizedStringKey(videoAllowed ? "Βίντεο από το YouTube" : "Απαιτείται συγκατάθεση για το YouTube"))
        }
    }
}

// MARK: - Σελίδα σειρᾶς

struct AthosSeriesDetailView: View {
    @Environment(\.locale) private var locale
    let collection: AthosTVCollection
    var sourceSpeaker: String? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedVideo: AthosTVVideo?
    @State private var filter: AthosEpisodeFilter = .all
    @State private var reversed = false
    @State private var toolbarOverEpisodes = false
    @State private var toolbarBottomY: CGFloat = 0
    @State private var scrollFrame: CGRect = .zero
    @State private var episodesHeadingHeight: CGFloat = 0
    @ObservedObject private var favorites = AthosTVFavoritesStore.shared
    private var visibleEpisodes: [AthosTVVideo] {
        let matching = collection.videos.filter {
            filter.includes(id: $0.videoId)
        }
        return reversed ? Array(matching.reversed()) : matching
    }

    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .top) {
                AthosPodcastStyle.background.ignoresSafeArea(edges: .bottom)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        seriesHero
                            .onGeometryChange(for: Bool.self) { geometry in
                                geometry.frame(in: .global).maxY <= toolbarBottomY + 8
                            } action: { toolbarOverEpisodes = $0 }
                        HStack {
                            Text("Επεισόδια").font(.system(size: 25, weight: .bold))
                            Image(systemName: "chevron.right").font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.tertiary)
                            Spacer()
                            Text("\(visibleEpisodes.count)").font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 16)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                            episodesHeadingHeight = $0
                        }
                        .id("athos-series-episodes")
                        ForEach(visibleEpisodes) { video in
                            let index = collection.videos.firstIndex { $0.id == video.id } ?? 0
                            AthosEpisodeRow(index: index + 1, video: video,
                                isFavorite: favorites.contains(video),
                                onFavorite: { favorites.toggle(video) }) {
                                selectedVideo = video
                            }
                        }
                        if visibleEpisodes.isEmpty {
                            ContentUnavailableView("Δεν υπάρχουν επεισόδια", systemImage: "line.3.horizontal.decrease",
                                description: Text("Δοκίμασε άλλο φίλτρο."))
                        }
                        Color.clear.frame(height: 90)
                    }
                }
                .scrollIndicators(.hidden)
                .contentMargins(.top, 0, for: .scrollContent)
                .ignoresSafeArea(.container, edges: .top)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                    scrollFrame = $0
                }
                AthosSeriesGlassToolbar(filter: $filter, reversed: $reversed,
                    overContent: toolbarOverEpisodes,
                    onBack: { dismiss() },
                    onEpisodes: {
                        filter = .all
                        // Land the heading below the floating toolbar, rather
                        // than hiding the heading and first episode behind it.
                        let toolbarDepth = max(0, toolbarBottomY - scrollFrame.minY)
                        let anchorY = min(1, (toolbarDepth + 52) / max(1, scrollFrame.height - episodesHeadingHeight))
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                            proxy.scrollTo("athos-series-episodes", anchor: UnitPoint(x: 0.5, y: anchorY))
                        }
                    },
                    onPlayFirst: { selectedVideo = collection.videos.first },
                    onPlayLatest: { selectedVideo = collection.videos.last })
                    .background {
                        Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .top)
                            .opacity(toolbarOverEpisodes ? 1 : 0)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: {
                        toolbarBottomY = $0
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: toolbarOverEpisodes)
            }
        }
        .foregroundStyle(Color.primary)
        .fullScreenCover(item: $selectedVideo) { video in AthosTVPlayerScreen(video: video) }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var seriesHero: some View {
        AthosTVPosterStage(collection: collection) {
            VStack(alignment: .leading, spacing: 16) {
                if let first = collection.videos.first {
                    AthosPodcastPlayButton(tone: .black) { selectedVideo = first }
                        .accessibilityIdentifier("athos.series.play")
                        .frame(maxWidth: .infinity)
                }
                if let sourceSpeaker {
                    Text(sourceSpeaker.interfaceGreek).font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                } else if collection.definition.sourceTitles.count > 1 {
                    Text("Ζωντανές και βιντεοσκοπημένες ομιλίες του Μητροπολίτη Λεμεσού Αθανασίου.")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                } else if let speaker = collection.videos.first?.speakerNames.first {
                    Text(speaker.interfaceGreek).font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                }
                Label("\(collection.episodeCountText(in: locale)) · YouTube", systemImage: "play.tv")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.85))
            }
        }
    }
}

#if DEBUG
struct AthosVideoReferencePreview: View {
    var collectionID: String? = nil
    var body: some View {
        NavigationStack {
            if let collection = AthosTVCatalogue.presentation.collections.first(where: { collectionID == nil || $0.id == collectionID }) {
                AthosSeriesDetailView(collection: collection)
            }
        }
    }
}

struct AthosSeriesArtworkPreview: View {
    var body: some View {
        ScrollView {
            AthosSeriesLibrary(collections: AthosTVCatalogue.presentation.collections, onSelect: { _ in })
                .padding(.vertical, 20)
        }.background { AppAtmosphere().ignoresSafeArea() }
    }
}

/// Exercise wrapping without altering playback history or real series order.
struct AthosEpisodeSpacingPreview: View {
    private var videos: [AthosTVVideo] {
        Array(AthosTVCatalogue.videos.filter {
            $0.title.count > 65 && ($0.editorialDescription?.count ?? 0) > 100
        }.prefix(2)) + Array(AthosTVCatalogue.videos.prefix(1))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Επεισόδια").font(.title2.bold()).padding(20)
                ForEach(Array(videos.enumerated()), id: \.element.id) { index, video in
                    AthosEpisodeRow(index: index + 1, video: video,
                        isFavorite: false, onFavorite: {}, onPlay: {})
                }
                HStack(spacing: 16) {
                    AthosPlaybackPillLabel(duration: 4440, fraction: 0.42,
                        started: true, finished: false, compact: true).frame(width: 96)
                    AthosPlaybackPillLabel(duration: 4440, fraction: 1,
                        started: false, finished: true, compact: true).frame(width: 96)
                }.padding(20)
            }
        }.background(AthosPodcastStyle.background)
    }
}
#endif

private struct AthosEpisodeRow: View {
    let index: Int
    let video: AthosTVVideo
    let isFavorite: Bool
    let onFavorite: () -> Void
    let onPlay: () -> Void
    @ScaledMetric(relativeTo: .caption) private var thumbnailWidth: CGFloat = 104

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ΕΠΕΙΣΟΔΙΟ \(index)  ·  YouTube").font(.caption2.weight(.semibold))
                .foregroundStyle(AthosPodcastStyle.secondary)
            HStack(alignment: .top, spacing: 12) {
                // Keep the duration attached to its artwork, independently of
                // the height of the neighbouring title and description.
                VStack(alignment: .leading, spacing: 4) {
                    Button(action: onPlay) {
                        AthosRemoteThumbnail(video: video, contentMode: .fill)
                            .frame(width: thumbnailWidth, height: thumbnailWidth * 9 / 16)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain).accessibilityLabel("Αναπαραγωγή από το YouTube, \(video.title)")
                    Button(action: onPlay) {
                        AthosPlaybackPill(id: video.videoId, duration: Double(video.durationSeconds), compact: true)
                    }.buttonStyle(.plain)
                }.frame(width: thumbnailWidth, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 6) {
                        Button(action: onPlay) {
                            Text(video.title).font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Color.primary).multilineTextAlignment(.leading).lineLimit(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        AthosFavoriteButton(isFavorite: isFavorite, action: onFavorite)
                            .frame(width: 44, height: 44)
                    }
                    if let description = video.editorialDescription, !description.isEmpty {
                        Button(action: onPlay) {
                            Text(description).font(.system(size: 14)).foregroundStyle(AthosPodcastStyle.secondary)
                                .lineLimit(2).multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                    if let speaker = video.speakerNames.first {
                        Text(speaker.interfaceGreek).font(.system(size: 13)).foregroundStyle(AthosPodcastStyle.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .background(MediaProgress.shared.isFinished(video.videoId) ? AthosPlaybackStatus.green.opacity(0.08) : .clear)
        .overlay(alignment: .bottom) {
            Rectangle().fill(AthosPodcastStyle.separator).frame(height: 0.5).padding(.leading, 20)
        }
    }
}

private struct AthosTVSearchView: View {
    @Environment(\.locale) private var locale
    let presentation: AthosTVPresentation
    @Binding var query: String
    let favoritesOnly: Bool
    let onSelect: (AthosTVVideo) -> Void
    @Namespace private var resultZoom
    @State private var scope = "Όλα"
    @ObservedObject private var favorites = AthosTVFavoritesStore.shared
    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var results: [AthosTVVideo] {
        let videos = favoritesOnly ? presentation.videos.filter(favorites.contains) : presentation.videos
        if term.isEmpty { return favoritesOnly ? videos : Array(videos.prefix(60)) }
        return videos.filter {
            $0.title.localizedCaseInsensitiveContains(term)
                || $0.speakerNames.contains { $0.localizedCaseInsensitiveContains(term) }
        }
    }
    private var series: [AthosTVCollection] {
        favoritesOnly ? [] : presentation.collections.filter { term.isEmpty || $0.matches(term) }
    }

    var body: some View {
        VStack(spacing: 0) {
                HStack(spacing: 5) {
                    if favoritesOnly {
                        Label("Αγαπημένα", systemImage: "heart.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Gild.accentForeground)
                    }
                    ForEach(favoritesOnly ? [] : ["Όλα", "Σειρές", "Επεισόδια"], id: \.self) { item in
                        Button { scope = item } label: {
                            Text(LocalizedStringKey(item)).font(.system(size: 13, weight: .semibold))
                                .padding(.horizontal, 13).padding(.vertical, 10)
                                .foregroundStyle(scope == item ? .white : .primary)
                                .background(scope == item ? Paper.gold : .clear, in: Capsule())
                        }.accessibilityAddTraits(scope == item ? .isSelected : [])
                    }
                    Spacer()
                }.padding(.horizontal, 20).padding(.vertical, 10)
                List {
                    if scope != "Επεισόδια" {
                        ForEach(Array(series.prefix(scope == "Όλα" ? 6 : series.count))) { collection in
                            NavigationLink {
                                AthosSeriesDetailView(collection: collection)
                                    .cardZoom(from: collection.id, in: resultZoom)
                            } label: {
                                HStack(spacing: 14) {
                                    AthosTVSeriesCover(collection: collection).frame(width: 112, height: 112)
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("Σειρά · YouTube").font(.subheadline.weight(.medium))
                                        Text(collection.episodeCountText(in: locale)).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }.padding(.vertical, 7)
                            }
                            .cardZoomSource(collection.id, in: resultZoom)
                            .accessibilityLabel("\(collection.title), \(collection.episodeCountText(in: locale)) στο YouTube")
                            .listRowBackground(AthosPodcastStyle.background)
                        }
                    }
                    if scope != "Σειρές" {
                        ForEach(results) { video in
                            HStack(spacing: 12) {
                                Button { onSelect(video) } label: {
                                    HStack(spacing: 12) {
                                        AthosRemoteThumbnail(video: video, contentMode: .fill)
                                            .frame(width: 58, height: 58).clipShape(RoundedRectangle(cornerRadius: 5))
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(video.title).font(.system(size: 16, weight: .medium)).lineLimit(2)
                                            Text(video.speakerNames.first.map { "YouTube · \($0.interfaceGreek)" } ?? "YouTube")
                                                .font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(1)
                                            AthosPlaybackPill(id: video.videoId, duration: Double(video.durationSeconds))
                                        }.frame(maxWidth: .infinity, alignment: .leading)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                AthosFavoriteButton(isFavorite: favorites.contains(video), action: { favorites.toggle(video) })
                            }.padding(.vertical, 5).listRowBackground(AthosPodcastStyle.background)
                        }
                    }
                    if (scope == "Όλα" && results.isEmpty && series.isEmpty)
                        || (scope == "Σειρές" && series.isEmpty)
                        || (scope == "Επεισόδια" && results.isEmpty) {
                        ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
                    }
                }.listStyle(.plain).scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively)
            }
            .background(AthosPodcastStyle.background).foregroundStyle(Color.primary)
            .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - YouTube

private extension YouTubePlayer.Parameters {
    static func athosTV(autoPlay: Bool, startAt seconds: Double = 0) -> Self {
        .init(
            autoPlay: autoPlay,
            startTime: seconds > 1 ? Measurement(value: seconds, unit: UnitDuration.seconds) : nil,
            showControls: true,
            showFullscreenButton: true,
            keyboardControlsDisabled: false,
            restrictRelatedVideosToSameChannel: false
        )
    }
}

private extension YouTubePlayer.HTMLBuilder {
    static var athosTV: Self {
        .init { builder, encodedOptions in
            let playerVariables = "\"playerVars\":{"
            let athosPlayerVariables = "\"playerVars\":{\"iv_load_policy\":3,"
            let patchedOptions = encodedOptions.replacingOccurrences(
                of: playerVariables,
                with: athosPlayerVariables
            )

            return try Self.defaultHTMLProvider()(builder, patchedOptions)
        }
    }
}

private extension YouTubePlayer.Configuration {
    static var athosTV: Self {
        .init(
            fullscreenMode: .system,
            allowsInlineMediaPlayback: true,
            useNonPersistentWebsiteDataStore: true,
            htmlBuilder: .athosTV
        )
    }

    static var athosTVSystemFullscreen: Self {
        .init(
            fullscreenMode: .system,
            allowsInlineMediaPlayback: false,
            useNonPersistentWebsiteDataStore: true,
            htmlBuilder: .athosTV
        )
    }
}

@MainActor
private enum AthosPlayerOrientation {
    static func request(_ orientations: UIInterfaceOrientationMask) {
        KlimaxAppDelegate.supportedOrientations = orientations

        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
        else {
            return
        }

        let rootViewController = scene.windows.first(where: \.isKeyWindow)?
            .rootViewController
        rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        topViewController(from: rootViewController)?
            .setNeedsUpdateOfSupportedInterfaceOrientations()

        scene.requestGeometryUpdate(
            .iOS(interfaceOrientations: orientations)
        )
    }

    private static func topViewController(
        from viewController: UIViewController?
    ) -> UIViewController? {
        if let presented = viewController?.presentedViewController {
            return topViewController(from: presented)
        }
        if let navigation = viewController as? UINavigationController {
            return topViewController(from: navigation.visibleViewController)
        }
        if let tab = viewController as? UITabBarController {
            return topViewController(from: tab.selectedViewController)
        }
        return viewController
    }
}

struct AthosTVPlayerScreen: View {
    let video: AthosTVVideo
    @ObservedObject private var connection = AthosConnection.shared
    @AppStorage(AthosVideoAccess.key) private var videoAllowed = false
    @Environment(\.dismiss) private var dismiss
    @State private var attempt = 0

    var body: some View {
        if connection.isOffline {
            ContentUnavailableView {
                Label("Εκτός σύνδεσης", systemImage: "wifi.slash")
            } description: {
                Text("Το βίντεο χρειάζεται σύνδεση στο διαδίκτυο.")
            } actions: {
                Button("Επιστροφή") { dismiss() }
            }
        } else if videoAllowed {
            player
        } else {
            AthosVideoAccess { dismiss() }
                .presentationBackground(.clear)
        }
    }

    private var player: some View {
        // Recreate even a player that never left its initial loading state.
        AthosTVPlaybackHost(video: video, showIntro: attempt == 0) { attempt += 1 }
            .id(attempt)
            .statusBarHidden(true)
            .task {
                await Task.yield()
                guard !Task.isCancelled else { return }
                AthosPlayerOrientation.request(.landscape)
            }
            .onDisappear { AthosPlayerOrientation.request(.portrait) }
    }
}

private struct AthosTVPlaybackHost: View {
    let video: AthosTVVideo
    let retry: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var player: YouTubePlayer
    @State private var isShowingIntro: Bool
    @State private var loadFailed = false
    @State private var isReady = false
    @State private var didRequestAutomaticPlayback = false
    @State private var didEnterSystemFullscreen = false
    @State private var isDismissing = false
    @State private var isActivelyPlaying = false

    init(video: AthosTVVideo, showIntro: Bool, retry: @escaping () -> Void) {
        self.video = video
        self.retry = retry
        _isShowingIntro = State(initialValue: showIntro)
        let resume = MediaProgress.shared.resumeSeconds(for: video.videoId)
        _player = StateObject(
            wrappedValue: YouTubePlayer(
                source: .video(id: video.videoId),
                parameters: .athosTV(autoPlay: false, startAt: resume),
                configuration: .athosTVSystemFullscreen
            )
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Keep a way out even before rotation, YouTube readiness or
            // system fullscreen. Never lay app controls over the player.
            HStack(spacing: 8) {
                Button(action: closePlayerBridge) {
                    Image(systemName: "xmark").font(.headline)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Κλείσιμο")
                .accessibilityIdentifier("athos.video.close")
                if loadFailed {
                    Text("Το βίντεο δεν φορτώθηκε.").font(.subheadline)
                    Spacer(minLength: 0)
                    Button("Ξανά", action: retry)
                        .font(.headline).frame(minHeight: 44)
                        .accessibilityLabel("Δοκιμή ξανά")
                        .accessibilityIdentifier("athos.video.retry")
                } else {
                    Text(video.title).font(.subheadline).lineLimit(1)
                    Spacer(minLength: 0)
                    if !isShowingIntro && !isReady { ProgressView().tint(.white) }
                }
            }
            .foregroundStyle(.white)
            .buttonStyle(.plain)
            .padding(.trailing, 16)

            if isShowingIntro {
                AthosTVPlaybackIntro { isShowingIntro = false }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else {
                YouTubePlayerView(player)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .task {
                        try? await Task.sleep(for: .seconds(12))
                        guard !Task.isCancelled, !isReady, !isDismissing else { return }
                        loadFailed = true
                    }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { break }
                guard isActivelyPlaying, !isShowingIntro else { continue }
                guard let current = try? await player.getCurrentTime() else { continue }
                let position = current.converted(to: .seconds).value
                // Preserve resume position without awarding goal or streak credit for YouTube views.
                let actualDuration = try? await player.getDuration()
                let total = actualDuration?.converted(to: .seconds).value ?? Double(video.durationSeconds)
                MediaProgress.shared.update(id: video.videoId, seconds: position, duration: total)
            }
        }
        .onReceive(player.statePublisher) { state in
            isReady = state.isReady
            if state.isError { loadFailed = true }
            if state.isReady {
                loadFailed = false
                requestAutomaticPlayback()
            }
        }
        .onReceive(player.playbackStatePublisher) { state in
            isActivelyPlaying = state == .playing
            if state == .ended {
                MediaProgress.shared.markFinished(video.videoId)
            } else if state != .playing {
                MediaProgress.shared.flush()
            }
        }
        .onReceive(player.fullscreenStatePublisher) { state in
            if state.isFullscreen {
                didEnterSystemFullscreen = true
            } else if didEnterSystemFullscreen {
                closePlayerBridge()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { requestAutomaticPlayback() }
            else { pause() }
        }
        .onDisappear { pause() }
    }

    private func closePlayerBridge() {
        guard !isDismissing else { return }
        isDismissing = true
        pause()
        AthosPlayerOrientation.request(.portrait)
        dismiss()
    }

    private func pause() {
        isActivelyPlaying = false
        MediaProgress.shared.flush()
        guard player.state.isReady else { return }
        Task {
            try? await player.pause()
        }
    }

    private func requestAutomaticPlayback() {
        guard !isDismissing, !isShowingIntro, scenePhase == .active,
              !didRequestAutomaticPlayback, player.state.isReady else { return }
        didRequestAutomaticPlayback = true

        Task {
            guard !isDismissing, scenePhase == .active else { return }
            do {
                try await player.play()
            } catch {
                await MainActor.run { isActivelyPlaying = false }
            }
        }
    }
}

// MARK: - Εἰσαγωγικὴ σήμανση

private struct AthosTVPlaybackIntro: View {
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mountainProgress: CGFloat = 0
    @State private var crossProgress: CGFloat = 0
    @State private var wordmarkOpacity: Double = 0
    @State private var wordmarkScale: CGFloat = 0.96
    @State private var screenOpacity: Double = 1
    @State private var hasStarted = false

    var body: some View {
        ZStack {
            AthosPalette.background

            VStack(spacing: 2) {
                ZStack {
                    AthosMountainOutline()
                        .trim(from: 0, to: mountainProgress)
                        .stroke(
                            AthosPalette.ink,
                            style: StrokeStyle(
                                lineWidth: 3.2,
                                lineCap: .round,
                                lineJoin: .round
                            )
                        )

                    AthosMountainCross()
                        .trim(from: 0, to: crossProgress)
                        .stroke(
                            AthosPalette.ink,
                            style: StrokeStyle(
                                lineWidth: 3.2,
                                lineCap: .square,
                                lineJoin: .round
                            )
                        )
                }
                .frame(width: 286, height: 104)
                .shadow(color: AthosPalette.gold.opacity(0.12), radius: 8)

                Image("AthosTVWordmark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 286, height: 72)
                    .foregroundStyle(AthosPalette.ink)
                    .opacity(wordmarkOpacity)
                    .scaleEffect(wordmarkScale)
            }
        }
        .opacity(screenOpacity)
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .task {
            // Switching tabs can cancel this task mid-intro. On return, reveal
            // the catalogue instead of leaving an invisible layer over it.
            guard !reduceMotion, !hasStarted else { onFinished(); return }
            hasStarted = true

            try? await Task.sleep(for: .milliseconds(90))
            withAnimation(.easeOut(duration: 0.3)) {
                wordmarkOpacity = 1
                wordmarkScale = 1
            }

            try? await Task.sleep(for: .milliseconds(230))
            withAnimation(.easeInOut(duration: 0.82)) {
                mountainProgress = 1
            }

            try? await Task.sleep(for: .milliseconds(550))
            withAnimation(.easeOut(duration: 0.28)) {
                crossProgress = 1
            }

            try? await Task.sleep(for: .milliseconds(420))
            withAnimation(.easeInOut(duration: 0.22)) {
                screenOpacity = 0
            }

            try? await Task.sleep(for: .milliseconds(230))
            guard !Task.isCancelled else { return }
            onFinished()
        }
    }
}

private struct AthosMountainOutline: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }

        var path = Path()
        path.move(to: point(0.03, 0.90))
        path.addCurve(
            to: point(0.22, 0.62),
            control1: point(0.10, 0.82),
            control2: point(0.17, 0.60)
        )
        path.addCurve(
            to: point(0.31, 0.64),
            control1: point(0.26, 0.60),
            control2: point(0.28, 0.70)
        )
        path.addLine(to: point(0.41, 0.42))
        path.addCurve(
            to: point(0.46, 0.38),
            control1: point(0.43, 0.39),
            control2: point(0.44, 0.38)
        )
        path.addLine(to: point(0.46, 0.28))
        path.addLine(to: point(0.50, 0.20))
        path.addLine(to: point(0.54, 0.28))
        path.addLine(to: point(0.54, 0.38))
        path.addCurve(
            to: point(0.59, 0.42),
            control1: point(0.56, 0.38),
            control2: point(0.57, 0.39)
        )
        path.addLine(to: point(0.69, 0.64))
        path.addCurve(
            to: point(0.78, 0.62),
            control1: point(0.72, 0.70),
            control2: point(0.74, 0.60)
        )
        path.addCurve(
            to: point(0.97, 0.90),
            control1: point(0.83, 0.60),
            control2: point(0.90, 0.82)
        )
        return path
    }
}

private struct AthosMountainCross: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }

        var path = Path()
        path.move(to: point(0.50, 0.20))
        path.addLine(to: point(0.50, 0.03))
        path.move(to: point(0.465, 0.085))
        path.addLine(to: point(0.535, 0.085))
        return path
    }
}
