#!/usr/bin/env node
// Compile the production models/store with an in-memory persistence adapter.
import { readFileSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { spawnSync } from 'node:child_process';
const progression = readFileSync(new URL('../Klimax/ProgressionStore.swift', import.meta.url), 'utf8');
const planner = readFileSync(new URL('../Klimax/TodayView.swift', import.meta.url), 'utf8');
const collectionModels = ['ScriptureModels', 'PrayerInvitationSchedule', 'PersonalCollectionStore']
    .map(name => readFileSync(new URL(`../Klimax/${name}.swift`, import.meta.url), 'utf8')).join('\n');
// Reminder queries use the production singletons. Replace only their defaults
// adapters and fail closed if a constructor changes.
function isolatedStore(source, name, defaults = 'VolatileDefaults()') {
    const ctor = `static let shared = ${name}()`;
    if (!source.includes(ctor)) throw new Error(`Check isolated ${name} defaults before running`);
    return source.replace(ctor, `static let shared = ${name}(defaults: ${defaults})`);
}
const models = isolatedStore(progression.slice(progression.indexOf('enum StreakKind:'), progression.indexOf('struct ActivityReadButton:')), 'StreakStore');
const celebrations = progression.slice(progression.indexOf('struct StreakCelebration:'), progression.indexOf('struct StreakCelebrationView:'));
const dayModels = isolatedStore(planner.slice(planner.indexOf('private enum DayPlanKind:'), planner.indexOf('/// Gives every Today row an exact two-column geometry.')), 'TodayDayPlanStore', 'VolatileDefaults.legacyPlanner()');
const prayerDraft = planner.match(/^private struct PrayerGoalDraft \{[\s\S]*?^\}/m)?.[0];
if (!prayerDraft) throw new Error('Review the prayer goal editor model boundary');
const shared = readFileSync(new URL('../Widgets/WidgetSharedData.swift', import.meta.url), 'utf8');
const widgetPlan = [
    shared.slice(0, shared.indexOf('enum WidgetSharedStore')).replace('import WidgetKit', ''),
    shared.slice(shared.indexOf('// MARK: - Interactive daily plan'), shared.lastIndexOf('extension WidgetSharedStore {')),
    planner.slice(planner.indexOf('private func weekdayLetter('), planner.indexOf('private struct TodayWidgetAtmosphere')),
    planner.slice(planner.indexOf('@MainActor\nprivate struct PlanWidgetSource {'), planner.indexOf('private enum DayPlanKind:'))
].join('\n');
const support = String.raw`
import Foundation
import SwiftUI
import Combine
enum Paper { static let gold = Color.red; static let ink = Color.black }
final class VolatileDefaults: UserDefaults {
    var values: [String: Any] = [:]
    var writes = 0
    override func dictionaryRepresentation() -> [String: Any] { values }
    override func removeObject(forKey key: String) { values.removeValue(forKey: key) }
    override func data(forKey name: String) -> Data? { values[name] as? Data }
    override func set(_ value: Any?, forKey name: String) { values[name] = value; writes += 1 }

    fileprivate func seedTasks(_ rows: [DayPlanItem]) {
        set(try! JSONEncoder().encode(rows), forKey: "today.dayPlan.v1")
    }
    static func legacyPlanner() -> VolatileDefaults {
        let defaults = VolatileDefaults()
        defaults.seedTasks([DayPlanItem(dayKey: 20261123, title: "Task", detail: "", kind: .reading,
            tracking: ActivityTarget(source: .scripture), cadence: .init(type: .daily))])
        return defaults
    }
}
@MainActor
enum WidgetSharedStore {
    static let inbox = PlanWidgetInbox(defaults: VolatileDefaults())
    static var published: [PhoneWidgetCard] = []
    static var inboxReads = 0
    static func consumePlanChanges(_ apply: (PlanWidgetChange) -> Void) {
        inboxReads += 1
        inbox.consume(apply)
    }
    static func updatePlan(_ days: [PhoneWidgetCard]) { published = days }
    static func cancelFinishedGoalReminders(after change: PlanWidgetChange, in days: [PhoneWidgetCard]) {}
}
`;
const tests = String.raw`
MainActor.assumeIsolated {
    var checks = 0
    func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        checks += 1; if !condition() { fatalError("FAIL: \(message)") }
    }
    func date(_ day: Int, hour: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }
    let monday = date(23), tuesday = date(24), nextMonday = date(30)
    do {
        var draft = PrayerGoalDraft(ActivityTarget(source: .prayer, target: 4))
        expect(!draft.specific && draft.valid && draft.amount == 4, "An unrestricted prayer goal opens with its saved count")
        draft.specific = true
        expect(!draft.valid && draft.amount == 0, "Opening an empty prayer list cannot silently create a one-prayer goal")
        draft.ids = ["morning", "evening"]
        expect(draft.valid && draft.amount == 2, "Named prayers determine the target independently of the numeric count")
        draft.specific = false
        expect(draft.valid && draft.amount == 4, "Switching back to any prayer restores the previous count")
        draft.quantity = 3
        draft.specific = true
        expect(draft.valid && draft.ids == ["morning", "evening"] && draft.amount == 2,
               "Switching modes retains the named selection after a numeric edit")
        draft.ids.removeAll()
        expect(!draft.valid, "Removing the last selected prayer disables confirmation")
        draft.specific = false
        expect(draft.valid && draft.amount == 3, "The numeric edit remains available when the list is cleared")
        let edited = PrayerGoalDraft(ActivityTarget(source: .prayer, target: 1, allowedItemIDs: ["morning", "evening"]))
        expect(edited.specific && edited.valid && edited.amount == 2 && edited.ids == ["morning", "evening"],
               "An existing named goal reopens with its selections, even if a legacy count was stale")
    }
    do {
        let profile = StreakStore(defaults: VolatileDefaults())
        let days = StreakStore.profileDays(ending: tuesday)
        expect(days == (18...24).map { date($0, hour: 0) },
               "Profile shows seven local dates ending today even across a week boundary")
        @MainActor func entry(_ id: UUID, _ day: Date) -> StreakStore.GoalDay {
            profile.profileDay(for: profile.allGoals.first { $0.id == id }!, on: day)
        }
        let reading = profile.addGoal(title: "Reading", subtitle: "",
            cadence: GoalCadence(type: .weekdays, weekdays: [2,3,5,7]), source: .scripture,
            icon: "book", tintIndex: 0, targetPerDay: 2, startsOn: tuesday)!
        profile.record(.scripture, itemID: "older", date: monday)
        expect(!entry(reading.id, monday).scheduled && entry(reading.id, monday).amount == 0 &&
               !entry(reading.id, date(25)).scheduled, "Rest days and activity before the start are excluded")
        expect(entry(reading.id, monday).calendarProgress == nil && entry(reading.id, date(25)).calendarProgress == nil &&
               entry(reading.id, tuesday).calendarProgress == 0, "Only due dates get an empty progress track")
        profile.record(.scripture, itemID: "one", date: tuesday)
        let partial = entry(reading.id, tuesday)
        expect(partial.calendarProgress == 0.5, "One of two chapters draws half of a calendar line")
        expect(partial.scheduled && !partial.weekly && !partial.completed && partial.amount == 1 &&
               partial.target == 2 && partial.date == days.last, "A partial reading day shows one of two chapters")
        profile.toggleCheckIn(goalID: reading.id, on: tuesday, celebrate: false)
        expect(entry(reading.id, tuesday).calendarProgress == 1, "The second chapter fills the line")
        expect(entry(reading.id, tuesday).completed && entry(reading.id, tuesday).amount == 2,
               "Manual and automatic credit complete a day together")
        profile.toggleCheckIn(goalID: reading.id, on: tuesday, celebrate: false)
        expect(!entry(reading.id, tuesday).completed && entry(reading.id, tuesday).amount == 1,
               "Undo refreshes the day without discarding automatic progress")
        var changed = profile.goals[0]
        changed.cadence = .weekly
        changed.targetPerDay = 4
        profile.updateGoal(changed, date: date(25))
        profile.record(.scripture, itemID: "two", date: date(25))
        expect(!entry(reading.id, tuesday).weekly && entry(reading.id, tuesday).target == 2 &&
               entry(reading.id, date(25)).weekly && entry(reading.id, date(25)).target == 4 &&
               entry(reading.id, date(25)).amount == 1, "The new weekly rule begins without subtracting older daily work")
        let switched = profile.profilePeriods(for: profile.goals[0], through: date(26))
        expect(switched.map(\.weekly) == [false, true] && switched.map(\.target) == [2, 4] &&
               switched.map(\.amount) == [1, 1] && switched.allSatisfy { !$0.completed },
               "A midweek change keeps the earlier daily deadline and just one weekly quota")
        profile.deleteGoal(changed, on: date(26))
        expect(entry(reading.id, date(25)).completed && !entry(reading.id, date(26)).completed &&
               !entry(reading.id, date(27)).scheduled, "Archived carry-over cannot create a new contribution on the final day")
        profile.clearGoalProgress(goalID: reading.id, on: date(25))
        expect(!entry(reading.id, date(25)).completed && entry(reading.id, tuesday).amount == 1,
               "Clearing archived weekly progress leaves prior daily rules intact")
        let flexible = profile.addGoal(title: "Weekly", subtitle: "", cadence: .weekly, source: .manual,
            icon: "flag", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
        profile.toggleCheckIn(goalID: flexible.id, on: monday, celebrate: false)
        profile.toggleCheckIn(goalID: flexible.id, on: tuesday, celebrate: false)
        profile.toggleCheckIn(goalID: flexible.id, on: tuesday, celebrate: false)
        expect(entry(flexible.id, monday).completed && entry(flexible.id, monday).amount == 1 &&
               entry(flexible.id, tuesday).amount == 2, "Weekly dots count only each day's contributions")
        expect(!entry(flexible.id, date(25)).completed && entry(flexible.id, date(25)).amount == 0,
               "A weekly completion does not repeat on later dates")
        expect(entry(flexible.id, monday).calendarProgress == 1.0 / 3 &&
               entry(flexible.id, tuesday).calendarProgress == 2.0 / 3 &&
               entry(flexible.id, date(25)).calendarProgress == 0,
               "Weekly calendar bars show the contribution of each day, without double counting")
        profile.toggleCheckIn(goalID: flexible.id, on: nextMonday, celebrate: false)
        expect(entry(flexible.id, nextMonday).amount == 1, "A new Monday starts the quota over, even on a rolling strip")
        let weeks = profile.profilePeriods(for: profile.goals[0], through: nextMonday)
        expect(weeks.map(\.date) == [date(29, hour: 0), date(30, hour: 0)] &&
               weeks.map(\.completed) == [true, false] && weeks.map(\.amount) == [3, 1],
               "A weekly goal counts the prior Sunday and the current partial week, one result each")
        let earlier = profile.profilePeriods(for: profile.goals[0], through: monday)
        expect(earlier.count == 1 && !earlier[0].completed && earlier[0].amount == 1,
               "Earlier weekly results cannot see later contributions")
        let late = profile.addGoal(title: "Late start", subtitle: "", cadence: .weekly, source: .scripture,
            icon: "book", tintIndex: 0, targetPerDay: 3, startsOn: tuesday)!
        expect(!entry(late.id, monday).scheduled && entry(late.id, tuesday).amount == 1 &&
               entry(late.id, date(25)).amount == 1, "A weekly target never absorbs activity before its start")
        let twice = profile.addGoal(title: "Twice", subtitle: "",
            cadence: GoalCadence(type: .weekdays, weekdays: [2,5]), source: .manual,
            icon: "flag", tintIndex: 0, startsOn: date(1))!
        profile.toggleCheckIn(goalID: twice.id, on: monday, celebrate: false)
        let scheduled = profile.profilePeriods(for: profile.goals[0], through: date(28))
        expect(scheduled.map(\.date) == [5,9,12,16,19,23,26].map { date($0, hour: 0) } &&
               scheduled.filter(\.completed).map(\.date) == [date(23, hour: 0)],
               "The last seven scheduled opportunities exclude rest days and remain oldest first")
        expect(scheduled.allSatisfy(\.scheduled) && scheduled.map(\.amount) == [0,0,0,0,0,1,0],
               "Missed scheduled dates remain real zero-progress periods on both sides of the completion")
        let daily = profile.addGoal(title: "Daily", subtitle: "", cadence: .daily, source: .manual,
            icon: "flag", tintIndex: 0, startsOn: date(21))!
        let first = profile.profilePeriods(for: daily, through: date(21))
        expect(first.count == 1 && first[0].scheduled && first[0].amount == 0 && !first[0].completed,
               "A new daily goal has exactly one empty period on its first day")
        expect(profile.profilePeriods(for: daily, through: date(20)).isEmpty &&
               profile.profilePeriods(for: daily, through: tuesday).map(\.date) == (21...24).map { date($0, hour: 0) },
               "A new goal has no padded misses before its start")
        let oldWeekly = profile.addGoal(title: "Weeks", subtitle: "", cadence: .weekly, source: .manual,
            icon: "flag", tintIndex: 0, startsOn: Calendar.current.date(byAdding: .weekOfYear, value: -8, to: monday)!)!
        let seven = profile.profilePeriods(for: oldWeekly, through: tuesday)
        expect(seven.count == 7 && seven.allSatisfy(\.weekly) && seven.last?.date == date(24, hour: 0) &&
               seven.first?.date == Calendar.current.date(byAdding: .day, value: -37, to: date(24, hour: 0)),
               "A weekly goal traverses six previous weeks plus this week")
        expect(seven.allSatisfy { $0.scheduled && $0.amount == 0 && !$0.completed },
               "All seven weeks without activity are scheduled periods, not padding")
        expect(profile.profilePeriods(for: daily, through: .distantFuture).last?.date == Calendar.current.startOfDay(for: Date()),
               "The profile cannot count future dates")
    }
    let defaults = VolatileDefaults()
    let store = StreakStore(defaults: defaults)
    @MainActor func add(_ source: GoalSource, _ target: Int = 1, cadence: GoalCadence = .daily, metric: GoalMetric = .count, ids: Set<String> = []) -> UUID {
        store.addGoal(title: source.title, subtitle: "", cadence: cadence, source: source, icon: source.icon, tintIndex: 0, targetPerDay: target, metric: metric, allowedItemIDs: ids, startsOn: monday)!.id
    }
    @MainActor func goal(_ id: UUID) -> StreakGoal { store.goals.first { $0.id == id }! }
    @MainActor func progress(_ id: UUID, _ day: Date = monday) -> Int { store.progressToday(goal(id), date: day) }
    // A goal created later in the day must still see earlier activity.
    store.record(.stories, itemID: "one", date: monday)
    let storyRule = ActivityTarget(source: .stories, target: 3)
    expect(store.activityProgress(storyRule, on: monday) == 1, "Activity exists independently of goals")
    let stories = add(.stories, 3)
    expect(progress(stories) == 1, "A later goal reads existing activity")
    store.record(.stories, itemID: "two", date: monday)
    store.record(.stories, itemID: "three", date: monday)
    expect(progress(stories) == 3 && store.isDone(goal(stories), on: monday), "Three read stories complete goal")
    expect(store.activityProgress(storyRule, on: monday) == 3, "Activity totals match the goal's progress")
    let writes = defaults.writes
    store.record(.stories, itemID: "three", date: monday)
    expect(defaults.writes == writes && progress(stories) == 3, "Duplicate callback does not count or write")
    expect(progress(stories, tuesday) == 0, "Daily progress resets")
    let prayers = add(.prayer, 2)
    store.record(.prayer, itemID: "morning", occurrenceID: "session1", date: monday)
    store.record(.prayer, itemID: "morning", occurrenceID: "session1", date: monday)
    expect(progress(prayers) == 1, "A prayer session cannot count twice")
    store.record(.prayer, itemID: "morning", occurrenceID: "session2", date: monday)
    expect(progress(prayers) == 2 && store.isDone(goal(prayers), on: monday), "Same prayer in two sessions counts twice")
    let selectedPrayer = add(.prayer, 1, ids: ["evening"])
    expect(progress(selectedPrayer) == 0, "Prayer content filter excludes other prayers")
    store.record(.prayer, itemID: "evening", occurrenceID: "session3", date: monday)
    expect(progress(selectedPrayer) == 1, "Selected prayer counts")
    expect(store.completedItemIDs(for: .prayer, on: monday) == ["morning", "evening"],
           "Prayer shortcuts mark each selected title once even when sessions repeat")
    let week = add(.stories, 4, cadence: .weekly)
    store.record(.stories, itemID: "four", date: tuesday)
    expect(progress(week, tuesday) == 4 && store.isDone(goal(week), on: tuesday), "Weekly target accumulates multiple days")
    expect(progress(week, monday) == 3, "Past date excludes future activity")
    expect(store.completedItemIDs(for: .stories, on: tuesday) == ["four"],
           "Daily shortcuts skip only today's stories")
    expect(store.completedItemIDs(for: .stories, on: tuesday, weekly: true) == ["one", "two", "three", "four"],
           "Weekly suggestions skip earlier readings in the same week")
    expect(store.completedItemIDs(for: .stories, on: tuesday, weekly: true, since: tuesday) == ["four"],
           "The shortcuts use the same start date as the weekly goal")
    expect(store.completedItemIDs(for: .stories, on: nextMonday, weekly: true).isEmpty,
           "Shortcuts reset with the new week")
    let delayed = store.addGoal(title: "Από την Τρίτη", subtitle: "", cadence: .weekly, source: .stories,
                                icon: "book", tintIndex: 0, targetPerDay: 3, startsOn: tuesday)!
    expect(progress(delayed.id, monday) == 0 && progress(delayed.id, tuesday) == 1,
           "A scheduled weekly goal excludes activity from before its start day")
    expect(progress(week, nextMonday) == 0 && !store.isDone(goal(week), on: nextMonday), "Weekly reset")
    let weekdays = add(.scripture, cadence: GoalCadence(type: .weekdays, weekdays: [3]))
    store.record(.scripture, itemID: "john:1", date: monday)
    expect(progress(weekdays) == 0 && !store.isDone(goal(weekdays), on: monday), "Unscheduled days do not complete goals")
    store.record(.scripture, itemID: "john:1", date: tuesday)
    expect(progress(weekdays, tuesday) == 1, "Scheduled day counts")
    let weeklyManual = add(.manual, 2, cadence: .weekly)
    store.record(goalID: weeklyManual, date: monday)
    store.record(goalID: weeklyManual, date: tuesday)
    expect(progress(weeklyManual, tuesday) == 2, "Manual weekly check-ins accumulate too")
    let three = add(.manual, 3, cadence: .weekly)
    store.record(goalID: three, date: monday, celebrate: false)
    expect(progress(three) == 1 && !store.isDone(goal(three), on: monday), "One tap credits one unit")
    store.record(goalID: three, date: tuesday, celebrate: false)
    let reopened = StreakStore(defaults: defaults)
    let sharedGoal = reopened.goals.first { $0.id == three }!
    expect(reopened.progressToday(sharedGoal, date: tuesday) == 2, "Profile reads the same persisted partial goal")
    store.record(goalID: three, date: tuesday, celebrate: false)
    store.record(goalID: three, date: tuesday, celebrate: false)
    expect(progress(three, tuesday) == 3 && store.isDone(goal(three), on: tuesday), "Check-ins stop at the target")
    store.undoManualCheckIn(goalID: three, on: monday)
    expect(progress(three, tuesday) == 2 && !store.isDone(goal(three), on: tuesday), "Undoing Monday also corrects a later completion")
    store.record(goalID: three, date: tuesday, celebrate: false)
    store.undoManualCheckIn(goalID: three, on: tuesday)
    expect(progress(three, tuesday) == 2 && progress(three, nextMonday) == 0, "Re-adding and undoing a check-in respects the week")
    store.undoManualCheckIn(goalID: prayers, on: monday)
    expect(progress(prayers) == 3, "Undo of manual check-ins never removes automatic activity")
    store.setPlannerCompletion(goalID: week, completed: true, date: tuesday)
    store.setPlannerCompletion(goalID: week, completed: false, date: tuesday)
    expect(store.isDone(goal(week), on: tuesday), "Undo does not erase genuine activity")
    let overrideGoal = add(.prayer, 100, cadence: .weekly)
    store.setPlannerCompletion(goalID: overrideGoal, completed: true, date: monday)
    expect(store.isManuallyCompleted(goal(overrideGoal), on: tuesday), "Weekly manual completion visible across period")
    store.setPlannerCompletion(goalID: overrideGoal, completed: false, date: tuesday)
    expect(progress(overrideGoal, tuesday) == 3 && !store.isDone(goal(overrideGoal), on: tuesday), "Undo restores real partial progress")
    let listening = add(.didaches, 1, metric: .minutes)
    let filteredListening = add(.didaches, 1, metric: .minutes, ids: ["audioA"])
    for _ in 0..<30 { store.addListeningSeconds(1, itemID: "audioA", date: monday) }
    for _ in 0..<30 { store.addListeningSeconds(1, itemID: "audioB", date: monday) }
    store.flushListeningProgress(date: monday)
    expect(progress(listening) == 1 && progress(filteredListening) == 0, "Listening totals and item filters")
    for invalid in [Double.nan, Double.infinity, -1, 100] { store.addListeningSeconds(invalid, itemID: "audioA", date: monday) }
    store.flushListeningProgress(date: monday)
    expect(progress(filteredListening) == 0, "Invalid durations/seeks cannot add listening")
    for _ in 0..<30 { store.addListeningSeconds(1, itemID: "audioA", date: monday) }
    store.flushListeningProgress(date: monday)
    expect(progress(filteredListening) == 1, "Filtered listening reaches target")
    expect(!store.recordMediaCompletion(itemID: "seek-only", duration: 100, date: monday), "Seeking to end cannot complete an episode")
    for _ in 0..<45 { store.addListeningSeconds(1, itemID: "double-speed", playbackSeconds: 2, date: monday) }
    expect(store.recordMediaCompletion(itemID: "double-speed", duration: 100, date: monday), "Played content can complete an episode at faster speed")
    expect(store.activityProgress(ActivityTarget(source: .didaches, metric: .minutes, allowedItemIDs: ["double-speed"]), on: monday) == 0, "Playback speed does not inflate actual listening minutes")
    expect(store.activityProgress(ActivityTarget(source: .didaches, allowedItemIDs: ["double-speed"]), on: monday) == 1, "Media completion counts once")
    store.recordMediaCompletion(itemID: "double-speed", duration: 100, date: monday)
    expect(store.activityProgress(ActivityTarget(source: .didaches, allowedItemIDs: ["double-speed"]), on: monday) == 1, "End callback deduplicates threshold completion")
    expect(!store.recordMediaCompletion(itemID: "double-speed", duration: 100, date: tuesday), "Yesterday's consumed playback cannot create a new completion")
    for _ in 0..<90 { store.addListeningSeconds(1, itemID: "double-speed", date: tuesday) }
    expect(store.recordMediaCompletion(itemID: "double-speed", duration: 100, date: tuesday), "A genuine replay can count on a new day")
    // Every automatic source must update both the activity ledger and its goal.
    for source in GoalSource.allCases where !source.isManualEntry {
        let id = add(source)
        store.record(source.appKind!, itemID: "coverage", date: nextMonday)
        expect(progress(id, nextMonday) >= 1, "Source integration: \(source)")
        expect(store.activityProgress(ActivityTarget(source: source), on: nextMonday) >= 1, "Standalone source: \(source)")
    }
    store.recordPrayer(itemID: "office", categoryID: "megali-evdomada", occurrenceID: "office-session", date: tuesday)
    expect(store.activityProgress(ActivityTarget(source: .services, allowedItemIDs: ["office"]), on: tuesday) == 1, "Holy Week prayer also advances office reading")
    store.recordPrayer(itemID: "psalm", categoryID: "psaltirion", occurrenceID: "psalm-session", date: tuesday)
    expect(store.activityProgress(ActivityTarget(source: .psalter, allowedItemIDs: ["psalm"]), on: tuesday) == 1, "Psalter completion shares its prayer source")
    let reload = StreakStore(defaults: defaults)
    expect(reload.activityProgress(storyRule, on: monday) == 3, "Ledger persists across relaunch")
    expect(reload.goals.count == store.goals.count, "Goal persistence retained")
    var edited = goal(stories); edited.targetPerDay = 5
    store.updateGoal(edited, date: monday)
    expect(progress(stories) == 3 && !store.isDone(goal(stories), on: monday), "Editing target retains partial progress and re-evaluates completion")
    let taskDefaults = VolatileDefaults()
    let weekday = Calendar.current.component(.weekday, from: monday)
    let legacyTasks = [
        DayPlanItem(dayKey: 20261123, title: "Stories", detail: "", kind: .reading,
                    tracking: storyRule, taskSymbol: "book", taskEmoji: "📚",
                    cadence: .init(type: .weekly), completedDayKeys: [20261123]),
        DayPlanItem(dayKey: 20261123, title: "Monday prayer", detail: "", kind: .personal,
                    tracking: ActivityTarget(source: .prayer),
                    cadence: .init(type: .weekly, weeklyDueWeekday: weekday), completedDayKeys: [20261123])
    ]
    taskDefaults.seedTasks(legacyTasks)
    let tasks = TodayDayPlanStore(defaults: taskDefaults)
    expect(tasks.items == legacyTasks, "Old tracked tasks retain their metadata, schedule and completed dates")
    expect(tasks.goalPlacements.isEmpty, "A legacy tracking rule cannot create a hidden goal")
    for day in [monday, tuesday, nextMonday] {
        expect(tasks.items(on: day, goals: []).isEmpty, "No scheduled or flexible standalone tasks reappear")
    }
    expect(TodayDayPlanStore(defaults: taskDefaults).items == legacyTasks, "Hidden task data survives relaunch")
    let syncedDefaults = VolatileDefaults()
    let profile = StreakStore(defaults: syncedDefaults)
    let plan = TodayDayPlanStore(defaults: syncedDefaults)
    var daily = profile.addGoal(title: "Prayer", subtitle: "", cadence: .daily, source: .prayer,
                                icon: "flag", tintIndex: 0, startsOn: monday)!
    expect(plan.items(on: monday, goals: profile.goals).first?.linkedGoalID == daily.id, "Profile goal immediately appears in Today")
    expect(plan.items(on: nextMonday, goals: profile.goals).count == 1, "Daily goal recurs across week boundaries")
    let center = StreakCelebrationCenter.shared
    center.dismiss()
    center.deferUntilDismissal(of: .prayer)
    profile.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "new", date: monday)
    expect(center.celebration == nil, "The prayer stays in front until dismissed")
    expect(profile.isDone(profile.goals[0], on: monday), "The prayer is saved immediately")
    center.didDismiss(.prayer)
    expect(center.celebration?.goalCount == 1 && center.celebration?.count == 1, "Dismissal presents the earned streak")
    center.dismiss()
    center.didDismiss(.prayer)
    expect(center.celebration == nil, "No duplicate celebration on another dismissal")
    expect(profile.isDone(profile.goals[0], on: monday) && !profile.isDone(profile.goals[0], on: tuesday), "Automatic progress is limited to its day")
    let future = profile.addGoal(title: "Future", subtitle: "", cadence: .daily, source: .manual,
                                 icon: "flag", tintIndex: 0, startsOn: tuesday)!
    plan.addLinkedGoal(future, on: tuesday)
    expect(plan.items(on: monday, goals: profile.goals).count == 1, "Today respects the selected start day")
    expect(plan.items(on: nextMonday, goals: profile.goals).count == 2, "Today-created goals recur once alongside Profile goals")
    profile.toggleCheckIn(goalID: future.id, on: tuesday, celebrate: false)
    expect(profile.isDone(profile.goals[0], on: tuesday), "A manual tap completes a scheduled day")
    profile.toggleCheckIn(goalID: future.id, on: tuesday)
    expect(!profile.isDone(profile.goals[0], on: tuesday) && profile.goals[0].record.activeDays.isEmpty, "Second tap reverses progress and streak")
    expect(profile.goals[0].record.best == 0, "Accidental completion cannot set a personal best")
    profile.setPlannerCompletion(goalID: daily.id, completed: true, date: tuesday)
    profile.toggleCheckIn(goalID: daily.id, on: tuesday)
    expect(profile.goals[1].record.best == 1 && !profile.isDone(profile.goals[1], on: tuesday), "Profile undo removes the manual override and retains the prayer")
    daily.title = "Renamed"
    daily.cadence = GoalCadence(type: .weekdays, weekdays: [2])
    profile.updateGoal(daily, date: monday)
    expect(plan.items(on: tuesday, goals: profile.goals).count == 1 && plan.items(on: nextMonday, goals: profile.goals).contains { $0.title == "Renamed" }, "Profile edits immediately change Today")
    plan.move(daily.id, before: future.id, on: nextMonday, goals: profile.goals)
    let restored = StreakStore(defaults: syncedDefaults)
    let restoredPlan = TodayDayPlanStore(defaults: syncedDefaults)
    expect(restoredPlan.items(on: nextMonday, goals: restored.goals).map(\.id) == [daily.id, future.id], "Reorder, schedule and identity persist together")
    restored.deleteGoal(future, on: tuesday)
    expect(restoredPlan.items(on: tuesday, goals: restored.allGoals).isEmpty, "Stopping an untouched goal on day one leaves no calendar row")
    store.toggleCheckIn(goalID: weeklyManual, on: tuesday)
    expect(progress(weeklyManual, tuesday) == 1 && !store.isDone(goal(weeklyManual), on: tuesday), "Undo weekly completion keeps earlier units")
    store.toggleCheckIn(goalID: prayers, on: monday)
    expect(progress(prayers) == 3, "Tapping an automatic completion preserves activity")
    // The planner circle counts repeated taps even when they all land on one date.
    for cadence in [GoalCadence.daily, .weekly] {
        let taps = StreakStore(defaults: VolatileDefaults())
        let target = taps.addGoal(title: "Μελέτη", subtitle: "", cadence: cadence, source: .manual,
                                  icon: "book", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
        for expected in [1, 2, 3, 2, 3] { // partial, finish, undo one unit, finish again
            taps.toggleCheckIn(goalID: target.id, on: monday, celebrate: false)
            let current = taps.goals[0]
            expect(taps.progressToday(current, date: monday) == expected &&
                   taps.isDone(current, on: monday) == (expected == 3),
                   "\(cadence.type) same-day taps must reach \(expected)/3 and only finish at 3")
            let carried = cadence.type == .weekly ? expected : 0
            expect(taps.progressToday(current, date: tuesday) == carried &&
                   taps.isDone(current, on: tuesday) == (carried == 3),
                   "\(cadence.type) next-day progress must be \(carried)/3 after each tap")
        }
    }

    // One flexible weekly target, with no weekdays selected, recorded from either screen.
    let weeklyDefaults = VolatileDefaults()
    let weeklyStore = StreakStore(defaults: weeklyDefaults)
    let weeklyPlan = TodayDayPlanStore(defaults: weeklyDefaults)
    let book = weeklyStore.addGoal(title: "Διάβασμα", subtitle: "", cadence: .weekly, source: .manual,
                                   icon: "book", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
    let sunday = date(29)
    for day in 23...29 {
        expect(weeklyPlan.items(on: date(day), goals: weeklyStore.goals).map(\.linkedGoalID) == [book.id], "Weekly goal is visible once on day \(day)")
    }
    weeklyStore.toggleCheckIn(goalID: book.id, on: monday, celebrate: false)
    expect(weeklyStore.progressToday(weeklyStore.goals[0], date: tuesday) == 1, "Monday's reading carries forward")
    weeklyStore.toggleCheckIn(goalID: book.id, on: date(26), celebrate: false)
    expect(weeklyStore.progressToday(weeklyStore.goals[0], date: sunday) == 2, "Sunday includes earlier readings")
    weeklyStore.toggleCheckIn(goalID: book.id, on: sunday, celebrate: false)
    let restoredWeek = StreakStore(defaults: weeklyDefaults)
    expect(restoredWeek.isDone(restoredWeek.goals[0], on: sunday) && restoredWeek.goals[0].record.activeDays.count == 1, "Three readings earn one weekly completion")
    expect(restoredWeek.progressToday(restoredWeek.goals[0], date: nextMonday) == 0, "New week starts on Monday")
    expect(restoredWeek.progressToday(restoredWeek.goals[0], date: tuesday) == 1, "Earlier view never sees later check-ins")
    restoredWeek.toggleCheckIn(goalID: book.id, on: sunday, celebrate: false)
    expect(restoredWeek.progressToday(restoredWeek.goals[0], date: sunday) == 2, "Undoing Sunday keeps the other two readings")
    let linked = weeklyStore.addGoal(title: "Προσευχή", subtitle: "", cadence: .weekly, source: .prayer,
                                    icon: "hands.sparkles", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
    weeklyStore.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "read", date: monday)
    weeklyStore.toggleCheckIn(goalID: linked.id, on: monday, celebrate: false)
    expect(weeklyStore.progressToday(weeklyStore.goals[0], date: tuesday) == 2, "Manual and automatic entries on one date add up")
    expect(weeklyStore.activityProgress(ActivityTarget(source: .prayer), on: monday) == 1, "Goal taps never create activity for other goals")
    weeklyStore.toggleCheckIn(goalID: linked.id, on: tuesday, celebrate: false)
    expect(weeklyStore.isDone(weeklyStore.goals[0], on: sunday), "A linked goal can finish with a circle tap")
    weeklyStore.toggleCheckIn(goalID: linked.id, on: sunday, celebrate: false)
    weeklyStore.undoManualCheckIn(goalID: linked.id, on: sunday)
    expect(weeklyStore.progressToday(weeklyStore.goals[0], date: sunday) == 1, "Undo preserves automatic prayer activity")
    let duration = weeklyStore.addGoal(title: "Ακρόαση", subtitle: "", cadence: .weekly, source: .didaches,
                                      icon: "waveform", tintIndex: 0, targetPerDay: 30, metric: .minutes, startsOn: monday)!
    weeklyStore.toggleCheckIn(goalID: duration.id, on: tuesday, celebrate: false)
    expect(weeklyStore.progressToday(weeklyStore.goals[0], date: sunday) == 30, "Time goals allow a manual confirmation")
    weeklyStore.toggleCheckIn(goalID: duration.id, on: sunday, celebrate: false)
    expect(weeklyStore.progressToday(weeklyStore.goals[0], date: sunday) == 0, "Time confirmation is reversible")
    // The store saves synchronously. The UI releases the result after
    // checkmark animation and, when applicable, native cover dismissal.
    let dailyDefaults = VolatileDefaults()
    let timing = StreakStore(defaults: dailyDefaults)
    let reading = timing.addGoal(title: "Ανάγνωση", subtitle: "", cadence: .daily, source: .manual,
                                 icon: "book", tintIndex: 0, startsOn: monday)!
    let twice = timing.addGoal(title: "Δύο φορές", subtitle: "", cadence: .daily, source: .prayer,
                               icon: "flag", tintIndex: 0, targetPerDay: 2, startsOn: monday)!
    center.dismiss()
    timing.toggleCheckIn(goalID: reading.id, on: monday)
    expect(center.celebration == nil && !center.hasPendingCelebration, "A completed goal stays silent when another remains")
    expect(timing.goals[1].record.current == 1, "Individual streaks still update immediately")
    expect(timing.globalStreak(on: monday) == 0 && timing.globalBestStreak == 0,
           "One completed goal out of two cannot start a daily streak or set a best")
    expect(!timing.weekStatus(date: monday)[0].isActive && timing.weekStatus(for: reading.id, date: monday)[0].isActive,
           "The global calendar requires all goals while an individual calendar keeps its checkmark")
    let partialAnimation = center.beginFeedback()
    timing.toggleCheckIn(goalID: twice.id, on: monday)
    expect(center.celebration == nil && !center.hasPendingCelebration, "No streak on partial progress")
    expect(timing.globalStreak(on: monday) == 0, "Partial progress on the last goal does not complete the day")
    let finalAnimation = center.beginFeedback()
    timing.toggleCheckIn(goalID: twice.id, on: monday)
    expect(timing.isDone(timing.goals[0], on: monday), "The goal is saved before the animation ends")
    expect(center.pendingGoalID == twice.id && center.celebration == nil, "The checkmark stays visible before the popup")
    center.finishFeedback(partialAnimation)
    expect(center.celebration == nil, "An earlier tap cannot release the final animation")
    center.finishFeedback(finalAnimation)
    expect(center.celebration?.goalCount == 2 && center.celebration?.count == 1, "The final animation releases one combined streak")
    center.dismiss()
    timing.toggleCheckIn(goalID: twice.id, on: monday)
    expect(center.celebration == nil, "Undo does not present another streak")
    let relaunched = StreakStore(defaults: dailyDefaults)
    expect(relaunched.globalStreak(on: monday) == 0 && !relaunched.weekStatus(date: monday)[0].isActive,
           "Undoing just one goal revokes the day even after relaunch")
    relaunched.toggleCheckIn(goalID: twice.id, on: monday)
    expect(relaunched.isDone(relaunched.goals[0], on: monday) && center.celebration == nil, "Rechecking after relaunch never repeats today's popup")
    timing.toggleCheckIn(goalID: twice.id, on: monday)
    timing.toggleCheckIn(goalID: reading.id, on: tuesday)
    timing.toggleCheckIn(goalID: twice.id, on: tuesday)
    expect(timing.globalStreak(on: tuesday) == 1 && !timing.weekStatus(date: tuesday)[1].isActive,
           "Yesterday's completed streak stays visible without crediting a partial day")
    expect(timing.globalStreak(on: date(25)) == 0, "A missed daily target breaks the streak the next morning")
    let interrupted = center.beginFeedback()
    timing.toggleCheckIn(goalID: twice.id, on: tuesday)
    expect(center.hasPendingCelebration, "The next day's final check-in is eligible")
    timing.toggleCheckIn(goalID: twice.id, on: tuesday)
    center.finishFeedback(interrupted)
    expect(center.celebration == nil && !center.hasPendingCelebration, "Undo during a checkmark cancels its celebration")
    center.deferUntilDismissal(of: .goalDetails)
    let detailsAnimation = center.beginFeedback()
    timing.recordPrayer(itemID: "evening", categoryID: "evening", occurrenceID: "session", date: tuesday)
    center.finishFeedback(detailsAnimation)
    expect(center.pendingGoalID == twice.id && center.celebration == nil, "Goal details must finish dismissing even after progress animation")
    center.didDismiss(.prayer)
    expect(center.hasPendingCelebration && center.celebration == nil, "An unrelated dismissal cannot release the streak")
    center.didDismiss(.goalDetails)
    expect(!center.hasPendingCelebration && center.celebration?.goalCount == 2 && center.celebration?.count == 2, "Closing details releases the result once")
    center.dismiss()
    let listeningStore = StreakStore(defaults: VolatileDefaults())
    let minutes = listeningStore.addGoal(title: "Ακρόαση", subtitle: "", cadence: .daily, source: .didaches,
                                 icon: "waveform", tintIndex: 0, targetPerDay: 20, metric: .minutes, startsOn: monday)!
    listeningStore.toggleCheckIn(goalID: minutes.id, on: monday)
    expect(center.celebration?.goalCount == 1, "A confirmed listening goal alone completes the day")
    expect(center.celebration?.previousCount == 0 && center.celebration?.count == 1, "The first streak starts at zero")
    center.dismiss()
    listeningStore.toggleCheckIn(goalID: minutes.id, on: tuesday)
    expect(center.celebration?.previousCount == 1 && center.celebration?.count == 2, "Second consecutive day advances 1 to 2")
    center.dismiss()
    listeningStore.toggleCheckIn(goalID: minutes.id, on: date(25))
    expect(center.celebration?.previousCount == 2 && center.celebration?.count == 3, "Third consecutive day advances 2 to 3")
    center.dismiss()
    listeningStore.toggleCheckIn(goalID: minutes.id, on: nextMonday)
    expect(center.celebration?.previousCount == 0 && center.celebration?.count == 1, "An expired streak restarts without displaying the old total")
    center.dismiss()
    let existingChurch = timing.addGoal(title: "Κυριακή", subtitle: "", cadence: .weekly, source: .church,
                                        icon: "building.columns", tintIndex: 0, startsOn: monday)!
    timing.toggleCheckIn(goalID: existingChurch.id, on: monday, celebrate: false)
    expect(timing.goals[0].source.isManualEntry && timing.isDone(timing.goals[0], on: monday), "Legacy church goals remain manual")
    expect(center.celebration == nil, "Silent history updates stay silent")
    timing.toggleCheckIn(goalID: existingChurch.id, on: nextMonday)
    expect(timing.goals[0].record.current == 2 && center.celebration == nil, "Weekly streaks still advance without separate popups")
    // A flexible weekly goal is visible every day but never gates the daily summary.
    let mixed = StreakStore(defaults: VolatileDefaults())
    let weeklyReading = mixed.addGoal(title: "Διάβασμα", subtitle: "", cadence: .weekly, source: .manual,
                                      icon: "book", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
    let dailyPrayer = mixed.addGoal(title: "Προσευχή", subtitle: "", cadence: .daily, source: .prayer,
                                    icon: "flag", tintIndex: 0, startsOn: monday)!
    let mondayOnly = mixed.addGoal(title: "Δευτέρα", subtitle: "", cadence: GoalCadence(type: .weekdays, weekdays: [2]),
                                   source: .manual, icon: "flag", tintIndex: 0, startsOn: monday)!
    mixed.toggleCheckIn(goalID: weeklyReading.id, on: monday)
    mixed.toggleCheckIn(goalID: dailyPrayer.id, on: monday)
    expect(center.celebration == nil, "A goal scheduled for this weekday still counts")
    expect(mixed.globalStreak(on: monday) == 0, "The Monday-only goal is also required on Monday")
    mixed.toggleCheckIn(goalID: mondayOnly.id, on: monday)
    expect(center.celebration?.goalCount == 2, "The daily summary shows 2/2 while weekly reading is at 1/3")
    expect(mixed.globalStreak(on: monday) == 1, "The incomplete flexible weekly goal does not block a completed day")
    center.dismiss()
    expect(mixed.goalStatuses(on: tuesday).count == 2 && mixed.progressToday(mixed.goals.last!, date: tuesday) == 1,
           "Weekly reading remains visible with its progress intact")
    mixed.toggleCheckIn(goalID: weeklyReading.id, on: tuesday)
    mixed.toggleCheckIn(goalID: weeklyReading.id, on: tuesday)
    expect(center.celebration == nil, "Finishing weekly reading first does not trigger the daily summary")
    expect(mixed.globalStreak(on: tuesday) == 1 && !mixed.weekStatus(date: tuesday)[1].isActive,
           "A weekly completion cannot extend a daily streak")
    mixed.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "daily", date: tuesday)
    expect(center.celebration?.goalCount == 1, "Completed weekly goals are excluded from the daily total too")
    expect(mixed.globalStreak(on: tuesday) == 2 && center.celebration?.count == 2,
           "Tuesday's prayer completes Tuesday without another Monday-only check-in")
    center.dismiss()
    mixed.toggleCheckIn(goalID: dailyPrayer.id, on: date(25))
    expect(center.celebration?.goalCount == 1, "Daily goals can finish before the weekly goal is touched again")
    center.dismiss()
    mixed.toggleCheckIn(goalID: weeklyReading.id, on: date(25))
    mixed.toggleCheckIn(goalID: weeklyReading.id, on: date(25))
    expect(center.celebration == nil, "Reaching the weekly target later cannot repeat the daily popup")
    let weeklyOnly = StreakStore(defaults: VolatileDefaults())
    expect(weeklyOnly.globalStreak(on: monday) == 0, "An empty schedule earns no streak")
    let flexible = weeklyOnly.addGoal(title: "Reading", subtitle: "", cadence: .weekly, source: .manual,
                                      icon: "book", tintIndex: 0, startsOn: monday)!
    weeklyOnly.toggleCheckIn(goalID: flexible.id, on: monday)
    expect(center.celebration == nil && !center.hasPendingCelebration, "No daily summary on a weekly-only day")
    expect(weeklyOnly.globalStreak(on: monday) == 0 && weeklyOnly.globalBestStreak == 0 &&
           !weeklyOnly.weekStatus(date: monday)[0].isActive, "Weekly-only days never earn global streak credit")
    expect(weeklyOnly.currentStreak(for: weeklyOnly.goals[0], date: monday) == 1,
           "The weekly goal retains its own weekly streak")
    let overlap = StreakStore(defaults: VolatileDefaults())
    for index in 1...2 {
        _ = overlap.addGoal(title: "Prayer \(index)", subtitle: "", cadence: .daily, source: .prayer,
                            icon: "flag", tintIndex: 0, startsOn: monday)
    }
    var laterGoal = overlap.addGoal(title: "Tomorrow", subtitle: "", cadence: .daily, source: .manual,
                                    icon: "flag", tintIndex: 0, startsOn: tuesday)!
    _ = overlap.addGoal(title: "Friday", subtitle: "", cadence: GoalCadence(type: .weekdays, weekdays: [6]),
                        source: .manual, icon: "flag", tintIndex: 0, startsOn: monday)
    center.deferUntilDismissal(of: .prayer)
    overlap.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "both", date: monday)
    expect(center.hasPendingCelebration && center.celebration == nil, "Two goals completed by one prayer wait for dismissal")
    center.didDismiss(.prayer)
    expect(center.celebration?.goalCount == 2, "Only today's scheduled goals count in the summary")
    center.dismiss()
    center.deferUntilDismissal(of: .prayer)
    overlap.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "next", date: tuesday)
    expect(!center.hasPendingCelebration, "Prayer stays silent while a third goal is due")
    center.didDismiss(.prayer)
    expect(center.celebration == nil, "No individual popup after a nonfinal prayer")
    expect(overlap.globalStreak(on: monday) == 1 && overlap.globalStreak(on: tuesday) == 1,
           "A later start preserves Monday but requires the new goal from Tuesday")
    overlap.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "third", date: date(25))
    overlap.toggleCheckIn(goalID: laterGoal.id, on: date(25))
    expect(center.celebration?.count == 1 && overlap.globalBestStreak == 1,
           "After a partial Tuesday the next complete day restarts at one despite a three-day prayer streak")
    center.dismiss()
    laterGoal.targetPerDay = 2
    overlap.updateGoal(laterGoal, date: date(25))
    expect(overlap.globalStreak(on: date(25)) == 0 && !overlap.weekStatus(date: monday)[2].isActive,
           "Raising a target above today's progress revokes today's credit")
    overlap.toggleCheckIn(goalID: laterGoal.id, on: date(25), celebrate: false)
    expect(overlap.globalStreak(on: date(25)) == 1, "Finishing the revised target restores today's credit")
    // Older saves have no ledger. Merge duplicate events from overlapping goals once.
    let legacyDefaults = VolatileDefaults()
    var oldGoal = goal(prayers)
    oldGoal.record = StreakRecord(dailyItems: [StreakStore.dayStamp(monday): ["morning"]])
    let oldObject = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(oldGoal))
    legacyDefaults.set(try! JSONSerialization.data(withJSONObject: ["goals": [oldObject, oldObject], "freezesEquipped": 2]), forKey: "klimax.streaks.v1")
    let migrated = StreakStore(defaults: legacyDefaults)
    expect(migrated.activityProgress(ActivityTarget(source: .prayer), on: monday) == 1, "Legacy overlapping goals deduplicate into history")
    migrated.record(.prayer, itemID: "morning", occurrenceID: "new", date: monday)
    expect(migrated.progressToday(migrated.goals[0], date: monday) == 2, "Migration retains old prayer plus new session")
    var legacyMinutes = goal(listening)
    legacyMinutes.record = StreakRecord(dailySeconds: [StreakStore.dayStamp(monday): 60])
    let minutesDefaults = VolatileDefaults()
    minutesDefaults.set(try! JSONSerialization.data(withJSONObject: ["goals": [try! JSONSerialization.jsonObject(with: JSONEncoder().encode(legacyMinutes))], "freezesEquipped": 2]), forKey: "klimax.streaks.v1")
    let minuteMigration = StreakStore(defaults: minutesDefaults)
    for _ in 0..<60 { minuteMigration.addListeningSeconds(1, itemID: "new", date: monday) }
    minuteMigration.flushListeningProgress(date: monday)
    expect(minuteMigration.progressToday(minuteMigration.goals[0], date: monday) == 2, "Legacy minutes are retained and new time adds to them")
    let suite = "Klimax.CollectionTests." + UUID().uuidString
    let albumDefaults = UserDefaults(suiteName: suite)!
    defer { albumDefaults.removePersistentDomain(forName: suite) }
    let album = PersonalCollectionStore(defaults: albumDefaults)
    let photo = PrayerInvitationKind.morning.imageName(at: monday)
    expect(album.collectInvitation(imageNamed: photo, at: monday), "First invitation earns the displayed photo")
    expect(!album.collectInvitation(imageNamed: photo, at: tuesday), "A returning photo is only collected once")
    expect(!album.collectInvitation(imageNamed: "invalid"), "Unknown images are never collected")
    let evening = PrayerInvitationKind.evening.imageName(at: monday)
    expect(album.collectInvitation(imageNamed: evening, at: monday), "Morning and evening earn separate images")

    let legacyVerse = Data(#"{"number":1,"ancient":"Α","modern":"trial"}"#.utf8)
    let passage = try! JSONDecoder().decode(Verse.self, from: legacyVerse)
    expect(passage == Verse(number: 1, ancient: "Α"), "Legacy Bible caches retain the original Greek")
    let refreshed = try! JSONEncoder().encode(passage)
    expect(!String(decoding: refreshed, as: UTF8.self).contains("modern"), "Trial text must not be cached again")
    let chapters = [Chapter(number: 1, verses: [passage]), Chapter(number: 2, verses: [passage])]
    var john = Book(id: "john", titleGreek: "Κατά Ιωάννην", titleEnglish: "John", order: 4, chapters: chapters)
    let cover = ScripturePrint(john)!
    expect(store.completedScriptureChapters["john"] == [1], "Stored readings across days count each chapter once")
    expect(cover.nextChapter(in: store.completedScriptureChapters) == 2, "Continue at the first unread chapter")
    expect(!album.collectFinishedBooks([cover], readings: store.completedScriptureChapters), "Partial books stay locked")
    store.record(.scripture, itemID: "john:2", date: tuesday)
    let historicalReadings = StreakStore(defaults: defaults).completedScriptureChapters
    expect(album.collectFinishedBooks([cover], readings: historicalReadings), "Historical completions unlock a whole book")
    expect(!album.collectFinishedBooks([cover], readings: historicalReadings), "Book unlocks are idempotent")
    john.chapters = [Chapter(number: 1, verses: [])]
    expect(ScripturePrint(john) == nil, "Incomplete books do not produce collectible covers")
    let reopenedAlbum = PersonalCollectionStore(defaults: albumDefaults)
    expect(reopenedAlbum.photos[photo] == monday && reopenedAlbum.photos.count == 2 && reopenedAlbum.bookIDs == ["john"], "Unlocks and first acquisition date survive relaunch")

    let invitations = PrayerInvitationSchedule(defaults: albumDefaults)
    invitations.markPresented(.morning, at: date(24, hour: 8))
    let later = PersonalCollectionStore(defaults: albumDefaults)
    let laterPhoto = PrayerInvitationKind.morning.imageName(at: date(24, hour: 8))
    expect(!later.completePrayer(id: "euches-trapezis-proino", at: tuesday), "An unrelated prayer cannot earn a photo")
    expect(later.completePrayer(id: "prooimiaki", at: date(24, hour: 16)), "A dismissed card can still be earned after noon")
    expect(later.photos[laterPhoto] == date(24, hour: 16), "The library awards the same morning image")
    expect(!later.completePrayer(id: "prooimiaki", at: date(24, hour: 17)), "One copy per image")
    invitations.markPresented(.evening, at: date(24, hour: 19))
    expect(invitations.snooze(.evening, minutes: 60, at: date(24, hour: 19)), "Evening reminder pending")
    expect(later.completePrayer(id: "mikron-apodeipnon", at: date(24, hour: 20)), "Small Compline grants the evening image")
    expect(invitations.pending(at: date(24, hour: 21)) == nil, "Completion cancels that prayer's reminder")
    expect(PersonalCollectionStore(defaults: albumDefaults).photos[PrayerInvitationKind.evening.imageName(at: tuesday)] != nil, "Evening award persists")
    let widgetDefaults = VolatileDefaults()
    let oldRows = [
        DayPlanItem(dayKey: 20261123, title: "Σημείωση", detail: "", kind: .personal),
        DayPlanItem(dayKey: 20261124, title: "Αύριο", detail: "", kind: .personal),
        DayPlanItem(dayKey: 20261123, title: "Μελέτη", detail: "", kind: .reading,
                    tracking: ActivityTarget(source: .scripture, target: 2), cadence: .init(type: .daily))
    ]
    widgetDefaults.seedTasks(oldRows)
    let widgetPlan = TodayDayPlanStore(defaults: widgetDefaults)
    let widgetStore = StreakStore(defaults: widgetDefaults)
    let widget = PlanWidgetSource(plan: widgetPlan, streaks: widgetStore)
    let dailyWidgetGoal = widgetStore.addGoal(title: "Προσευχή", subtitle: "", cadence: .daily, source: .prayer,
        icon: "book", tintIndex: 0, targetPerDay: 2, startsOn: monday)!
    let weeklyWidgetGoal = widgetStore.addGoal(title: "Εβδομάδα", subtitle: "", cadence: .weekly, source: .manual,
        icon: "flag", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
    let timeWidgetGoal = widgetStore.addGoal(title: "Ομιλία", subtitle: "", cadence: .daily, source: .didaches,
        icon: "speaker", tintIndex: 0, targetPerDay: 5, metric: .minutes, startsOn: monday)!
    @MainActor func visibleCard(_ date: Date) -> PhoneWidgetCard { widget.cards(from: date, days: 1)[0] }
    @MainActor func change(_ title: String, _ date: Date) -> PlanWidgetChange {
        let card = visibleCard(date)
        let row = card.items.first { $0.title == title }!
        return PlanWidgetChange(id: row.planID!, date: card.date!, progress: row.planProgress!,
                                target: row.planTarget!, next: row.planNextProgress!)
    }
    let planDays = widget.cards(from: monday)
    do {
        let planner = TodayDayPlanStore.shared
        let goals = StreakStore.shared
        let dates = (0..<60).map { Calendar.current.date(byAdding: .day, value: $0, to: monday)! }
        let newYear = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 1))!
        expect(GoalReminderID.dayKey(newYear) == "2027-01-01" &&
               GoalReminderID.dayKey(newYear.addingTimeInterval(-1)) == "2026-12-31",
               "Reminder day keys use local Gregorian midnight, including the year boundary")
        expect(GoalReminderID.forDay(newYear.addingTimeInterval(43_200)) == GoalReminderID.prefix + GoalReminderID.dayKey(newYear),
               "Widget, foreground and background reminders use one identifier per civil day")
        var scheduleChanges = 0
        GoalReminderSchedule.observeChanges { scheduleChanges += 1 }
        expect(planner.items.first?.tracking?.source == .scripture && planner.items.first?.linkedGoalID == nil,
               "An old tracked task is present in the reminder test's saved data")
        goals.addListeningSeconds(3, itemID: "unrelated", date: monday)
        goals.flushListeningProgress(date: monday)
        RunLoop.main.run(until: Date().addingTimeInterval(0.25))
        expect(scheduleChanges == 0, "Standalone tasks and unrelated audio ticks do not regenerate reminders")
        expect(GoalReminderSchedule.daysNeedingReminders(dates).isEmpty, "Even a tracked daily task is never a goal reminder")
        let selected = goals.addGoal(title: "Selected", subtitle: "", cadence: .init(type: .weekdays, weekdays: [2,4,6]),
            source: .prayer, icon: "book", tintIndex: 0, targetPerDay: 2, startsOn: tuesday)!
        let notification = GoalReminderID.forGoal(selected.id, on: newYear)
        expect(notification == "klimax.notification.goal." + selected.id.uuidString + ".2027-01-01" &&
               GoalReminderID.goalID(from: notification) == selected.id,
               "Notifications distinguish individual goals by stable UUID, never by title")
        let invalidIDs = [GoalReminderID.forDay(newYear), "klimax.notification.feast." + selected.id.uuidString + ".2027-01-01",
            GoalReminderID.prefix + "bad.2027-01-01", notification + ".late", GoalReminderID.prefix + selected.id.uuidString + ".2027-02-29"]
        expect(invalidIDs.allSatisfy { GoalReminderID.goalID(from: $0) == nil },
               "Generic, unrelated and malformed identifiers never target a goal")
        expect(GoalReminderSchedule.lookup(for: [])(date(25)).isEmpty &&
               GoalReminderSchedule.lookup(for: [planner.items[0].id, UUID()])(date(25)).isEmpty,
               "An empty selection, unknown key or task cannot opt a goal into reminders")
        let due = dates.filter { selected.isScheduled(on: $0) }
        let initialReads = WidgetSharedStore.inboxReads
        let selectedDays = GoalReminderSchedule.lookup(for: [selected.id])
        expect(dates.filter { !selectedDays($0).isEmpty } == due && due.first == date(25),
               "Two months of reminders respect weekdays and future starts")
        expect(WidgetSharedStore.inboxReads == initialReads + 1, "The scheduler reconciles widget changes once across all queried dates")
        let wednesday = date(25)
        let placement = planner.items(on: wednesday, goals: goals.goals).first { $0.linkedGoalID == selected.id }!
        planner.remove(placement, on: wednesday)
        expect(GoalReminderSchedule.remaining(on: wednesday).isEmpty && !GoalReminderSchedule.remaining(on: date(27)).isEmpty,
               "A hidden date is quiet without suppressing the next scheduled day")
        planner.addLinkedGoal(selected, on: wednesday)
        goals.record(.prayer, itemID: "morning", date: wednesday)
        expect(GoalReminderSchedule.remaining(on: wednesday).count == 1, "Partial automatic progress still needs a reminder")
        goals.record(.prayer, itemID: "evening", date: wednesday)
        expect(GoalReminderSchedule.remaining(on: wednesday).isEmpty, "Automatic completion clears a reminder")
        RunLoop.main.run(until: Date().addingTimeInterval(0.25))
        expect(scheduleChanges == 1, "A burst of goal edits and completion events is reconciled once")
        let weekly = goals.addGoal(title: "Week", subtitle: "", cadence: .weekly, source: .manual,
            icon: "book", tintIndex: 0, targetPerDay: 2, startsOn: monday)!
        goals.record(goalID: weekly.id, date: monday, celebrate: false)
        expect(GoalReminderSchedule.lookup(for: [weekly.id])(date(27)).map(\.id) == [weekly.id] &&
               GoalReminderSchedule.lookup(for: [selected.id])(date(27)).map(\.id) == [selected.id],
               "Two open goals on the same day can be scheduled independently")
        var friday = TodayPlanWidget.cards(from: date(27))
        let partial = PlanWidgetChange(id: "goal:" + selected.id.uuidString, date: friday[0].date!, progress: 0, target: 2, next: 1)
        let complete = PlanWidgetChange(id: partial.id, date: partial.date, progress: 1, target: 2, next: 2)
        expect(partial.project(onto: &friday) && GoalReminderID.finishedDays(after: partial, in: friday).isEmpty &&
               GoalReminderID.finishedDays(after: complete, in: friday).isEmpty, "Partial progress or an unconfirmed tap cannot clear a goal reminder")
        expect(complete.project(onto: &friday) &&
               GoalReminderID.finishedDays(after: complete, in: friday) == [GoalReminderID.forGoal(selected.id, on: date(27))],
               "A daily completion cancels only that goal and that day, even with the weekly goal still open")
        var projection = TodayPlanWidget.cards(from: tuesday)
        let tap = PlanWidgetChange(id: "goal:" + weekly.id.uuidString, date: projection[0].date!, progress: 1, target: 2, next: 2)
        expect(tap.project(onto: &projection) && WidgetSharedStore.inbox.enqueue(tap), "Complete an outstanding weekly goal from the widget")
        let cancelled = (24...29).map { GoalReminderID.forGoal(weekly.id, on: date($0)) }
        expect(GoalReminderID.finishedDays(after: tap, in: projection) == cancelled &&
               GoalReminderID.finishedDays(after: tap, in: [projection[0]]) == cancelled,
               "Weekly completion clears this goal through Sunday, even when Friday has another goal or the snapshot ends early")
        let pending = GoalReminderSchedule.lookup(for: [selected.id, weekly.id])
        expect(dates[1...7].filter { !pending($0).isEmpty } == [date(27), nextMonday] &&
               pending(date(27)).map(\.id) == [selected.id],
               "The selected-goal scheduler applies pending widget actions before reading and preserves another goal on Friday")
        expect(!WidgetSharedStore.published.isEmpty && GoalReminderSchedule.remaining(on: nextMonday).count == 2,
               "A reminder refresh republishes reconciled progress and recognizes the new week")
        let undo = PlanWidgetChange(id: tap.id, date: tap.date, progress: 2, target: 2, next: 1)
        expect(undo.project(onto: &projection) && GoalReminderID.finishedDays(after: undo, in: projection).isEmpty,
               "A widget undo never cancels pending notifications")
        expect(WidgetSharedStore.inbox.enqueue(undo) && GoalReminderSchedule.lookup(for: [weekly.id])(tuesday).map(\.id) == [weekly.id],
               "Undo is reflected by single-day reminder queries")
        goals.deleteGoal(weekly)
        goals.deleteGoal(selected)
        expect(GoalReminderSchedule.daysNeedingReminders(dates).isEmpty, "Deleted goals cannot leave stale reminders")
        RunLoop.main.run(until: Date().addingTimeInterval(0.25))
        expect(scheduleChanges == 2, "Deleting the last goal requests a reminder refresh")
    }
    do {
        // Independent app and widget storage. A tap arriving while the app is
        // draining its snapshot must remain visible for the next reconciliation.
        let suite = VolatileDefaults()
        let inbox = PlanWidgetInbox(defaults: suite)
        let journal = VolatileDefaults()
        let goals = StreakStore(defaults: journal)
        let source = PlanWidgetSource(plan: TodayDayPlanStore(defaults: journal), streaks: goals)
        let goal = goals.addGoal(title: "Ανάγνωση", subtitle: "", cadence: .daily, source: .manual,
            icon: "book", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
        var base = KlimaxWidgetSnapshot.sample
        base.planDays = source.cards(from: monday)
        let day = base.planDays![0].date!
        func tap(_ current: Int) -> PlanWidgetChange {
            PlanWidgetChange(id: "goal:" + goal.id.uuidString, date: day, progress: current,
                             target: 3, next: current == 3 ? 2 : current + 1)
        }
        expect(inbox.enqueue(tap(0), at: monday), "First extension tap is queued")
        let first = inbox.projectingChanges(in: base)
        expect(first.planDays![0].items[0].planProgress == 1 && base.planDays![0].items[0].planProgress == 0,
               "Widget read projects the pending tap without writing over the app snapshot")
        expect(inbox.projectingChanges(in: base).planDays == first.planDays && suite.values.count == 1,
               "Repeated widget timeline reads never consume or duplicate a pending tap")
        inbox.consume { pending in
            expect(suite.values.count == 1 && source.apply(pending), "Apply before acknowledging the observed record")
            expect(inbox.enqueue(tap(1), at: monday.addingTimeInterval(1)), "Concurrent tap accepted")
        }
        expect(suite.values.count == 1, "Acknowledge only the processed record")
        base.planDays = source.cards(from: monday)
        expect(inbox.projectingChanges(in: base).planDays![0].items[0].planProgress == 2,
               "A fresh app export still includes a newer outstanding tap in the widget")
        expect(inbox.enqueue(tap(2), at: monday.addingTimeInterval(2)), "Third extension tap accepted")
        let finished = inbox.projectingChanges(in: base)
        expect(finished.planDays![0].value == "1" && finished.todayCards["streaks"]?.progress == 1,
               "Projected check-ins reach the actual target before advancing the streak")
        inbox.consume { expect(source.apply($0), "Taps are applied in submission order") }
        expect(suite.values.isEmpty && source.cards(from: monday) == finished.planDays,
               "Reconciled app and widget agree across the full timeline")
        expect(StreakStore(defaults: journal).globalStreak(on: monday) == 1, "Check-ins survive relaunch")
        let legacy = "klimax.widget.plan.pending.v1"
        suite.set(try! JSONEncoder().encode([tap(3)]), forKey: legacy)
        expect(inbox.enqueue(tap(2)), "A new tap can follow an older version's pending array")
        inbox.consume { expect(source.apply($0), "Legacy changes must be applied before newer ones") }
        expect(suite.values.isEmpty && source.cards(from: monday) == finished.planDays,
               "Older pending check-ins remain compatible and are acknowledged once")
    }
    let widgetGoalIDs = Set([dailyWidgetGoal, weeklyWidgetGoal, timeWidgetGoal].map { "goal:" + $0.id.uuidString })
    expect(planDays.count == 7 && planDays.allSatisfy { card in
        card.items.count == 3 && card.items.last?.title == "Εβδομάδα" &&
        Set(card.items.compactMap(\.planID)) == widgetGoalIDs && card.items.allSatisfy(\.isPlanGoal)
    }, "Every widget day contains only the scheduled goals with daily rows before weekly")
    let checkTask = PlanWidgetChange(id: "task:" + oldRows[0].id.uuidString, date: planDays[0].date!,
                                     progress: 0, target: 1, next: 1)
    var oldTimeline = planDays
    oldTimeline[0].items.append(PhoneWidgetItem(symbol: "checkmark", title: oldRows[0].title, detail: "0/1",
        progress: 0, planID: checkTask.id, planProgress: 0, planTarget: 1, canCheckIn: true, isTask: true, planNextProgress: 1))
    let beforeTap = oldTimeline
    expect(!checkTask.project(onto: &oldTimeline) && oldTimeline == beforeTap,
           "A stale widget button cannot project completion of a retired task")
    expect(!widget.apply(checkTask), "The app ignores task intents left in the inbox by older builds")
    widgetStore.record(.scripture, itemID: "john:1", date: monday)
    widgetStore.record(.scripture, itemID: "john:2", date: monday)
    expect(widget.cards(from: monday) == planDays, "Activity matching an old task cannot change goal tallies")
    expect(TodayDayPlanStore(defaults: widgetDefaults).items == oldRows,
           "Stale taps and recorded activity leave persisted task data intact")
    let stale = change("Προσευχή", monday)
    var projected = planDays
    expect(stale.project(onto: &projected) && !stale.project(onto: &projected),
           "Extension fallback immediately reflects a goal tap and ignores a duplicate")
    widgetStore.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "before", date: monday)
    var streakProjection = widget.cards(from: monday)
    expect(change("Προσευχή", monday).project(onto: &streakProjection), "The second prayer completes the prayer goal in the extension")
    expect(!widget.apply(stale) && widget.apply(change("Προσευχή", monday)), "The widget cannot double-count a prayer already recorded by the app")
    expect(streakProjection == widget.cards(from: monday), "Extension and app agree on all seven streak labels and week markers")
    expect(visibleCard(monday).progress == 0.5 && visibleCard(monday).value == "0",
           "The badge shows 1/2 without advancing the streak")
    expect(change("Προσευχή", monday).project(onto: &streakProjection), "Extension can undo a manual unit")
    expect(widget.apply(change("Προσευχή", monday)) && change("Προσευχή", monday).progress == 1, "Undo only affects manual prayer entries")
    expect(streakProjection == widget.cards(from: monday), "Undo restores the full previous streak week")
    widgetStore.recordPrayer(itemID: "evening", categoryID: "evening", occurrenceID: "after", date: monday)
    expect(!widget.apply(change("Προσευχή", monday)), "Automatic goal completion is read-only")
    streakProjection = widget.cards(from: monday)
    expect(change("Ομιλία", monday).project(onto: &streakProjection), "The final daily goal completes the day in the extension")
    expect(widget.apply(change("Ομιλία", monday)) && change("Ομιλία", monday).progress == 5, "A time goal confirms duration in one press")
    expect(streakProjection == widget.cards(from: monday) && streakProjection[0].value == "1" &&
           streakProjection[1].value == "1" && streakProjection[2].value == "0",
           "Only the next day carries the completed streak while waiting for new goals")
    expect(change("Ομιλία", monday).project(onto: &streakProjection) && streakProjection[0].value == "0",
           "Undoing either required goal revokes the day in the extension")
    expect(visibleCard(monday).progress == 1 && widget.apply(change("Ομιλία", monday)), "Undo time-goal override")
    expect(streakProjection == widget.cards(from: monday), "Undo also removes tomorrow's carried streak")
    // Hiding a row in Today does not change its schedule in Profile.
    expect(widget.apply(change("Ομιλία", monday)), "Restore Monday's completed day before checking Tuesday")
    let hidden = widgetPlan.items(on: tuesday, goals: widgetStore.goals).first { $0.linkedGoalID == timeWidgetGoal.id }!
    widgetPlan.remove(hidden, on: tuesday)
    expect(!widgetPlan.items(on: tuesday, goals: widgetStore.goals).contains { $0.linkedGoalID == timeWidgetGoal.id },
           "The hidden goal is absent from Tuesday's planner")
    widgetStore.recordPrayer(itemID: "morning", categoryID: "morning", occurrenceID: "hidden-day", date: tuesday)
    streakProjection = widget.cards(from: tuesday)
    let visiblePrayer = change("Προσευχή", tuesday)
    expect(visiblePrayer.project(onto: &streakProjection) && widget.apply(visiblePrayer) &&
           streakProjection == widget.cards(from: tuesday) && streakProjection[0].value == "1" &&
           streakProjection[0].progress == 0.5 && streakProjection[1].value == "0",
           "Finishing all visible goals cannot bypass a hidden scheduled goal")
    widgetStore.setPlannerCompletion(goalID: timeWidgetGoal.id, completed: true, date: tuesday)
    streakProjection = widget.cards(from: tuesday)
    expect(streakProjection[0].value == "2" && streakProjection[1].value == "2",
           "Completing a hidden goal in Profile earns the day")
    let undoTuesday = change("Προσευχή", tuesday)
    expect(undoTuesday.project(onto: &streakProjection) && widget.apply(undoTuesday) &&
           streakProjection == widget.cards(from: tuesday) && streakProjection[0].value == "1" &&
           streakProjection[1].value == "0", "Undo preserves Monday's streak only until Tuesday ends")
    let weeklyFirst = change("Εβδομάδα", monday)
    var weekProjection = widget.cards(from: monday, days: 8)
    expect(weeklyFirst.project(onto: &weekProjection) &&
           weekProjection[6].items.last?.planProgress == 1 && weekProjection[7].items.last?.planProgress == 0,
           "Extension progress carries into Sunday and stops at Monday, even under Sunday-first locales")
    expect(widget.apply(weeklyFirst) && !widget.apply(weeklyFirst), "A stale weekly tap adds exactly one unit")
    expect(change("Εβδομάδα", tuesday).progress == 1 && widget.apply(change("Εβδομάδα", tuesday)), "Weekly widget progress carries over")
    expect(widget.apply(change("Εβδομάδα", tuesday)) && change("Εβδομάδα", tuesday).progress == 3, "Three readings finish a weekly goal")
    expect(change("Εβδομάδα", nextMonday).progress == 0 && widget.apply(change("Εβδομάδα", tuesday)), "Weekly progress resets and supports undo")
    let persistedGoals = StreakStore(defaults: widgetDefaults)
    let savedWeekly = persistedGoals.goals.first { $0.id == weeklyWidgetGoal.id }!
    expect(persistedGoals.progressToday(savedWeekly, date: tuesday) == 2, "Widget check-ins persist in the profile")
    // This fixture needs a weekly-only schedule throughout the test week.
    widgetStore.deleteGoal(dailyWidgetGoal, on: date(22))
    widgetStore.deleteGoal(timeWidgetGoal, on: date(22))
    expect(visibleCard(monday).goalCountLabel == "Στόχοι εβδομάδας · 0/1", "With no daily goals the badge uses weekly goals")
    weekProjection = widget.cards(from: tuesday)
    let finishWeekly = change("Εβδομάδα", tuesday)
    expect(finishWeekly.project(onto: &weekProjection) && widget.apply(finishWeekly) &&
           weekProjection == widget.cards(from: tuesday) && weekProjection[0].progress == 1 &&
           weekProjection[0].value == "0" && weekProjection[1].value == "0",
           "A completed weekly-only tally earns no daily streak today or tomorrow")

    // Only scheduled days earn credit or break a run. The widget must
    // project the same deadlines while the app is asleep.
    let restDefaults = VolatileDefaults()
    let restStore = StreakStore(defaults: restDefaults)
    let restWidget = PlanWidgetSource(plan: TodayDayPlanStore(defaults: restDefaults), streaks: restStore)
    let alternating = restStore.addGoal(title: "Δευτέρα, Τετάρτη, Παρασκευή", subtitle: "",
        cadence: GoalCadence(type: .weekdays, weekdays: [2, 4, 6]), source: .manual,
        icon: "book", tintIndex: 0, startsOn: monday)!
    let optionalReading = restStore.addGoal(title: "Εβδομάδα", subtitle: "", cadence: .weekly,
        source: .manual, icon: "flag", tintIndex: 0, startsOn: monday)!
    restStore.toggleCheckIn(goalID: alternating.id, on: monday, celebrate: false)
    restStore.toggleCheckIn(goalID: optionalReading.id, on: tuesday, celebrate: false)
    expect(restStore.globalStreak(on: tuesday) == 1 && !restStore.weekStatus(date: monday)[1].isActive,
           "A weekly completion on a rest day neither earns a day nor breaks the run")
    expect(restStore.globalStreak(on: date(25)) == 1 && restStore.globalStreak(on: date(26)) == 0,
           "Missing Wednesday breaks Monday's run only after Wednesday ends")
    center.dismiss()
    restStore.toggleCheckIn(goalID: alternating.id, on: date(25))
    expect(center.celebration?.previousCount == 1 && center.celebration?.count == 2,
           "The popup advances directly from Monday to Wednesday")
    center.dismiss()
    var weekend = restWidget.cards(from: date(27))
    let fridayCheck = PlanWidgetChange(id: "goal:" + alternating.id.uuidString, date: weekend[0].date!,
                                      progress: 0, target: 1, next: 1)
    expect(fridayCheck.project(onto: &weekend) && restWidget.apply(fridayCheck) &&
           weekend == restWidget.cards(from: date(27)) && weekend.prefix(5).map(\.value) == ["3", "3", "3", "3", "0"],
           "The widget carries Friday's run through the weekend until Monday ends")
    let reloadedRest = StreakStore(defaults: restDefaults)
    expect(reloadedRest.globalBestStreak == 3 && reloadedRest.globalStreak(on: nextMonday) == 3 &&
           reloadedRest.currentStreak(for: reloadedRest.goals.last!, date: nextMonday) == 3,
           "A Monday-Wednesday-Friday run survives relaunch without counting rest days")
    let undoFriday = PlanWidgetChange(id: fridayCheck.id, date: fridayCheck.date, progress: 1, target: 1, next: 0)
    expect(undoFriday.project(onto: &weekend) && restWidget.apply(undoFriday) &&
           weekend == restWidget.cards(from: date(27)) && weekend[0].value == "2" && weekend[1].value == "0",
           "Undoing Friday keeps Wednesday's count on Friday only")
    restStore.toggleCheckIn(goalID: alternating.id, on: date(25), celebrate: false)
    restStore.toggleCheckIn(goalID: alternating.id, on: date(27), celebrate: false)
    expect(restStore.globalStreak(on: nextMonday) == 1 && restStore.globalBestStreak == 1,
           "A missed Wednesday separates Monday and Friday in both current and best runs")
    let onceAWeek = StreakStore(defaults: VolatileDefaults())
    let scheduledMonday = onceAWeek.addGoal(title: "Δευτέρα", subtitle: "",
        cadence: GoalCadence(type: .weekdays, weekdays: [2]), source: .manual,
        icon: "book", tintIndex: 0, startsOn: monday)!
    onceAWeek.toggleCheckIn(goalID: scheduledMonday.id, on: monday, celebrate: false)
    onceAWeek.toggleCheckIn(goalID: scheduledMonday.id, on: nextMonday, celebrate: false)
    expect(onceAWeek.globalStreak(on: nextMonday) == 2 && onceAWeek.globalBestStreak == 2,
           "One scheduled weekday per week spans the full seven-day interval")

    // A flexible quota has one deadline, after the last day of the week.
    do {
        let defaults = VolatileDefaults()
        let store = StreakStore(defaults: defaults)
        let source = PlanWidgetSource(plan: TodayDayPlanStore(defaults: defaults), streaks: store)
        let daily = store.addGoal(title: "Προσευχή", subtitle: "", cadence: .daily, source: .manual,
            icon: "flag", tintIndex: 0, startsOn: monday)!
        let weekly = store.addGoal(title: "Μελέτη", subtitle: "", cadence: .weekly, source: .manual,
            icon: "book", tintIndex: 0, targetPerDay: 2, startsOn: monday)!
        for day in 23...28 { store.toggleCheckIn(goalID: daily.id, on: date(day), celebrate: false) }
        store.toggleCheckIn(goalID: weekly.id, on: date(25), celebrate: false)
        var days = source.cards(from: sunday)
        let lastDay = days[0].date!
        let pray = PlanWidgetChange(id: "goal:" + daily.id.uuidString, date: lastDay, progress: 0, target: 1, next: 1)
        var legacyDays = days
        for i in legacyDays.indices { legacyDays[i].weeklyGoals = nil }
        expect(pray.project(onto: &legacyDays) && legacyDays[0].value == "7" && legacyDays[1].value == "0",
               "An older snapshot still checks visible weekly goals at the deadline")
        expect(pray.project(onto: &days) && source.apply(pray) && days == source.cards(from: sunday)
               && days[0].value == "7" && days[1].value == "0",
               "Sunday earns its daily credit but a partial weekly quota blocks Monday's carry")
        expect(store.globalStreak(on: date(29, hour: 23)) == 7 && store.globalStreak(on: date(30, hour: 0)) == 0,
               "The missed weekly deadline takes effect at local Monday midnight")
        let finish = PlanWidgetChange(id: "goal:" + weekly.id.uuidString, date: lastDay, progress: 1, target: 2, next: 2)
        let undo = PlanWidgetChange(id: finish.id, date: lastDay, progress: 2, target: 2, next: 1)
        let sundayMarks = days[0].weekActivity
        expect(finish.project(onto: &days) && source.apply(finish) && days == source.cards(from: sunday)
               && days[1].value == "7" && days[0].weekActivity == sundayMarks,
               "Completing the weekly quota on Sunday preserves the run without adding another day")
        expect(undo.project(onto: &days) && source.apply(undo) && days == source.cards(from: sunday)
               && days[1].value == "0" && days[0].weekActivity == sundayMarks,
               "Undoing Sunday's weekly completion changes Monday's count without losing Sunday")
        center.dismiss()
        store.toggleCheckIn(goalID: daily.id, on: nextMonday)
        expect(center.celebration?.previousCount == 0 && center.celebration?.count == 1,
               "The first daily celebration after a missed week restarts at one")
        center.dismiss()
        for _ in 1...2 { store.toggleCheckIn(goalID: weekly.id, on: nextMonday, celebrate: false) }
        let saved = StreakStore(defaults: defaults)
        let savedDaily = saved.goals.first { $0.id == daily.id }!
        expect(saved.globalStreak(on: nextMonday) == 1 && saved.globalBestStreak == 7 &&
               saved.currentStreak(for: savedDaily, date: nextMonday) == 8,
               "The new week's progress cannot fix a missed week or change a personal daily run")
    }

    // The local Monday–Sunday week can cross New Year. Neither a Sunday rest
    // day nor a hidden planner row removes an actual weekly deadline.
    do {
        let defaults = VolatileDefaults()
        let store = StreakStore(defaults: defaults)
        defaults.seedTasks([DayPlanItem(dayKey: 20260104, title: "Εργασία", detail: "", kind: .personal,
                                        cadence: .init(type: .weekly))])
        let plan = TodayDayPlanStore(defaults: defaults)
        let source = PlanWidgetSource(plan: plan, streaks: store)
        let calendar = GoalCadence.weekCalendar
        let start = calendar.date(from: DateComponents(year: 2025, month: 12, day: 29))!
        let friday = calendar.date(byAdding: .day, value: 4, to: start)!
        let sunday = calendar.date(byAdding: .day, value: 6, to: start)!
        let monday = calendar.date(byAdding: .day, value: 7, to: start)!
        let fixed = store.addGoal(title: "Παρασκευή", subtitle: "",
            cadence: GoalCadence(type: .weekdays, weekdays: [6]), source: .manual,
            icon: "flag", tintIndex: 0, startsOn: start)!
        let reading = store.addGoal(title: "Ανάγνωση", subtitle: "", cadence: .weekly, source: .stories,
            icon: "book", tintIndex: 0, startsOn: start)!
        let remaining = store.addGoal(title: "Μελέτη", subtitle: "", cadence: .weekly, source: .manual,
            icon: "book", tintIndex: 0, startsOn: friday)!
        _ = store.addGoal(title: "Επόμενη εβδομάδα", subtitle: "", cadence: .weekly, source: .manual,
            icon: "book", tintIndex: 0, startsOn: monday)
        store.record(.stories, itemID: "one", date: start)
        store.toggleCheckIn(goalID: fixed.id, on: friday, celebrate: false)
        let hidden = plan.items(on: sunday, goals: store.goals).first { $0.linkedGoalID == remaining.id }!
        plan.remove(hidden, on: sunday)
        var days = source.cards(from: friday)
        expect(store.isDone(store.goals.first { $0.id == reading.id }!, on: sunday) &&
               days[2].goalCountLabel == "Στόχοι εβδομάδας · 1/2" &&
               days.prefix(4).map(\.value) == ["1", "1", "1", "0"],
               "One missed weekly goal breaks the run on Monday, even when Monday is a rest day")
        let finish = PlanWidgetChange(id: "goal:" + remaining.id.uuidString, date: friday, progress: 0, target: 1, next: 1)
        expect(finish.project(onto: &days) && source.apply(finish) && days == source.cards(from: friday)
               && days[2].goalCountLabel == "Στόχοι εβδομάδας · 2/2" && days[3].value == "1",
               "Friday's tap reaches a hidden Sunday goal and neither tasks nor new Monday goals break the run")
        let undo = PlanWidgetChange(id: finish.id, date: days[1].date!, progress: 1, target: 1, next: 0)
        expect(undo.project(onto: &days) && source.apply(undo) &&
               Array(days.dropFirst()) == source.cards(from: undo.date, days: 6) &&
               days[1].value == "1" && days[3].value == "0",
               "Undo on Saturday preserves Friday's run until Monday while the app is asleep")
    }

    do {
        let journal = VolatileDefaults()
        let goals = StreakStore(defaults: journal)
        let plan = TodayDayPlanStore(defaults: journal)
        let g = goals.addGoal(title: "Reading", subtitle: "", cadence: .daily, source: .stories,
                              icon: "book", tintIndex: 0, targetPerDay: 2, startsOn: monday)!
        plan.addLinkedGoal(g, on: monday)
        goals.record(.stories, itemID: "one", date: monday)
        goals.record(goalID: g.id, date: monday, celebrate: false)
        goals.record(.stories, itemID: "two", date: tuesday)
        let pending = PlanWidgetChange(id: "goal:" + g.id.uuidString, date: tuesday, progress: 1, target: 2, next: 2)
        expect(goals.dailyGoalTally(on: tuesday).scheduled == 1, "The partial goal is initially due")
        goals.deleteGoal(g, on: tuesday)
        goals.deleteGoal(g, on: tuesday)
        goals.record(.stories, itemID: "after cancellation", date: tuesday)
        let restored = StreakStore(defaults: journal)
        let archived = restored.allGoals[0]
        expect(restored.goals.isEmpty && restored.allGoals.count == 1 && archived.isArchived,
               "Archive once without keeping an editable goal")
        expect(restored.goalStatuses(on: monday).first?.isDone == true && restored.dailyGoalTally(on: monday).isComplete,
               "The last live manual and linked entries survive stopping and relaunch")
        expect(restored.progressToday(archived, date: tuesday) == 1 && !restored.isDone(archived, on: tuesday)
               && restored.dailyGoalTally(on: tuesday).scheduled == 0,
               "Partial cancellation-day progress freezes with no outstanding deadline")
        let dots = plan.scheduledDayLookup(goals: restored.allGoals)
        expect(dots(monday) && dots(tuesday) && !dots(date(25)) && restored.goalStatuses(on: date(25)).isEmpty,
               "Planner and calendar end after the last recorded progress")
        expect(!restored.canUndoCheckIn(archived, on: monday) && restored.record(goalID: g.id, date: tuesday) == nil
               && !PlanWidgetSource(plan: plan, streaks: restored).apply(pending)
               && plan.remainingGoalLookup(streaks: restored, selected: nil)(tuesday).isEmpty,
               "No check-ins, stale phone taps or reminders can revive an archived goal")
        let later = Calendar.current.date(byAdding: .day, value: 21, to: monday)!
        expect(restored.globalStreak(on: later) == 1 && restored.globalBestStreak == 1,
               "Weeks off preserve the archived run")
        let restarted = restored.addGoal(title: "Reading", subtitle: "", cadence: .daily, source: .manual,
                                         icon: "book", tintIndex: 0, startsOn: later)!
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: later)!
        let extendedBreak = PlanWidgetSource(plan: plan, streaks: restored).cards(from: tuesday)
        expect(extendedBreak.last?.streakRestUntil == Calendar.current.startOfDay(for: later) &&
               restored.globalStreak(on: later) == 1 && restored.globalStreak(on: tomorrow) == 0,
               "The first deadline after a long break stays open through that day only")
        restored.record(goalID: restarted.id, date: later, celebrate: false)
        restored.deleteGoal(restarted, on: later)
        let reloaded = StreakStore(defaults: journal)
        expect(reloaded.globalStreak(on: later) == 2 && reloaded.globalBestStreak == 2 &&
               reloaded.goalStatuses(on: later).first?.isDone == true && reloaded.goals.isEmpty,
               "Completed cancellation day counts once even across a long gap and reused title")
    }
    do {
        for cancelDay in [26, 29, 30] {
            let journal = VolatileDefaults()
            let goals = StreakStore(defaults: journal)
            let daily = goals.addGoal(title: "Daily", subtitle: "", cadence: .daily, source: .manual,
                                      icon: "flag", tintIndex: 0, startsOn: monday)!
            let weekly = goals.addGoal(title: "Weekly", subtitle: "", cadence: .weekly, source: .manual,
                                       icon: "book", tintIndex: 0, targetPerDay: 2, startsOn: monday)!
            goals.record(goalID: daily.id, date: monday, celebrate: false)
            goals.deleteGoal(daily, on: tuesday)
            goals.record(goalID: weekly.id, date: tuesday, celebrate: false)
            goals.deleteGoal(weekly, on: date(cancelDay))
            let saved = StreakStore(defaults: journal)
            expect(saved.weeklyGoalTally(on: date(29)).scheduled == (cancelDay == 30 ? 1 : 0),
                   "Only weekly goals still due at the end of Sunday count")
            expect(saved.globalStreak(on: date(29)) == 1 && saved.globalStreak(on: nextMonday) == (cancelDay == 30 ? 0 : 1)
                   && saved.globalStreak(on: date(44)) == (cancelDay == 30 ? 0 : 1),
                   "Cancelling before the deadline releases it, cancelling afterwards cannot undo a missed week")
        }
    }

    do {
        let prefs = VolatileDefaults()
        let goals = StreakStore(defaults: prefs)
        let choices: Set<String> = ["morning", "noon", "evening", "night", "thanks"]
        let rule = ActivityTarget(source: .prayer, allowedItemIDs: choices)
        let daily = goals.addGoal(title: "Five", subtitle: "", cadence: .daily, source: .prayer,
            icon: "book", tintIndex: 0, allowedItemIDs: choices, startsOn: monday)!
        let weekly = goals.addGoal(title: "Week", subtitle: "", cadence: .weekly, source: .prayer,
            icon: "book", tintIndex: 0, targetPerDay: 30, allowedItemIDs: choices, startsOn: monday)!
        @MainActor func current(_ id: UUID) -> StreakGoal { goals.goals.first { $0.id == id }! }
        expect(rule.amount == 5 && daily.targetPerDay == 5 && weekly.targetPerDay == 5,
               "Named prayer targets use the selection, independent of the old quantity")
        goals.record(.prayer, itemID: "other", occurrenceID: "a", date: monday)
        goals.record(.prayer, itemID: "morning", occurrenceID: "b", date: monday)
        goals.record(.prayer, itemID: "morning", occurrenceID: "c", date: monday)
        goals.record(.prayer, itemID: "morning", occurrenceID: "d", date: tuesday)
        goals.toggleCheckIn(goalID: daily.id, on: monday, celebrate: false)
        goals.setPlannerCompletion(goalID: daily.id, completed: true, date: monday)
        goals.togglePrayerCheckIn(goalID: daily.id, itemID: "other", on: monday, celebrate: false)
        expect(goals.progressToday(current(daily.id), date: monday) == 1 &&
               !goals.isDone(current(daily.id), on: monday) && goals.globalStreak(on: monday) == 0,
               "One prayer, repeats, unrelated prayers and anonymous taps cannot complete a selection")
        let planner = TodayDayPlanStore(defaults: prefs)
        let widget = PlanWidgetSource(plan: planner, streaks: goals)
        let row = widget.cards(from: monday, days: 1)[0].items.first { $0.title == "Five" }!
        expect(row.planTarget == 5 && row.planProgress == 1 && row.canCheckIn == false &&
               planner.remainingGoalLookup(streaks: goals, selected: [daily.id])(monday).count == 1,
               "The widget reports 1/5 without guessing a prayer and the incomplete goal keeps its reminder")
        let staleTap = PlanWidgetChange(id: "goal:" + daily.id.uuidString, date: monday, progress: 0, target: 1, next: 1)
        expect(!widget.apply(staleTap) && goals.progressToday(current(daily.id), date: monday) == 1,
               "A pending 1/1 tap from an old widget cannot override a corrected 1/5 goal")
        expect(goals.progressToday(current(weekly.id), date: tuesday) == 1 &&
               goals.activityProgress(rule, on: tuesday, weekly: true) == 1 &&
               goals.activityProgress(ActivityTarget(source: .prayer), on: tuesday, weekly: true) == 4,
               "A named selection deduplicates across the whole week while any-prayer quotas count sessions")
        for id in ["noon", "evening"] {
            goals.togglePrayerCheckIn(goalID: daily.id, itemID: id, on: monday, celebrate: false)
        }
        let partial = goals.profileDay(for: current(daily.id), on: monday)
        expect(partial.amount == 3 && partial.target == 5 && partial.calendarProgress == 0.6 && !partial.completed,
               "Three distinct prayers out of five fill 60% of the daily calendar line without completing the goal")
        let periods = goals.profilePeriods(for: current(daily.id), through: monday)
        expect(periods.count == 1 && periods[0].amount == 3 && periods[0].target == 5 && !periods[0].completed,
               "The profile shows just the first partial 3/5 prayer period without extra missed dates")
        for id in ["night", "thanks"] {
            goals.togglePrayerCheckIn(goalID: daily.id, itemID: id, on: monday, celebrate: false)
        }
        goals.record(.prayer, itemID: "evening", occurrenceID: "e", date: monday)
        expect(goals.completedPrayerIDs(for: current(daily.id), on: monday) == choices &&
               goals.progressToday(current(daily.id), date: monday) == 5 && goals.globalStreak(on: monday) == 1 &&
               goals.progressToday(current(weekly.id), date: tuesday) == 2,
               "Named taps and readings overlap once and tap credit stays local to the selected goal")
        expect(planner.remainingGoalLookup(streaks: goals, selected: [daily.id])(monday).isEmpty,
               "The fifth distinct prayer silences the selected goal's reminder")
        goals.togglePrayerCheckIn(goalID: daily.id, itemID: "evening", on: monday, celebrate: false)
        let restored = StreakStore(defaults: prefs)
        let corrected = restored.goals.first { $0.id == daily.id }!
        expect(restored.progressToday(corrected, date: monday) == 4 &&
               !restored.completedPrayerIDs(for: corrected, on: monday).contains("evening") &&
               restored.activityProgress(rule, on: monday) == 2 && restored.globalBestStreak == 0,
               "Correcting a named prayer survives relaunch without erasing another goal's reader history")
        goals.record(.prayer, itemID: "evening", occurrenceID: "f", date: monday)
        expect(goals.isDone(current(daily.id), on: monday), "A new session after a correction can count again")
        var edit = current(daily.id)
        edit.allowedItemIDs = ["evening", "thanks", "new"]
        edit.targetPerDay = 1
        goals.updateGoal(edit, date: monday)
        expect(current(daily.id).targetPerDay == 3 && current(daily.id).record.best == 0 &&
               goals.completedPrayerIDs(for: current(daily.id), on: monday) == ["evening", "thanks"],
               "Editing reuses retained manual and automatic evidence, removing stale completion marks")
        goals.togglePrayerCheckIn(goalID: weekly.id, itemID: "night", on: tuesday, celebrate: false)
        goals.togglePrayerCheckIn(goalID: weekly.id, itemID: "night", on: nextMonday, celebrate: false)
        goals.clearGoalProgress(goalID: weekly.id, on: monday)
        expect(goals.progressToday(current(weekly.id), date: tuesday) == 0 &&
               goals.progressToday(current(weekly.id), date: nextMonday) == 1 &&
               goals.progressToday(current(daily.id), date: monday) == 2,
               "A weekly correction clears its own Monday–Sunday quota and nothing else")
        let single = goals.addGoal(title: "One", subtitle: "", cadence: .daily, source: .prayer,
            icon: "book", tintIndex: 0, targetPerDay: 5, allowedItemIDs: ["single"], startsOn: monday)!
        goals.toggleCheckIn(goalID: single.id, on: monday, celebrate: false)
        expect(goals.completedPrayerIDs(for: current(single.id), on: monday) == ["single"],
               "A single named prayer still supports a direct check-in")
        goals.toggleCheckIn(goalID: single.id, on: monday, celebrate: false)
        expect(!goals.isDone(current(single.id), on: monday), "A single direct prayer check-in can be undone")
        goals.toggleCheckIn(goalID: single.id, on: monday, celebrate: false)
        goals.recordPrayer(itemID: "single", categoryID: "morning", occurrenceID: "after-tap", date: monday)
        let staleUndo = PlanWidgetChange(id: "goal:" + single.id.uuidString, date: monday, progress: 1, target: 1, next: 0)
        expect(!widget.apply(staleUndo) && !goals.canUndoCheckIn(current(single.id), on: monday) &&
               goals.progressToday(current(single.id), date: monday) == 1,
               "A later reader report on a manually checked prayer prevents a stale widget undo")
        goals.togglePrayerCheckIn(goalID: single.id, itemID: "single", on: monday, celebrate: false)
        goals.recordPrayer(itemID: "single", categoryID: "morning", occurrenceID: "after-tap", date: monday)
        expect(!goals.isDone(current(single.id), on: monday),
               "A duplicate reader callback cannot reinstate a corrected prayer")
        goals.deleteGoal(current(daily.id), on: monday)
        goals.record(.prayer, itemID: "new", occurrenceID: "g", date: monday)
        let afterStop = StreakStore(defaults: prefs)
        let stopped = afterStop.allGoals.first { $0.id == daily.id }!
        expect(afterStop.completedPrayerIDs(for: stopped, on: monday) == ["evening", "thanks"] &&
               afterStop.progressToday(stopped, date: monday) == 2 && !afterStop.isDone(stopped, on: monday),
               "Later readings cannot alter the checklist frozen when the goal was stopped")
        center.dismiss()
    }
    do {
        let prefs = VolatileDefaults()
        let stamp = StreakStore.dayStamp(monday)
        let prayers: Set<String> = ["a", "b", "c", "d", "e"]
        let active = StreakGoal(title: "Old active", subtitle: "", icon: "book", tintIndex: 0, cadence: .daily,
            source: .prayer, startsOn: monday,
            record: StreakRecord(current: 1, best: 1, lastDayStamp: stamp, activeDays: [stamp]),
            targetPerDay: 1, allowedItemIDs: prayers)
        var archived = active
        archived.id = UUID()
        archived.archive = .init(cancelledOn: monday, finalProgress: 1, lastDeadline: monday)
        var anonymous = active
        anonymous.id = UUID()
        anonymous.record.dailyItems[stamp] = ["manual:\(stamp):old"]
        var legacy = StreakSave(goals: [active, anonymous], freezesEquipped: 2)
        legacy.archivedGoals = [archived]
        legacy.activity = ["prayer": [stamp: ActivityDay(completions: ["session:1": "a", "session:2": "a"])]]
        var json = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(legacy)) as! [String: Any]
        json.removeValue(forKey: "countsDistinctPrayers")
        prefs.set(try! JSONSerialization.data(withJSONObject: json), forKey: "klimax.streaks.v1")
        let goals = StreakStore(defaults: prefs)
        let stopped = goals.allGoals.first { $0.id == archived.id }!
        expect(goals.goals[0].targetPerDay == 5 && goals.goals[0].record.best == 0 &&
               goals.progressToday(goals.goals[0], date: monday) == 1 &&
               !goals.isDone(goals.goals[0], on: monday) && goals.globalBestStreak == 0,
               "A previously cached one-of-five completion no longer counts as a streak")
        expect(goals.unassignedPrayerCount(for: goals.goals[1], on: monday) == 1 &&
               goals.progressToday(goals.goals[1], date: monday) == 1,
               "An old anonymous tap cannot duplicate a named reading")
        goals.undoManualCheckIn(goalID: anonymous.id, on: monday)
        expect(goals.unassignedPrayerCount(for: goals.goals[1], on: monday) == 0 &&
               goals.completedPrayerIDs(for: goals.goals[1], on: monday) == ["a"],
               "Old anonymous taps remain independently reversible")
        expect(stopped.isArchived && !stopped.isDue(on: monday) &&
               goals.progressToday(stopped, date: monday) == 1 && !goals.isDone(stopped, on: monday),
               "A previously deleted five-prayer goal retains partial history without a deadline")
        goals.clearGoalProgress(goalID: stopped.id, on: monday)
        let restored = StreakStore(defaults: prefs)
        expect(!restored.allGoals.contains { $0.id == stopped.id } &&
               restored.completedItemIDs(for: .prayer, on: monday) == ["a"],
               "Removing an accidental archived first day leaves the reading and live goals intact")
    }
    do {
        let prefs = VolatileDefaults()
        let goals = StreakStore(defaults: prefs)
        let goal = goals.addGoal(title: "Reading", subtitle: "", cadence: .daily, source: .scripture,
            icon: "book", tintIndex: 0, startsOn: monday)!
        goals.record(.scripture, itemID: "john:1", date: monday)
        goals.record(.scripture, itemID: "john:2", date: tuesday)
        goals.deleteGoal(goal, on: tuesday)
        let history = StreakStore(defaults: prefs)
        expect(history.globalStreak(on: tuesday) == 2, "Stopping a goal preserves genuine history by default")
        history.clearGoalProgress(goalID: goal.id, on: tuesday)
        let corrected = StreakStore(defaults: prefs)
        expect(corrected.globalBestStreak == 1 && corrected.globalStreak(on: nextMonday) == 1 &&
               corrected.goalStatuses(on: tuesday).isEmpty && corrected.allGoals[0].record.best == 1 &&
               corrected.completedScriptureChapters["john"] == [1, 2],
               "Removing the archived final entry keeps the earlier streak and Scripture collection")
        let fresh = corrected.addGoal(title: "New goal", subtitle: "", cadence: .daily, source: .manual,
            icon: "flag", tintIndex: 0, startsOn: nextMonday)!
        corrected.toggleCheckIn(goalID: fresh.id, on: nextMonday, celebrate: false)
        expect(corrected.globalStreak(on: nextMonday) == 2,
               "A later goal can continue the corrected streak across a rest period")
        corrected.clearGoalProgress(goalID: goal.id, on: monday)
        let after = StreakStore(defaults: prefs)
        expect(after.globalStreak(on: nextMonday) == 1 && after.globalBestStreak == 1 &&
               !after.dailyGoalTally(on: monday).isComplete && after.dailyGoalTally(on: nextMonday).isComplete,
               "Correcting an earlier archived completion does not reset a different goal")
        center.dismiss()
    }
    do {
        let prefs = VolatileDefaults()
        let legacy = StreakGoal(title: "Five", subtitle: "", icon: "book", tintIndex: 0, cadence: .daily,
            source: .prayer, startsOn: monday, targetPerDay: 1, allowedItemIDs: ["a", "b", "c", "d", "e"],
            archive: .init(cancelledOn: monday, finalProgress: 1, lastDeadline: monday))
        var old = StreakSave(goals: [], freezesEquipped: 2)
        old.countsDistinctPrayers = false
        old.archivedGoals = [legacy]
        prefs.set(try! JSONEncoder().encode(old), forKey: "klimax.streaks.v1")
        let goals = StreakStore(defaults: prefs)
        let stopped = goals.allGoals[0]
        expect(goals.targetToday(stopped) == 5 && goals.progressToday(stopped, date: monday) == 1 &&
               goals.unassignedPrayerCount(for: stopped, on: monday) == 1 &&
               goals.completedPrayerIDs(for: stopped, on: monday).isEmpty &&
               goals.dailyGoalTally(on: monday).scheduled == 0,
               "A frozen 1/5 entry without named evidence remains visible and does not create a deadline")
        goals.clearGoalProgress(goalID: stopped.id, on: monday)
        expect(StreakStore(defaults: prefs).allGoals.isEmpty, "A purely anonymous 1/5 archive can still be cleared")
    }
    do {
        let prefs = VolatileDefaults()
        let goals = StreakStore(defaults: prefs)
        let daily = goals.addGoal(title: "Prayer", subtitle: "", cadence: .daily, source: .prayer,
            icon: "book", tintIndex: 0, allowedItemIDs: ["a", "b"], startsOn: monday)!
        goals.togglePrayerCheckIn(goalID: daily.id, itemID: "a", on: monday, celebrate: false)
        goals.togglePrayerCheckIn(goalID: daily.id, itemID: "b", on: monday, celebrate: false)
        var edit = goals.goals[0]
        edit.allowedItemIDs = ["c", "d", "e"]
        goals.updateGoal(edit, date: tuesday)
        goals.deleteGoal(daily, on: tuesday)
        let saved = StreakStore(defaults: prefs)
        expect(saved.dailyGoalTally(on: monday).isComplete && saved.globalBestStreak == 1 &&
               saved.weekStatus(for: daily.id, date: monday)[0].isActive && saved.goalStatuses(on: tuesday).isEmpty,
               "Changing the selection and then stopping keeps earlier earned days")
        let earlier = saved.goalStatuses(on: monday)[0].goal
        expect(earlier.selectedPrayerIDs == ["a", "b"] && saved.targetToday(earlier) == 2 &&
               saved.completedPrayerIDs(for: saved.allGoals[0], on: monday) == ["a", "b"] &&
               saved.progressToday(saved.allGoals[0], date: monday) == 2,
               "The archived checklist and target use the prayers actually selected at that time")
        let weekly = goals.addGoal(title: "Weekly", subtitle: "", cadence: .weekly, source: .manual,
            icon: "book", tintIndex: 0, startsOn: monday)!
        goals.toggleCheckIn(goalID: weekly.id, on: sunday, celebrate: false)
        var weeklyEdit = goals.goals[0]
        weeklyEdit.targetPerDay = 3
        goals.updateGoal(weeklyEdit, date: nextMonday)
        goals.toggleCheckIn(goalID: weekly.id, on: nextMonday, celebrate: false)
        goals.deleteGoal(weekly, on: nextMonday)
        let archived = StreakStore(defaults: prefs)
        expect(archived.weeklyGoalTally(on: sunday).isComplete && archived.globalStreak(on: nextMonday) == 1,
               "An increased Monday quota cannot take away a previously earned Sunday")
        expect(archived.goalStatuses(on: sunday)[0].goal.targetPerDay == 1 &&
               archived.goalStatuses(on: nextMonday)[0].goal.targetPerDay == 3,
               "The previous week's quota and the edited one both survive reload")
        archived.clearGoalProgress(goalID: weekly.id, on: nextMonday)
        expect(archived.weeklyGoalTally(on: sunday).isComplete && archived.goalStatuses(on: nextMonday).isEmpty,
               "Resetting a stopped weekly goal on Monday preserves the previous week")
    }
    do {
        let prefs = VolatileDefaults()
        let goals = StreakStore(defaults: prefs)
        let daily = goals.addGoal(title: "Reading", subtitle: "", cadence: .daily, source: .stories,
            icon: "book", tintIndex: 0, targetPerDay: 3, startsOn: monday)!
        goals.record(.stories, itemID: "one", date: monday)
        goals.record(.stories, itemID: "two", date: monday)
        var lower = goals.goals[0]
        lower.targetPerDay = 1
        goals.updateGoal(lower, date: tuesday)
        expect(!goals.isDone(goals.goals[0], on: monday) && goals.progressToday(goals.goals[0], date: monday) == 2,
               "Lowering a quota does not retroactively grant unearned days")
        var change = goals.goals[0]
        change.source = .prayer
        change.allowedItemIDs = ["a", "b"]
        goals.updateGoal(change, date: tuesday)
        goals.togglePrayerCheckIn(goalID: daily.id, itemID: "a", on: tuesday, celebrate: false)
        goals.togglePrayerCheckIn(goalID: daily.id, itemID: "b", on: tuesday, celebrate: false)
        var weekly = goals.goals[0]
        weekly.cadence = .weekly
        goals.updateGoal(weekly, date: date(25))
        let restored = StreakStore(defaults: prefs)
        let current = restored.goals[0]
        expect(current.priorRules.count == 2 && current.ruleSnapshot(on: monday).source == .stories &&
               current.ruleSnapshot(on: tuesday).selectedPrayerIDs == ["a", "b"] &&
               restored.dailyGoalTally(on: tuesday).isComplete && restored.dailyGoalTally(on: date(25)).scheduled == 0 &&
               restored.weeklyGoalTally(on: date(25)).scheduled == 1,
               "Same-day revisions keep one earlier rule and a cadence change preserves previous deadlines")
        expect(!restored.isDone(current, on: date(25)) && restored.progressToday(current, date: date(25)) == 0,
               "Moving to a weekly schedule does not reuse an earlier day's checked prayers")
        restored.togglePrayerCheckIn(goalID: daily.id, itemID: "a", on: date(25), celebrate: false)
        restored.togglePrayerCheckIn(goalID: daily.id, itemID: "b", on: date(25), celebrate: false)
        restored.togglePrayerCheckIn(goalID: daily.id, itemID: "b", on: tuesday, celebrate: false)
        expect(!restored.dailyGoalTally(on: tuesday).isComplete && restored.weeklyGoalTally(on: sunday).isComplete &&
               restored.goals[0].cadence.type == .weekly,
               "Correcting a historical checklist cannot edit the current rule or later week")
        restored.togglePrayerCheckIn(goalID: daily.id, itemID: "b", on: tuesday, celebrate: false)
        restored.clearGoalProgress(goalID: daily.id, on: sunday)
        expect(restored.dailyGoalTally(on: tuesday).isComplete && !restored.weeklyGoalTally(on: sunday).isComplete &&
               restored.goals[0].record.activeDays == [StreakStore.dayStamp(tuesday)],
               "A weekly correction stops at a mid-week schedule change")
        restored.togglePrayerCheckIn(goalID: daily.id, itemID: "a", on: date(25), celebrate: false)
        restored.togglePrayerCheckIn(goalID: daily.id, itemID: "b", on: date(25), celebrate: false)
        var backToDaily = restored.goals[0]
        backToDaily.cadence = .daily
        backToDaily.source = .manual
        backToDaily.targetPerDay = 1
        backToDaily.allowedItemIDs = []
        restored.updateGoal(backToDaily, date: date(26))
        restored.toggleCheckIn(goalID: daily.id, on: date(26), celebrate: false)
        restored.clearGoalProgress(goalID: daily.id, on: date(25))
        let final = StreakStore(defaults: prefs)
        expect(final.dailyGoalTally(on: tuesday).isComplete && final.dailyGoalTally(on: date(26)).isComplete &&
               !final.weeklyGoalTally(on: date(25)).isComplete && final.globalStreak(on: date(26)) == 2,
               "Correcting a retired midweek quota cannot clear daily goals on either side of it")
    }
    do {
        let prefs = VolatileDefaults()
        let goals = StreakStore(defaults: prefs)
        let accidental = goals.addGoal(title: "Accidental", subtitle: "", cadence: .daily, source: .manual,
            icon: "flag", tintIndex: 0, startsOn: monday)!
        goals.toggleCheckIn(goalID: accidental.id, on: monday, celebrate: false)
        goals.deleteGoal(accidental, on: monday)
        let archived = StreakStore(defaults: prefs)
        expect(archived.goals.isEmpty && archived.globalStreak(on: nextMonday) == 1 &&
               archived.goalStatuses(on: monday).first?.isDone == true,
               "An accidental completed first day remains reachable even with no live goals")
        archived.clearGoalProgress(goalID: accidental.id, on: monday)
        let corrected = StreakStore(defaults: prefs)
        expect(corrected.allGoals.isEmpty && corrected.globalStreak(on: nextMonday) == 0 &&
               corrected.globalBestStreak == 0 && !corrected.weekStatus(date: monday)[0].isActive,
               "Clearing that sole archived day removes the calendar mark, current streak and best")
    }
    do {
        let prefs = VolatileDefaults()
        let goals = StreakStore(defaults: prefs)
        let audio = goals.addGoal(title: "Audio", subtitle: "", cadence: .daily, source: .didaches,
            icon: "waveform", tintIndex: 0, targetPerDay: 1, metric: .minutes, startsOn: monday)!
        for _ in 0..<62 { goals.addListeningSeconds(1, itemID: "homily", date: monday) }
        goals.clearGoalProgress(goalID: audio.id, on: monday)
        expect(goals.activityProgress(ActivityTarget(source: .didaches, metric: .minutes), on: monday) == 1 &&
               goals.progressToday(goals.goals[0], date: monday) == 0,
               "A correction includes buffered listening time and leaves the shared ledger intact")
        for _ in 0..<59 { goals.addListeningSeconds(1, itemID: "homily", date: monday) }
        goals.flushListeningProgress(date: monday)
        expect(!goals.isDone(goals.goals[0], on: monday), "Only new listening seconds count after a correction")
        goals.addListeningSeconds(1, itemID: "homily", date: monday)
        goals.flushListeningProgress(date: monday)
        expect(goals.isDone(goals.goals[0], on: monday), "A new minute of listening completes the goal normally")
        center.dismiss()
    }
    // Reproduce a saved week that used to earn a seven-day streak. Only
    // yesterday was complete, even though one goal has its own seven-day run.
    let savedWeek = VolatileDefaults()
    let today = Calendar.current.startOfDay(for: Date())
    let days = (-6...0).map { Calendar.current.date(byAdding: .day, value: $0, to: today)! }
    let stamps = days.map(StreakStore.dayStamp)
    let oldGoals = [stamps, [stamps[5]]].map { history in
        StreakGoal(title: "Daily", subtitle: "", icon: "book", tintIndex: 0, cadence: .daily,
                   source: .manual, startsOn: days[0],
                   record: StreakRecord(current: history.count, best: history.count, activeDays: Set(history)))
    }
    let savedObjects = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(oldGoals))
    let savedData = try! JSONSerialization.data(withJSONObject: ["goals": savedObjects, "freezesEquipped": 2])
    savedWeek.set(savedData, forKey: "klimax.streaks.v1")
    let restoredDaily = StreakStore(defaults: savedWeek)
    expect(!restoredDaily.completedToday && restoredDaily.globalCurrentStreak == 1 &&
           restoredDaily.globalBestStreak == 1, "Only yesterday counted in the existing seven-day history")
    restoredDaily.refreshForCurrentDate()
    expect(!restoredDaily.completedToday && savedWeek.data(forKey: "klimax.streaks.v1") == savedData,
           "Reopening the app never creates a completion or rewrites check-ins")
    restoredDaily.toggleCheckIn(goalID: oldGoals[1].id, on: today, celebrate: false)
    expect(restoredDaily.completedToday && restoredDaily.globalCurrentStreak == 2 &&
           restoredDaily.globalBestStreak == 2, "Only the last goal can extend the saved streak")
    let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!
    let afterTomorrow = Calendar.current.date(byAdding: .day, value: 2, to: today)!
    expect(restoredDaily.globalStreak(on: tomorrow) == 2 && restoredDaily.globalStreak(on: afterTomorrow) == 0,
           "An untouched day never adds to the streak and ends it at the next midnight")
    restoredDaily.toggleCheckIn(goalID: oldGoals[1].id, on: today, celebrate: false)
    expect(!restoredDaily.completedToday && StreakStore(defaults: savedWeek).globalCurrentStreak == 1,
           "Undo after a saved run restores yesterday on relaunch")

    // Future dates can be scheduled, but opening them must never record new work
    // or reach back into a weekly quota to undo a check-in made earlier.
    do {
        let prefs = VolatileDefaults()
        let ledger = StreakStore(defaults: prefs)
        let single = ledger.addGoal(title: "Daily", subtitle: "", cadence: .daily, source: .manual,
            icon: "flag", tintIndex: 0, startsOn: today)!
        let planned = ledger.addGoal(title: "Starts tomorrow", subtitle: "", cadence: .daily, source: .manual,
            icon: "flag", tintIndex: 0, targetPerDay: 3, startsOn: tomorrow)!
        let weekly = ledger.addGoal(title: "Weekly", subtitle: "", cadence: .weekly, source: .manual,
            icon: "book", tintIndex: 0, startsOn: today)!
        let prayers = ledger.addGoal(title: "Two prayers", subtitle: "", cadence: .weekly, source: .prayer,
            icon: "hands.sparkles", tintIndex: 0, allowedItemIDs: ["morning", "evening"], startsOn: today)!
        let audio = ledger.addGoal(title: "Listening", subtitle: "", cadence: .weekly, source: .didaches,
            icon: "waveform", tintIndex: 0, targetPerDay: 5, metric: .minutes, startsOn: today)!
        @MainActor func current(_ goal: StreakGoal) -> StreakGoal { ledger.goals.first { $0.id == goal.id }! }
        // A date later in the same local day is still today, including on DST transitions.
        let lateToday = tomorrow.addingTimeInterval(-1)
        ledger.toggleCheckIn(goalID: weekly.id, on: lateToday, celebrate: false)
        ledger.toggleCheckIn(goalID: audio.id, on: today, celebrate: false)
        ledger.togglePrayerCheckIn(goalID: prayers.id, itemID: "morning", on: today, celebrate: false)
        expect(ledger.isDone(current(weekly), on: today) && ledger.isDone(current(audio), on: today) &&
               ledger.completedPrayerIDs(for: current(prayers), on: today) == ["morning"],
               "Today accepts weekly count, duration and individual prayer check-ins")
        expect(!planned.isScheduled(on: today) && planned.isScheduled(on: tomorrow),
               "Future goal creation and scheduling remain available")
        let widget = PlanWidgetSource(plan: TodayDayPlanStore(defaults: prefs), streaks: ledger)
        let baseline = ledger.goals
        let writes = prefs.writes
        for day in [tomorrow, afterTomorrow] {
            let statuses = ledger.goalStatuses(on: day)
            expect(statuses.count == baseline.count && !statuses.contains(where: { $0.isDone }),
                   "The future schedule remains visible without presenting earlier weekly credit as a completed day")
            expect(!ledger.canUndoCheckIn(current(weekly), on: day) && !ledger.canUndoCheckIn(current(audio), on: day),
                   "The future schedule must not offer to undo today's weekly check-ins")
            let intent = PlanWidgetChange(id: "goal:" + single.id.uuidString, date: day, progress: 0, target: 1, next: 1)
            expect(!widget.apply(intent), "An otherwise valid future widget intent is rejected")
            ledger.toggleCheckIn(goalID: single.id, on: day, celebrate: false)
            ledger.record(goalID: planned.id, date: day, celebrate: false)
            ledger.toggleCheckIn(goalID: planned.id, on: day, celebrate: false)
            ledger.setPlannerCompletion(goalID: planned.id, completed: true, date: day)
            expect(ledger.goals == baseline && ledger.dailyGoalTally(on: day).completed == 0,
                   "Neither a single tap nor partial or full planner confirmation can credit a future date")
            ledger.togglePrayerCheckIn(goalID: prayers.id, itemID: "evening", on: day, celebrate: false)
            ledger.togglePrayerCheckIn(goalID: prayers.id, itemID: "morning", on: day, celebrate: false)
            expect(ledger.goals == baseline,
                   "Tomorrow cannot add a second named prayer or remove today's first one")
            ledger.toggleCheckIn(goalID: weekly.id, on: day, celebrate: false)
            ledger.undoManualCheckIn(goalID: weekly.id, on: day)
            ledger.clearGoalProgress(goalID: weekly.id, on: day)
            ledger.setPlannerCompletion(goalID: audio.id, completed: false, date: day)
            ledger.toggleCheckIn(goalID: audio.id, on: day, celebrate: false)
            expect(ledger.goals == baseline && prefs.writes == writes,
                   "Future check-ins, undo and clear cannot write or alter existing weekly achievements")
            ledger.recordPrayer(itemID: "evening", categoryID: "evening", occurrenceID: "future", date: day)
            ledger.addListeningSeconds(5, itemID: "future", date: day)
            ledger.flushListeningProgress(date: day)
            expect(!ledger.recordMediaCompletion(itemID: "future", duration: 5, date: day) &&
                   ledger.completedItemIDs(for: .prayer, on: day).isEmpty &&
                   ledger.goals == baseline && prefs.writes == writes,
                   "A future prayer or playback callback cannot record activity or finish a goal")
            for goal in baseline {
                let cell = ledger.profileDay(for: goal, on: day)
                expect(cell.scheduled && cell.amount == 0 && !cell.completed,
                       "No future day displays completed or partial work for \(goal.title)")
            }
        }
        let reloaded = StreakStore(defaults: prefs)
        let savedWeekly = reloaded.goals.first { $0.id == weekly.id }!
        let period = reloaded.profilePeriods(for: savedWeekly, through: tomorrow).last
        expect(reloaded.goals == baseline && period?.completed == true && period?.date == today &&
               reloaded.goalStatuses(on: today).first(where: { $0.goal.id == weekly.id })?.isDone == true,
               "A completed week stays credited to today after relaunch without extending into tomorrow")
        ledger.toggleCheckIn(goalID: single.id, on: today, celebrate: false)
        expect(ledger.isDone(current(single), on: today), "A rejected future tap does not disable today's check-in")
        ledger.toggleCheckIn(goalID: single.id, on: today, celebrate: false)
        expect(!ledger.isDone(current(single), on: today), "Today's check-in can still be corrected")
    }

    print("PASS: \(checks) shared activity / goal / planner / collection checks")
}
`;
const cache = mkdtempSync(join(tmpdir(), 'klimax-activity-tests-'));
try {
    const r = spawnSync('xcrun', ['swift', '-module-cache-path', cache, '-'], {
        input: `${support}\n${collectionModels}\n${models}\n${celebrations}\n${dayModels}\n${prayerDraft}\n${widgetPlan}\n${tests}`, encoding: 'utf8', timeout: 120000, maxBuffer: 4*1024*1024,
    });
    process.stdout.write(r.stdout ?? ''); process.stderr.write(r.stderr ?? '');
    if(r.error) throw r.error;
    process.exitCode = r.status ?? 1;
} finally { rmSync(cache, {recursive:true, force:true}); }
