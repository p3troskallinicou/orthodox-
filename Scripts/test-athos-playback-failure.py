"""Test real queue transitions with silent and invalid files on macOS.

Set SIMULATOR_UDID to run the same checks on a booted iOS simulator.
"""
import os
from pathlib import Path
import platform
import subprocess
import tempfile
import wave

root = Path(__file__).resolve().parents[1]
logos = (root / "Klimax/LogosDidaches.swift").read_text()
mini = (root / "Klimax/HomilyMiniPlayer.swift").read_text()
# Isolate iOS audio-session, Lock Screen, widget and persistence side effects.
test = r"""
import AVFoundation
import Combine
import SwiftUI

struct Homily {
    let id: String
    let audioURL: URL?
    var activityID: String { id }
    var durationSeconds: Int? = 20
    let isVideo = false
}

// The real file manager is exercised by test-athos-audio.py. Keep playback tests isolated.
@MainActor final class HomilyDownloads {
    static let shared = HomilyDownloads()
    var saved: [String: URL] = [:]
    func localURL(id: String, remote: URL?) -> URL? { saved[id] }
}

@MainActor enum PlaybackProgress {
    static var positions = ["bad": 3.0]
    static func seconds(for id: String) -> Double { positions[id] ?? 0 }
    static func set(_ seconds: Double, for id: String) { positions[id] = seconds }
}
enum LastListened { static func save(_ item: Homily, context: String) {} }
@MainActor final class StreakStore {
    static let shared = StreakStore()
    var listened = 0.0
    func addListeningSeconds(_ amount: Double, itemID: String, playbackSeconds: Double) { listened += amount }
    func flushListeningProgress() {}
    var completions: [String] = []
    func recordMediaCompletion(itemID: String, duration: Double) -> Bool {
        completions.append(itemID)
        return true
    }
}
final class MediaProgress {
    static let shared = MediaProgress()
    func flush() {}
    func update(id: String, seconds: Double, duration: Double) {}
    var finished: [String] = []
    func markFinished(_ id: String) { finished.append(id) }
}
enum AthosAudioWidgetBridge { static func playerChanged(_ p: HomilyPlayer, periodic: Bool = false) {} }
final class MPNowPlayingInfoCenter {
    static let shared = MPNowPlayingInfoCenter()
    static func `default`() -> MPNowPlayingInfoCenter { shared }
    var nowPlayingInfo: Int?
}
"""
test += mini[mini.index("enum HomilySleep:"):mini.index("struct HomilyMiniBar:")]
test += logos[logos.index("@MainActor\nfinal class HomilyPlayer:"):logos.index("    private func configureSession()")]
test += logos[logos.index("    func setSleep("):logos.index("    private func loadChapters(")]
test += r"""
    var observedItem: AVPlayerItem? { player?.currentItem }
    var staged: AVPlayerItem? { player?.items().dropFirst().first }
    var observedRate: Float? { player?.rate }
    func simulateBoundary() { player?.advanceToNextItem() }
    var diagnostic: String {
        "state=\(String(describing: player?.timeControlStatus.rawValue)) time=\(String(describing: observedItem?.currentTime().seconds)) status=\(String(describing: observedItem?.status.rawValue)) staged=\(staged != nil) same=\(activeItem === observedItem)"
    }
    func configureSession() {}
    func setupRemoteCommands() {}
    func loadChapters(from item: AVPlayerItem, for id: String) {}
    func updateNowPlaying() {}
    func publishNowPlaying() {}
}

@main @MainActor struct Check {
    static func waitFor(_ description: String, _ condition: () -> Bool) async throws {
        for _ in 0..<250 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        let p = HomilyPlayer.shared
        fatalError("Timed out: \(description), current=\(p.current?.id ?? "-") position=\(p.currentTime) playing=\(p.isPlaying) failed=\(p.playbackFailed) ended=\(p.reachedEnd) queue=\(p.queue.map(\.id)) \(p.diagnostic)")
    }

    static func main() async throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        let bad = Homily(id: "bad", audioURL: folder.appendingPathComponent("bad.wav"))
        let good = Homily(id: "good", audioURL: folder.appendingPathComponent("silent.wav"))
        let p = HomilyPlayer.shared
        p.present(bad, context: "Test", upNext: [good])
        try await waitFor("unplayable file") { p.playbackFailed }
        precondition(!p.isPlaying && !p.playbackRequested && p.observedItem == nil)
        p.skip(30)
        precondition(PlaybackProgress.seconds(for: bad.id) == 3 && StreakStore.shared.listened == 0)
        // The same playback URL now resolves to valid audio on retry.
        try Data(contentsOf: good.audioURL!).write(to: bad.audioURL!, options: .atomic)
        p.toggle()
        precondition(!p.playbackFailed && p.queue.count == 1 && p.current?.id == bad.id)
        try await waitFor("local retry") { p.isPlaying }
        let previous = p.observedItem!
        NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: previous)
        try await waitFor("mid-playback failure") { p.playbackFailed }
        precondition(!p.isPlaying && !p.playbackRequested && p.queue.count == 1)
        p.play()
        precondition(p.observedItem !== previous && !p.playbackFailed)
        NotificationCenter.default.post(name: .AVPlayerItemDidPlayToEndTime, object: previous)
        NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: p.observedItem)
        p.nextTrack()
        try await waitFor("new track despite stale notifications") { p.isPlaying }
        precondition(p.current?.id == good.id && !p.playbackFailed && p.queue.isEmpty)
        p.pause()
        precondition(!p.isPlaying && !p.playbackRequested)
        p.stop()
        precondition(p.current == nil && !p.playbackFailed)
        let offline = Homily(id: "saved", audioURL: nil)
        HomilyDownloads.shared.saved[offline.id] = good.audioURL
        let last = Homily(id: "last", audioURL: good.audioURL, durationSeconds: 3)
        p.present(good, context: "Λήψεις", upNext: [bad, offline, last])
        p.pause()
        p.playQueued(offline)
        try await waitFor("queued saved file without a stream") { p.isPlaying }
        precondition((p.observedItem?.asset as? AVURLAsset)?.url == good.audioURL)
        precondition(p.current?.id == offline.id && p.queue.map(\.id) == [last.id])
        precondition(p.fullScreenHomily?.id == good.id && p.contextTitle == "Λήψεις")
        precondition(p.history.map(\.id) == [good.id])
        let playing = p.observedItem
        p.playQueued(offline) // A second tap from a stale row cannot start it again.
        precondition(p.observedItem === playing && p.history.count == 1)
        p.seek(to: 0)
        p.previousTrack()
        precondition(p.current?.id == good.id && p.queue.map(\.id) == [offline.id, last.id])
        p.nextTrack()
        precondition(p.current?.id == offline.id && p.queue.map(\.id) == [last.id])
        p.stop()
        precondition(p.fullScreenHomily == nil && p.current == nil && p.queue.isEmpty && p.history.isEmpty)
        precondition(StreakStore.shared.completions.isEmpty && MediaProgress.shared.finished.isEmpty)
        print("PASS: load failure, retry, mid-track failure, stale notifications, queue, stop and offline playback")

        // Let two real WAVs with inaccurate catalogue lengths end on their own.
        let a = Homily(id: "a", audioURL: folder.appendingPathComponent("short.wav"))
        let b = Homily(id: "b", audioURL: nil)
        HomilyDownloads.shared.saved[b.id] = a.audioURL
        PlaybackProgress.set(2, for: a.id) // Obsolete position beyond the actual file.
        PlaybackProgress.set(5, for: last.id)
        p.present(a, context: "Natural end", upNext: [last])
        try await waitFor("staging second recording") { p.staged != nil }
        precondition(p.currentTime < 1 && p.duration == 1)
        let oldNext = p.staged!
        p.playNext(b)
        let second = p.staged!
        precondition(second !== oldNext && p.queue.map(\.id) == [b.id, last.id])
        try await waitFor("automatic second track") { p.current?.id == b.id && p.isPlaying }
        precondition(p.observedItem === second && p.history.map(\.id) == [a.id])
        let third = p.staged!
        try await waitFor("automatic third track") { p.current?.id == last.id && p.isPlaying && p.currentTime >= 5 }
        precondition(p.observedItem === third && p.queue.isEmpty && p.history.map(\.id) == [a.id, b.id])
        precondition(MediaProgress.shared.finished == [a.id, b.id] && p.playbackSymbol == "pause.fill")
        NotificationCenter.default.post(name: .AVPlayerItemDidPlayToEndTime, object: second)
        try await Task.sleep(for: .milliseconds(80))
        precondition(!p.reachedEnd && p.isPlaying && p.observedItem === third)
        try await waitFor("third track resumed from saved position") { third.currentTime().seconds >= 5 }
        p.seek(to: 19.5)
        try await waitFor("last track ended") { p.reachedEnd && !p.playbackRequested }
        precondition(p.playbackSymbol == "arrow.counterclockwise" && p.currentTime == p.duration)
        precondition(MediaProgress.shared.finished == [a.id, b.id, last.id])
        precondition(StreakStore.shared.completions == MediaProgress.shared.finished)
        p.toggle()
        try await waitFor("replaying from zero") { p.isPlaying && p.currentTime >= 1 && p.currentTime < 3 }
        p.toggle()
        let pausedTime = p.currentTime
        precondition(!p.reachedEnd && p.playbackSymbol == "play.fill" && !p.isPlaying)
        precondition(PlaybackProgress.seconds(for: last.id) == pausedTime)
        p.toggle()
        try await waitFor("resume replay") { p.isPlaying && p.currentTime > pausedTime }
        precondition(p.observedItem === third && third.currentTime().seconds >= pausedTime)
        p.stop()
        print("PASS: automatic A → B → C with saved position, clean finish, replay, pause and resume")

        p.present(a, context: "Sleep", upNext: [b])
        p.setSleep(.endOfTrack)
        precondition(p.staged == nil)
        try await waitFor("sleep at end") { p.reachedEnd && p.sleepMode == .off }
        precondition(p.current?.id == a.id && p.queue.map(\.id) == [b.id] && !p.playbackRequested)
        p.seek(to: 0.1)
        precondition(!p.reachedEnd && p.playbackSymbol == "play.fill")
        p.clearQueue()
        p.addToQueue(a)
        p.play()
        try await waitFor("repeat current track") { p.history.map(\.id) == [a.id] && p.isPlaying }
        try await waitFor("repeat finished") { p.reachedEnd }
        p.stop()
        precondition(!p.reachedEnd && PlaybackProgress.seconds(for: a.id) == 0)
        print("PASS: sleep respects the queue, seeking back, clearing, same-episode repeat and stop")

        // Insert just after the native player has changed, before its KVO callback runs.
        p.present(good, context: "Editing", upNext: [last, a])
        try await waitFor("edit test") { p.isPlaying && p.staged != nil }
        let alreadyPlaying = p.staged!
        p.simulateBoundary()
        p.playNext(b)
        try await waitFor("edited queue") { p.current?.id == last.id && p.isPlaying }
        precondition(p.observedItem === alreadyPlaying && p.queue.map(\.id) == [b.id, a.id])
        p.stop()
        let broken = Homily(id: "broken", audioURL: folder.appendingPathComponent("broken.wav"))
        p.present(a, context: "Invalid queued file", upNext: [broken, good])
        try await waitFor("failure after a valid track") { p.playbackFailed }
        precondition(p.current?.id == broken.id && p.queue.map(\.id) == [good.id])
        precondition(!MediaProgress.shared.finished.contains(broken.id))
        p.stop()
        print("PASS: queue edits at the boundary and failure of the next recording")

        // Pause a replay near its real end. Resuming must not start over.
        p.present(good, context: "Speed", upNext: [last])
        try await waitFor("ready to pause") { p.isPlaying && p.staged != nil }
        p.pause()
        p.seek(to: 19.7)
        p.setRate(1.5)
        try await waitFor("paused near end") { (p.observedItem?.currentTime().seconds ?? 0) > 19.6 }
        try await Task.sleep(for: .milliseconds(400))
        precondition(p.current?.id == good.id && !p.reachedEnd && p.playbackSymbol == "play.fill")
        p.toggle()
        try await waitFor("resumed at chosen speed") { p.current?.id == last.id && p.isPlaying && p.observedRate == 1.5 }
        p.stop()
        print("PASS: pause near the end, resume and maintain playback speed across a queue transition")
    }
}
"""

with tempfile.TemporaryDirectory() as directory:
    tmp = Path(directory)
    (tmp / "bad.wav").write_bytes(b"Not an audio file")
    (tmp / "broken.wav").write_bytes(b"Not an audio file")
    with wave.open(str(tmp / "silent.wav"), "wb") as out:
        out.setparams((1, 2, 8000, 0, "NONE", ""))
        out.writeframes(bytes(20 * 8000 * 2))
    with wave.open(str(tmp / "short.wav"), "wb") as out:
        out.setparams((1, 2, 8000, 0, "NONE", ""))
        out.writeframes(bytes(8000 * 2))
    (tmp / "main.swift").write_text(test)
    compiler, runner = ["swiftc"], []
    if simulator := os.environ.get("SIMULATOR_UDID"):
        sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"],
                                      text=True).strip()
        compiler = ["xcrun", "--sdk", "iphonesimulator", "swiftc", "-sdk", sdk,
                    "-target", f"{platform.machine()}-apple-ios18.0-simulator"]
        runner = ["xcrun", "simctl", "spawn", simulator]
    subprocess.run(compiler + ["-parse-as-library", "-module-cache-path", tmp / "cache",
                               tmp / "main.swift", "-o", tmp / "check"], check=True)
    subprocess.run(runner + [tmp / "check", tmp], check=True, cwd=tmp)
