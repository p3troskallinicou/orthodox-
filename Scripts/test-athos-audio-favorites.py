"""Check saved audio IDs against the app's real episode and favorites models."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
models = (root / "Klimax/LogosDidaches.swift").read_text()
audio = (root / "Klimax/AthosAudioView.swift").read_text()
source = "import Foundation\nimport Combine\n"
source += models[models.index("private func didachesSearchKey"):models.index("struct Subject:")]
source += audio[audio.index("@MainActor\nfinal class AthosAudioFavoritesStore:"):audio.index("struct AthosAudioFavoriteButton:")]
source += r"""
@main @MainActor struct Test {
    static func main() throws {
        let suite = "test.athos.audio.favorites." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["tv"], forKey: "athosTV.favoriteVideoIDs")
        let store = AthosAudioFavoritesStore(defaults: defaults)
        let a = Homily(id: "a", title: "First", audioUrl: "https://example.org/a.m4a")
        let b = Homily(id: "b", title: "Second", audioUrl: "https://example.org/b.m4a")
        let video = Homily(id: "v", title: "Video", youtubeVideoId: "v")
        let missing = Homily(id: "missing", title: "Unavailable")
        store.toggle(video)
        store.toggle(missing)
        precondition(store.episodeIDs.isEmpty)
        store.toggle(a)
        store.toggle(b)
        let restored = AthosAudioFavoritesStore(defaults: defaults)
        precondition(restored.episodes(in: [a, b, video, missing]).map(\.id) == ["b", "a"])
        precondition(restored.episodes(in: [a]) == [a] && restored.contains(b))
        var local = b
        let file = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("saved.m4a")
        try Data([1]).write(to: file)
        local.audioUrl = file.absoluteString
        precondition(restored.episodes(in: [a, local]).first?.audioURL == file)
        restored.toggle(local)
        precondition(!restored.contains(b) && FileManager.default.fileExists(atPath: file.path))
        restored.toggle(a)
        precondition(AthosAudioFavoritesStore(defaults: defaults).episodeIDs.isEmpty)
        precondition(defaults.stringArray(forKey: "athosTV.favoriteVideoIDs") == ["tv"])
        print("PASS: newest first, persistence, offline copies, temporary omissions and separate TV favorites")
    }
}
"""

with tempfile.TemporaryDirectory() as folder:
    tmp = Path(folder)
    (tmp / "checks.swift").write_text(source)
    subprocess.run(["swiftc", "-parse-as-library", "-module-cache-path", tmp / "modules",
                    tmp / "checks.swift", "-o", tmp / "test"], check=True)
    subprocess.run([tmp / "test", tmp], check=True)
