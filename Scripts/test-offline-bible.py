"""Run the Swift reader against a fresh, offline copy of the app resources."""
import argparse
from pathlib import Path
from shutil import copyfile
from subprocess import run
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "Klimax"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--bundle", type=Path, default=APP, help="A built Klimax.app directory")
args = parser.parse_args()

with TemporaryDirectory(prefix="orthodox-offline-") as tmp:
    directory = Path(tmp)
    for resource in ("scripture.json", "scripture-study.json"):
        copyfile(args.bundle / resource, directory / resource)

    # Use the real load, cache and lookup logic, with a private directory
    # and a deterministic failure in place of the outgoing HTTP transport.
    store = (APP / "ScriptureStore.swift").read_text()
    cache = 'FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)'
    request = 'URLSession.shared.data(for: req)'
    assert store.count(cache) == store.count(request) == 1
    store = store.replace(cache, '[Bundle.main.bundleURL]').replace(request, 'offline(req)')
    assert "URLSession" not in store
    (directory / "Offline.swift").write_text(store + r"""
private func offline(_ request: URLRequest) async throws -> (Data, URLResponse) {
    throw URLError(.notConnectedToInternet)
}

@main struct OfflineBibleCheck {
    @MainActor static func main() async throws {
        let cache = Bundle.main.bundleURL.appendingPathComponent("klimax-scripture-cache.json")
        precondition(!FileManager.default.fileExists(atPath: cache.path))
        let suite = "klimax.offline-bible.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let reader = ScriptureStore(defaults: defaults)
        await reader.load()
        precondition(!reader.isLoading && reader.loadError == nil)
        let bible = reader.bible!
        precondition(bible.testaments.map { $0.books.count } == [52, 27])
        var routes: [ChapterRoute] = []
        var newTestamentIDs: Set<String> = []
        var verses = 0, studies = 0, passages = 0
        for testament in bible.testaments {
            for book in testament.books {
                for text in book.chapters {
                    let key = ChapterRoute(bookID: book.id, chapterNumber: text.number)
                    precondition(reader.chapter(key) == text)
                    precondition(!text.verses.isEmpty && text.verses.allSatisfy { $0.ancient.contains { !$0.isWhitespace } })
                    routes.append(key)
                    verses += text.verses.count
                    if testament.id == "nt" {
                        newTestamentIDs.insert("\(book.id):\(text.number)")
                        let study = ScriptureStudy.lookup(bookID: book.id, chapter: text)!
                        precondition(study.passages.allSatisfy { !$0.summary.isEmpty && !$0.interpretation.isEmpty })
                        studies += 1
                        passages += study.passages.count
                    }
                }
            }
        }
        precondition(routes.count == 1375 && verses >= 36498 && studies == 260)
        print("PASS offline clean launch: 79 books, \(routes.count) chapters, \(verses) verses, \(studies) NT chapters and \(passages) study passages")

        // Looking up every chapter above must leave a fresh reader at Matthew 1.
        let start = ChapterRoute(bookID: "matthew", chapterNumber: 1)
        precondition(reader.lastMarkedChapter == nil && reader.continueReading() == start)
        let firstTwo: Set<String> = ["matthew:1", "matthew:2"]
        let third = ChapterRoute(bookID: "matthew", chapterNumber: 3)
        precondition(reader.continueReading(skipping: firstTwo) == third)
        precondition(reader.lastMarkedChapter == nil && reader.continueReading(skipping: []) == start,
                     "Today's goal suggestion must not advance the reading bookmark")
        precondition(routes.last == ChapterRoute(bookID: "revelation", chapterNumber: 22))
        for (marked, next) in zip(routes, routes.dropFirst() + [start]) {
            reader.markRead(marked)
            precondition(reader.lastMarkedChapter == marked && reader.continueReading() == next,
                         "Expected \(next) after marking \(marked)")
        }
        print("PASS offline continuation: every chapter and book boundary, Revelation 22 back to Matthew 1")

        precondition(reader.continueReading(skipping: firstTwo) == third)
        precondition(reader.continueReading(skipping: newTestamentIDs.subtracting(["revelation:22"])) == routes.last,
                     "The only remaining NT chapter must be reachable after skipping 259 chapters")
        precondition(reader.continueReading(skipping: newTestamentIDs) == nil,
                     "Exhausting the NT must stop the search without falling through to the OT")
        reader.markRead(ChapterRoute(bookID: "john", chapterNumber: 20))
        precondition(reader.continueReading(skipping: ["john:21", "acts:1"]) == ChapterRoute(bookID: "acts", chapterNumber: 2),
                     "Skipped chapters must follow the edition across book boundaries")

        // The last explicit choice wins, even when revisiting an earlier chapter.
        let chosen = ChapterRoute(bookID: "john", chapterNumber: 3)
        let expected = ChapterRoute(bookID: "john", chapterNumber: 4)
        reader.markRead(ChapterRoute(bookID: "john", chapterNumber: 17))
        reader.markRead(chosen)
        reader.markRead(chosen)
        precondition(reader.lastMarkedChapter == chosen && reader.continueReading() == expected)
        for invalid in [ChapterRoute(bookID: "missing", chapterNumber: 1),
                        ChapterRoute(bookID: "john", chapterNumber: 0),
                        ChapterRoute(bookID: "john", chapterNumber: 22)] {
            reader.markRead(invalid)
            precondition(reader.lastMarkedChapter == chosen && reader.continueReading() == expected)
        }
        var badCache = bible
        badCache.testaments[0].books[0].chapters[0] = badCache.testaments[0].books[0].chapters[1]
        try JSONEncoder().encode(badCache).write(to: cache)
        let upgrade = ScriptureStore(defaults: UserDefaults(suiteName: suite)!)
        await upgrade.load()
        precondition(upgrade.bible == bible && upgrade.loadError == nil)
        precondition(upgrade.continueReading(skipping: ["john:4", "john:5"]) == ChapterRoute(bookID: "john", chapterNumber: 6))
        precondition(upgrade.lastMarkedChapter == chosen && upgrade.continueReading() == expected)
        print("PASS offline goal suggestions: consecutive skips, book boundaries, NT exhaustion and preserved bookmark")
        print("PASS offline continuation: out-of-order, duplicate and invalid marks, saved position after relaunch")
        print("PASS offline upgrade: incomplete cached Bible rejected")
    }
}
""")
    binary = directory / "Check"
    run(["swiftc", "-module-cache-path", directory / "Modules", "-parse-as-library",
         APP / "ScriptureModels.swift", directory / "Offline.swift",
         "-o", binary], check=True)
    run([binary], cwd=directory, check=True, timeout=90)
