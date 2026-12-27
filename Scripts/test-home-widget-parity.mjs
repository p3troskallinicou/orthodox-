import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import assert from 'node:assert/strict';

const shared = readFileSync('Widgets/WidgetSharedData.swift', 'utf8');
const model = shared.slice(0, shared.indexOf('enum WidgetSharedStore')).replace('import WidgetKit', '')
    + '\n' + shared.slice(shared.indexOf('extension PhoneWidgetCard {'), shared.indexOf('struct PlanWidgetChange:'));
const root = readFileSync('Klimax/RootView.swift', 'utf8');
const chapter = readFileSync('Klimax/ScriptureModels.swift', 'utf8').match(/struct ChapterRoute: Hashable \{[^}]+\}/)[0];
const fastingEngine = ['Paschalion', 'FastingCalendar'].map(file => readFileSync('Klimax/' + file + '.swift', 'utf8')).join('\n');
const routes = root.slice(root.indexOf('private struct WidgetVisit:'), root.indexOf('struct RootView: View'));
const checks = `
let original = KlimaxWidgetSnapshot.sample
let encoded = try JSONEncoder().encode(original)
var old = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
for key in ["fastingCalendar", "stories", "upcomingFeasts"] { old.removeValue(forKey: key) }
let legacy = try JSONDecoder().decode(KlimaxWidgetSnapshot.self, from: JSONSerialization.data(withJSONObject: old))
assert(legacy.todayCards == original.todayCards)
assert(legacy.fastingCalendar == nil && legacy.stories == nil && legacy.upcomingFeasts == nil)
assert(legacy.planDays == nil)
assert(legacy.todayCards["didaches"]?.backgroundImageFileName == nil)
assert(legacy.todayCards["feastCalendar"]?.commemorations == nil)
assert(legacy.todayCards["saintSayings"]?.sayings == nil)

// Check the real fixed calendar, including days with one entry and long groups.
let data = try Data(contentsOf: URL(fileURLWithPath: "Klimax/calendar.json"))
let churchYear = try JSONSerialization.jsonObject(with: data) as! [String: Any]
let fixed = churchYear["fixed"] as! [String: [String: Any]]
assert(fixed.count >= 365)
var total = 0
for day in fixed.values {
    var pages: [String] = []
    for item in day["commemorations"] as? [[String: Any]] ?? [] {
        let name = item["name"] as! String
        let pieces = WidgetCommemoration.pages(for: name)
        assert(!pieces.isEmpty)
        assert(pieces.joined(separator: " ") == name.split(whereSeparator: { $0.isWhitespace }).joined(separator: " "))
        assert(pieces.allSatisfy { $0.count <= 50 || !$0.contains(" ") })
        pages.append(contentsOf: pieces)
        total += 1
    }
    let count = pages.count
    var page = 0
    for i in pages.indices {
        assert(page == i)
        page = WidgetCommemoration.index(page, by: 1, count: count)
    }
    assert(page == 0)
    for i in pages.indices.reversed() {
        page = WidgetCommemoration.index(page, by: -1, count: count)
        assert(page == i)
    }
}
assert(total > 900)
assert(WidgetCommemoration.index(0, by: 1, count: 0) == 0)
print("PASS:", total, "calendar entries preserve names, order and navigation in both directions")
var artworkOnly = legacy
artworkOnly.todayCards["didaches"]?.backgroundImageFileName = "widget-atmosphere-test.jpg"
let artworkRoundTrip = try JSONDecoder().decode(KlimaxWidgetSnapshot.self, from: JSONEncoder().encode(artworkOnly))
assert(artworkRoundTrip == artworkOnly)
assert(WidgetRefreshPlan.kinds(from: legacy, to: artworkOnly) == ["Klimax.Today.didaches"])
var sayingOnly = legacy
sayingOnly.todayCards["saintSayings"]?.backgroundImageFileName = "widget-atmosphere-saint.jpg"
assert(WidgetRefreshPlan.kinds(from: legacy, to: sayingOnly) == ["Klimax.Today.saintSayings"])

var visual = legacy
visual.todayCards["streaks"]?.weekActivity = [WidgetWeekDay(label: "Δ", active: true)]
visual.todayCards["continueReading"]?.chapterNumber = 2
assert(Set(WidgetRefreshPlan.kinds(from: legacy, to: visual)) == ["Klimax.Today.streaks", "Klimax.Today.consistency", "Klimax.Today.continueReading"])
let decodedVisual = try JSONDecoder().decode(KlimaxWidgetSnapshot.self, from: JSONEncoder().encode(visual))
assert(decodedVisual == visual)
var interactive = legacy
interactive.todayCards["feastCalendar"]?.commemorations = [
    WidgetCommemoration(title: "Άγιος Σεβαστιανός", backgroundImageFileName: "portrait.jpg"),
    WidgetCommemoration(title: "Άγιοι Νικόστρατος, Ζωή", backgroundImageFileName: nil)
]
interactive.todayCards["saintSayings"]?.sayings = [
    PhoneWidgetItem(symbol: "quote.opening", title: "Λόγος", detail: "Άγιος", category: "Αγάπη", imageFileName: "avatar.jpg")
]
let decodedInteractive = try JSONDecoder().decode(KlimaxWidgetSnapshot.self, from: JSONEncoder().encode(interactive))
assert(decodedInteractive == interactive)
assert(WidgetRefreshPlan.kinds(from: legacy, to: interactive) == ["Klimax.Today.feastCalendar", "Klimax.Today.saintSayings"])

var updated = legacy
updated.fastingCalendar = [PhoneWidgetCard(eyebrow: "ΝΗΣΤΕΙΑ", title: "Χωρίς νηστεία", detail: "", symbol: "fork.knife", themeKey: "free", date: Date())]
updated.stories = [PhoneWidgetCard(eyebrow: "ΓΕΡΟΝΤΙΚΟ", title: "Ιστορία", detail: "Αρχαίο κείμενο", symbol: "text.quote", reflection: "Σκέψη")]
let roundTrip = try JSONDecoder().decode(KlimaxWidgetSnapshot.self, from: JSONEncoder().encode(updated))
assert(updated == roundTrip)
assert(WidgetRefreshPlan.kinds(from: updated, to: updated).isEmpty)
var timestampOnly = updated
timestampOnly.day = updated.day.addingTimeInterval(0.001)
assert(WidgetRefreshPlan.kinds(from: updated, to: timestampOnly).isEmpty)
var goalOnly = updated
goalOnly.todayCards["streaks"]?.value = "99"
assert(WidgetRefreshPlan.kinds(from: updated, to: goalOnly) == ["Klimax.Today.streaks", "Klimax.Today.consistency"])
var storyOnly = updated
storyOnly.stories?[0].title = "Άλλη ιστορία"
assert(WidgetRefreshPlan.kinds(from: updated, to: storyOnly) == ["Klimax.Today.dailyStories"])
var calendarOnly = updated
calendarOnly.fastingCalendar?[0].title = "Άλλη ημέρα"
assert(WidgetRefreshPlan.kinds(from: updated, to: calendarOnly) == ["Klimax.Today.fasting"])
var churchCalendar = Calendar(identifier: .gregorian)
churchCalendar.timeZone = TimeZone(identifier: "Europe/Nicosia")!
let december = churchCalendar.date(from: DateComponents(year: 2026, month: 12, day: 31))!
let january = churchCalendar.date(byAdding: .day, value: 1, to: december)!
let liturgies = [december, january].map {
    WidgetLiturgy(date: $0, title: "Θεία Λειτουργία", occasion: "Εορτή", detail: "Κείμενο", gospel: nil)
}
assert(WidgetLiturgy.upcoming(liturgies, from: january.addingTimeInterval(-1), calendar: churchCalendar) == liturgies)
assert(WidgetLiturgy.upcoming(liturgies, from: january, calendar: churchCalendar) == [liturgies[1]])
assert(WidgetLiturgy.upcoming(liturgies, from: january.addingTimeInterval(86400), calendar: churchCalendar).isEmpty)
assert(liturgies[0].link != liturgies[1].link)
var widgetData = original
var plans = original
let todayList = PhoneWidgetCard(eyebrow: "", title: "Τελευταία ημέρα", detail: "", symbol: "checklist", date: december)
let tomorrowList = PhoneWidgetCard(eyebrow: "", title: "Πρώτη ημέρα", detail: "", symbol: "checklist", date: january)
plans.planDays = [todayList, tomorrowList]
assert(WidgetRefreshPlan.kinds(from: original, to: plans) == ["Klimax.Today.streaks", "Klimax.Today.consistency"])
let prayer = PhoneWidgetItem(symbol: "hands.sparkles", title: "Προσευχή", detail: "1/2",
    progress: 0.5, planID: "goal:prayer", planProgress: 1, planTarget: 2, canCheckIn: true)
let weekly = PhoneWidgetItem(symbol: "book", title: "Ανάγνωση", detail: "0/3",
    isWeekly: true, planID: "goal:reading", planProgress: 0, planTarget: 3)
let task = PhoneWidgetItem(symbol: "checkmark", title: "Εργασία", detail: "0/1", planID: "task:1", isTask: true)
let rows = [task, prayer, weekly]
// Upgrades can leave a cached timeline or an older single-day snapshot.
var mixed = plans
var oldDay = todayList
oldDay.items = rows
mixed.planDays = [oldDay]
assert(mixed.planCard(at: december, calendar: churchCalendar).items == [prayer, weekly])
mixed.planDays = nil
mixed.day = december
mixed.todayCards["streaks"] = oldDay
assert(mixed.planCard(at: december, calendar: churchCalendar).items == [prayer, weekly])
assert(mixed.todayCards["streaks"]?.items == rows)
for target in [1, 2, 3, 10] {
    for amount in 0...target {
        var row = weekly
        row.planTarget = target
        row.planProgress = amount
        assert(row.goalCount == String(amount) + "/" + String(target))
        assert(row.goalFraction == Double(amount) / Double(target))
        assert((row.goalFraction == 1) == (amount == target))
    }
}
var minutesRow = weekly
minutesRow.detail = "0/3′"
minutesRow.planProgress = 1
assert(minutesRow.goalCount == "1/3′" && minutesRow.goalFraction == 1.0 / 3)
let firstGoal = GoalWidgetPage(items: rows, selected: 0)
assert(firstGoal.item == prayer && firstGoal.count == 2 && firstGoal.item?.progress == 0.5)
assert(firstGoal.moving(-1) == 1 && firstGoal.moving(1) == 1)
let lastGoal = GoalWidgetPage(items: rows, selected: 99)
assert(lastGoal.item == weekly && lastGoal.moving(1) == 0)
let summary = GoalWidgetPage(items: rows, selected: 0, includeSummary: true)
assert(summary.item == nil && summary.count == 3 && summary.moving(-1) == 2)
assert(GoalWidgetPage(items: rows, selected: summary.moving(1), includeSummary: true).item == prayer)
let rest = GoalWidgetPage(items: [task], selected: 1)
assert(rest.count == 1 && rest.item == nil && rest.moving(-1) == 0)
print("PASS: one goal per page, weekly goals, task exclusion, summary, wrapping and removal")
assert(plans.planCard(at: january.addingTimeInterval(-1), calendar: churchCalendar) == todayList)
assert(plans.planCard(at: january, calendar: churchCalendar) == tomorrowList)
assert(plans.planCard(at: january.addingTimeInterval(86400), calendar: churchCalendar).date == nil)
var onBreak = plans
let restEnd = churchCalendar.date(byAdding: .day, value: 21, to: january)!
var lastRestDay = tomorrowList
lastRestDay.streakRestUntil = restEnd
lastRestDay.value = "5"
lastRestDay.dailyGoals = DailyGoalTally()
lastRestDay.weeklyGoals = DailyGoalTally()
onBreak.planDays = [lastRestDay]
let duringRest = onBreak.planCard(at: churchCalendar.date(byAdding: .day, value: 18, to: january)!, calendar: churchCalendar)
assert(duringRest.value == "5" && duringRest.items.isEmpty && duringRest.date == nil)
assert(onBreak.planCard(at: restEnd, calendar: churchCalendar).value == nil)
print("PASS: an extended break retains only the streak count, without a stale checklist")
for capacity in [2, 3, 5] {
    for total in 0...40 {
        let first = WidgetPlanPage(total: total, capacity: capacity, selected: -1)
        let last = WidgetPlanPage(total: total, capacity: capacity, selected: 100)
        assert(first.index == 0 && last.index == first.count - 1)
        let all = (0..<first.count).flatMap { WidgetPlanPage(total: total, capacity: capacity, selected: $0).range }
        assert(all == Array(0..<total))
    }
}
print("PASS: shared planner refresh, midnight rollover, expiry and all checklist page sizes")
widgetData.todayCards["sundayLiturgy"] = todayList
widgetData.todayCards["sundayLiturgy"]?.liturgies = liturgies
widgetData.todayCards["feastCalendar"]?.date = january
widgetData.fastingCalendar = [PhoneWidgetCard(eyebrow: "", title: "", detail: "", symbol: "", date: december)]
private func visit(_ path: String) -> WidgetVisit? {
    WidgetVisit(url: URL(string: "klimax://widget/" + path)!, snapshot: widgetData)
}
assert(WidgetVisit(url: liturgies[1].link, snapshot: widgetData)?.page == .sundayLiturgy(january))
assert(visit("feastCalendar/" + String(Int(january.timeIntervalSince1970)))?.page == .feastCalendar(january))
let fastBase = URL(string: "klimax://widget/fasting")!
let civil = FastingWidgetSelection.calendar
let current = civil.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23, minute: 57))!
let tomorrow = civil.date(from: DateComponents(year: 2027, month: 1, day: 1))!
let previous = civil.date(byAdding: .day, value: -1, to: civil.startOfDay(for: current))!
let oldURL = fastBase.appendingPathComponent(String(Int(previous.timeIntervalSince1970)))
assert(WidgetVisit(url: oldURL, snapshot: widgetData, now: current)?.page == .fasting(current))
let liveURL = FastingWidgetSelection(date: current, on: current).link(from: fastBase)
assert(liveURL == fastBase)
assert(WidgetVisit(url: liveURL, snapshot: widgetData, now: tomorrow)?.page == .fasting(tomorrow))
for choice in [previous, tomorrow] {
    let preview = FastingWidgetSelection(date: choice, on: current)
    let url = preview.link(from: fastBase)
    assert(WidgetVisit(url: url, snapshot: widgetData, now: current)?.page == .fasting(choice))
    assert(WidgetVisit(url: url, snapshot: widgetData, now: tomorrow)?.page == .fasting(tomorrow))
    assert(preview.date(on: tomorrow) == nil)
}
assert(FastingWidgetSelection(day: Int(civil.startOfDay(for: current).timeIntervalSince1970), offset: Int.max)?.date(on: current) == nil)
for zone in ["Europe/Nicosia", "America/New_York", "Pacific/Auckland", "Asia/Tokyo"] {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: zone)!
    for (month, day) in [(3, 7), (3, 28), (10, 24), (10, 31), (12, 24), (12, 31)] {
        let now = cal.date(from: DateComponents(year: 2026, month: month, day: day, hour: 23, minute: 59))!
        let entries = FastingWidgetSelection.timeline(from: now, calendar: cal)
        assert(entries.first == now && entries.count == 8)
        for (index, date) in entries.enumerated() {
            if index > 0 { assert(date == cal.startOfDay(for: date) && date > entries[index-1]) }
            let utc = Paschalion.cal.date(from: DateComponents(year: 2026, month: month, day: day + index))!
            assert(FastingCalendar.civilDate(for: date, calendar: cal) == utc)
            assert(FastingCalendar.shared.level(onLocalDate: date, calendar: cal) == FastingCalendar.shared.level(for: utc))
            if month == 12 && day == 24 && index == 1 {
                assert(FastingCalendar.shared.level(onLocalDate: date, calendar: cal) == .free)
            }
        }
    }
}
print("PASS: fasting previews expire, cached taps open today, and local midnights match app rules across DST and New Year")
assert(visit("saints/petros")?.page == .saints("petros"))
assert(visit("saintSayings/1")?.page == .saintSayings(1))
assert(visit("dailyStories/2")?.page == .dailyStories(2))
assert(visit("dailyStories/-1")?.page == .dailyStories(nil))
assert(visit("didaches")?.page == .didaches(nil))
assert(visit("didaches/episode.1")?.page == .didaches("episode.1"))
for path in ["didaches/downloads", "audioDownloads", "downloads"] {
    assert(visit(path)?.page == .audioDownloads)
}
assert(visit("verse/john/3")?.page == .scripture(ChapterRoute(bookID: "john", chapterNumber: 3), verse: true))
// Cached Home Screen links must resolve the latest marked chapter in the reader.
for path in ["continueReading", "continueReading/john/1", "continueReading/mark/6"] {
    assert(visit(path)?.page == .scripture(nil, verse: false))
}
assert(visit("streaks")?.page == .streaks && visit("iconostasis")?.page == .iconostasis)
assert(visit("unknown") == nil)
assert(visit("streaks")?.id != visit("streaks")?.id)
assert(WidgetVisit(url: URL(string: "https://widget/verse")!, snapshot: widgetData) == nil)
print("PASS: Home Screen destinations, selected dates and content, legacy links and repeated taps")
var agenda = updated
for key in ["sundayLiturgy", "verse", "saints", "planner"] {
    assert(original.todayCards[key] == nil)
    agenda.todayCards[key] = todayList
}
assert(WidgetRefreshPlan.kinds(from: updated, to: agenda).isEmpty)
for rate in [0.75, 1, 1.25, 1.5, 1.75, 2] {
    let audio = WidgetAudioState(id: "test", elapsed: 30, duration: 120, rate: rate, playingSince: december,
        isCurrent: true, sleepEnabled: false, nextTitle: nil)
    let interval = audio.interval!
    assert(abs(interval.upperBound.timeIntervalSince(december) - 90 / rate) < 0.001)
    var player = updated
    player.todayCards["didaches"]?.audio = audio
    assert(WidgetRefreshPlan.kinds(from: updated, to: player) == ["Klimax.Today.didaches"])
}
var feastWeek = updated
feastWeek.todayCards["feastCalendar"] = PhoneWidgetCard(eyebrow: "", title: "December", detail: "", symbol: "calendar", date: december)
var nextDay = feastWeek
nextDay.upcomingFeasts = [PhoneWidgetCard(eyebrow: "", title: "January", detail: "", symbol: "calendar", date: january)]
assert(WidgetRefreshPlan.kinds(from: feastWeek, to: nextDay) == ["Klimax.Today.feastCalendar"])
assert(nextDay.feastCard(at: january.addingTimeInterval(-1))?.title == "December")
assert(nextDay.feastCard(at: january)?.title == "January")
assert(nextDay.feastCard(at: january.addingTimeInterval(86400))?.value == "2")
assert(nextDay.feastCard(at: january.addingTimeInterval(86400))?.title == "Εορτολόγιο")
var journeyOnly = updated
journeyOnly.scriptureJourney?.streak = 7
assert(WidgetRefreshPlan.kinds(from: updated, to: journeyOnly) == ["Klimax.ScriptureJourney"])
for zone in ["Europe/Athens", "Europe/London", "America/Los_Angeles"] {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    for month in 1...12 {
        let date = calendar.date(from: DateComponents(year: 2026, month: month, day: 1))!
        let days = calendar.range(of: .day, in: .month, for: date)!.count
        let leading = (calendar.component(.weekday, from: date) + 5) % 7
        let cells = ((leading + days + 6) / 7) * 7
        assert(cells % 7 == 0 && cells >= leading + days && cells <= 42)
        assert((0..<cells).filter { $0 >= leading && $0 < leading + days }.count == days)
    }
}
print("PASS: legacy snapshots, new payload round trip, 36 month/timezone grids")
`;
const renderer = readFileSync('Widgets/HomeDashboardWidget.swift', 'utf8');
const registration = readFileSync('Widgets/TodayAndIconostasisWidgets.swift', 'utf8');
const app = readFileSync('Klimax/TodayView.swift', 'utf8');
const layout = app.match(/private enum TodayWidgetID:[\s\S]*?private struct TodayWidgetConfig:[\s\S]*?\n\}/)?.[0];
assert.ok(layout, 'Found the widget identifiers, sizes and saved configuration.');
const loadLayout = app.slice(app.indexOf('private func loadSavedWidgets()'), app.indexOf('private func saveWidgets('));
const layoutChecks = [
    'assert(TodayWidgetID.selectable.map { $0.rawValue }.sorted() == ["continueReading", "dailyStories", "didaches", "fasting", "feastCalendar", "saintSayings", "streaks"])',
    'private var savedWidgetLayout = #"[{"id":"verse","size":"small","isVisible":true},{"id":"fasting","size":"large","isVisible":true},{"id":"fasting","size":"small","isVisible":true},{"id":"saints","size":"wide","isVisible":true},{"id":"sundayLiturgy","size":"wide","isVisible":true}]"#',
    'private let restored = loadSavedWidgets()',
    'assert(restored.first?.id == .fasting && restored.first?.size == .large)',
    'assert(restored.allSatisfy { TodayWidgetID.selectable.contains($0.id) })',
    'assert(Set(restored.map { $0.id }).count == restored.count)',
    'assert(restored.count == 1)',
    'savedWidgetLayout = ""',
    'private let initial = loadSavedWidgets()',
    'assert(initial.map { $0.id } == [.streaks, .continueReading, .fasting, .dailyStories, .feastCalendar, .saintSayings])',
    'assert(initial.map { $0.size } == [.small, .small, .wide, .small, .small, .large])',
    'private var oldLayout = TodayWidgetConfig.previousDefault',
    'savedWidgetLayout = String(decoding: try! JSONEncoder().encode(oldLayout), as: UTF8.self)',
    'assert(loadSavedWidgets() == initial)',
    'oldLayout[1].isVisible = false',
    'savedWidgetLayout = String(decoding: try! JSONEncoder().encode(oldLayout), as: UTF8.self)',
    'assert(loadSavedWidgets() == oldLayout)',
].join('\n');
console.log(execFileSync('swift', ['-module-cache-path', '/private/tmp/klimax-widget-module-cache', '-'], { input: [model, fastingEngine, chapter, routes, checks, layout, loadLayout, layoutChecks].join('\n'), encoding: 'utf8' }).trim());
assert(registration.includes('HomeDashboardWidget(entry: entry)'));
assert(registration.includes('.widgetURL(destinationURL)'));
const bundle = readFileSync('Widgets/KlimaxWidget.swift','utf8').split('struct KlimaxWidgetBundle:')[1];
const active = bundle.split('#if')[0].match(/\b\w+Widget\(\)/g);
assert.deepEqual(active.sort(), ['TodayConsistencyWidget()', 'TodayContinueReadingWidget()', 'TodayDidachesWidget()', 'TodayFastingPhoneWidget()', 'TodayFeastCalendarWidget()', 'TodaySaintSayingsWidget()', 'TodayStoriesWidget()', 'TodayStreaksWidget()']);
assert(!/PlannerWidget\(\)|IconostasisWidget\(\)|VerseWidget\(\)|SaintsWidget\(\)|LiturgyWidget\(\)/.test(bundle));
assert(registration.includes('snapshot.planCard(at: date)') && registration.includes('AppIntentConfiguration(kind: "Klimax.Today.streaks"'));
assert(registration.includes('showIndividualGoal = family == .systemSmall && display == .goal'));
assert(registration.includes('StaticConfiguration(kind: "Klimax.Today.consistency"'));
assert(registration.split('struct TodayConsistencyWidget:')[1].split('struct IconostasisEntry')[0].includes('.supportedFamilies([.systemSmall])'));
assert(registration.includes('GoalWidgetPage(items: card.items') && app.includes('GoalWidgetPage('));
assert(renderer.includes('DashboardGoalFace(') && app.includes('DashboardGoalFace('));
assert(renderer.includes('completedGoal') && registration.includes('completedGoal: entry.goalIsComplete'));

assert(renderer.includes('base.mix(with: tint') && renderer.includes('.background(wash(tint'));
assert(renderer.includes('Button(intent: PlanCheckInIntent(') && renderer.includes('Button(intent: HomePlanPageIntent('));
assert(root.includes('url.path == "/planner"') && root.includes('TodayView(showPlanner: startOnPlanner)'));
for (const component of ['DashboardFastingFood', 'DashboardFastingWash', 'DashboardFastingDay', 'DashboardSayingContent', 'DashboardSayingBackground']) {
    assert(renderer.includes(component + '(') && app.includes(component + '('), component);
}
const fastingTile = readFileSync('Widgets/DashboardArtwork.swift', 'utf8')
    .split('struct DashboardFastingDay: View')[1].split('enum DashboardMaterial')[0];
assert(fastingTile.includes('RoundedRectangle(') && !fastingTile.includes('Circle()'),
    'The week and month use the same square date tiles on both surfaces');
assert(root.includes('.navigationDestination(for: WidgetVisit.self)') && root.includes('todayPath = NavigationPath([visit])'));
assert(!root.includes('.sheet(item: $widgetRoute)'));
assert(registration.includes('"Klimax.Today.\\(kind.rawValue)"'));
assert(!renderer.includes('ScrollView') && !renderer.includes('DragGesture'));
for (const name of ['HomeSelectFastingDateIntent', 'HomeNextStoryIntent', 'LogosOrthodoxCross()', 'thumbnail(side:', 'weekActivity', 'DashboardFastingWash', 'monthGrid']) assert(renderer.includes(name));
assert(registration.includes('FastingWidgetSelection.timeline(from: now)'));
assert(registration.includes('FastingCalendar.shared.level(onLocalDate: day'));
assert(!renderer.includes('snapshot.fastingCalendar') && !registration.includes('snapshot.fastingCards'));
assert(!shared.includes('klimax.widget.fasting.offset'));
assert(renderer.includes('0.106, green: 0.122, blue: 0.157'));
console.log('PASS: WidgetKit-safe layouts, stable widget identifiers, dated export and Today surface palette');
assert(!shared.includes('reloadAllTimelines()'));
assert(!renderer.slice(renderer.indexOf('struct HomeDashboardWidget:')).includes('WidgetSharedStore.'));
assert(!renderer.includes('reloadTimelines('));
assert(registration.includes('let card: PhoneWidgetCard'));
assert(renderer.includes('let days = monthDays'));
for (const control of ['HomeMoveCommemorationIntent', 'HomeNextSayingIntent', 'AthosAudioWidgetIntent', 'DashboardFastingFood']) assert(renderer.includes(control));
const feast = app.slice(app.indexOf('private struct TodayFeastWidget'), app.indexOf('private func icon(for feast:'));
assert(feast.includes('PlannerHorizontalSwipe(') && feast.includes('WidgetCommemoration.index('));
assert(!feast.includes('date(byAdding: .day'));
assert(!renderer.includes('DashboardMaterial'));
assert(!app.includes('.init(id: .sundayLiturgy, size:'));
assert(app.includes('LiturgicalDate.liturgyEvent(on:') && app.includes('today.liturgy.dismiss'));
assert(registration.includes('WidgetLiturgy.upcoming(') && registration.includes('entry.card.liturgies?.first?.link'));
console.log('PASS: targeted reloads, no-op suppression, immutable rendering and single interaction reload');
