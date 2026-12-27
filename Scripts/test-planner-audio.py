"""Exercise planner audio selection and inline playback without network or app state."""
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory


root = Path(__file__).resolve().parents[1]
logos = (root / "Klimax/LogosDidaches.swift").read_text()
today = (root / "Klimax/TodayView.swift").read_text()
row = today.split("private struct PlannerAudioRow: View {", 1)[1].split("\n}", 1)[0]
for action in ("open", "play", "library", "speaker", "album", "page."):
    assert f"today.planner.audio.{action}" in row
assert "PlannerHorizontalSwipe(allowLeft: true, allowRight: true)" in row
assert ".plannerShortcutArea()" in row and "show(1 - page)" in row
assert ".allowsHitTesting(index == page)" in row
assert ".accessibilityHidden(index != page)" in row


def section(start, end):
    offset = logos.index(start)
    return logos[offset:logos.index(end, offset)]


source = "import Foundation\n"
source += section("private func didachesSearchKey", "struct Subject:")
source += section("struct PlannerAudioSuggestion {", "@MainActor\nextension PlannerAudioSuggestion")
source += r"""
// Use the real queue and presentation paths with a stand-in for AVPlayer.
@MainActor final class HomilyPlayer {
    static let shared = HomilyPlayer()
    var contextTitle = ""
    var fullScreenHomily: Homily?
    var current: Homily?
    var queue: [Homily] = []
    var history: [Homily] = []
    var playbackRequested = false
    var starts = 0
    func open(_ item: Homily, context: String) {
        starts += 1
        current = item
        playbackRequested = true
    }
"""
source += section("    func present(_ homily:", "    func open(_ homily:")
source += "}\n@MainActor extension PlannerAudioSuggestion {\n"
source += section("    func play(present: Bool", "@MainActor\nfinal class DailyClipStore")
source += r"""
func episode(_ id: String, _ album: String = "A") -> Homily {
    Homily(id: id, title: id, audioUrl: "https://example.org/\(id).mp3", durationSeconds: 100, topic: album)
}
let a = episode("a"), b = episode("b"), c = episode("c"), other = episode("d", "B")
let missing = Homily(id: "gone", title: "", audioUrl: "https://caveat.myhideout.online/files/6191_OY_FONEYSEIS.mp3", topic: "A")
let video = Homily(id: "tv", title: "", audioUrl: "https://example.org/video.mp4", youtubeVideoId: "video")
let tracks = [a, missing, video, b, c, other]
func suggest(_ last: Homily? = nil, catalogue: [Homily] = tracks, queue: [Homily] = [],
             positions: [String: Double] = [:], finished: Set<String> = [], done: Set<String> = [],
             failed: String? = nil, playing: String? = nil, downloads: [Homily] = [], offline: Bool = false,
             day: Int = 0) -> [PlannerAudioSuggestion] {
    PlannerAudioSuggestion.resolve(catalogue: catalogue, downloads: downloads, offline: offline,
        recent: last, queued: queue, positions: positions, completedIDs: done,
        failedID: failed, playingID: playing, day: day, isFinished: finished.contains)
}

let old = Homily(id: "a", title: "old metadata", audioUrl: "file:///expired/audio.mp3")
let choices = suggest(old, positions: ["a": 27.5])
precondition(choices.count == 2 && choices[1].reason == .suggested && choices[1].homily == b)
let resumed = choices[0]
precondition(resumed.reason == .resume && resumed.resumeSeconds == 27.5)
precondition(resumed.homily.title == "a" && resumed.homily.audioURL == a.audioURL)
precondition(resumed.context == "A" && resumed.queue == [b, c])
precondition(suggest(positions: ["b": 12]).first?.homily == b)
precondition(suggest(positions: ["b": .nan]).first?.homily == a)
precondition(suggest(old, positions: ["a": 27, "b": 15])[1].homily == c)
let next = suggest(a, positions: ["a": 99], finished: ["a"])[0]
precondition(next.homily == b && next.reason == .next && next.queue == [c])
precondition(suggest(a, positions: ["a": 99], finished: ["a"], done: ["a"], playing: "a").first?.homily == a)
precondition(suggest(a, queue: [other], done: ["a", "b"]).first?.homily == c)
precondition(suggest(a, failed: "a").first?.homily == b)
precondition(suggest(a, catalogue: tracks + [old], finished: ["c"], done: ["b"], failed: "d").map(\.homily) == [a])
let reordered = suggest(a, queue: [c, b, b, other], finished: ["a"])[0]
precondition(reordered.homily == c && reordered.queue == [b, other])
precondition(suggest(finished: ["a", "b", "c", "d"]).isEmpty)
precondition(suggest(old, offline: true).isEmpty)
var saved = c
saved.audioUrl = "file:///latest/c.mp3"
let offline = suggest(old, downloads: [saved], offline: true)
precondition(offline.count == 1 && offline[0].homily.audioURL == saved.audioURL && offline[0].queue.isEmpty)
precondition(suggest(catalogue: [], downloads: [saved], offline: true).first?.homily == c)
var savedB = b
savedB.audioUrl = "file:///latest/b.mp3"
let local = suggest(saved, positions: ["c": 23], downloads: [saved, savedB], offline: true)
precondition(local.map(\.homily.audioURL) == [saved.audioURL, savedB.audioURL])
precondition(local[0].reason == .resume && local[1].reason == .suggested)
precondition(local.flatMap(\.queue).allSatisfy { $0.audioURL?.isFileURL == true })

let catalogue = try JSONDecoder().decode([Homily].self,
    from: Data(contentsOf: URL(fileURLWithPath: "Klimax/athos-audio.json")))
let playable = catalogue.filter { !$0.isVideo && $0.isAudioAvailable }.sorted { $0.id < $1.id }
for day in [0, 1, 23, 738000] {
    let pages = suggest(catalogue: catalogue, day: day)
    precondition(pages.count == 2 && pages[0].homily != pages[1].homily)
    precondition(pages[0].homily == playable[day % playable.count])
    for choice in pages {
        precondition(choice.reason == .suggested && choice.homily.isAudioAvailable)
        precondition(choice.queue.allSatisfy { $0.subject == choice.context && $0.isAudioAvailable })
    }
}
MainActor.assumeIsolated {
    let player = HomilyPlayer.shared
    resumed.play(present: false)
    precondition(player.current == a && player.queue == [b, c] && player.fullScreenHomily == nil)
    player.queue = [other]
    resumed.play()
    precondition(player.starts == 1 && player.fullScreenHomily == a && player.queue == [other])
    player.playbackRequested = false
    resumed.play(present: false)
    precondition(player.starts == 2 && player.queue == [other])
    next.play()
    precondition(player.current == b && player.queue == [c] && player.fullScreenHomily == b)
}
print("PASS: planner audio resume, album order, downloads, distinct daily choices and playback controls")
"""
with TemporaryDirectory() as cache:
    subprocess.run(["swift", "-module-cache-path", cache, "-"],
                   cwd=root, input=source, text=True, check=True)
