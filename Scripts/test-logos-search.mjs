// Exercise the actual search models against the four offline catalogues.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

function excerpt(file, start, end) {
  const swift = readFileSync(`Klimax/${file}.swift`, 'utf8');
  const from = swift.indexOf(start);
  const to = swift.indexOf(end, from);
  assert(from >= 0 && to > from, file);
  return swift.slice(from, to);
}

const check = `
import Foundation
import Combine
import Observation
import CoreGraphics
${excerpt('ScriptureModels', 'struct Bible:', 'struct ScriptureStudy:')}
${excerpt('ScriptureLibraryView', 'struct VerseSearchHit:', 'private struct BookCell:')}
${excerpt('SaintsCatalog', 'func saintSearchKey', 'enum SaintGlyph')}
${excerpt('SaintSayings', 'struct SaintSaying:', 'struct SaintSayingTextLayout')}
${excerpt('KlimaxShortStories', 'struct PatericStory:', 'private extension PatericStory')}
${excerpt('RootView', 'private struct LogosMatches', 'private struct LogosSearchView')}

func read<T: Decodable>(_ file: String) throws -> T {
    try JSONDecoder().decode(T.self, from: Data(contentsOf: URL(fileURLWithPath: "Klimax/" + file + ".json")))
}

@MainActor func checkSearch() async throws {
    let bible: Bible = try read("scripture")
    let saints: SaintsData = try read("saints")
    let stories: BundledStories = try read("pateric-stories")
    let collection = stories.stories
    let catalog: SaintSayingsCatalog = try read("saint-sayings")

    func find(_ query: String) async -> LogosMatches {
        let request = LogosMatches.Request(query: query, ranks: saints.ranks.count,
                                          stories: collection.count, refreshing: false)
        return await LogosMatches.find(request, ranks: saints.ranks, stories: collection, catalog: catalog)
    }

    let saint = await find("αγιος παισιος")
    precondition(saint.saints.contains { $0.id == "paisios-agioreitis" })
    precondition(saint.sayings.contains { $0.saintID == "paisios" })
    let saying = await find("ψυχη θολωνει")
    precondition(saying.sayings.contains { $0.id == "porfyrios-0001" })
    let advice = await find("νεκταριος συγχωρω")
    precondition(advice.sayings.contains { $0.id == "advice-nektarios-0005" })
    let friendship = await find("φιλια και σχεσεις")
    precondition(friendship.sayings.filter { $0.categoryID == "friendship" }.count == 6)
    let story = await find("ισιδωρος νηψη")
    precondition(story.stories.contains { $0.id == "patericStory.gerontikon-isidore-priest-b-001" })
    let empty = await find("  ... ")
    precondition(empty.isEmpty)

    let search = ScriptureSearch()
    await search.update("λογος", in: bible)
    precondition(!search.verses.isEmpty && search.verses.count <= 80)
    await search.update("ΕΝ ΑΡΧΗ ΗΝ Ο ΛΟΓΟΣ", in: bible)
    precondition(search.verses.contains {
        $0.route == ChapterRoute(bookID: "john", chapterNumber: 1) && $0.verse == 1
    })
    await search.update("ουτως γαρ ηγαπησεν", in: bible)
    precondition(search.verses.contains {
        $0.route == ChapterRoute(bookID: "john", chapterNumber: 3) && $0.verse == 16
    })
    let superseded = Task { await search.update("κοσμος", in: bible) }
    await Task.yield()
    superseded.cancel()
    await search.update("ιωαννην", in: bible)
    await superseded.value
    precondition(search.books.contains { $0.id == "john" })
    precondition(!search.isLoading)
    await search.update("John", in: bible)
    precondition(search.books.contains { $0.id == "john" })
    await search.update("", in: bible)
    precondition(search.books.isEmpty && search.verses.isEmpty && !search.isLoading)
}
try await checkSearch()
print("PASS: Greek and English books, polytonic verse routes, saints, authors, sayings, stories and empty queries")
`;

const run = spawnSync('swift', ['-module-cache-path', '/tmp/klimax-logos-swift-cache', '-'],
  { input: check, encoding: 'utf8' });
assert.equal(run.status, 0, run.stderr || run.stdout);
console.log(run.stdout.trim());
