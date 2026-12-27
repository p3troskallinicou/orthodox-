// Run the actual welcome, search and favorites logic in an isolated preferences domain.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

function excerpt(file, start, end) {
  const swift = readFileSync(`Klimax/${file}.swift`, 'utf8');
  const from = swift.indexOf(start);
  const to = swift.indexOf(end, from);
  assert(from >= 0 && to > from);
  return swift.slice(from, to);
}

const model = excerpt('WelcomeView', 'struct WelcomeProfile', 'struct WelcomeView');
const tabs = excerpt('RootView', 'enum KlimaxTab', '    var title: String') + '}';
const tour = excerpt('ApplicationGuide', 'enum GuideTopic', 'struct ApplicationGuide');
const welcome = readFileSync('Klimax/WelcomeView.swift', 'utf8');
for (const text of [welcome.slice(welcome.indexOf('struct WelcomeView')),
  ...['ProfileView.swift', 'PrivacyPolicy.md', 'Support.md'].map(file => readFileSync('Klimax/' + file, 'utf8'))]) {
  assert.doesNotMatch(text, /nickname|username|ψευδώνυμο|στο μονοπάτι/iu);
}
const reading = excerpt('ScriptureLibraryView', 'enum ReadingState', 'struct ScriptureLibraryView');
const saints = excerpt('SaintsCatalog', 'func saintSearchKey', 'enum SaintGlyph')
  .replaceAll('UserDefaults.standard', 'testDefaults');

const checks = `
import Foundation
import Combine
let suite = "welcome-tests-" + UUID().uuidString
let testDefaults = UserDefaults(suiteName: suite)!
defer { testDefaults.removePersistentDomain(forName: suite) }
${reading}
${saints}
${model}
${tabs}
${tour}

func checkGuide() {
    var path = GuidePath()
    precondition(path.current == .exercise(.calendar))
    for topic in GuideTopic.allCases {
        if topic.tab == .logos || topic.tab == .profile {
            precondition(path.current == (topic.tab == .logos ? .library : .profile))
            precondition(path.suggested(in: topic.tab) == topic)
            path.visit(.exercise(topic))
        }
        precondition(path.current == .exercise(topic))
        path.advance(completing: topic)
    }
    precondition(path.current == .finish && path.completed == Set(GuideTopic.allCases))
    path.back()
    path.advance(completing: .iconostasis)
    precondition(path.current == .finish && path.completed.count == GuideTopic.allCases.count)

    var replay = GuidePath()
    precondition(replay.completed.isEmpty)
    replay.open(.logos)
    replay.visit(.exercise(.scripture))
    replay.advance(completing: .scripture, credit: false)
    precondition(replay.completed.isEmpty && replay.suggested(in: .logos) == .saints)
    replay.back()
    precondition(replay.current == .exercise(.scripture))
    replay.advance(completing: .scripture)
    precondition(replay.completed == [.scripture])
    for tab in KlimaxTab.allCases {
        replay.open(tab)
        precondition(replay.current.tab == tab)
    }

    var request = GuidePath()
    request.start(.saints)
    precondition(request.current == .library && request.suggested(in: .logos) == .saints)
    precondition(request.completed.isEmpty)
    request.visit(.exercise(.saints))
    request.advance(completing: .saints)
    precondition(request.current == .library && request.suggested(in: .logos) == .scripture)
    request.start(.goal)
    precondition(request.current == .exercise(.calendar) && request.preferred == .goal)
    precondition(request.completed == [.saints])
}

@MainActor func checkWelcome() {
    let d = testDefaults
    func isNew() -> Bool { WelcomeProfile.shouldPresent(defaults: d) }
    for key in ["profile.joinedAt", "profile.displayName", ReadingState.lastBookKey, "klimax.streaks.v1"] {
        d.set(1, forKey: key)
        precondition(!isNew())
        d.removePersistentDomain(forName: suite)
    }
    // Older installations may have only a handle. It must stay private and untouched.
    d.set("legacy", forKey: "profile.nickname")
    precondition(!isNew())
    WelcomeProfile(name: "Ελένη").finish(defaults: d)
    precondition(d.string(forKey: "profile.nickname") == "legacy")
    precondition(d.string(forKey: "profile.displayName") == "Ελένη")
    d.removePersistentDomain(forName: suite)
    precondition(isNew())
    d.set("john", forKey: ReadingState.lastBookKey)
    precondition(isNew(), "A widget visit should leave an unfinished welcome pending")
    WelcomeProfile(name: "  ").finish(defaults: d)
    precondition(!isNew())
    precondition(d.object(forKey: "profile.displayName") == nil && d.object(forKey: "profile.nickname") == nil)
    precondition(d.object(forKey: "klimax.saints.favoriteIDs") == nil)
    let date = d.double(forKey: "profile.joinedAt")
    precondition(date > 0)

    let favoritesKey = "klimax.saints.favoriteIDs"
    d.set(["nikolaos"], forKey: favoritesKey)
    let ranks = try! JSONDecoder().decode(SaintsData.self, from: Data(contentsOf: URL(fileURLWithPath: "Klimax/saints.json"))).ranks
    let selected = SaintSearchResult.find("αγιος παισιος", in: ranks).first { $0.id == "paisios-agioreitis" }!
    precondition(SaintSearchResult.find("Paisios", in: ranks).contains { $0.id == selected.id })
    let draft = WelcomeProfile(name: "  Ελένη  ", saint: selected.saint)
    draft.finish(defaults: d)
    draft.finish(defaults: d)
    precondition(!isNew() && d.double(forKey: "profile.joinedAt") == date)
    precondition(d.string(forKey: "profile.displayName") == "Ελένη")
    precondition(d.object(forKey: "profile.nickname") == nil)
    precondition(d.stringArray(forKey: favoritesKey) == ["nikolaos", selected.id])
    precondition(d.object(forKey: "profile.backgroundFigure.v1") == nil)
    SaintFavoritesStore.shared.toggle(selected.saint)
    precondition(d.stringArray(forKey: favoritesKey) == ["nikolaos"])
}
MainActor.assumeIsolated { checkWelcome() }
checkGuide()
print("PASS: tour routing, skipping without credit, revisiting, completion and clean replay")
print("PASS: new and existing users, skip, legacy preference preservation, search, repeat saves, favorite and display name")
`;
const run = spawnSync('swift', ['-module-cache-path', '/tmp/klimax-welcome-swift-cache', '-'],
  { input: checks, encoding: 'utf8' });
assert.equal(run.status, 0, run.stderr || run.stdout);
console.log(run.stdout.trim());
