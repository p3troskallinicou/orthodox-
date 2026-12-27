//
//  HomilyMiniPlayer.swift
//  Klimax
//
//  Ἡ σταθερὴ μπάρα ἀναπαραγωγῆς ποὺ κάθεται πάνω ἀπὸ τὸ tab bar καὶ μένει
//  ὁρατὴ σὲ ΚΑΘΕ ὀθόνη ὅσο παίζει μία ὁμιλία, μαζὶ μὲ τὴν πλήρη ὀθόνη, τὴν
//  οὐρά, καὶ τὶς λήψεις offline. Ὅλα δένουν μὲ τὸν ὑπάρχοντα HomilyPlayer.shared.
//
//  Σύνδεση: στὸ RootView, ἡ μπάρα μπαίνει σὲ «.tabViewBottomAccessory» (iOS 26),
//  ὥστε νὰ κάθεται ΠΑΝΩ ἀπὸ τὸ γυάλινο tab bar, ὄχι πάνω του.
//

import SwiftUI
import AVFoundation
// MARK: - Βοηθητικοὶ τύποι

enum HomilySleep: Equatable {
    case off
    case minutes(Int)
    case endOfTrack
}

struct HomilyChapter: Identifiable {
    let id = UUID()
    let title: String
    let startTime: Double
}

// MARK: - Σταθερὴ μπάρα (mini player)
//
//  Στὸ iOS 26 μπαίνει μέσα στὸ tabViewBottomAccessory (RootView), ποὺ τῆς δίνει
//  μόνο του τὸ γυαλὶ καὶ τὴ σωστὴ θέση ΠΑΝΩ ἀπὸ τὸ tab bar, ὅπως τὸ Apple Music.
//  Στὶς παλιότερες ἐκδόσεις τυλίγεται μόνη της σὲ γυαλί (glassWrapped).

struct HomilyMiniBar: View {
    @Environment(\.locale) private var locale
    @ObservedObject private var player = HomilyPlayer.shared
    // Resolve against the page, outside the native glass accessory's vibrancy.
    let appearance: ColorScheme
    var glassWrapped: Bool = false

    private var ink: Color { appearance == .dark ? .white : Color(red: 0.12, green: 0.11, blue: 0.09) }

    var body: some View {
        if let h = player.current {
            let row = HStack(spacing: 0) {
                Button { player.fullScreenHomily = h } label: {
                    HStack(spacing: 8) {
                        AthosPodcastCover(title: h.subject, showsTitle: false, fades: false)
                            .frame(width: 38, height: 38)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                        VStack(alignment: .leading, spacing: 1) {
                            Text(h.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(ink)
                            Text(player.playbackFailed ? locale.orthodox("Η αναπαραγωγή απέτυχε") : (h.speakerByline ?? player.contextTitle.interfaceGreek))
                                .font(.system(size: 11))
                                .foregroundStyle(ink.opacity(0.65))
                        }
                        .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Άνοιγμα πλήρους οθόνης αναπαραγωγής")
                .contextMenu {
                    Button("Διακοπή αναπαραγωγής", systemImage: "stop.fill") { player.stop() }
                }

                Button { player.toggle() } label: {
                    Image(systemName: player.playbackSymbol)
                        .font(.system(size: 16))
                        .foregroundStyle(ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.playbackLabel)

                Button { player.skip(30) } label: {
                    Image(systemName: "goforward.30")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ink.opacity(0.65))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Μπροστά 30 δευτερόλεπτα")
                .disabled(player.playbackFailed)

                Button { player.stop() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(ink.opacity(0.75))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Διακοπή και κλείσιμο αναπαραγωγής")
                .accessibilityIdentifier("athos.audio.mini.close")
            }
            .padding(.leading, 12)
            .padding(.trailing, 4)
            .frame(maxWidth: .infinity, minHeight: 52)

            if glassWrapped {
                row
                    .klimaxLiquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous), interactive: false)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                row
            }
        }
    }
}

// MARK: - Οὐρά «Τί ἀκολουθεῖ» + Κεφάλαια

struct QueueSheet: View {
    @ObservedObject private var player = HomilyPlayer.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if !player.chapters.isEmpty {
                    Section("Κεφάλαια") {
                        ForEach(player.chapters) { ch in
                            Button {
                                player.jumpTo(ch); dismiss()
                            } label: {
                                HStack {
                                    Text(ch.title).foregroundStyle(Paper.ink)
                                    Spacer()
                                    Text(timeLabel(ch.startTime)).foregroundStyle(Paper.inkMute)
                                }
                            }
                        }
                    }
                }

                Section("Τι ακολουθεί") {
                    if player.queue.isEmpty {
                        Text("Η ουρά είναι άδεια.").foregroundStyle(Paper.inkMute)
                    } else {
                        ForEach(player.queue) { h in
                            Button {
                                player.playQueued(h)
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    AthosSpeakerPortraits(episode: h, size: 34)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(h.title).foregroundStyle(Paper.ink).lineLimit(2)
                                        if let byline = h.speakerByline {
                                            Text(byline).font(.caption).foregroundStyle(Paper.inkMute).lineLimit(2)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                    if let d = h.durationSeconds {
                                        Text(timeLabel(Double(d))).font(.caption).foregroundStyle(Paper.inkMute)
                                    }
                                }.frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Αναπαραγωγή τώρα")
                        }
                        .onMove { player.moveInQueue(from: $0, to: $1) }
                        .onDelete { idx in idx.map { player.queue[$0] }.forEach { player.removeFromQueue($0) } }
                    }
                }
            }
            .navigationTitle("Τι ακολουθεί")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    if !player.queue.isEmpty {
                        Button("Καθαρισμός") { player.clearQueue() }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Λήψη offline

enum HomilyDownloadState: Equatable {
    case none
    case downloading(Double)
    case downloaded
}

struct HomilyDownloadButton: View {
    let homily: Homily
    var compact: Bool = true
    var tint: Color = Paper.gold
    var muted: Color = Paper.inkMute
    @ObservedObject private var downloads = HomilyDownloads.shared

    @State private var confirmRemoval = false
    @State private var message: String?

    var body: some View {
        let state = downloads.state(id: homily.id, remote: homily.audioURL)
        Button {
            switch state {
            case .none: downloads.download(homily)
            case .downloaded: confirmRemoval = true
            case .downloading: break
            }
        } label: {
            Group {
                if compact {
                    icon(for: state)
                } else {
                    VStack(spacing: 3) {
                        icon(for: state)
                        Text(LocalizedStringKey(label(for: state))).font(.system(size: 11))
                    }
                    .foregroundStyle(state == .downloaded ? tint : muted)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LocalizedStringKey(state == .downloaded ? "Διαγραφή λήψης" : label(for: state)))
        .confirmationDialog("Διαγραφή λήψης;", isPresented: $confirmRemoval) {
            Button("Διαγραφή λήψης", role: .destructive) {
                downloads.remove(id: homily.id, remote: homily.audioURL)
            }
            Button("Ακύρωση", role: .cancel) {}
        } message: { Text(homily.title) }
        .onChange(of: downloads.failures[homily.id]) { _, error in message = error }
        .alert("Athos Audio", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("Εντάξει", role: .cancel) {}
        } message: { Text(LocalizedStringKey(message ?? "")) }
    }

    @ViewBuilder private func icon(for s: HomilyDownloadState) -> some View {
        switch s {
        case .none:
            Image(systemName: "arrow.down.circle").font(.system(size: 17)).foregroundStyle(tint)
        case .downloading(let p):
            if p <= 0.001 {
                ProgressView().controlSize(.small).tint(tint).frame(width: 18, height: 18)
            } else {
                ZStack {
                    Circle().stroke(muted.opacity(0.22), lineWidth: 2)
                    Circle().trim(from: 0, to: p)
                        .stroke(tint, lineWidth: 2)
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 18, height: 18)
            }
        case .downloaded:
            Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(tint)
        }
    }

    private func label(for s: HomilyDownloadState) -> String {
        switch s {
        case .none: return "Λήψη"
        case .downloading: return "Λήψη…"
        case .downloaded: return "Στις λήψεις"
        }
    }
}

@MainActor
final class HomilyDownloads: ObservableObject {
    static let shared = HomilyDownloads()

    @Published private var active = Set<String>()
    @Published private(set) var savedFiles: [String: URL] = [:]
    @Published private(set) var failures: [String: String] = [:]
    private let folder: URL
    // Keep the title, album and credits available if a recording disappears
    // from the feed. File URLs are always resolved in the current app container.
    private var metadata: [String: Homily] = [:]
    private var indexURL: URL { folder.appendingPathComponent("episodes-v1.json") }

    init(directory: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var dir = directory ?? base.appendingPathComponent("KlimaxHomilies", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try? dir.setResourceValues(attributes)
        folder = dir
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey],
                                                                  options: .skipsHiddenFiles)) ?? []
        for url in files where Self.extensions.contains(url.pathExtension.lowercased()) {
            if (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 > 0 {
                savedFiles[url.deletingPathExtension().lastPathComponent] = url
            }
        }
        if !savedFiles.isEmpty, let data = try? Data(contentsOf: indexURL),
           let entries = try? JSONDecoder().decode([String: Homily].self, from: data) {
            metadata = entries.filter { savedFiles[$0.key] != nil && $0.key == Self.key($0.value.id) }
        }
    }

    nonisolated private static let extensions: Set<String> = ["mp3", "m4a", "mp4", "aac", "wav", "caf"]
    nonisolated static func key(_ id: String) -> String {
        id.replacingOccurrences(of: "[^A-Za-z0-9]", with: "_", options: .regularExpression)
    }

    func isSaved(_ episode: Homily) -> Bool { savedFiles[Self.key(episode.id)] != nil }

    func downloadedEpisodes(in catalogue: [Homily]) -> [Homily] {
        guard !savedFiles.isEmpty else { return [] }
        // Prefer current catalogue metadata. Earlier downloads without an
        // index are still matched by the same stable on-disk key.
        var records = metadata
        for item in catalogue where !item.isVideo {
            let key = Self.key(item.id)
            if savedFiles[key] != nil { records[key] = item }
        }
        return records.compactMap { key, item -> Homily? in
            guard !item.isVideo, let url = savedFiles[key] else { return nil }
            var local = item
            local.audioUrl = url.absoluteString
            return local
        }.sorted {
            ($0.subject, $0.episodeNumber ?? 9999, $0.title, $0.id)
                < ($1.subject, $1.episodeNumber ?? 9999, $1.title, $1.id)
        }
    }

    func localURL(id: String, remote: URL?) -> URL? {
        savedFiles[Self.key(id)]
    }

    func state(id: String, remote: URL?) -> HomilyDownloadState {
        if localURL(id: id, remote: remote) != nil { return .downloaded }
        return active.contains(id) ? .downloading(0) : .none
    }

    func download(_ episode: Homily) {
        guard !episode.isVideo, let remote = episode.audioURL else { return }
        let id = episode.id
        let key = Self.key(id)
        guard !key.isEmpty, savedFiles[key] == nil, active.insert(id).inserted else { return }
        failures[id] = nil
        let ext = remote.pathExtension.lowercased()
        let destination = folder.appendingPathComponent(key).appendingPathExtension(Self.extensions.contains(ext) ? ext : "m4a")
        Task {
            defer { active.remove(id) }
            do {
                try await Self.save(remote, to: destination)
                var record = episode
                record.audioUrl = nil
                metadata[key] = record
                persistMetadata(for: id)
                savedFiles[key] = destination
            } catch {
                failures[id] = "Η λήψη απέτυχε. Έλεγξε τη σύνδεση, την πρόσβαση στο αρχείο και τον διαθέσιμο χώρο."
            }
        }
    }

    private func persistMetadata(for id: String) {
        do {
            if metadata.isEmpty {
                if FileManager.default.fileExists(atPath: indexURL.path) {
                    try FileManager.default.removeItem(at: indexURL)
                }
            } else {
                try JSONEncoder().encode(metadata).write(to: indexURL, options: .atomic)
            }
        } catch {
            failures[id] = "Δεν ήταν δυνατή η ενημέρωση του καταλόγου λήψεων."
        }
    }

    nonisolated private static func save(_ source: URL, to destination: URL) async throws {
        let staging = destination.deletingLastPathComponent()
            .appendingPathComponent("." + UUID().uuidString).appendingPathExtension(destination.pathExtension)
        defer { try? FileManager.default.removeItem(at: staging) }
        if source.isFileURL {
            try FileManager.default.copyItem(at: source, to: staging)
        } else {
            guard source.scheme == "https" else { throw URLError(.unsupportedURL) }
            let (temp, response) = try await URLSession.shared.download(from: source)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.mimeType?.hasPrefix("text/") != true,
                  http.mimeType != "application/json" else { throw URLError(.badServerResponse) }
            try FileManager.default.moveItem(at: temp, to: staging)
        }
        let asset = AVURLAsset(url: staging)
        guard try await asset.load(.isPlayable),
              try await !asset.loadTracks(withMediaType: .audio).isEmpty else { throw URLError(.cannotDecodeContentData) }
        try FileManager.default.moveItem(at: staging, to: destination)
    }

    func remove(id: String, remote: URL?) {
        let key = Self.key(id)
        guard let url = savedFiles[key] else { return }
        do {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            failures[id] = nil
            if metadata.removeValue(forKey: key) != nil { persistMetadata(for: id) }
            savedFiles[key] = nil
            if remote == url { Task { await HomilyStore.shared.rebuild() } }
        } catch {
            failures[id] = "Δεν ήταν δυνατή η διαγραφή της λήψης."
        }
    }
}
