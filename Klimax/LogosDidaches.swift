//
//  LogosDidaches.swift
//  Klimax, ἑνότητα «Λόγος» / Διδαχές (ὀργάνωση κατὰ θέμα)
//
//  ΣΗΜΑΝΤΙΚΟ (μία φορά): Target → Signing & Capabilities → «+ Capability» →
//  Background Modes → τσέκαρε «Audio, AirPlay, and Picture in Picture».
//

import SwiftUI
import AVFoundation
import MediaPlayer
import Combine

// MARK: - Ρυθμίσεις Sanity

private enum Sanity {
    static let projectId = "uqaka7yh"
    static let dataset = "production"
    static let apiVersion = "v2021-06-07"

    static let query = """
    *[_type=="homily"]{
      _id, title, episodeNumber, audioUrl, durationSeconds, hook, isShort,
      topic, youtubeVideoId, mediaType, "seriesTitle": series->title
    }
    """
    static func queryURL(_ query: String = Sanity.query) -> URL {
        var c = URLComponents()
        c.scheme = "https"; c.host = "\(projectId).apicdn.sanity.io"
        c.path = "/\(apiVersion)/data/query/\(dataset)"
        c.queryItems = [URLQueryItem(name: "query", value: query)]
        return c.url!
    }
}

private let THEME_ORDER: [String] = [
        "Πνευματικὴ ζωὴ & ἀγώνας",
        "Πνευματικὸς πόλεμος",
        "Μετάνοια, πένθος & ταπείνωση",
        "Προσευχή",
        "Πάθη & λογισμοί",
        "Ἀρετὲς & καρποὶ τοῦ Πνεύματος",
        "Αὐτογνωσία",
        "Οἱ Δέκα Ἐντολές",
    "Οἱ Μακαρισμοί",
    "Πίστη & σχέση μὲ τὸν Θεό",
    "Θεία χάρις & πνευματικὰ χαρίσματα",
    "Διάκριση & πνευματικὴ σοφία",
    "Θεολογία & ἀνθρωπολογία",
        "Μυστήρια & Ἐκκλησία",
        "Δεσποτικὲς ἑορτὲς & Τριῴδιο",
        "Ἑρμηνεία τῆς Ἀποκαλύψεως",
        "Παναγία, Ἅγιοι & βίοι",
    "Γάμος & οἰκογένεια",
    "Νέοι & παιδεία",
    "Σύγχρονος κόσμος & κοινωνία",
    "Θλίψεις & δοκιμασίες",
    "Θάνατος & αἰώνια ζωή",
    "Νηστεία & πνευματικὴ ἄσκηση",
    "Ὀρθόδοξη πίστη & ὁμολογία",
    "Ἐρωτήσεις & πνευματικοὶ διάλογοι",
    "Ἁγία Γραφὴ & ἑρμηνεία",
    "Ἀκολουθίες & λατρεία",
    "Βυζαντινὴ μουσικὴ & ψαλμωδία",
    "Χιοῦμορ (σύντομα κλιπ)"
]
private let THEME_ICON: [String: String] = [
        "Πνευματικὴ ζωὴ & ἀγώνας": "flame",
        "Πνευματικὸς πόλεμος": "shield.lefthalf.filled",
        "Μετάνοια, πένθος & ταπείνωση": "drop.fill",
        "Προσευχή": "hands.and.sparkles",
        "Πάθη & λογισμοί": "wind",
        "Ἀρετὲς & καρποὶ τοῦ Πνεύματος": "leaf",
        "Αὐτογνωσία": "eye",
        "Οἱ Δέκα Ἐντολές": "list.number",
    "Οἱ Μακαρισμοί": "mountain.2",
    "Πίστη & σχέση μὲ τὸν Θεό": "sparkles",
    "Θεία χάρις & πνευματικὰ χαρίσματα": "sun.max",
    "Διάκριση & πνευματικὴ σοφία": "lamp.desk",
        "Θεολογία & ἀνθρωπολογία": "book.closed",
        "Μυστήρια & Ἐκκλησία": "building.columns",
        "Δεσποτικὲς ἑορτὲς & Τριῴδιο": "calendar",
        "Ἑρμηνεία τῆς Ἀποκαλύψεως": "scroll",
        "Παναγία, Ἅγιοι & βίοι": "person.2",
    "Γάμος & οἰκογένεια": "heart",
    "Νέοι & παιδεία": "person.3",
        "Σύγχρονος κόσμος & κοινωνία": "globe",
    "Θλίψεις & δοκιμασίες": "cloud.rain",
    "Θάνατος & αἰώνια ζωή": "infinity",
    "Νηστεία & πνευματικὴ ἄσκηση": "figure.mind.and.body",
    "Ὀρθόδοξη πίστη & ὁμολογία": "cross.case",
    "Ἐρωτήσεις & πνευματικοὶ διάλογοι": "questionmark.bubble",
    "Ἁγία Γραφὴ & ἑρμηνεία": "text.book.closed",
    "Ἀκολουθίες & λατρεία": "building.columns",
    "Βυζαντινὴ μουσικὴ & ψαλμωδία": "music.note.list",
    "Χιοῦμορ (σύντομα κλιπ)": "face.smiling"
]
private func themeIcon(_ name: String) -> String { THEME_ICON[name] ?? "text.book.closed" }
private func didachesSearchKey(_ text: String) -> String {
    let folded = text
        .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el"))
        .lowercased()
        .replacingOccurrences(of: "ς", with: "σ")
    var out = ""
    var lastWasSpace = false
    for ch in folded {
        if ch.isLetter || ch.isNumber {
            out.append(ch)
            lastWasSpace = false
        } else if !lastWasSpace {
            out.append(" ")
            lastWasSpace = true
        }
    }
    return out.trimmingCharacters(in: .whitespacesAndNewlines)
}

// MARK: - Μοντέλα

enum AudioEpisodeTitle {
    static func display(_ title: String) -> String {
        guard title.first == "Χ" || title.first == "χ" else { return title }
        let text = title.replacingOccurrences(
            of: #"(?i)^Χιο[υύῦ]μορ\s*(?:κλιπ|clip|[·•])\s*\(?\s*\d+\b['΄’′"″]?\)?\s*[-–—:·]?\s*(?:\((.+)\)|(.+))$"#,
            with: "$1$2", options: .regularExpression)
        return text.hasPrefix("O ") ? "Ο " + text.dropFirst(2) : text
    }
}

struct Homily: Identifiable, Codable, Equatable {
    let id: String
    // Keep the original JSON key so existing queues and downloads also get
    // the same clean title as newly fetched episodes.
    private var storedTitle: String
    var title: String {
        get { isVideo ? storedTitle : AudioEpisodeTitle.display(storedTitle) }
        set { storedTitle = newValue }
    }
    let episodeNumber: Int?
    var audioUrl: String?
    let durationSeconds: Int?
    let hook: String?
    let isShort: Bool?
    let topic: String?
    var activityID: String {
        guard let youtubeVideoId, !youtubeVideoId.isEmpty else { return id }
        return youtubeVideoId
    }
    let youtubeVideoId: String?
    let mediaType: String?
    let seriesTitle: String?
    let audioPath: String?
    let catalogCode: String?
    let speaker: String?
    let speakers: [String]?
    let catalogDescription: String?
    let searchTerms: String?

    enum CodingKeys: String, CodingKey {
        case id = "_id", storedTitle = "title", episodeNumber, audioUrl, durationSeconds, hook, isShort
        case topic, youtubeVideoId, mediaType, seriesTitle, audioPath, catalogCode
        case speaker, speakers, catalogDescription, searchTerms
    }

    init(
        id: String,
        title: String,
        episodeNumber: Int? = nil,
        audioUrl: String? = nil,
        durationSeconds: Int? = nil,
        hook: String? = nil,
        isShort: Bool? = nil,
        topic: String? = nil,
        youtubeVideoId: String? = nil,
        mediaType: String? = nil,
        seriesTitle: String? = nil,
        audioPath: String? = nil,
        catalogCode: String? = nil,
        speaker: String? = nil,
        speakers: [String]? = nil,
        catalogDescription: String? = nil,
        searchTerms: String? = nil
    ) {
        self.id = id
        self.storedTitle = title
        self.episodeNumber = episodeNumber
        self.audioUrl = audioUrl
        self.durationSeconds = durationSeconds
        self.hook = hook
        self.isShort = isShort
        self.topic = topic
        self.youtubeVideoId = youtubeVideoId
        self.mediaType = mediaType
        self.seriesTitle = seriesTitle
        self.audioPath = audioPath
        self.catalogCode = catalogCode
        self.speaker = speaker
        self.speakers = speakers
        self.catalogDescription = catalogDescription
        self.searchTerms = searchTerms
    }

    var audioURL: URL? {
        if let audioUrl, let url = URL(string: audioUrl), url.isFileURL { return url }
        return Self.streamURL(audioUrl)
    }

    // The catalogue, previous sessions and older notebook anchors share this check.
    nonisolated static func streamURL(_ address: String?) -> URL? {
        guard let address, var parts = URLComponents(string: address),
              let scheme = parts.scheme?.lowercased(), scheme == "https" || scheme == "http",
              parts.user == nil, parts.password == nil else { return nil }
        guard let host = parts.host, !host.isEmpty else { return nil }
        if host.lowercased() == "caveat.myhideout.online" {
            parts.scheme = "https"
            // Both publisher links return 404. A replacement URL can enter via the feed.
            if ["/files/6191_OY_FONEYSEIS.m4a", "/files/6191_OY_FONEYSEIS.mp3"].contains(parts.path) { return nil }
        }
        return parts.scheme?.lowercased() == "https" ? parts.url : nil
    }

    var cleanedAudioMetadata: Homily {
        guard !isVideo else { return self }
        var item = self
        item.audioUrl = audioURL.flatMap { $0.isFileURL ? nil : $0.absoluteString }
        let fixes = ["H ": "Η ", "To ": "Το ", "Oι ": "Οι ", "Tα ": "Τα "]
        for (prefix, greek) in fixes where title.hasPrefix(prefix) {
            item.title = greek + title.dropFirst(prefix.count)
        }
        item.title = item.title
            .replacingOccurrences(of: "(O ", with: "(Ο ")
            .replacingOccurrences(of: "(A')", with: "(Α΄)")
            .replacingOccurrences(of: "(B’)", with: "(Β΄)")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return item
    }
    var subject: String { topic ?? seriesTitle ?? "Άλλα" }
    var hasClipLabel: Bool { storedTitle.localizedCaseInsensitiveContains("Κλιπ") }
    var isVideo: Bool { mediaType == "video" || youtubeVideoId != nil }
    var isAudioAvailable: Bool { audioURL != nil }
    var speakerNames: [String] {
        if let speakers, !speakers.isEmpty { return speakers }
        if let speaker, !speaker.isEmpty { return [speaker] }
        return AthosAudioFeed.credits[id] ?? []
    }
    var youtubeURL: URL? { youtubeVideoId.flatMap { URL(string: "https://www.youtube.com/watch?v=\($0)") } }

    func matchesSearch(_ query: String) -> Bool {
        let tokens = didachesSearchKey(query).split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return true }
        let haystack = didachesSearchKey([
            title, subject, speakerNames.joined(separator: " "), catalogCode, catalogDescription, searchTerms
        ].compactMap { $0 }.joined(separator: " "))
        return tokens.allSatisfy { haystack.contains($0) }
    }

    func resolvingAudioPath(against baseURL: URL?) -> Homily {
        guard audioUrl == nil, let audioPath, let baseURL else { return self }
        return Homily(
            id: id,
            title: title,
            episodeNumber: episodeNumber,
            audioUrl: baseURL.appendingPathComponent(audioPath).absoluteString,
            durationSeconds: durationSeconds,
            hook: hook,
            isShort: isShort,
            topic: topic,
            youtubeVideoId: youtubeVideoId,
            mediaType: mediaType,
            seriesTitle: seriesTitle,
            audioPath: audioPath,
            catalogCode: catalogCode,
            speaker: speaker,
            speakers: speakers,
            catalogDescription: catalogDescription,
            searchTerms: searchTerms
        )
    }

    static func == (a: Homily, b: Homily) -> Bool { a.id == b.id }
}

// Stable Sanity IDs also connect clips and joint talks to the publisher's credits.
enum AthosAudioFeed {
    static let entries: [Homily] = {
        guard let url = Bundle.main.url(forResource: "athos-audio", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Homily].self, from: data)) ?? []
    }()
    static let credits = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0.speakers ?? []) })
}

struct Subject: Identifiable {
    let id: String
    let episodes: [Homily]
    var name: String { id }
}

func timeLabel(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let s = Int(seconds), h = s / 3600, m = (s % 3600) / 60, sec = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
}

private struct SanityResult: Decodable { let result: [Homily] }

private struct BundledHomilyArchive: Decodable {
    let audioBaseURL: String?
    let items: [Homily]
}

// MARK: - Πρόοδος

enum PlaybackProgress {
    private static let key = "klimax.homily.progress"
    // Take one snapshot when considering several recordings for the planner.
    static var positions: [String: Double] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: Double] ?? [:]
    }
    static func seconds(for id: String) -> Double {
        (UserDefaults.standard.dictionary(forKey: key)?[id] as? Double) ?? 0
    }
    static func set(_ seconds: Double, for id: String) {
        var d = UserDefaults.standard.dictionary(forKey: key) ?? [:]
        d[id] = seconds; UserDefaults.standard.set(d, forKey: key)
    }
    static func fraction(for id: String, duration: Int?) -> Double {
        guard let dur = duration, dur > 0 else { return 0 }
        return min(1, seconds(for: id) / Double(dur))
    }
}

// MARK: - Store

@MainActor
final class HomilyStore: ObservableObject {
    static let shared = HomilyStore()

    @Published var subjects: [Subject] = []
    @Published private(set) var audioIndex = AthosAudioCatalogueIndex()
    @Published var isLoading = false
    @Published var errorText: String?
    private var catalogueLoaded = false
    private var localLoad: Task<Void, Never>?
    private var bundled: [Homily] = []
    private var online: [Homily] = []
    private var hasLoaded = false
    private var revision = 0

    private static var cache: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AthosAudioCatalogue.json")
    }

    func load() async {
        guard !hasLoaded, !isLoading else { return }
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        let cache = Self.cache
        await loadLocalIfNeeded()
        guard !Task.isCancelled else { return }
        await refreshOnline(cache: cache)
    }

    /// Downloads and the TV speaker directory can open without contacting Sanity.
    func loadLocalIfNeeded() async {
        guard !catalogueLoaded else { return }
        if let localLoad {
            await localLoad.value
            return
        }
        let task = Task { await loadLocalCatalogue(cache: Self.cache) }
        localLoad = task
        await task.value
        localLoad = nil
    }

    private func loadLocalCatalogue(cache: URL) async {
        let local = await Task.detached(priority: .userInitiated) {
            let saved = (try? JSONDecoder().decode([Homily].self, from: Data(contentsOf: cache))) ?? []
            let cachedIDs = Set(saved.map(\.id))
            let initial = saved + AthosAudioFeed.entries.filter { !cachedIDs.contains($0.id) }
            return (Self.loadBundledArchive(), initial)
        }.value
        bundled = local.0
        online = local.1
        await rebuild()
        catalogueLoaded = true
    }

    private func refreshOnline(cache: URL) async {
        do {
            let req = URLRequest(url: Sanity.queryURL(), timeoutInterval: 20)
            let (data, resp) = try await URLSession.shared.data(for: req)
            // A private catalogue is an unavailable editorial refresh, not an
            // offline device. Keep the bundled catalogue and the user's tab.
            if let http = resp as? HTTPURLResponse, [401, 403, 404].contains(http.statusCode), !subjects.isEmpty {
                hasLoaded = true
                return
            }
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { throw URLError(.badServerResponse) }
            let remote = try await Task.detached(priority: .utility) {
                try JSONDecoder().decode(SanityResult.self, from: data).result
            }.value
            guard !remote.isEmpty else { throw URLError(.zeroByteResource) }
            let ids = Set(remote.map(\.id))
            online = remote + online.filter {
                guard !ids.contains($0.id) else { return false }
                if HomilyDownloads.shared.isSaved($0) { return true }
                return AthosAudioFeed.credits[$0.id] != nil
            }
            let updated = online
            await Task.detached(priority: .utility) {
                try? FileManager.default.createDirectory(at: cache.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? JSONEncoder().encode(updated).write(to: cache, options: .atomic)
            }.value
            await rebuild()
            hasLoaded = true
        } catch {
            errorText = "Δεν ήταν δυνατή η ενημέρωση των ομιλιών."
        }
    }

    func rebuild() async {
        revision += 1
        let request = revision
        let saved = HomilyDownloads.shared.savedFiles
        let result = await Task.detached(priority: .userInitiated) { [bundled, online] in
            let items = Self.resolve(bundled: bundled, online: online, saved: saved)
            let grouped = Self.group(items)
            return (grouped, AthosAudioCatalogueIndex(subjects: grouped))
        }.value
        guard request == revision else { return }
        audioIndex = result.1
        subjects = result.0
    }

    nonisolated static func resolve(bundled: [Homily], online: [Homily],
                                    saved: [String: URL]) -> [Homily] {
        var merged: [String: Homily] = [:]
        func include(_ item: Homily) {
            var episode = item
            if episode.audioURL == nil { episode.audioUrl = saved[HomilyDownloads.key(episode.id)]?.absoluteString }
            if episode.isAudioAvailable || episode.isVideo { merged[episode.id] = episode }
        }
        for episode in bundled { include(episode) }
        for episode in online { include(episode.cleanedAudioMetadata) }
        return Array(merged.values)
    }

    nonisolated private static func loadBundledArchive(bundle: Bundle = .main) -> [Homily] {
        guard let url = bundle.url(forResource: "homily-archive", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let archive = try? JSONDecoder().decode(BundledHomilyArchive.self, from: data) else {
            return []
        }
        let configured = (bundle.object(forInfoDictionaryKey: "HomilyArchiveBaseURL") as? String)
            .flatMap { $0.isEmpty ? nil : $0 }
        let baseURL = (configured ?? archive.audioBaseURL).flatMap(URL.init(string:))
        return archive.items.map { $0.resolvingAudioPath(against: baseURL) }
    }
    nonisolated private static func group(_ all: [Homily]) -> [Subject] {
        var byName: [String: [Homily]] = [:]
        for h in all { byName[h.subject, default: []].append(h) }
        func rank(_ n: String) -> Int { THEME_ORDER.firstIndex(of: n) ?? THEME_ORDER.count }
        return byName.map { (name, eps) in
            Subject(id: name, episodes: eps.sorted {
                ($0.episodeNumber ?? 9999, $0.title) < ($1.episodeNumber ?? 9999, $1.title) })
        }.sorted { (rank($0.name), $0.name) < (rank($1.name), $1.name) }
    }
}

// MARK: - Player engine

@MainActor
final class HomilyPlayer: ObservableObject {
    static let shared = HomilyPlayer()
    @Published var current: Homily?
    @Published var contextTitle = ""
    @Published private(set) var isPlaying = false
    @Published private(set) var playbackRequested = false
    @Published private(set) var playbackFailed = false
    // The library checkmark survives a replay. This flag belongs only to this listen.
    @Published private(set) var reachedEnd = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var rate: Float = 1.0
    @Published var queue: [Homily] = [] {
        didSet { if oldValue.first?.id != queue.first?.id { prepareNext() } }
    }
    @Published var history: [Homily] = []
    @Published var fullScreenHomily: Homily?
    @Published var chapters: [HomilyChapter] = []
    @Published var sleepMode: HomilySleep = .off
    @Published var sleepRemaining: TimeInterval?
    private let downloads = HomilyDownloads.shared
    private var sleepTimer: Timer?
    private var sleepDeadline: Date?
    private var player: AVQueuePlayer?
    private var activeItem: AVPlayerItem?
    private var preparedNext: (homily: Homily, item: AVPlayerItem)?
    private var pendingResume: Double?
    private var timeObserver: Any?
    private var playerObservers = Set<AnyCancellable>()
    private var commandsReady = false
    private var lastObservedTime: Double = 0     // for accumulating true listened seconds
    private var completionRecordedID: String?    // guards a single completion per item
    private init() {}

    /// Start a fresh queue. Inline playback keeps the existing screen visible.
    func present(_ homily: Homily, context: String, upNext: [Homily] = [], showPlayer: Bool = true) {
        contextTitle = context
        if showPlayer { fullScreenHomily = homily }
        guard !homily.isVideo else { return }
        queue = upNext.filter { !$0.isVideo && $0.id != homily.id }
        history = []
        open(homily, context: context)
    }

    func open(_ homily: Homily, context: String) {
        guard !homily.isVideo else { return }
        let source = playbackURL(for: homily)
        if let url = source, current?.id == homily.id, let player, player.status != .failed, let item = player.currentItem, item === activeItem,
           item.status != .failed, (item.asset as? AVURLAsset)?.url == url { play(); return }
        teardownObserver()
        playbackRequested = false
        isPlaying = false
        select(homily, context: context)
        guard let url = source else { failPlayback(); return }
        configureSession(); setupRemoteCommands()
        let item = AVPlayerItem(url: url)
        let p = AVQueuePlayer(items: [item])
        player = p
        follow(p, item: item, homily: homily)
        play()
        #if DEBUG
        print("KlimaxAudio play: \(homily.title) source=\(url.isFileURL ? "local" : "remote") queue=\(queue.count)")
        #endif
    }

    private func playbackURL(for homily: Homily) -> URL? {
        downloads.localURL(id: homily.id, remote: homily.audioURL) ?? homily.audioURL
    }

    private func select(_ homily: Homily, context: String) {
        reachedEnd = false
        playbackFailed = false
        if current?.id != homily.id { completionRecordedID = nil }
        current = homily; contextTitle = context; chapters = []
        duration = Double(homily.durationSeconds ?? 0)
        currentTime = PlaybackProgress.seconds(for: homily.id)
        lastObservedTime = currentTime
    }

    private func follow(_ p: AVQueuePlayer, item: AVPlayerItem, homily: Homily) {
        activeItem = item
        LastListened.save(homily, context: contextTitle)
        pendingResume = currentTime > 0 ? currentTime : nil
        addObservers(for: p, item: item)
        loadChapters(from: item, for: homily.id)
        prepareNext()
    }

    private func restorePositionIfReady(_ item: AVPlayerItem) {
        guard item.status == .readyToPlay else { return }
        let length = item.duration.seconds
        let knownLength = length.isFinite && length > 0
        if knownLength, duration != length { duration = length }
        guard let saved = pendingResume else { return }
        pendingResume = nil
        // Older builds could persist EOF on stop. Check the actual media length,
        // since a rounded or outdated catalogue length can discard a valid resume.
        if knownLength && saved >= length {
            currentTime = 0
            lastObservedTime = 0
            saveProgress()
        } else {
            player?.seek(to: CMTime(seconds: saved, preferredTimescale: 600))
        }
    }

    // Keep just the next recording buffered. AVFoundation can cross the boundary
    // while the screen is locked, without waiting for the app to open a new stream.
    private func prepareNext() {
        guard let player, let activeItem, player.currentItem === activeItem else { return }
        player.actionAtItemEnd = .pause
        if let preparedNext {
            player.remove(preparedNext.item)
            self.preparedNext = nil
        }
        guard !reachedEnd, activeItem.status == .readyToPlay, sleepMode != .endOfTrack,
              let next = queue.first, !next.isVideo,
              let url = playbackURL(for: next) else { return }
        let item = AVPlayerItem(url: url)
        guard player.canInsert(item, after: activeItem) else { return }
        preparedNext = (next, item)
        player.insert(item, after: activeItem)
        player.actionAtItemEnd = .advance
    }

    // Οὐρά «Τί ἀκολουθεῖ»
    func playNext(_ h: Homily) {
        guard !h.isVideo else { return }
        if current == nil { present(h, context: contextTitle); return }
        queue.removeAll { $0.id == h.id }; queue.insert(h, at: 0)
    }
    func addToQueue(_ h: Homily) {
        guard !h.isVideo else { return }
        if current == nil { present(h, context: contextTitle); return }
        guard !queue.contains(where: { $0.id == h.id }) else { return }
        queue.append(h)
    }
    func removeFromQueue(_ h: Homily) { queue.removeAll { $0.id == h.id } }
    func moveInQueue(from s: IndexSet, to d: Int) { queue.move(fromOffsets: s, toOffset: d) }
    func clearQueue() { queue.removeAll() }

    var hasNext: Bool { !queue.isEmpty }

    /// Jump within the current session. Only heard tracks belong in history.
    func playQueued(_ item: Homily) {
        guard let index = queue.firstIndex(where: { $0.id == item.id }) else { return }
        let selected = queue[index]
        guard !selected.isVideo else { return }
        if let current { history.append(current) }
        queue.removeFirst(index + 1)
        open(selected, context: contextTitle)
    }

    func nextTrack() {
        if let next = queue.first { playQueued(next) }
    }

    /// Μία φορά: πίσω στὸ 0. Δεύτερη φορά (ἤδη στὴν ἀρχή): προηγούμενη ὁμιλία.
    func previousTrack() {
        if currentTime > 3 { seek(to: 0); return }
        guard let prev = history.popLast() else { seek(to: 0); return }
        if let cur = current { queue.insert(cur, at: 0) }
        open(prev, context: contextTitle)
    }

    /// Κλείνει τελείως τὴ μικρὴ μπάρα: σταματᾶ, ἀδειάζει, καὶ κρύβει τὸ accessory.
    func stop() {
        pause()
        teardownObserver()
        player = nil
        setSleep(.off)
        current = nil
        queue = []
        history = []
        chapters = []
        fullScreenHomily = nil
        playbackFailed = false
        reachedEnd = false
        isPlaying = false
        currentTime = 0
        duration = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        AthosAudioWidgetBridge.playerChanged(self)
    }

    func skipForward() { skip(30) }
    func skipBackward() { skip(-15) }
    func jumpTo(_ chapter: HomilyChapter) { seek(to: chapter.startTime) }

    var playbackSymbol: String {
        if playbackRequested { return "pause.fill" }
        return reachedEnd || playbackFailed ? "arrow.counterclockwise" : "play.fill"
    }

    var playbackLabel: LocalizedStringKey {
        if playbackRequested { return "Παύση" }
        if playbackFailed { return "Δοκιμή ξανά" }
        return reachedEnd ? "Αναπαραγωγή από την αρχή" : "Αναπαραγωγή"
    }

    func play() {
        if playbackFailed, let current {
            // Re-resolve the source on retry.
            open(current, context: contextTitle)
            return
        }
        guard let player else { return }
        if reachedEnd { seek(to: 0) }
        playbackRequested = true
        player.defaultRate = rate
        player.play()
        updateNowPlaying()
    }
    func pause() {
        StreakStore.shared.flushListeningProgress()
        playbackRequested = false
        player?.pause()
        isPlaying = false
        saveProgress()
        MediaProgress.shared.flush()
        updateNowPlaying()
    }
    func toggle() { playbackRequested ? pause() : play() }
    func seek(to seconds: Double) {
        guard !playbackFailed else { return }
        pendingResume = nil
        let t = max(0, min(seconds, duration > 0 ? duration : seconds))
        let length = activeItem?.duration.seconds ?? 0
        reachedEnd = !playbackRequested && length.isFinite && length > 0 && t >= length
        currentTime = t; lastObservedTime = t; player?.seek(to: CMTime(seconds: t, preferredTimescale: 600)); saveProgress(); updateNowPlaying()
    }
    func skip(_ d: Double) { seek(to: currentTime + d) }
    func setRate(_ r: Float) {
        rate = r
        player?.defaultRate = r
        if playbackRequested { player?.rate = r }
        updateNowPlaying()
    }

    private func failPlayback() {
        teardownObserver()
        player = nil
        playbackRequested = false
        isPlaying = false
        reachedEnd = false
        playbackFailed = true
        MediaProgress.shared.flush()
        updateNowPlaying()
    }

    private func addObservers(for source: AVQueuePlayer, item: AVPlayerItem) {
        source.publisher(for: \.currentItem)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak source] _ in
                guard let self, let source, self.player === source, self.activeItem === item,
                      self.preparedNext != nil, source.currentItem !== item else { return }
                guard item.status != .failed else { self.failPlayback(); return }
                self.didFinish()
            }
            .store(in: &playerObservers)
        // AVFoundation may deliver an old notification after a retry or track change.
        Publishers.CombineLatest4(source.publisher(for: \.status), item.publisher(for: \.status),
                                  source.publisher(for: \.timeControlStatus), item.publisher(for: \.duration))
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak source] _ in
                guard let self, let source, self.player === source, self.activeItem === item else { return }
                if source.status == .failed || item.status == .failed {
                    self.failPlayback()
                    return
                }
                guard source.currentItem === item else { return }
                if self.hasNext && self.preparedNext == nil && item.status == .readyToPlay {
                    self.prepareNext()
                }
                self.restorePositionIfReady(item)
                let active = self.playbackRequested && item.status == .readyToPlay && source.timeControlStatus == .playing
                if self.isPlaying != active {
                    self.isPlaying = active
                    self.updateNowPlaying()
                }
            }
            .store(in: &playerObservers)
        for name in [Notification.Name.AVPlayerItemFailedToPlayToEndTime, .AVPlayerItemDidPlayToEndTime] {
            NotificationCenter.default.publisher(for: name, object: item)
                .receive(on: DispatchQueue.main)
                .sink { [weak self, weak source] event in
                    guard let self, let source, self.player === source, self.activeItem === item else { return }
                    if event.name == .AVPlayerItemFailedToPlayToEndTime || item.status == .failed {
                        self.failPlayback()
                    } else if self.preparedNext == nil {
                        // A queued transition is handled by currentItem, regardless
                        // of whether its change arrives before or after this event.
                        self.didFinish()
                    }
                }
                .store(in: &playerObservers)
        }
        timeObserver = source.addPeriodicTimeObserver(forInterval: CMTime(seconds: 1, preferredTimescale: 2), queue: .main) { [weak self, weak source] t in
            MainActor.assumeIsolated {
            guard let self, let source, self.player === source, self.activeItem === item,
                  source.currentItem === item, self.pendingResume == nil, self.isPlaying,
                  source.timeControlStatus == .playing, item.status == .readyToPlay else { return }
            let now = t.seconds
            guard now.isFinite else { return }
            let delta = now - self.lastObservedTime
            self.lastObservedTime = now
            if self.isPlaying, delta > 0, delta <= max(2, Double(self.rate) * 2) {
                if let current = self.current {
                    StreakStore.shared.addListeningSeconds(delta / Double(max(0.25, self.rate)), itemID: current.activityID, playbackSeconds: delta)
                }
            }
            self.currentTime = now
            if let id = self.current?.id {
                MediaProgress.shared.update(id: id, seconds: now, duration: self.duration)
            }
            if self.isPlaying, delta > 0, self.duration > 0, now >= self.duration * 0.9,
               let id = self.current?.id, self.completionRecordedID != id {
                if StreakStore.shared.recordMediaCompletion(itemID: self.current?.activityID ?? id, duration: self.duration) {
                    self.completionRecordedID = id
                }
            }
            self.saveProgress(); self.publishNowPlaying()
            AthosAudioWidgetBridge.playerChanged(self, periodic: true)
            }
        }
    }
    private func teardownObserver(keepPlaying: Bool = false) {
        StreakStore.shared.flushListeningProgress()
        playerObservers.removeAll()
        if let o = timeObserver { player?.removeTimeObserver(o); timeObserver = nil }
        if !keepPlaying { player?.pause() }
        activeItem = nil
        preparedNext = nil
        pendingResume = nil
    }
    private func saveProgress() { if let id = current?.id { PlaybackProgress.set(reachedEnd ? 0 : currentTime, for: id) } }
    private func didFinish() {
        guard !reachedEnd, let current, let player else { return }
        MediaProgress.shared.markFinished(current.id)
        if completionRecordedID != current.id,
           StreakStore.shared.recordMediaCompletion(itemID: current.activityID, duration: duration) {
            completionRecordedID = current.id
        }
        PlaybackProgress.set(0, for: current.id)
        if let preparedNext {
            teardownObserver(keepPlaying: true)
            history.append(current)
            // An edit may arrive between the native hand-off and our main-queue
            // callback. Match the recording that actually started by identity.
            let next = preparedNext.homily
            if let index = queue.firstIndex(where: { $0.id == next.id }) { queue.remove(at: index) }
            select(next, context: contextTitle)
            // A failed preloaded item can be discarded by AVQueuePlayer. Show
            // retry on that recording and leave the rest of the queue intact.
            guard player.currentItem === preparedNext.item else {
                failPlayback()
                return
            }
            follow(player, item: preparedNext.item, homily: next)
            isPlaying = playbackRequested && player.timeControlStatus == .playing
            updateNowPlaying()
            return
        }
        reachedEnd = true
        isPlaying = false
        if duration > 0 { currentTime = duration }
        if sleepMode != .endOfTrack, playbackRequested, hasNext {
            // Retry source resolution for an item that could not be prepared.
            nextTrack()
            return
        }
        playbackRequested = false
        if sleepMode == .endOfTrack { setSleep(.off) }
        updateNowPlaying()
    }
    private func configureSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .spokenAudio); try? s.setActive(true)
    }
    private func setupRemoteCommands() {
        guard !commandsReady else { return }; commandsReady = true
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in self?.play(); return .success }
        c.pauseCommand.addTarget { [weak self] _ in self?.pause(); return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in self?.toggle(); return .success }
        c.nextTrackCommand.addTarget { [weak self] _ in self?.nextTrack(); return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in self?.previousTrack(); return .success }
        c.skipForwardCommand.preferredIntervals = [30]
        c.skipForwardCommand.addTarget { [weak self] _ in self?.skip(30); return .success }
        c.skipBackwardCommand.preferredIntervals = [15]
        c.skipBackwardCommand.addTarget { [weak self] _ in self?.skip(-15); return .success }
        c.changePlaybackPositionCommand.addTarget { [weak self] e in
            if let e = e as? MPChangePlaybackPositionCommandEvent { self?.seek(to: e.positionTime) }
            return .success
        }
    }
    // Χρονοδιακόπτης ὕπνου
    func setSleep(_ mode: HomilySleep) {
        sleepTimer?.invalidate(); sleepTimer = nil; sleepDeadline = nil
        let wasStopping = sleepMode == .endOfTrack
        sleepMode = mode
        if wasStopping != (mode == .endOfTrack) { prepareNext() }
        if player != nil { AthosAudioWidgetBridge.playerChanged(self) }
        switch mode {
        case .off: sleepRemaining = nil
        case .endOfTrack: sleepRemaining = nil
        case .minutes(let m):
            let dl = Date().addingTimeInterval(TimeInterval(m * 60))
            sleepDeadline = dl; sleepRemaining = dl.timeIntervalSinceNow
            sleepTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tickSleep() }
            }
        }
    }
    private func tickSleep() {
        guard let dl = sleepDeadline else { return }
        sleepRemaining = max(0, dl.timeIntervalSinceNow)
        if dl.timeIntervalSinceNow <= 0 { fadeOutAndPause(); setSleep(.off) }
    }
    private func fadeOutAndPause() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let steps = 8
            for i in 0..<steps {
                self.player?.volume = Float(steps - i) / Float(steps)
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
            self.pause()
            self.player?.volume = 1
        }
    }

    // Κεφάλαια ἀπὸ ἐνσωματωμένα metadata (ἂν ὑπάρχουν στὸ ἀρχεῖο)
    private func loadChapters(from item: AVPlayerItem, for id: String) {
        let asset = item.asset
        Task { [weak self] in
            let langs = Locale.preferredLanguages
            guard let groups = try? await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: langs),
                  !groups.isEmpty else { return }
            var result: [HomilyChapter] = []
            for g in groups {
                let start = g.timeRange.start.seconds
                let titleItem = g.items.first { $0.commonKey == .commonKeyTitle }
                let title = (try? await titleItem?.load(.stringValue)) ?? nil
                result.append(HomilyChapter(title: title ?? "Κεφάλαιο", startTime: start))
            }
            await MainActor.run {
                guard let self, self.current?.id == id, self.player?.currentItem === item else { return }
                self.chapters = result
            }
        }
    }

    private func updateNowPlaying() {
        publishNowPlaying()
        AthosAudioWidgetBridge.playerChanged(self)
    }

    private func publishNowPlaying() {
        guard let h = current else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: h.title,
            MPMediaItemPropertyArtist: h.speakerByline ?? contextTitle,
            MPMediaItemPropertyAlbumTitle: h.subject,
            MPNowPlayingInfoPropertyExternalContentIdentifier: h.id,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? rate : 0
        ]
        // Keep artwork on every update, including seeking, pausing and queue
        // changes. Replacing the dictionary without this key produces a grey box.
        info[MPMediaItemPropertyArtwork] = AthosNowPlayingArtwork.audio(subject: h.subject)
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

/// Only the episode identifier and display metadata cross the App Group boundary.
@MainActor
enum AthosAudioWidgetBridge {
    private static let dailyKey = "klimax.homily.widgetDaily"
    private static var activeCard: PhoneWidgetCard?
    private static var handlingIntent = false

    static func card(daily: Homily?) -> PhoneWidgetCard? {
        if let activeCard { return activeCard }
        if let recent = LastListened.load()?.homily, playable(recent) {
            return makeCard(recent, source: "Συνέχεια ακρόασης")
        }
        guard let daily, playable(daily) else { return nil }
        // A tap can launch the app in the background before Today has loaded.
        if let data = try? JSONEncoder().encode(daily) {
            UserDefaults.standard.set(data, forKey: dailyKey)
        }
        return makeCard(daily, source: "Ομιλία ημέρας")
    }

    private static func playable(_ item: Homily) -> Bool {
        guard !item.isVideo else { return false }
        if HomilyDownloads.shared.isSaved(item) { return true }
        return item.isAudioAvailable
    }

    static func playerChanged(_ player: HomilyPlayer, periodic: Bool = false) {
        // No disk or WidgetKit work on ordinary player ticks. Re-anchor when a
        // stream reports its duration or resumes after substantial buffering.
        if periodic, let audio = activeCard?.audio, audio.id == player.current?.id,
           audio.duration == player.duration, audio.nextTitle == player.queue.first?.title {
            guard let start = audio.playingSince, player.currentTime > audio.elapsed,
                  abs(audio.elapsed + Date().timeIntervalSince(start) * audio.rate - player.currentTime) > 4
            else { return }
        }
        activeCard = player.current.map {
            let source = player.playbackFailed ? "Η αναπαραγωγή απέτυχε"
                : player.isPlaying ? "Τώρα παίζει" : player.playbackRequested ? "Φόρτωση" : "Σε παύση"
            return makeCard($0, source: source, player: player)
        }
        if !handlingIntent, let card = card(daily: nil) {
            WidgetSharedStore.updateAudio(card, fromIntent: false)
        }
    }

    private static func makeCard(_ item: Homily, source: String, player: HomilyPlayer? = nil) -> PhoneWidgetCard {
        let duration = max(0, player?.duration ?? Double(item.durationSeconds ?? 0))
        let elapsed = max(0, player?.currentTime ?? PlaybackProgress.seconds(for: item.id))
        let audio = WidgetAudioState(
            id: item.id, elapsed: duration > 0 ? min(elapsed, duration) : elapsed,
            duration: duration, rate: Double(player?.rate ?? 1),
            playingSince: player?.isPlaying == true ? Date() : nil,
            isCurrent: player != nil, sleepEnabled: (player?.sleepMode ?? .off) != .off,
            nextTitle: player?.queue.first?.title, reachedEnd: player?.reachedEnd
        )
        return PhoneWidgetCard(
            eyebrow: source, title: item.title, detail: item.speakerNames.first ?? item.subject,
            symbol: "waveform", progress: duration > 0 ? audio.elapsed / duration : 0,
            secondaryDetail: item.subject, backgroundImageFileName: artwork(subject: item.subject), audio: audio
        )
    }

    private static func artwork(subject: String) -> String? {
        guard let directory = WidgetSharedStore.containerURL else { return nil }
        let asset = AthosAudioCoverLibrary.assetName(for: subject)
        let key = Data(asset.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_")
        let name = "widget-audio-\(key).jpg"
        let url = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) { return name }
        let size = CGSize(width: 224, height: 224)
        guard let cover = AthosNowPlayingArtwork.audio(subject: subject)?.image(at: size),
              let data = (cover.preparingThumbnail(of: size) ?? cover).jpegData(compressionQuality: 0.85)
        else { return nil }
        do { try data.write(to: url, options: .atomic); return name }
        catch { return nil }
    }

    // Both the widget's Play button and its cover must resolve the same
    // episode, even before Today has loaded the catalogue on a cold start.
    static func cachedEpisode(id: String) -> (item: Homily, context: String)? {
        if let recent = LastListened.load(), recent.homily.id == id, playable(recent.homily) {
            return (recent.homily, recent.context)
        }
        guard let data = UserDefaults.standard.data(forKey: dailyKey),
              let daily = try? JSONDecoder().decode(Homily.self, from: data),
              daily.id == id, playable(daily) else { return nil }
        return (daily, "Ομιλία ημέρας")
    }

    static func perform(_ action: AthosAudioWidgetIntent.Action, id: String) {
        let player = HomilyPlayer.shared
        handlingIntent = true
        defer {
            handlingIntent = false
            if let card = card(daily: nil) { WidgetSharedStore.updateAudio(card, fromIntent: true) }
        }
        guard let current = player.current else {
            guard action == .play, let episode = cachedEpisode(id: id) else { return }
            player.open(episode.item, context: episode.context)
            return
        }
        // A stale button must never affect a different track in the queue.
        guard current.id == id else { return }
        switch action {
        case .play: player.play()
        case .pause: player.pause()
        case .back: player.skipBackward()
        case .forward: player.skipForward()
        case .speed: player.setRate(player.rate >= 2 ? 0.75 : player.rate + 0.25)
        case .sleep: player.setSleep(player.sleepMode == .off ? .endOfTrack : .off)
        case .next: player.nextTrack()
        }
    }
}

// MARK: - Παλέτα (Paper / Gild)

private enum Pal {
    static let paper  = Paper.bg
    static let card   = Paper.card
    static let ink    = Paper.ink
    static let gild   = Paper.gold
    static let gildSoft = Gild.goldBright
    static let faint  = Paper.inkMute
    static let hair   = Paper.hairline
    static let blueGlass = Color.adaptive(
        Color(red: 0.80, green: 0.90, blue: 1.0),
        Color(red: 0.06, green: 0.16, blue: 0.28)
    )
    static let deepGlass = Color.adaptive(
        Color.white,
        Color(red: 0.05, green: 0.08, blue: 0.13)
    )
}

private struct DidachesSurface: ViewModifier {
    var cornerRadius: CGFloat = 18
    var highlighted = false

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if highlighted {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Pal.blueGlass.opacity(0.25),
                                Pal.deepGlass.opacity(0.70),
                                Pal.gild.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .overlay(
                    shape.stroke(
                        LinearGradient(
                            colors: [
                                Color.adaptive(.white.opacity(0.78), Pal.blueGlass.opacity(0.22)),
                                Pal.hair.opacity(0.82),
                                Color.adaptive(Pal.gild.opacity(0.18), Pal.gild.opacity(0.10))
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.05
                    )
                )
                .shadow(color: Color.adaptive(.black.opacity(0.07), .clear), radius: 16, x: 0, y: 8)
        } else {
            content
                .background(
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Pal.card,
                                Pal.blueGlass.opacity(0.10),
                                Pal.card
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .overlay(shape.stroke(Pal.hair.opacity(0.62), lineWidth: 0.75))
                .shadow(color: Color.adaptive(.black.opacity(0.018), .clear), radius: 3, x: 0, y: 1)
        }
    }
}

private extension View {
    func didachesSurface(cornerRadius: CGFloat = 18, highlighted: Bool = false) -> some View {
        modifier(DidachesSurface(cornerRadius: cornerRadius, highlighted: highlighted))
    }
}

// Διακοσμητικὸς χρυσὸς κανόνας (manuscript)
private struct GoldRule: View {
    var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Pal.gild.opacity(0.35)).frame(height: 1)
            Image(systemName: "seal").font(.system(size: 9)).foregroundStyle(Pal.gild.opacity(0.8))
            Rectangle().fill(Pal.gild.opacity(0.35)).frame(height: 1)
        }
    }
}

// MARK: - Βιβλιοθήκη (θέματα)

struct DidachesLibraryView: View {
    @ObservedObject private var store = HomilyStore.shared
    @State private var query = ""

    private var visibleSubjects: [Subject] {
        let needle = didachesSearchKey(query)
        guard !needle.isEmpty else { return store.subjects }
        return store.subjects.filter { subject in
            didachesSearchKey(subject.name).contains(needle) ||
            subject.episodes.contains { $0.matchesSearch(query) }
        }
    }

    var body: some View {
        ZStack {
            Pal.paper.ignoresSafeArea()
            content
        }
        .navigationTitle("Διδαχές")
        .task { if store.subjects.isEmpty { await store.load() } }
        .tint(Pal.gild)
    }

    @ViewBuilder private var content: some View {
        if store.isLoading && store.subjects.isEmpty {
            ProgressView("Φόρτωση…").tint(Pal.gild)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let err = store.errorText, store.subjects.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(Pal.gild)
                Text("Δεν φορτώθηκαν οι ομιλίες").font(.headline).foregroundStyle(Pal.ink)
                Text(LocalizedStringKey(err)).font(.footnote).foregroundStyle(Pal.faint).multilineTextAlignment(.center)
                Button("Δοκίμασε ξανά") { Task { await store.load() } }.buttonStyle(.borderedProminent).tint(Pal.gild)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    didachesHeader
                        .logosBlockRise(0)
                    quickCards
                        .logosBlockRise(1)
                    searchField
                        .logosBlockRise(2)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(LocalizedStringKey(query.isEmpty ? "ΘΕΜΑΤΑ" : "ΑΠΟΤΕΛΕΣΜΑΤΑ"))
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(3)
                            .foregroundStyle(Pal.gild)
                            .padding(.horizontal, 4)
                            .logosBlockRise(3)

                        if visibleSubjects.isEmpty {
                            emptySearchState
                                .logosBlockRise(4)
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(visibleSubjects) { subject in
                                    NavigationLink { SubjectDetailView(subject: subject) } label: {
                                        SubjectCard(subject: subject)
                                    }
                                    .buttonStyle(CalmCardStyle())
                                }
                            }
                            .logosBlockRise(4)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 78)
                .padding(.bottom, 28)
            }
        }
    }

    private var didachesHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ΔΙΔΑΧΕΣ")
                .font(.system(size: 12, weight: .semibold))
                .tracking(4)
                .foregroundStyle(Pal.gild)
            Text("Λόγοι για την πορεία")
                .font(.system(size: 34, weight: .regular, design: .serif))
                .foregroundStyle(Pal.ink)
            Text("Θέματα, ομιλίες και σύντομα αποσπάσματα για ακρόαση.")
                .font(.system(size: 15, design: .serif))
                .foregroundStyle(Pal.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 14)
        .padding(.horizontal, 4)
    }

    private var quickCards: some View {
        VStack(spacing: 10) {
            ContinueListeningCard()
            DailyClipCard()
        }
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Pal.faint)
            TextField("Αναζήτηση σε θέματα ή ομιλίες…", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(Pal.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Pal.faint.opacity(0.65))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(Pal.card, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Pal.hair, lineWidth: 1))
    }

    private var emptySearchState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 24))
                .foregroundStyle(Pal.gild.opacity(0.75))
            Text("Δεν βρέθηκε διδαχή")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Pal.ink)
            Text("Δοκίμασε άλλη λέξη ή θέμα.")
                .font(.footnote)
                .foregroundStyle(Pal.faint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .didachesSurface()
    }
}

private struct SubjectCard: View {
    @Environment(\.locale) private var locale
    let subject: Subject
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().fill(Pal.gild.opacity(0.13))
                Circle().stroke(Pal.gild.opacity(0.30), lineWidth: 1)
                Image(systemName: themeIcon(subject.name))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Pal.gild)
            }
            .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(subject.name.interfaceGreek)
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Text(locale.athosTalkCount(subject.episodes.count))
                    if let first = subject.episodes.first?.title {
                        Text("•")
                        Text(first)
                            .lineLimit(1)
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(Pal.faint)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Pal.faint.opacity(0.78))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .didachesSurface(cornerRadius: 18)
    }
}

// MARK: - Ὁμιλίες θέματος

struct SubjectDetailView: View {
    @Environment(\.locale) private var locale
    let subject: Subject
    private let player = HomilyPlayer.shared

    private var totalDuration: String {
        let duration = subject.episodes.compactMap(\.durationSeconds).reduce(0, +)
        return duration > 0 ? locale.athosDuration(duration) : locale.orthodox("0λ")
    }

    private func after(_ ep: Homily) -> [Homily] {
        Array(subject.episodes.drop(while: { $0.id != ep.id }).dropFirst())
    }

    private var featuredEpisode: Homily? {
        subject.episodes.first {
            let progress = PlaybackProgress.fraction(for: $0.id, duration: $0.durationSeconds)
            return progress > 0.01 && progress < 0.99 && !$0.isVideo && $0.isAudioAvailable
        } ?? subject.episodes.first(where: { $0.isVideo || $0.isAudioAvailable })
    }

    var body: some View {
        ZStack {
            detailBackdrop
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if let featuredEpisode {
                        ListenNextCard(
                            episode: featuredEpisode,
                            progress: PlaybackProgress.fraction(for: featuredEpisode.id, duration: featuredEpisode.durationSeconds)
                        ) {
                            player.present(featuredEpisode, context: subject.name, upNext: after(featuredEpisode))
                        }
                    }
                    episodeSectionHeader
                    LazyVStack(spacing: 10) {
                        ForEach(Array(subject.episodes.enumerated()), id: \.element.id) { idx, ep in
                            EpisodeRow(index: idx + 1, episode: ep,
                                       progress: PlaybackProgress.fraction(for: ep.id, duration: ep.durationSeconds),
                                       onPlay: { player.present(ep, context: subject.name, upNext: after(ep)) },
                                       onQueue: { player.addToQueue(ep) })
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 34)
            }
        }
        .navigationTitle("Διδαχές")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var detailBackdrop: some View {
        ZStack {
            Pal.paper.ignoresSafeArea()
            LinearGradient(
                colors: [
                    Pal.blueGlass.opacity(0.18),
                    Color.clear,
                    Pal.gild.opacity(0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: themeIcon(subject.name))
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Pal.gild)
                    .frame(width: 58, height: 58)
                    .background(
                        Circle()
                            .fill(Pal.gild.opacity(0.12))
                            .overlay(Circle().stroke(Pal.gild.opacity(0.22), lineWidth: 1))
                    )

                VStack(alignment: .leading, spacing: 7) {
                    Text("ΘΕΜΑ")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(3.4)
                        .foregroundStyle(Pal.gild)
                    Text(subject.name.interfaceGreek)
                        .font(.system(size: 31, weight: .semibold, design: .serif))
                        .foregroundStyle(Pal.ink)
                        .lineSpacing(1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                infoPill("\(subject.episodes.count)", "ομιλίες", icon: "rectangle.stack.fill")
                infoPill(totalDuration, "σύνολο", icon: "clock.fill")
            }

            if let first = subject.episodes.first {
                Text("Ξεκίνα από το «\(first.title)» ή συνέχισε εκεί που έμεινες.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Pal.faint)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .didachesSurface(cornerRadius: 26, highlighted: true)
    }

    private var episodeSectionHeader: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ΟΜΙΛΙΕΣ")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(3.2)
                    .foregroundStyle(Pal.gild)
                Text("Διάλεξε μάθημα")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(Pal.ink)
            }
            Spacer()
            Text(totalDuration)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Pal.faint)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private func infoPill(_ value: String, _ label: String, icon: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Pal.gild)
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Pal.ink)
            Text(LocalizedStringKey(label))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Pal.faint)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(Pal.ink.opacity(0.045), in: Capsule())
        .overlay(Capsule().stroke(Pal.hair.opacity(0.75), lineWidth: 1))
    }
}

private struct ListenNextCard: View {
    let episode: Homily
    let progress: Double
    let action: () -> Void

    private var label: String {
        progress > 0.01 && progress < 0.99 ? "ΣΥΝΕΧΙΣΕ" : "ΠΡΩΤΗ ΟΜΙΛΙΑ"
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Pal.gild)
                    Image(systemName: episode.isVideo ? "play.rectangle.fill" : "play.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: episode.isVideo ? 0 : 1)
                }
                .frame(width: 50, height: 50)
                .shadow(color: Pal.gild.opacity(0.22), radius: 10, y: 4)

                VStack(alignment: .leading, spacing: 5) {
                    Text(LocalizedStringKey(label))
                        .font(.system(size: 10, weight: .bold))
                        .tracking(2.4)
                        .foregroundStyle(Pal.gild)
                    Text(episode.title)
                        .font(.system(size: 18, weight: .semibold, design: .serif))
                        .foregroundStyle(Pal.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 8) {
                        if let d = episode.durationSeconds {
                            Label(timeLabel(Double(d)), systemImage: "clock")
                        }
                        if progress > 0.01 && progress < 0.99 {
                            Text("\(Int(progress * 100))%")
                        }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Pal.faint)

                    if progress > 0.01 && progress < 0.99 && !episode.isVideo {
                        ProgressBar(fraction: progress)
                            .frame(height: 4)
                            .padding(.top, 3)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .didachesSurface(cornerRadius: 22, highlighted: true)
        }
        .buttonStyle(CalmCardStyle())
    }
}

private struct EpisodeRow: View {
    let index: Int
    let episode: Homily
    let progress: Double
    var onPlay: () -> Void = {}
    var onQueue: () -> Void = {}
    @ObservedObject private var downloads = HomilyDownloads.shared

    private var isDownloaded: Bool {
        downloads.state(id: episode.id, remote: episode.audioURL) == .downloaded
    }

    var body: some View {
        HStack(spacing: 12) {
            numberBadge

            VStack(alignment: .leading, spacing: 6) {
                Text(episode.title)
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    if let d = episode.durationSeconds {
                        Label(timeLabel(Double(d)), systemImage: "clock")
                    }
                    if let speaker = episode.speaker, !speaker.isEmpty {
                        Text(speaker).lineLimit(1)
                    }
                    if episode.isVideo { tag("βίντεο") }
                    if episode.isShort == true { tag("σύντομο") }
                    if isDownloaded {
                        Image(systemName: "arrow.down.circle.fill").foregroundStyle(Pal.gild)
                    }
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(Pal.faint)
            }

            Spacer(minLength: 8)

            Menu { menuContent } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Pal.faint)
                    .frame(width: 30, height: 34)
                    .contentShape(Rectangle())
            }

            Image(systemName: episode.isAudioAvailable || episode.isVideo ? (episode.isVideo ? "play.rectangle.fill" : "play.fill") : "externaldrive.badge.exclamationmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Pal.gild))
                .shadow(color: Pal.gild.opacity(0.20), radius: 8, y: 3)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .didachesSurface(cornerRadius: 18)
        .mediaProgressRow(id: episode.id, duration: Double(episode.durationSeconds ?? 0))
        .contentShape(Rectangle())
        .onTapGesture {
            if episode.isVideo || episode.isAudioAvailable { onPlay() }
        }
    }

    @ViewBuilder private var menuContent: some View {
        if episode.isVideo || episode.isAudioAvailable {
            Button { onPlay() } label: { Label("Αναπαραγωγή τώρα", systemImage: "play.fill") }
        }
        if !episode.isVideo {
            if episode.isAudioAvailable {
                Button { onQueue() } label: { Label("Προσθήκη στην ουρά", systemImage: "plus") }
                Divider()
                switch downloads.state(id: episode.id, remote: episode.audioURL) {
                case .none:
                    Button {
                        downloads.download(episode)
                    } label: { Label("Λήψη", systemImage: "arrow.down.circle") }
                case .downloading:
                    Label("Γίνεται λήψη…", systemImage: "arrow.down.circle")
                case .downloaded:
                    Button(role: .destructive) {
                        downloads.remove(id: episode.id, remote: episode.audioURL)
                    } label: { Label("Διαγραφή λήψης", systemImage: "trash") }
                }
            } else {
                Label("Δεν έχει συνδεθεί το αρχείο ήχου", systemImage: "externaldrive.badge.exclamationmark")
            }
        }
    }

    private var numberBadge: some View {
        ZStack {
            Circle().fill(Pal.gild.opacity(progress > 0.99 && !episode.isVideo ? 0.18 : 0.08))
            Circle().stroke(Pal.gild.opacity(0.28), lineWidth: 1)
            if progress > 0.99 && !episode.isVideo {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Pal.gild)
            } else {
                Text("\(index)")
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundStyle(Pal.gild)
            }
        }
        .frame(width: 38, height: 38)
    }

    private func tag(_ t: String) -> some View {
        Text(LocalizedStringKey(t)).font(.caption2).padding(.horizontal, 6).padding(.vertical, 1)
            .background(Capsule().fill(Pal.gild.opacity(0.15))).foregroundStyle(Pal.gild)
    }
}

// MARK: - Player

/// Decide at touch-down so a flick through a long queue cannot also close the
/// player when it reaches the first row. Keep native sliders and reorder handles.
private struct HomilyMinimizeGesture: UIGestureRecognizerRepresentable {
    let update: (_ distance: CGFloat, _ finished: Bool, _ minimize: Bool) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var ancestor = touch.view
            while let view = ancestor {
                if view is UISlider || view is MPVolumeView { return false }
                if let scroll = view as? UIScrollView {
                    if scroll.contentOffset.y + scroll.adjustedContentInset.top > 1 { return false }
                    if scroll is UICollectionView || scroll is UITableView {
                        let point = touch.location(in: scroll)
                        let rtl = scroll.effectiveUserInterfaceLayoutDirection == .rightToLeft
                        let trailing = rtl ? point.x - scroll.bounds.minX : scroll.bounds.maxX - point.x
                        if trailing < 44 { return false }
                    }
                }
                if view === gestureRecognizer.view { break }
                ancestor = view.superview
            }
            return true
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: nil)
            return velocity.y > abs(velocity.x) * 1.3
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let scroll = other.view as? UIScrollView else { return false }
            return other === scroll.panGestureRecognizer
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let distance = recognizer.translation(in: nil).y
        switch recognizer.state {
        case .began, .changed:
            update(distance, false, false)
        case .ended:
            let flick = distance >= 24 && recognizer.velocity(in: nil).y > 650
            update(distance, true, distance >= 96 || flick)
        case .cancelled, .failed:
            update(0, true, false)
        default: break
        }
    }
}

struct HomilyPlayerView: View {
    let episode: Homily
    let context: String
    let openPage: ((AthosAudioPage) -> Void)?
    @ObservedObject private var player = HomilyPlayer.shared
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var scrubbing = false
    @State private var scrubValue = 0.0
    @State private var showQueue = false
    @State private var noteDraft: NotebookSourceNoteDraft?
    @State private var openedEpisode = false
    @State private var pullDown: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let speeds: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]

    init(episode: Homily, context: String, initiallyShowingQueue: Bool = false,
         openPage: ((AthosAudioPage) -> Void)? = nil) {
        self.episode = episode
        self.context = context
        self.openPage = openPage
        _showQueue = State(initialValue: initiallyShowingQueue)
    }

    private var shown: Homily { episode.isVideo ? episode : (player.current ?? episode) }
    private var shownContext: String { episode.isVideo ? context : player.contextTitle }
    private var tone: Color { AthosPodcastStyle.tone(for: AthosAudioCoverLibrary.assetName(for: shown.subject)) }
    private var displayTime: Double { scrubbing ? scrubValue : player.currentTime }

    var body: some View {
        GeometryReader { geometry in
            // Only the queue scrolls. In landscape the controls fit alongside it.
            let landscape = geometry.size.height < 500 && geometry.size.width > geometry.size.height
            let layout = landscape
                ? AnyLayout(HStackLayout(alignment: .bottom, spacing: 0))
                : AnyLayout(VStackLayout(spacing: 0))
            VStack(spacing: 0) {
                minimizeButton
                layout {
                    playerPanel.frame(maxWidth: .infinity, maxHeight: .infinity)
                    if episode.isVideo {
                        Button {
                            if let url = episode.youtubeURL { openURL(url) }
                        } label: {
                            Label("Άνοιγμα στο YouTube", systemImage: "play.rectangle.fill")
                                .font(.headline).padding(18)
                        }
                    } else {
                        playerControls.fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.bottom, 12)
            .frame(maxWidth: landscape ? .infinity : 600)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .offset(y: pullDown)
        .foregroundStyle(.white).tint(.white)
        .background {
            ZStack {
                tone
                LinearGradient(colors: [.white.opacity(0.14), .clear, .black.opacity(0.30)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }.ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .gesture(HomilyMinimizeGesture { distance, finished, minimize in
            if minimize {
                dismiss()
            } else if finished {
                withAnimation(.snappy(duration: 0.22)) { pullDown = 0 }
            } else if !reduceMotion {
                pullDown = min(72, max(0, distance) * 0.55)
            }
        })
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("athos.player.fullscreen")
        .onAppear {
            // A widget can open the player directly. Returning from a note must
            // keep the current track, even after jumping through the queue.
            guard !openedEpisode, !episode.isVideo else { return }
            openedEpisode = true
            if player.current?.id != episode.id { player.open(episode, context: context) }
        }
        .sheet(item: $noteDraft) { draft in
            NotebookSourceNoteSheet(draft: draft).presentationDetents([.medium, .large])
        }
    }

    private var playerPanel: some View {
        VStack(spacing: 0) {
            if showQueue {
                queuePanel.frame(maxHeight: .infinity)
            } else {
                AthosPodcastCover(title: shown.subject, showsTitle: false, fades: false)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.24), radius: 20, y: 12)
                    .frame(maxWidth: 360, maxHeight: 360)
                    .padding(.horizontal, 32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 8)
                    .layoutPriority(-1)
                titleBlock.padding(.horizontal, 28).padding(.top, 20).padding(.bottom, 12)
            }
        }
    }

    private var playerControls: some View {
        VStack(spacing: 0) {
            if player.playbackFailed {
                HStack(spacing: 12) {
                    Text("Η αναπαραγωγή απέτυχε.").font(.subheadline)
                    Button("Ξανά") { player.play() }
                        .font(.subheadline.bold()).frame(minHeight: 44)
                        .accessibilityLabel("Δοκιμή ξανά")
                        .accessibilityIdentifier("athos.audio.retry")
                }
                .padding(.horizontal, 22)
            } else if !showQueue {
                scrubber.padding(.horizontal, 28)
            }
            transport.padding(.horizontal, 22).padding(.top, 8)
            HStack(spacing: 12) {
                Image(systemName: "speaker.fill").font(.caption)
                AthosPodcastVolume().frame(height: 28)
                Image(systemName: "speaker.wave.3.fill").font(.caption)
            }
            .foregroundStyle(.white.opacity(0.55))
            .padding(.horizontal, 28).padding(.top, showQueue ? 10 : 20)
            HStack(spacing: 64) {
                AthosPodcastAirPlay().frame(width: 44, height: 44)
                    .accessibilityLabel("AirPlay")
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { showQueue.toggle() }
                } label: {
                    Image(systemName: showQueue ? "list.bullet.rectangle.fill" : "list.bullet")
                        .font(.system(size: 22)).frame(width: 44, height: 44)
                        .foregroundStyle(.white.opacity(showQueue ? 1 : 0.6))
                }
                .accessibilityLabel(LocalizedStringKey(showQueue ? "Εμφάνιση εξωφύλλου" : "Τι ακολουθεί"))
                .accessibilityIdentifier("athos.player.toggleQueue")
            }
            .padding(.top, 12)
        }
    }

    private var minimizeButton: some View {
        Button { dismiss() } label: {
            Capsule().fill(.white.opacity(0.4)).frame(width: 36, height: 5)
                .frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ελαχιστοποίηση αναπαραγωγής")
        .accessibilityIdentifier("athos.player.close")
    }

    private var titleBlock: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                currentTitle
                currentSpeaker
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            optionsMenu
        }
    }

    private var currentTitle: some View {
        Button {
            openPage?(.subject(shown.subject, episodeID: shown.id, visit: UUID()))
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                if !showQueue {
                    HStack(spacing: 5) {
                        Text(shown.subject.interfaceGreek).tracking(1).lineLimit(1)
                        Image(systemName: "chevron.right").imageScale(.small)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.72))
                }
                Text(shown.title)
                    .font(.system(size: showQueue ? 17 : 22, weight: .semibold))
                    .lineLimit(showQueue ? 2 : 3)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: showQueue ? 32 : 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(openPage == nil || episode.isVideo)
        .accessibilityIdentifier("athos.player.topic")
        .accessibilityHint("Άνοιγμα θέματος \(shown.subject.interfaceGreek)")
    }

    @ViewBuilder private var currentSpeaker: some View {
        if let openPage, let first = shown.speakerNames.first, !episode.isVideo {
            if shown.speakerNames.count == 1 {
                Button { openPage(.speaker(first)) } label: { speakerCredit }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("athos.player.speaker")
                    .accessibilityHint("Άνοιγμα σελίδας ομιλητή")
            } else {
                Menu {
                    ForEach(shown.speakerNames, id: \.self) { name in
                        Button(name.interfaceGreek) { openPage(.speaker(name)) }
                    }
                } label: { speakerCredit }
                .accessibilityIdentifier("athos.player.speaker")
                .accessibilityHint("Επιλογή ομιλητή")
            }
        } else {
            speakerCredit
        }
    }

    private var speakerCredit: some View {
        HStack(spacing: 8) {
            AthosSpeakerPortraits(episode: shown, size: showQueue ? 26 : 34)
            Text(shown.speakerByline ?? shownContext.interfaceGreek)
                .font(.system(size: showQueue ? 14 : 16))
                .foregroundStyle(.white.opacity(0.82))
                .lineLimit(shown.speakerNames.count > 1 ? 3 : 2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.leading)
            if shown.speakerByline != nil && openPage != nil {
                Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(minHeight: showQueue ? 36 : 44)
        .contentShape(Rectangle())
    }

    private var optionsMenu: some View {
        Menu {
            if !shown.isVideo && shown.isAudioAvailable {
                AthosAudioFavoriteButton(episode: shown, inMenu: true)
            }
            Button("Προηγούμενη ομιλία", systemImage: "backward.end.fill") { player.previousTrack() }
            Button("Επόμενη ομιλία", systemImage: "forward.end.fill") { player.nextTrack() }.disabled(!player.hasNext)
            Button("Σημείωση αποσπάσματος", systemImage: "note.text.badge.plus") { noteDraft = makeCurrentClipNoteDraft() }
            HomilyDownloadButton(homily: shown, compact: false, tint: .white, muted: .white.opacity(0.6))
            if !player.chapters.isEmpty {
                Menu("Κεφάλαια") {
                    ForEach(player.chapters) { chapter in
                        Button(chapter.title) { player.jumpTo(chapter) }
                    }
                }
            }
            Button("Διακοπή και κλείσιμο", systemImage: "stop.fill") { player.stop(); dismiss() }
        } label: {
            Image(systemName: "ellipsis").font(.system(size: 16, weight: .bold))
                .frame(width: 30, height: 30).background(.white.opacity(0.16), in: Circle())
                .frame(width: 44, height: 44)
        }.accessibilityLabel("Επιλογές ομιλίας")
    }

    private var scrubber: some View {
        VStack(spacing: 0) {
            AthosPodcastScrubber(value: Binding(get: { displayTime }, set: { scrubValue = $0 }),
                   duration: player.duration,
                   onEditing: { editing in
                       if editing { scrubValue = player.currentTime }
                       scrubbing = editing
                       if !editing { player.seek(to: scrubValue) }
                   })
                .frame(height: 28)
            HStack {
                Text(timeLabel(displayTime))
                Spacer()
                Text("−\(timeLabel(max(0, player.duration - displayTime)))")
            }
            .font(.system(size: 11)).monospacedDigit().foregroundStyle(.white.opacity(0.5))
        }
    }

    private var transport: some View {
        HStack(spacing: 0) {
            Menu {
                ForEach(speeds, id: \.self) { rate in
                    Button { player.setRate(rate) } label: {
                        Label(String(format: "%g×", rate), systemImage: player.rate == rate ? "checkmark" : "")
                    }
                }
            } label: {
                Text(String(format: "%g×", player.rate)).font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.65)).frame(maxWidth: .infinity, minHeight: 52)
            }.accessibilityLabel("Ταχύτητα αναπαραγωγής")
            Button { player.skip(-15) } label: {
                Image(systemName: "gobackward.15").font(.system(size: 28))
                    .frame(maxWidth: .infinity, minHeight: 60)
            }.accessibilityLabel("Πίσω 15 δευτερόλεπτα")
            .disabled(player.playbackFailed)
            Button { player.toggle() } label: {
                Image(systemName: player.playbackSymbol)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(tone)
                    .frame(width: 72, height: 72).background(.white, in: Circle())
                    .frame(maxWidth: .infinity, minHeight: 80)
            }.accessibilityLabel(player.playbackLabel)
            Button { player.skip(30) } label: {
                Image(systemName: "goforward.30").font(.system(size: 28))
                    .frame(maxWidth: .infinity, minHeight: 60)
            }.accessibilityLabel("Μπροστά 30 δευτερόλεπτα")
            .disabled(player.playbackFailed)
            Menu {
                Button("Ανενεργό") { player.setSleep(.off) }
                ForEach([5, 10, 15, 30, 60], id: \.self) { minutes in
                    Button("\(minutes) λεπτά") { player.setSleep(.minutes(minutes)) }
                }
                Button("Στο τέλος του ηχητικού") { player.setSleep(.endOfTrack) }
            } label: {
                Image(systemName: player.sleepMode == .off ? "moon.zzz" : "moon.zzz.fill")
                    .font(.system(size: 19)).foregroundStyle(.white.opacity(0.65))
                    .frame(maxWidth: .infinity, minHeight: 52)
            }.accessibilityLabel("Χρονοδιακόπτης ύπνου")
        }.buttonStyle(.plain)
    }

    private var queuePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AthosPodcastCover(title: shown.subject, showsTitle: false, fades: false)
                    .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 5))
                VStack(alignment: .leading, spacing: 0) {
                    currentTitle
                    currentSpeaker
                }
                Spacer(minLength: 0)
                optionsMenu
            }
            .padding(.top, 4)
            HStack {
                Text("Τι ακολουθεί").font(.system(size: 17, weight: .medium))
                Spacer()
                if !player.queue.isEmpty {
                    Button("Καθαρισμός") { player.clearQueue() }.font(.system(size: 15))
                }
            }.frame(minHeight: 40)
            if player.queue.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "text.line.first.and.arrowtriangle.forward").font(.title2)
                    Text("Η ουρά είναι άδεια").font(.headline)
                    Text("Πρόσθεσε ομιλίες για να συνεχίσεις την ακρόαση.").font(.subheadline)
                }
                .foregroundStyle(.white.opacity(0.6)).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(player.queue) { item in
                        queueRow(item)
                            .contextMenu { Button("Αφαίρεση από την ουρά", systemImage: "minus.circle") { player.removeFromQueue(item) } }
                            .listRowBackground(Color.clear).listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 7, leading: 0, bottom: 7, trailing: 0))
                    }
                    .onMove { player.moveInQueue(from: $0, to: $1) }
                }
                .listStyle(.plain).scrollContentBackground(.hidden)
                .environment(\.editMode, .constant(.active))
                .id(shown.id)
            }
        }.padding(.horizontal, 22)
    }

    private func queueRow(_ item: Homily) -> some View {
        Button {
            player.playQueued(item)
        } label: {
            HStack(spacing: 12) {
                AthosPodcastCover(title: item.subject, showsTitle: false, fades: false)
                    .frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.system(size: 16)).lineLimit(2)
                    HStack(spacing: 6) {
                        if let speaker = item.speakerByline { Text(speaker).lineLimit(1) }
                        if let duration = item.durationSeconds {
                            Text(timeLabel(Double(duration))).monospacedDigit().fixedSize()
                        }
                    }
                    .font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Αναπαραγωγή τώρα")
        .accessibilityIdentifier("athos.player.queue.\(item.id)")
    }

    private func makeCurrentClipNoteDraft() -> NotebookSourceNoteDraft? {
        guard !shown.isVideo, let url = shown.audioURL else { return nil }
        let start = max(0, displayTime)
        let end = min(player.duration > 0 ? player.duration : start + 15, start + 15)
        return NotebookSourceNoteDraft(
            title: shown.title,
            category: .didaches,
            anchor: NotebookAnchor(
                kind: .didaches,
                title: shown.title,
                excerpt: shown.hook ?? "Απόσπασμα \(timeLabel(start)) έως \(timeLabel(end))",
                routeValue: shown.id,
                startTime: start,
                endTime: end,
                audioUrl: url.absoluteString,
                contextTitle: shownContext
            )
        )
    }
}

// MARK: - «Σήμερα»: Συνέχισε + Ἀπόσπασμα ἡμέρας

enum LastListened {
    private static let key = "klimax.homily.lastListened"
    struct Snapshot: Codable { let homily: Homily; let context: String }
    static func save(_ homily: Homily, context: String) {
        if let data = try? JSONEncoder().encode(Snapshot(homily: homily, context: context)) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
    static func load() -> Snapshot? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }
}

/// A planner tap opens the same recording and sequence that its preview described.
struct PlannerAudioSuggestion {
    enum Reason { case resume, next, suggested }
    let homily: Homily
    let context: String
    let queue: [Homily]
    let reason: Reason
    let resumeSeconds: Double

    // The catalogue is in Athos Audio album order. Only the download manager's
    // current index can authorize a local file, never a path from last session.
    static func resolve(catalogue: [Homily], downloads: [Homily], offline: Bool,
                        recent: Homily?, queued: [Homily], positions: [String: Double],
                        completedIDs: Set<String>, failedID: String?, playingID: String?, day: Int,
                        isFinished: (String) -> Bool) -> [Self] {
        let local = Dictionary(downloads.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var byID: [String: Homily] = [:]
        let ordered = (catalogue + downloads).filter { item in
            guard !item.isVideo, byID[item.id] == nil else { return false }
            byID[item.id] = item
            return true
        }
        func available(_ episode: Homily) -> Homily? {
            guard episode.id != failedID else { return nil }
            // MediaProgress awards completion at 90%. Keep the pause button
            // attached to the live recording until playback actually stops.
            if episode.id != playingID, completedIDs.contains(episode.id) || isFinished(episode.id) { return nil }
            if let saved = local[episode.id], !saved.isVideo, saved.audioURL?.isFileURL == true { return saved }
            guard !offline, episode.audioURL?.isFileURL == false else { return nil }
            return episode
        }
        func position(_ episode: Homily) -> Double {
            guard let seconds = positions[episode.id], seconds.isFinite, seconds > 1,
                  seconds < Double(Int.max) else { return 0 }
            return seconds
        }
        func following(_ item: Homily) -> [Homily] {
            let album = ordered.filter { $0.subject == item.subject }
            guard let index = album.firstIndex(of: item) else { return [] }
            return album.dropFirst(index + 1).compactMap(available)
        }
        func pick(_ item: Homily, _ reason: Reason, queue: [Homily]? = nil) -> Self {
            let seconds = position(item)
            return Self(homily: item, context: item.subject, queue: queue ?? following(item),
                        reason: seconds > 0 ? .resume : reason, resumeSeconds: seconds)
        }

        func continuation() -> Self? {
            if let recent, !recent.isVideo {
                let last = byID[recent.id] ?? recent
                var seen = Set([last.id])
                let upcoming = queued.compactMap { track in
                    seen.insert(track.id).inserted ? byID[track.id].flatMap(available) : nil
                }
                if byID[last.id] != nil, let item = available(last) {
                    return pick(item, .resume, queue: queued.isEmpty ? nil : upcoming)
                }
                // Honor a custom queue within the last theme, then use album order.
                if let index = upcoming.firstIndex(where: { $0.subject == last.subject }) {
                    return pick(upcoming[index], .next, queue: Array(upcoming.dropFirst(index + 1)))
                }
                let remainder = following(last)
                if let next = remainder.first { return pick(next, .next, queue: Array(remainder.dropFirst())) }
                if let next = upcoming.first { return pick(next, .next, queue: Array(upcoming.dropFirst())) }
            }
            for item in ordered where position(item) > 0 {
                if let partial = available(item) { return pick(partial, .resume) }
            }
            return nil
        }
        // The second page should offer something new even when the daily
        // pick happens to be the very episode the listener is resuming.
        let pool = ordered.compactMap(available).sorted { $0.id < $1.id }
        guard !pool.isEmpty else { return [] }
        let dayIndex = max(0, day)
        let first = continuation() ?? pick(pool[dayIndex % pool.count], .suggested)
        let others = pool.filter { $0.id != first.homily.id }
        guard !others.isEmpty else { return [first] }
        let unstarted = others.filter { position($0) == 0 }
        let choices = unstarted.isEmpty ? others : unstarted
        return [first, pick(choices[dayIndex % choices.count], .suggested)]
    }
}

@MainActor
extension PlannerAudioSuggestion {
    static func current(on date: Date = Date(), completedIDs: Set<String> = []) -> [Self] {
        let player = HomilyPlayer.shared
        let catalogue = HomilyStore.shared.audioIndex.episodes
        let downloads = HomilyDownloads.shared.downloadedEpisodes(in: catalogue)
        var positions = PlaybackProgress.positions
        if let current = player.current { positions[current.id] = player.currentTime }
        return resolve(catalogue: catalogue, downloads: downloads, offline: AthosConnection.shared.isOffline,
                       recent: player.current ?? LastListened.load()?.homily, queued: player.queue,
                       positions: positions, completedIDs: completedIDs,
                       failedID: player.playbackFailed ? player.current?.id : nil,
                       playingID: player.playbackRequested ? player.current?.id : nil,
                       day: Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0,
                       isFinished: MediaProgress.shared.isFinished)
    }

    func play(present: Bool = true) {
        let player = HomilyPlayer.shared
        if let current = player.current, current.id == homily.id {
            // Reopening now-playing must not reset a manually edited queue.
            if present { player.fullScreenHomily = current }
            if !player.playbackRequested { player.open(homily, context: player.contextTitle) }
        } else {
            player.present(homily, context: context, upNext: queue, showPlayer: present)
        }
    }
}

@MainActor
final class DailyClipStore: ObservableObject {
    @Published var clip: Homily?
    private static let q = """
    *[_type=="homily" && (isShort==true || durationSeconds<=240 || title match "Κλιπ")]{
      _id,title,episodeNumber,audioUrl,durationSeconds,hook,isShort,topic,youtubeVideoId,mediaType,"seriesTitle":series->title
    }
    """
    nonisolated private static func select(from entries: [Homily], day: Int) -> Homily? {
        let pool = entries.filter {
            !$0.isVideo && ($0.isShort == true || (1...240).contains($0.durationSeconds ?? 0)
                || $0.hasClipLabel)
        }.map(\.cleanedAudioMetadata).filter(\.isAudioAvailable).sorted { $0.id < $1.id }
        guard !pool.isEmpty else { return nil }
        return pool[day % pool.count]
    }

    func load() async {
        guard clip == nil else { return }
        let day = Int(Date().timeIntervalSince1970 / 86400)
        // Publish a real recommendation before attempting an anonymous refresh.
        clip = await Task.detached(priority: .utility) {
            Self.select(from: AthosAudioFeed.entries, day: day)
        }.value
        let req = URLRequest(url: Sanity.queryURL(Self.q), timeoutInterval: 10)
        guard let (data, response) = try? await URLSession.shared.data(for: req),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let entries = try? JSONDecoder().decode(SanityResult.self, from: data).result,
              let refreshed = Self.select(from: entries, day: day) else { return }
        clip = refreshed
    }
}

// Κάρτα «Συνέχισε ἀπ' ὅπου ἔμεινες»
struct ContinueListeningCard: View {
    @State private var snap = LastListened.load()
    private let player = HomilyPlayer.shared
    var body: some View {
        if let s = snap {
            Button { player.present(s.homily, context: s.context) } label: { body(for: s) }
                .buttonStyle(.plain)
                .onAppear { snap = LastListened.load() }
        }
    }
    private func body(for s: LastListened.Snapshot) -> some View {
        let prog = PlaybackProgress.fraction(for: s.homily.id, duration: s.homily.durationSeconds)
        return VStack(alignment: .leading, spacing: 10) {
            Label("Συνέχισε", systemImage: "play.circle.fill").font(.caption.weight(.semibold)).foregroundStyle(Pal.gild)
            Text(s.homily.title).font(.system(.headline, design: .serif)).foregroundStyle(Pal.ink).lineLimit(2)
            Text(s.context).font(.caption).foregroundStyle(Pal.faint)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Pal.gild.opacity(0.15)).frame(height: 4)
                    Capsule().fill(Pal.gild).frame(width: max(4, g.size.width * prog), height: 4)
                }
            }.frame(height: 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .didachesSurface(cornerRadius: 18, highlighted: true)
    }
}

// Κάρτα «Ἀπόσπασμα τῆς ἡμέρας»
struct DailyClipCard: View {
    @ObservedObject private var store = HomilyStore.shared
    private let player = HomilyPlayer.shared

    private var clip: Homily? {
        let pool = store.subjects
            .flatMap(\.episodes)
            .filter { !$0.isVideo && $0.isAudioAvailable }
            .sorted { $0.id < $1.id }
        guard !pool.isEmpty else { return nil }
        let day = Int(Date().timeIntervalSince1970 / 86400)
        return pool[day % pool.count]
    }

    var body: some View {
        Group {
            if let clip {
                Button { player.present(clip, context: "Απόσπασμα της ημέρας") } label: { body(for: clip) }
                    .buttonStyle(.plain)
            }
        }
    }
    private func body(for clip: Homily) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Pal.gild.opacity(0.12))
                Image(systemName: "sparkles").font(.system(size: 20)).foregroundStyle(Pal.gild)
            }.frame(width: 50, height: 50)
            VStack(alignment: .leading, spacing: 3) {
                Text("Απόσπασμα της ημέρας").font(.caption.weight(.semibold)).foregroundStyle(Pal.gild)
                Text(clip.title).font(.system(.subheadline, design: .serif)).foregroundStyle(Pal.ink).lineLimit(2)
                if let d = clip.durationSeconds {
                    Text(timeLabel(Double(d))).font(.caption2).foregroundStyle(Pal.faint)
                }
            }
            Spacer(minLength: 6)
            Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(Pal.gild)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .didachesSurface(cornerRadius: 18)
    }
}

#Preview { DidachesLibraryView() }
