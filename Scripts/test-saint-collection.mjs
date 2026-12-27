// Exercise the real quiz loader, gallery filters and collection journal without
// launching the UI. The only storage is an in-memory copy of a saved journal.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const saints = readFileSync('Klimax/SaintsCatalog.swift', 'utf8');
const cards = readFileSync('Klimax/SaintCollection.swift', 'utf8');
const personal = readFileSync('Klimax/PersonalCollectionView.swift', 'utf8');
const root = readFileSync('Klimax/RootView.swift', 'utf8');
const quizURLHandler = section(root, 'extension URL {', '\n}\n') + '\n}';
const openQuiz = section(root, 'if url.opensSaintsQuiz {', 'openWidgetURL(url)');
assert.match(openQuiz, /widgetVisitID = UUID\(\)/, 'An explicit quiz visit must dismiss the launch prompt');
assert.match(openQuiz, /CollectionRoute\.collection, \.saintsQuiz/, 'Back should return to the collection');
assert.match(root, /case \.saintsQuiz: SaintCardGallery\(\)/);
const cardLink = section(personal, 'SaintCardGallery()', '.accessibilityIdentifier("collection.cards")');
assert.match(cardLink, /earned:\s*saintIDs\.intersection\(saints\.records\.keys\)\.count,\s*total:\s*saintIDs\.count\)/,
  'The profile should count only playable Saints’ cards');
const profileGallery = section(cards, 'struct SaintCardGallery:', '// MARK: - Full card');
assert.match(profileGallery, /SaintCollectionView\(/);
assert.match(profileGallery, /showsCatalogHeader: false/);
assert.doesNotMatch(profileGallery, /SaintsCatalogView/);
assert.match(cards, /SaintCollectibleCardView\(item: item, allItems: displayedItems, showsCatalogLink: true\)/);
assert.doesNotMatch(cards.slice(cards.indexOf('struct SaintCardQuizView:')), /sourceUrls|SaintQuizFactory\.sources|Πηγές/,
  'Keep sources in the quiz catalogue, outside the result screen');
function section(source, start, end) {
  const from = source.indexOf(start);
  const to = source.indexOf(end, from);
  assert(from >= 0 && to > from, `Missing Swift section: ${start}`);
  return source.slice(from, to);
}

const models = section(saints, 'func saintSearchKey', '@MainActor\nfinal class SaintFavoritesStore')
  + section(saints, 'struct Apolytikion:', 'enum SaintGlyph');
const collection = section(cards, 'struct SaintCollectionItem:', 'struct SaintCollectionView:')
  .replaceAll('UserDefaults.standard', 'journal');
const factory = section(cards, 'private struct SaintQuizQuestion:', 'struct SaintCardQuizView:')
  .replace('Bundle.main.url(forResource: "saint-quizzes", withExtension: "json")', 'Optional(quizURL)');
const match = section(cards, 'private func matchingItems(', '@State private var searching');
const filters = section(cards, 'let publishedRanks = Set(catalog.map', 'return VStack');
const cardFace = section(cards, 'private struct SaintCardFace:', 'private struct SaintQuizQuestion:');
// Every published category needs an explicit symbol. Otherwise new ranks silently
// share the generic person icon, even when their names are completely different.
const { ranks } = JSON.parse(readFileSync('Klimax/saints.json', 'utf8'));
const glyphs = new Map(Array.from(
  section(saints, 'enum SaintGlyph', '// MARK: - Store').matchAll(/case "([^"]+)":\s*Image\(([^)]+)\)/g),
  ([, id, glyph]) => [id, glyph]
));
const seenSymbols = new Set();
for (const { id } of ranks) {
  const glyph = glyphs.get(id);
  assert(glyph, 'Missing category symbol for ' + id);
  assert(!seenSymbols.has(glyph), 'Repeated category symbol for ' + id);
  assert.notEqual(glyph, 'systemName: "star.fill"', 'The star marks favorites');
  seenSymbols.add(glyph);
}
assert.equal(cardFace.match(/SaintPrintVeil\(locked: !isCollected/g)?.length, 2,
  'Both printed card styles conceal the artwork before the first unlock');
assert(!saints.includes('SaintPrintVeil') && !cards.split('struct SaintCardQuizView:')[1].includes('SaintPrintVeil'),
  'Biography pictures and quiz portraits are available before unlocking a card');

const checks = String.raw`
import Foundation
import Combine
${quizURLHandler}

final class Journal {
    private var values = [String: Data]()
    func data(forKey key: String) -> Data? { values[key] }
    func set(_ data: Data, forKey key: String) { values[key] = data }
}
let journal = Journal()
let quizURL = URL(fileURLWithPath: "Klimax/saint-quizzes.json")
${models}
${collection}
${factory}
extension SaintCollectionStore {
    static func reopen() -> SaintCollectionStore { Self() }
}

@MainActor private struct Gallery {
    let ranks: [SaintRank]
    let collection: SaintCollectionStore
    var rankID: String?
    var filter: CardCollectionFilter = .all
    var query = ""
    ${match}
    func result() -> (items: [String], categories: [String], kept: Int, total: Int, moreComing: Bool) {
        let catalog = ranks.saintCollectionItems
        ${filters}
        return (displayedItems.map(\.id), available.map(\.id), collectedCount, categoryItems.count, moreQuizzesComing)
    }
}

struct Answers: Decodable {
    struct Quiz: Decodable {
        struct Question: Decodable { let correctAnswer: String }
        let saintID: String
        let questions: [Question]
    }
    let quizzes: [Quiz]
}

@MainActor func verify() throws {
    precondition(URL(string: "klimax://event/saints-quiz")!.opensSaintsQuiz)
    precondition(URL(string: "klimax://event/saints-quiz?source=store")!.opensSaintsQuiz)
    for other in ["klimax://event/christmas-2026", "klimax://widget/saints-quiz",
                  "klimax://event/saints-quiz/other", "https://event/saints-quiz"] {
        precondition(!URL(string: other)!.opensSaintsQuiz)
    }
    let decoder = JSONDecoder()
    let ranks = try decoder.decode(SaintsData.self,
        from: Data(contentsOf: URL(fileURLWithPath: "Klimax/saints.json"))).ranks
    let quizzes = try decoder.decode(Answers.self, from: Data(contentsOf: quizURL)).quizzes
    let expected = Dictionary(uniqueKeysWithValues: quizzes.map { ($0.saintID, $0.questions) })
    let cards = ranks.saintCollectionItems
    let ids = ranks.flatMap(\.saints).map(\.id).filter { expected[$0] != nil }
    precondition(ids.count == quizzes.count && ids.count >= 2)
    precondition(SaintCollectionStore.collectibleIDs == Set(ids), "Collection cover must count only playable cards")
    precondition(cards.map(\.id) == ids, "Keep catalog order, including quizzes beyond gaps")
    precondition((ranks + ranks).saintCollectionItems.map(\.id) == ids, "Duplicate cards")
    for card in cards {
        let questions = SaintQuizFactory.questions(for: card)
        precondition(questions.count == 10)
        for (i, question) in questions.enumerated() {
            precondition(Set(question.options.map(saintSearchKey)).count == 3)
            precondition(question.options[question.correctIndex] == expected[card.id]![i].correctAnswer)
        }
    }
    print("PASS:", ids.count, "playable cards in catalog order and", ids.count * 10, "shuffled answers")

    // Simulate a rank whose portraits and biographies predate its quizzes.
    func pending(_ id: String) -> SaintEntry {
        SaintEntry(id: id, name: "Δοκιμή " + id, nameEnglish: nil, feast: nil,
                   icon: cards[0].saint.icon, rankTitle: nil, bio: ["Βίος"], apolytikion: nil,
                   source: nil, sourceUrl: nil)
    }
    let hidden = pending("unpublished"), neverEarned = pending("pending")
    let extra = SaintRank(id: "pending-rank", titleGreek: "Δοκιμή", titleEnglish: nil,
                          subtitle: nil, saints: [hidden, neverEarned])
    let full = ranks + [extra]
    precondition(SaintSearchResult.find(hidden.name, in: full).contains { $0.id == hidden.id })
    precondition(SaintCollectionItem(saint: hidden, rank: extra) == nil)

    let old = Date(timeIntervalSince1970: 123)
    let earned = cards[0].saint, fresh = cards[1].saint
    let saved = [hidden, earned].map {
        SaintCollectionStore.Record(saintID: $0.id, collectedAt: old, quizVersion: 1)
    }
    journal.set(try JSONEncoder().encode(Dictionary(uniqueKeysWithValues: saved.map { ($0.saintID, $0) })),
                forKey: "klimax.saints.collection.v1")
    let store = SaintCollectionStore.reopen()
    var gallery = Gallery(ranks: full, collection: store, rankID: extra.id)
    let result = gallery.result()
    precondition(result.items.isEmpty && result.total == 0 && result.kept == 0 && !result.moreComing,
                 "A category awaiting its quizzes must never show cards from another category")
    let categories = ranks.filter { rank in rank.saints.contains { expected[$0.id] != nil } }
    precondition(result.categories == categories.map(\.id), "Hide categories without quizzes")
    gallery.rankID = "unknown"
    precondition(gallery.result().items.isEmpty)
    for rank in ranks {
        gallery.rankID = rank.id
        let published = rank.saints.map(\.id).filter { expected[$0] != nil }
        let local = Gallery(ranks: [rank], collection: store, rankID: nil).result()
        for scoped in [local, gallery.result()] {
            precondition(scoped.items == published && scoped.total == published.count)
            precondition(scoped.kept == (published.contains(earned.id) ? 1 : 0))
            precondition(scoped.moreComing == (!published.isEmpty && published.count < rank.saints.count))
        }
    }
    gallery.rankID = nil
    let overall = gallery.result()
    precondition(overall.items == ids && overall.total == ids.count && overall.kept == 1 && overall.moreComing)
    gallery.query = hidden.name
    precondition(gallery.result().items.isEmpty)
    gallery.query = ""
    gallery.filter = .collected
    precondition(gallery.result().items == [earned.id])
    precondition(!store.collect(neverEarned), "Missing quizzes must never trigger the unlock effect")
    precondition(!store.collect(earned), "Replaying an earned quiz must not trigger the unlock effect")
    precondition(store.collect(fresh), "First completion must trigger the unlock effect")
    precondition(!store.collect(fresh), "Revealing the same card twice must not repeat the effect")
    let reloaded = SaintCollectionStore.reopen()
    precondition(!reloaded.collect(fresh), "Existing cards must stay unlocked after relaunch")
    precondition(reloaded.records.count == 3 && !reloaded.contains(neverEarned))
    precondition(saved.allSatisfy { reloaded.records[$0.saintID] == $0 }, "Lost saved card metadata")
    let restored = Gallery(ranks: full, collection: reloaded, filter: .collected).result()
    precondition(restored.items == [earned.id, fresh.id] && restored.kept == 2)
    print("PASS: category isolation, quiz availability, progress, search, held cards, duplicate awards and hidden journal retention")
}
try MainActor.assumeIsolated { try verify() }
`;

assert(!checks.includes('UserDefaults'), 'The test must only access its in-memory journal');
const run = spawnSync('swift', ['-module-cache-path', '/tmp/klimax-saint-collection-cache', '-'],
  { input: checks, encoding: 'utf8' });
assert.equal(run.status, 0, run.stderr || run.stdout);
console.log(run.stdout.trim());
