#!/usr/bin/env node
// Exercise the actual planner persistence/scheduling code without an app build.
// Use production goal schedules with isolated preferences.
import { readFileSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { spawnSync } from 'node:child_process';

const source = readFileSync(new URL('../Klimax/TodayView.swift', import.meta.url), 'utf8');
const start = source.indexOf('private enum DayPlanKind:');
const end = source.indexOf('/// Gives every Today row an exact two-column geometry.');
if (start < 0 || end <= start) throw new Error('Planner model boundary changed; review this harness.');
const progression = readFileSync(new URL('../Klimax/ProgressionStore.swift', import.meta.url), 'utf8');
const shared = readFileSync(new URL('../Widgets/WidgetSharedData.swift', import.meta.url), 'utf8');
const cadenceStart = progression.indexOf('enum GoalCadenceType:');
const cadenceEnd = progression.indexOf('enum GoalSource:', cadenceStart);
if (cadenceStart < 0 || cadenceEnd <= cadenceStart) throw new Error('Goal cadence boundary changed; review this harness.');
const scaffolding = String.raw`
import Foundation
import SwiftUI
import Combine

enum Paper { static let gold = Color.red; static let ink = Color.black }
${shared.slice(shared.indexOf('struct DailyGoalTally:'), shared.indexOf('struct PhoneWidgetCard:'))}
${progression.slice(progression.indexOf('struct StreakCelebration:'), progression.indexOf('struct StreakCelebrationView:'))}
final class VolatileDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    var writes = 0
    override func data(forKey defaultName: String) -> Data? { values[defaultName] as? Data }
    override func set(_ value: Any?, forKey defaultName: String) {
        values[defaultName] = value
        writes += 1
    }
}
`;
const tests = String.raw`
MainActor.assumeIsolated {
    var checks = 0
    func expect(_ condition: @autoclosure () -> Bool, _ description: String) {
        guard condition() else { fatalError("FAIL: \(description)") }
        checks += 1
    }
    func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }
    let friday = date(2026, 10, 9)
    let thursday = date(2026, 10, 8)
    let saturday = date(2026, 10, 10)
    let monday = date(2026, 10, 12)
    let nextFriday = date(2026, 10, 16)
    let key = "today.dayPlan.v1"
    let decoder = JSONDecoder()

    let legacy = try! decoder.decode(DayPlanItem.self, from: Data(#"{"dayKey":20261009,"title":"Παλιό","detail":"σημείωση","kind":"prayer","isComplete":true}"#.utf8))
    expect(legacy.categoryID == nil && legacy.colorID == nil, "Legacy items decode without category and colour")
    expect(legacy.cadence.type == .once, "Legacy items retain once-only schedule")
    expect(legacy.completedDayKeys == [20261009], "Legacy completed flag migrates to its own date")
    expect(legacy.linkedGoalID == nil, "Legacy items do not invent a goal link")
    let uncompleted = try! decoder.decode(DayPlanItem.self, from: Data(#"{"dayKey":20261009,"title":"Παλιό","kind":"quiet"}"#.utf8))
    expect(uncompleted.completedDayKeys.isEmpty, "Uncompleted legacy item remains incomplete")

    // Existing installs can have standalone items alongside goal placements.
    // Seed saved rows directly so the test never needs a task authoring API.
    let defaults = VolatileDefaults()
    let oldTasks = [
        legacy,
        DayPlanItem(dayKey: 20261009, title: "Καθημερινή", detail: "Λεπτομέρεια",
                    kind: .other, customKind: "Σπίτι", categoryID: UUID(), colorID: "sage",
                    cadence: .init(type: .daily), order: 1, completedDayKeys: [20261010]),
        DayPlanItem(dayKey: 20261009, title: "Εβδομαδιαία", detail: "", kind: .reading,
                    tracking: ActivityTarget(source: .scripture, target: 2), taskSymbol: "book", taskEmoji: "📚",
                    cadence: .init(type: .weekly, weeklyDueWeekday: 6), order: 2),
        DayPlanItem(dayKey: 20261009, title: "Δευτέρα και Παρασκευή", detail: "", kind: .quiet,
                    cadence: .init(type: .weekdays, weekdays: [2, 6]), order: 3)
    ]
    defaults.set(try! JSONEncoder().encode(oldTasks), forKey: key)
    let noWrite = defaults.writes
    let store = TodayDayPlanStore(defaults: defaults)
    expect(store.items == oldTasks, "All legacy schedules, custom styles and completions decode")
    let days = [thursday, friday, saturday, monday, nextFriday]
    let scheduled = store.scheduledDayLookup(goals: [])
    for day in days {
        expect(!scheduled(day), "Standalone items cannot mark the goal calendar")
        expect(store.items(on: day, goals: []).isEmpty, "Today hides every kind of standalone item")
    }
    expect(DayPlanSection.groups(for: oldTasks, goals: []).isEmpty, "Standalone rows cannot create a visible section")
    expect(store.goalPlacements.isEmpty, "Legacy items are never promoted to goals automatically")
    expect(defaults.writes == noWrite, "Showing a goal-only planner does not rewrite a legacy save")

    let goal = StreakGoal(title: "Κοινός στόχος", subtitle: "Λεπτομέρειες", icon: "flag", tintIndex: 0, cadence: .daily, source: .manual, startsOn: friday)
    let second = StreakGoal(title: "Δεύτερος", subtitle: "", icon: "book", tintIndex: 0, cadence: .daily, source: .manual, startsOn: friday)
    let goals = [goal, second]
    // A row linked in an older release still follows its goal's live schedule.
    let linked = DayPlanItem(dayKey: 20261009, title: "Παλιός τίτλος", detail: "", kind: .other,
        categoryID: UUID(), colorID: "rose", cadence: .init(type: .weekdays, weekdays: [6]),
        linkedGoalID: goal.id, order: 4, completedDayKeys: [20261009])
    defaults.set(try! JSONEncoder().encode(oldTasks + [linked]), forKey: key)
    let mixed = TodayDayPlanStore(defaults: defaults)
    expect(mixed.items(on: thursday, goals: goals).isEmpty, "No dates before the goals' start")
    for day in days.dropFirst() {
        let visible = mixed.items(on: day, goals: goals)
        expect(visible.map(\.linkedGoalID) == [goal.id, second.id], "Only scheduled linked goals appear")
        expect(visible.first?.id == linked.id && visible.first?.title == goal.title,
               "An old placement retains its identity but displays the current title")
    }

    var publications = 0
    let subscription = mixed.$items.dropFirst().sink { _ in publications += 1 }
    let writeCount = defaults.writes
    mixed.move(second.id, before: legacy.id, on: friday, goals: goals)
    expect(publications == 0 && defaults.writes == writeCount, "A stale drag target cannot alter the saved order")
    mixed.move(second.id, before: linked.id, on: friday, goals: goals)
    expect(publications == 1, "Reorder publishes exactly one new items array")
    expect(defaults.writes == writeCount + 1, "Reorder persists exactly once")
    let reorderedList = TodayDayPlanStore(defaults: defaults)
    expect(reorderedList.items(on: friday, goals: goals).map(\.id) == [second.id, linked.id],
           "Reordering goals persists across relaunch")
    expect(reorderedList.items.filter { $0.linkedGoalID == nil } == oldTasks,
           "Moving a goal leaves all stored legacy task data intact")
    expect(reorderedList.items.count == oldTasks.count + 2, "Reorder neither loses nor duplicates rows")
    let restored = reorderedList.goalPlacements[goal.id]!
    expect(restored.id == linked.id && restored.categoryID == linked.categoryID && restored.colorID == linked.colorID &&
           restored.completedDayKeys == linked.completedDayKeys, "Reorder preserves linked history and styling")
    mixed.move(second.id, before: second.id, on: friday, goals: goals)
    expect(publications == 1, "No-op reorder does not publish")
    subscription.cancel()

    let separate = TodayDayPlanStore(defaults: VolatileDefaults())
    separate.addLinkedGoal(goal, on: friday)
    separate.addLinkedGoal(goal, on: friday)
    expect(separate.items.count == 1, "Same goal cannot be linked twice on one date")
    separate.addLinkedGoal(goal, on: saturday)
    expect(separate.items.count == 1, "Adding a recurring goal on another day does not duplicate it")
    expect(separate.items(on: friday, goals: [goal]).count == 1 && separate.items(on: saturday, goals: [goal]).count == 1, "One goal appears on every scheduled day")
    separate.remove(separate.items[0], on: friday)
    let shown = separate.scheduledDayLookup(goals: [goal])
    expect(!shown(friday) && shown(saturday), "Hidden day has no dot, later dates retain theirs")
    expect(!separate.scheduledDayLookup(goals: [])(saturday), "A deleted goal leaves no marks")
    expect(separate.items(on: friday, goals: [goal]).isEmpty && separate.items(on: saturday, goals: [goal]).count == 1, "Removing one day preserves the recurrence")
    separate.addLinkedGoal(goal, on: friday)
    expect(separate.items(on: friday, goals: [goal]).count == 1, "A removed day can be restored")
    var old = goal
    old.startsOn = nil
    let legacyProfile = VolatileDefaults()
    let baseline = TodayDayPlanStore(defaults: legacyProfile)
    baseline.anchorLegacyGoals([old], today: friday)
    let later = TodayDayPlanStore(defaults: legacyProfile)
    later.anchorLegacyGoals([old], today: monday)
    expect(later.items(on: friday, goals: [old]).count == 1, "Legacy Profile start remains stable after relaunch")
    let legacyStore = VolatileDefaults()
    let links = [20261010, 20261009].map { DayPlanItem(dayKey: $0, title: "Old", detail: "", kind: .personal, linkedGoalID: old.id) }
    legacyStore.set(try! JSONEncoder().encode(links), forKey: key)
    let upgraded = TodayDayPlanStore(defaults: legacyStore)
    expect(upgraded.items(on: thursday, goals: [old]).isEmpty && upgraded.items(on: friday, goals: [old]).count == 1, "Legacy links retain the first scheduled day")
    expect(upgraded.items(on: monday, goals: [old]).map(\.title) == [goal.title], "Multiple one-day links become one recurring row")
    expect(upgraded.items(on: monday, goals: []).isEmpty, "Deleted goals do not become tasks")

    let weeklyGoal = StreakGoal(title: "Weekly", subtitle: "", icon: "book", tintIndex: 0,
                                cadence: .weekly, source: .manual, startsOn: friday)
    let fridayGoal = StreakGoal(title: "Fridays", subtitle: "", icon: "flag", tintIndex: 0,
                                cadence: GoalCadence(type: .weekdays, weekdays: [6]), source: .manual, startsOn: friday)
    let roster = [weeklyGoal, goal, fridayGoal]
    let calendarOnly = TodayDayPlanStore(defaults: VolatileDefaults())
    let weeklyDots = calendarOnly.scheduledDayLookup(goals: [weeklyGoal])
    expect(!weeklyDots(thursday) && weeklyDots(friday) && weeklyDots(saturday), "Flexible weekly goals mark every scheduled day")
    let weekdayDots = calendarOnly.scheduledDayLookup(goals: [fridayGoal])
    expect(weekdayDots(friday) && !weekdayDots(saturday) && weekdayDots(nextFriday), "Profile goals respect selected weekdays")
    let list = TodayDayPlanStore(defaults: VolatileDefaults())
    let groups = DayPlanSection.groups(for: list.items(on: friday, goals: roster), goals: roster)
    expect(groups.map(\.section) == [.daily, .weekly], "The planner groups by period only")
    expect(groups[0].rows.map(\.id) == [goal.id, fridayGoal.id], "Daily and weekday goals share a section")
    expect(groups[1].rows.map(\.id) == [weeklyGoal.id], "The weekly section contains only weekly goals")
    list.move(fridayGoal.id, before: goal.id, on: friday, goals: roster)
    let reordered = DayPlanSection.groups(for: list.items(on: friday, goals: roster), goals: roster)
    expect(reordered[0].rows.map(\.id) == [fridayGoal.id, goal.id], "Goals can move within a period")
    var laterGoal = fridayGoal
    laterGoal.startsOn = saturday
    let followingFriday = date(2026, 10, 16)
    expect(laterGoal.firstScheduledDay == followingFriday, "A Saturday start on a Friday schedule opens the following Friday")
    let laterList = TodayDayPlanStore(defaults: VolatileDefaults())
    laterList.addLinkedGoal(laterGoal, on: friday)
    expect(laterList.items(on: friday, goals: [laterGoal]).isEmpty, "Linking a future goal does not show it early")
    expect(laterList.items(on: followingFriday, goals: [laterGoal]).map(\.linkedGoalID) == [laterGoal.id], "The goal appears on its first scheduled date")
    let saturdayGroups = DayPlanSection.groups(for: list.items(on: saturday, goals: roster), goals: roster)
    expect(saturdayGroups.map(\.section) == [.daily, .weekly] && saturdayGroups[0].rows.count == 1, "Empty sections and unscheduled rows disappear")
    var changed = weeklyGoal
    changed.cadence = .daily
    let revised = [changed, goal, fridayGoal]
    expect(DayPlanSection.groups(for: list.items(on: saturday, goals: revised), goals: revised).map(\.section) == [.daily], "Schedule edits regroup existing rows")
    expect(DayPlanSection.groups(for: [], goals: roster).isEmpty, "An empty plan has no headings")

    let corrupt = VolatileDefaults()
    corrupt.set(Data("not-json".utf8), forKey: key)
    expect(TodayDayPlanStore(defaults: corrupt).items.isEmpty, "Corrupt planner data fails safely")
    print("PASS: \(checks) day planner checks; no app preferences changed.")
}
`;

const cache = mkdtempSync(join(tmpdir(), 'klimax-day-planner-tests-'));
try {
    const result = spawnSync('xcrun', ['swift', '-module-cache-path', cache, '-'], {
        input: `${scaffolding}\n${progression.slice(progression.indexOf("enum StreakKind:"), progression.indexOf("struct ActivityReadButton:"))}\n${source.slice(start, end)}\n${tests}`,
        encoding: 'utf8',
        timeout: 120_000,
        maxBuffer: 2 * 1024 * 1024,
    });
    if (result.stdout) process.stdout.write(result.stdout);
    if (result.stderr) process.stderr.write(result.stderr);
    if (result.error) throw result.error;
    process.exitCode = result.status ?? 1;
} finally {
    rmSync(cache, { recursive: true, force: true });
}
