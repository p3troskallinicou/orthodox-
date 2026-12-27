"""Exercise the app's catalogue and offline storage on macOS in a temporary directory."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import wave
import shutil

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--catalogue", type=Path, help="Also test a short live download from a Sanity result array")
args = parser.parse_args()

logos = (ROOT / "Klimax/LogosDidaches.swift").read_text()
player = (ROOT / "Klimax/HomilyMiniPlayer.swift").read_text()
# Compile the same Swift logic as the app. Only the UI refresh after removal is stubbed.
source = "import Foundation\nimport AVFoundation\nimport Combine\n"
source += logos[logos.index("private func didachesSearchKey"):logos.index("struct Subject:")]
source += player[player.index("enum HomilyDownloadState:"):player.index("struct HomilyDownloadButton:")]
source += player[player.index("@MainActor\nfinal class HomilyDownloads:"):]
source += """
@MainActor final class HomilyStore {
    static let shared = HomilyStore()
    func rebuild() async {}
"""
source += logos[logos.index("    nonisolated static func resolve(bundled:"):logos.index("    nonisolated private static func loadBundledArchive")]
source += r"""
}
struct Archive: Decodable { let items: [Homily] }

@main @MainActor struct Test {
    static func check(_ item: Homily, _ directory: URL, valid: Bool = true) async throws {
        let manager = HomilyDownloads(directory: directory)
        let source = item.audioURL!
        manager.download(item)
        manager.download(item)
        for _ in 0..<600 {
            guard case .downloading = manager.state(id: item.id, remote: source) else { break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let restarted = HomilyDownloads(directory: directory)
        precondition(restarted.isSaved(item) == valid, item.id + " " + (manager.failures[item.id] ?? "unexpected state"))
        if !valid {
            precondition(manager.failures[item.id] != nil)
            return
        }
        let offlineURL = restarted.localURL(id: item.id, remote: nil)!
        precondition(offlineURL.isFileURL && offlineURL != source)
        let playable = try await AVURLAsset(url: offlineURL).load(.isPlayable)
        precondition(playable)
        var disconnected = item
        disconnected.audioUrl = nil
        let rows = HomilyStore.resolve(bundled: [disconnected], online: [], saved: restarted.savedFiles)
        precondition(rows.count == 1 && restarted.localURL(id: item.id, remote: rows[0].audioURL) == offlineURL)
        restarted.remove(id: item.id, remote: offlineURL)
        precondition(!FileManager.default.fileExists(atPath: offlineURL.path))
        precondition(!source.isFileURL || FileManager.default.fileExists(atPath: source.path))
        print("Saved, reopened offline and removed", item.id)
    }

    static func checkAlbums(_ directory: URL, source: URL) async throws {
        let manager = HomilyDownloads(directory: directory)
        let first = Homily(id: "prayer.1", title: "Πρώτη", episodeNumber: 1, audioUrl: source.absoluteString,
                           topic: "Προσευχή", speakers: ["Ομιλητής"])
        let second = Homily(id: "prayer.2", title: "Δεύτερη", episodeNumber: 2, audioUrl: source.absoluteString,
                            topic: first.subject)
        let other = Homily(id: "faith", title: "Πίστη", audioUrl: source.absoluteString, topic: "Πίστη")
        let unsaved = Homily(id: "prayer.3", title: "Τρίτη", audioUrl: source.absoluteString, topic: first.subject)
        for item in [second, other, first] { manager.download(item) }
        for _ in 0..<300 {
            if manager.savedFiles.count == 3 { break }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        precondition(manager.savedFiles.count == 3 && manager.failures.isEmpty)
        // Simulate a changed app container and a missing catalogue on cold launch.
        let moved = directory.deletingLastPathComponent().appendingPathComponent("moved")
        try FileManager.default.moveItem(at: directory, to: moved)
        let restarted = HomilyDownloads(directory: moved)
        let offline = restarted.downloadedEpisodes(in: [])
        precondition(offline.count == 3 && offline.allSatisfy {
            $0.audioURL?.isFileURL == true && FileManager.default.fileExists(atPath: $0.audioURL!.path)
        })
        let albums = Dictionary(grouping: offline, by: \.subject)
        precondition(albums.count == 2 && albums[first.subject]?.map(\.id) == [first.id, second.id])
        precondition(albums[first.subject]?.first?.speakerNames == first.speakerNames)
        var updated = first
        updated.title = "Ενημερωμένη"
        let rows = restarted.downloadedEpisodes(in: [unsaved, updated, second, second])
        precondition(rows.count == 3 && rows.first { $0.id == first.id }?.title == updated.title)
        precondition(!rows.contains(unsaved) && rows.contains(other))
        restarted.remove(id: other.id, remote: other.audioURL)
        let again = HomilyDownloads(directory: moved)
        precondition(again.downloadedEpisodes(in: [other]).map(\.id) == [first.id, second.id])
        for item in [first, second] { again.remove(id: item.id, remote: item.audioURL) }
        precondition(HomilyDownloads(directory: moved).downloadedEpisodes(in: offline).isEmpty)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: moved.path)
        precondition(leftovers.isEmpty)
        // A pre-index download must still resolve against the bundled catalogue.
        let oldFile = moved.appendingPathComponent(HomilyDownloads.key(first.id) + ".wav")
        try FileManager.default.copyItem(at: source, to: oldFile)
        let legacy = HomilyDownloads(directory: moved)
        let legacyURL = legacy.downloadedEpisodes(in: [first, second]).first?.audioURL
        precondition(legacyURL?.resolvingSymlinksInPath() == oldFile.resolvingSymlinksInPath())
        print("Saved albums survive restart, relocation and a missing feed, exclude unsaved tracks and reflect deletion")
    }

    static func main() async throws {
        let args = CommandLine.arguments
        let tmp = URL(fileURLWithPath: args[1])
        let downloads = tmp.appendingPathComponent("saved")
        let archive = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: URL(fileURLWithPath: args[2]))).items
        let talk = Homily(id: "test", title: "H αγάπη", audioUrl: "http://caveat.myhideout.online/files/test.mp3")
        precondition(talk.cleanedAudioMetadata.title == "Η αγάπη" && talk.audioURL?.scheme == "https")
        for heading in ["Χιούμορ Κλιπ 59' (Ο διακριτικός μοναχός)", "Χιούμορ · 59 — Ο διακριτικός μοναχός",
                        "Χιούμορ Κλιπ (59) Ο διακριτικός μοναχός", "Χιοῦμορ κλιπ 59 – Ο διακριτικός μοναχός"] {
            let clip = Homily(id: "old", title: heading, topic: "Χιοῦμορ (σύντομα κλιπ)")
            let saved = try JSONDecoder().decode(Homily.self, from: JSONEncoder().encode(clip))
            precondition(saved.title == "Ο διακριτικός μοναχός" && saved.cleanedAudioMetadata.title == saved.title)
            precondition(saved.subject == clip.subject && saved.id == clip.id)
        }
        precondition(Homily(id: "normal", title: "Χιούμορ και χαρά").title == "Χιούμορ και χαρά")
        precondition(Homily(id: "film", title: "Χιούμορ · 1 — Κλιπ", mediaType: "video").title == "Χιούμορ · 1 — Κλιπ")
        let retired = Homily(id: "404", title: "", audioUrl: "http://caveat.myhideout.online/files/6191_OY_FONEYSEIS.m4a")
        let unsafe = Homily(id: "bad", title: "", audioUrl: "file:///private/audio.mp3")
        precondition(HomilyStore.resolve(bundled: [], online: [unsafe, retired], saved: [:]).isEmpty)
        let sample = Homily(id: "test.file", title: "Ομιλία", audioPath: "voice.wav")
        let rows = HomilyStore.resolve(bundled: [sample.resolvingAudioPath(against: tmp),
            Homily(id: "missing", title: "", audioPath: "missing.mp3")], online: [], saved: [:])
        let keys = Set(archive.map { HomilyDownloads.key($0.id) })
        precondition(keys.count == archive.count && !keys.contains(""))
        precondition(rows.count == 1)
        try await check(rows[0], downloads)
        try await checkAlbums(tmp.appendingPathComponent("albums"), source: rows[0].audioURL!)
        try await check(Homily(id: "invalid", title: "", audioUrl: tmp.appendingPathComponent("bad.mp3").absoluteString),
                        downloads, valid: false)
        let legacy = ["test_file": tmp.appendingPathComponent("voice.wav")]
        precondition(HomilyStore.resolve(bundled: [sample], online: [], saved: legacy).first?.audioURL == legacy["test_file"])
        precondition(Homily.streamURL("file:///private/test.mp3") == nil)
        precondition(Homily.streamURL("http://example.com/talk.mp3") == nil)
        precondition(Homily.streamURL("https://user:pass@example.com/talk.mp3") == nil)
        precondition(Homily.streamURL("https://caveat.myhideout.online/files/6191_OY_FONEYSEIS.mp3") == nil)
        let initial = HomilyStore.resolve(bundled: archive, online: AthosAudioFeed.entries, saved: [:])
        let expected = Set(AthosAudioFeed.entries.map { $0.id }).subtracting(["homily.PAML1022-004"])
        precondition(initial.count == 224 && Set(initial.map { $0.id }) == expected)
        precondition(initial.allSatisfy { !$0.speakerNames.isEmpty && $0.isAudioAvailable })
        precondition(Set(initial.flatMap { $0.speakerNames }).count == 14)
        precondition(initial.filter { $0.speakerNames.count == 2 }.count == 3)
        precondition(initial.allSatisfy { $0.audioURL?.scheme == "https" })
        let streamKeys = Set(initial.map { HomilyDownloads.key($0.id) })
        precondition(streamKeys.count == initial.count && !streamKeys.contains("") && keys.isDisjoint(with: streamKeys))
        // Every available episode must survive losing its stream, without conflating saved files.
        let offline = Dictionary(uniqueKeysWithValues: streamKeys.map { ($0, downloads.appendingPathComponent($0 + ".m4a")) })
        let disconnected = initial.map { original in
            var item = original
            item.audioUrl = nil
            return item
        }
        let restored = HomilyStore.resolve(bundled: archive, online: disconnected, saved: offline)
        precondition(Set(restored.map { $0.id }) == expected)
        precondition(restored.allSatisfy { $0.audioURL == offline[HomilyDownloads.key($0.id)] })
        print("224 credited HTTPS streams with distinct offline download paths")
        if !args[3].isEmpty {
            let online = try JSONDecoder().decode([Homily].self, from: Data(contentsOf: URL(fileURLWithPath: args[3])))
            let playable = HomilyStore.resolve(bundled: [], online: online, saved: [:])
            precondition(Set(initial.map { $0.id }) == Set(playable.map { $0.id }))
            precondition(playable.allSatisfy { !$0.speakerNames.isEmpty && $0.isAudioAvailable })
            precondition(keys.isDisjoint(with: playable.map { HomilyDownloads.key($0.id) }))
            try await check(playable.filter { ($0.durationSeconds ?? 0) > 0 && !$0.isVideo }
                .min { $0.durationSeconds! < $1.durationSeconds! }!, downloads)
        }
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: downloads.path)
        precondition(leftovers.isEmpty)
        print("Athos Audio checks passed")
    }
}
"""
with tempfile.TemporaryDirectory() as folder:
    tmp = Path(folder)
    with wave.open(str(tmp / "voice.wav"), "wb") as wav:
        wav.setparams((1, 2, 8000, 0, "NONE", "not compressed"))
        wav.writeframes(bytes(16000))
    (tmp / "bad.mp3").write_bytes(b"<html>Missing resource</html>")
    (tmp / "checks.swift").write_text(source)
    shutil.copyfile(ROOT / "Klimax/athos-audio.json", tmp / "athos-audio.json")
    subprocess.run(["swiftc", "-parse-as-library", "-module-cache-path", tmp / "modules",
                    tmp / "checks.swift", "-o", tmp / "test"], check=True)
    subprocess.run([tmp / "test", tmp, ROOT / "Klimax/homily-archive.json",
                    args.catalogue or ""], check=True)
