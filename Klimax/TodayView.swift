//
//  TodayView.swift
//  Klimax
//
//  Today shows a customizable widget board and a separate daily planner.
//

import SwiftUI
import Combine
import MapKit
import UniformTypeIdentifiers
import UIKit

private enum TodayWidgetID: String, CaseIterable, Codable, Identifiable {
    case sundayLiturgy
    case didaches
    case dailyStories
    case saintSayings
    case continueReading
    case verse
    case fasting
    case feastCalendar
    case saints
    case streaks
    case nearby

    // Keep legacy IDs decodable without exposing unfinished widgets.
    static let selectable: [Self] = [
        .streaks, .fasting, .feastCalendar, .didaches, .dailyStories, .saintSayings, .continueReading
    ]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sundayLiturgy: return "Θεία Λειτουργία"
        case .didaches: return "Athos Audio"
        case .dailyStories: return "Γεροντικό"
        case .saintSayings: return "Λόγοι Αγίων"
        case .continueReading: return "Συνέχεια Γραφής"
        case .verse: return "Χωρίο ημέρας"
        case .fasting: return "Νηστεία"
        case .feastCalendar: return "Εορτολόγιο"
        case .saints: return "Άγιοι ημέρας"
        case .streaks: return "Στόχοι"
        case .nearby: return "Κοντά σου"
        }
    }

    var icon: String {
        switch self {
        case .sundayLiturgy: return "cross.fill"
        case .didaches: return "waveform"
        case .dailyStories: return "text.quote"
        case .saintSayings: return "quote.opening"
        case .continueReading: return "book.fill"
        case .verse: return "book.closed.fill"
        case .fasting: return "leaf.fill"
        case .feastCalendar: return "calendar"
        case .saints: return "seal.fill"
        case .streaks: return "flame.fill"
        case .nearby: return "mappin.circle.fill"
        }
    }
}

private enum TodayWidgetSize: String, CaseIterable, Codable, Identifiable {
    case small
    case wide
    case large

    var id: String { rawValue }
    var title: String {
        switch self {
        case .small: return "Μικρό"
        case .wide: return "Μεσαίο"
        case .large: return "Μεγάλο"
        }
    }

    var icon: String {
        switch self {
        case .small: return "square"
        case .wide: return "rectangle"
        case .large: return "square.grid.2x2"
        }
    }

    var columns: Int {
        switch self {
        case .small: return 1
        case .wide, .large: return 2
        }
    }

}

private struct TodayWidgetConfig: Identifiable, Codable, Equatable {
    var id: TodayWidgetID
    var size: TodayWidgetSize
    var isVisible = true

    static let defaultLayout: [TodayWidgetConfig] = [
        .init(id: .streaks, size: .small),
        .init(id: .continueReading, size: .small),
        .init(id: .fasting, size: .wide),
        .init(id: .dailyStories, size: .small),
        .init(id: .feastCalendar, size: .small),
        .init(id: .saintSayings, size: .large)
    ]

    // Only migrate an untouched layout. Resizing, hiding or moving any
    // card should keep that person's saved dashboard exactly as arranged.
    static let previousDefault: [TodayWidgetConfig] = [
        .init(id: .streaks, size: .small),
        .init(id: .continueReading, size: .small),
        .init(id: .fasting, size: .wide),
        .init(id: .dailyStories, size: .small),
        .init(id: .didaches, size: .small),
        .init(id: .feastCalendar, size: .wide)
    ]
}

// The widget and Today use the very same scheduled rows, progress and actions.
// Keeping the stores injectable also lets the interactive path run offline in tests.
@MainActor
private struct PlanWidgetSource {
    let plan: TodayDayPlanStore
    let streaks: StreakStore

    func cards(from date: Date, days: Int = 7) -> [PhoneWidgetCard] {
        let start = Calendar.current.startOfDay(for: date)
        return (0..<max(days, 0)).compactMap { offset in
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: start) else { return nil }
            let goals = streaks.goals
            let rows = plan.items(on: day, goals: goals)
            let sections = DayPlanSection.groups(for: rows, goals: goals)
            let items = sections.flatMap { $0.rows }.compactMap { item($0, on: day) }
            var card = PhoneWidgetCard(
                eyebrow: "ΣΤΟΧΟΙ", title: "", detail: "",
                symbol: "flame.fill", value: String(streaks.globalStreak(on: day)),
                items: items, date: day,
                weekActivity: streaks.weekStatus(date: day).map {
                    WidgetWeekDay(label: weekdayLetter($0.date), active: $0.isActive, date: $0.date)
                }, dailyGoals: streaks.dailyGoalTally(on: day),
                weeklyGoals: streaks.weeklyGoalTally(on: day))
            if offset == days - 1 {
                // A long break can outlast the widget's seven-day checklist.
                // Preserve only the count until the first possible new obligation.
                card.streakRestUntil = goals.map { goal in
                    guard let first = goal.firstScheduledDay, first > day else { return day }
                    return first
                }.min() ?? .distantFuture
            }
            card.updateGoalTally()
            return card
        }
    }

    func item(_ row: DayPlanItem, on day: Date) -> PhoneWidgetItem? {
        guard let goalID = row.linkedGoalID,
              let goal = streaks.goals.first(where: { $0.id == goalID })?.ruleSnapshot(on: day) else { return nil }
        let id = "goal:" + goalID.uuidString
        let symbol = goal.icon
        let weekly = goal.cadence.type == .weekly
        let minutes = goal.metric == .minutes
        let target = streaks.targetToday(goal)
        let amount = streaks.progressToday(goal, date: day)
        let progress = streaks.isDone(goal, on: day) ? target : amount
        let next: Int
        if goal.selectedPrayerIDs.count > 1 {
            // The widget has no way to ask which prayer was completed.
            next = progress
        } else if progress < target {
            next = minutes ? target : progress + 1
        } else if streaks.isManuallyCompleted(goal, on: day) {
            // Undo reveals recorded minutes without erasing listening time.
            var original = goal
            original.record.plannerCompletedDays = []
            next = min(target, streaks.progressToday(original, date: day))
        } else if streaks.canUndoCheckIn(goal, on: day) {
            next = min(target, max(0, amount - 1))
        } else {
            next = target
        }
        return PhoneWidgetItem(symbol: symbol, title: row.title,
            detail: "\(progress)/\(target)" + (minutes ? "′" : ""),
            progress: Double(progress) / Double(target), isWeekly: weekly,
            planID: id, planProgress: progress, planTarget: target, canCheckIn: next != progress,
            isTask: false, planNextProgress: next)
    }

    // Compare against live state. A duplicate intent or stale widget must not
    // undo a newer check-in, count an activity twice or resurrect a deleted row.
    @discardableResult
    func apply(_ change: PlanWidgetChange, celebrate: Bool = false) -> Bool {
        let day = change.date
        guard !StreakStore.isFuture(day), change.id.hasPrefix("goal:"),
              let id = UUID(uuidString: String(change.id.dropFirst("goal:".count))),
              let row = plan.items(on: day, goals: streaks.goals).first(where: { $0.linkedGoalID == id }),
              let current = item(row, on: day), change.matches(current) else { return false }
        streaks.toggleCheckIn(goalID: id, on: day, celebrate: celebrate)
        return true
    }
}

@MainActor
enum TodayPlanWidget {
    private static let source = PlanWidgetSource(plan: .shared, streaks: .shared)
    private static var observation: AnyCancellable?

    @discardableResult
    private static func applyPendingChanges() -> Bool {
        var changed = false
        WidgetSharedStore.consumePlanChanges { if source.apply($0) { changed = true } }
        return changed
    }

    fileprivate static func remainingGoalLookup(for selected: Set<UUID>? = nil) -> (Date) -> LazyFilterSequence<[StreakGoal]> {
        // A background reminder refresh can be the first app-side read after
        // a widget tap. Republish accepted changes before querying the journal.
        if applyPendingChanges() {
            WidgetSharedStore.updatePlan(source.cards(from: Date()))
        }
        return source.plan.remainingGoalLookup(streaks: source.streaks, selected: selected)
    }

    static func cards(from date: Date, days: Int = 7, applying change: PlanWidgetChange? = nil) -> [PhoneWidgetCard] {
        // Startup, background sync and the full Today export may race a tap.
        // Apply queued edits in order before publishing from the private stores.
        applyPendingChanges()
        if let change, Calendar.current.isDateInToday(change.date) { source.apply(change) }
        return source.cards(from: date, days: days)
    }

    static func sync(_ change: PlanWidgetChange? = nil) {
        let days = cards(from: Date(), applying: change)
        WidgetSharedStore.updatePlan(days)
        if let change { WidgetSharedStore.cancelFinishedGoalReminders(after: change, in: days) }
    }

    // Observe the stores even when Today is off screen. A single check-in can
    // publish several intermediate updates, so wait for the edit to finish.
    static func reconcile(_ change: PlanWidgetChange? = nil) {
        if observation == nil {
            observation = Publishers.Merge(source.plan.objectWillChange, source.streaks.objectWillChange)
                .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
                .sink { _ in sync() }
        }
        sync(change)
    }
}

@MainActor
enum GoalReminderSchedule {
    private static var observation: AnyCancellable?

    // One read of pending widget taps per rebuild. Evaluate only opted-in
    // goals and only on dates the notification queue still has room to visit.
    static func lookup(for selected: Set<UUID>) -> (Date) -> [StreakGoal] {
        guard !selected.isEmpty else { return { _ in [] } }
        let remaining = TodayPlanWidget.remainingGoalLookup(for: selected)
        return { date in Array(remaining(date)) }
    }

    static func remaining(on date: Date) -> [StreakGoal] {
        let remaining = TodayPlanWidget.remainingGoalLookup()
        return Array(remaining(date))
    }

    static func daysNeedingReminders(_ dates: [Date]) -> [Date] {
        let remaining = TodayPlanWidget.remainingGoalLookup()
        // The batch needs just the first unfinished goal on each day.
        return dates.filter { remaining($0).first != nil }
    }

    // Coalesce each edit or completion. Audio playback also updates the
    // activity journal every few seconds, even without a changed goal.
    static func observeChanges(_ action: @escaping @MainActor () -> Void) {
        let plan = TodayDayPlanStore.shared
        let streaks = StreakStore.shared
        var goals = streaks.goals
        var placements = plan.goalPlacements
        observation = Publishers.Merge(plan.objectWillChange, streaks.objectWillChange)
            .debounce(for: .milliseconds(100), scheduler: DispatchQueue.main)
            .sink { _ in
                let nextPlacements = plan.goalPlacements
                guard goals != streaks.goals || placements != nextPlacements else { return }
                goals = streaks.goals
                placements = nextPlacements
                action()
            }
    }
}

// Decode older placements and preserve their original metadata when goals move.
private enum DayPlanKind: String, Codable {
    case prayer, reading, fasting, quiet, church, personal, other
}

private enum DayPlanCadenceType: String, CaseIterable, Codable, Identifiable {
    case once, daily, weekly, weekdays

    var id: String { rawValue }
    var title: String {
        switch self {
        case .once: "Μόνο αυτή την ημέρα"
        case .daily: "Κάθε μέρα"
        case .weekly: "Κάθε εβδομάδα"
        case .weekdays: "Συγκεκριμένες ημέρες"
        }
    }
}

private struct DayPlanCadence: Codable, Hashable {
    var type: DayPlanCadenceType = .once
    var weekdays: Set<Int> = []
    var weeklyDueWeekday: Int?
}

private struct DayPlanItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var dayKey: Int
    var title: String
    var detail: String
    var kind: DayPlanKind
    var customKind = ""
    var categoryID: UUID?
    var colorID: String?
    var tracking: ActivityTarget?
    var taskSymbol: String?
    var taskEmoji: String?
    var cadence = DayPlanCadence()
    var linkedGoalID: UUID?
    var hiddenDayKeys: Set<Int> = []
    var order = 0
    var isComplete = false
    var completedDayKeys: Set<Int> = []
    var createdAt = Date()

    enum CodingKeys: String, CodingKey {
        case id, dayKey, title, detail, kind, customKind, categoryID, colorID, tracking, taskSymbol, taskEmoji, cadence, linkedGoalID, hiddenDayKeys, order, isComplete, completedDayKeys, createdAt
    }

    init(
        id: UUID = UUID(),
        dayKey: Int,
        title: String,
        detail: String,
        kind: DayPlanKind,
        customKind: String = "",
        categoryID: UUID? = nil,
        colorID: String? = nil,
        tracking: ActivityTarget? = nil,
        taskSymbol: String? = nil,
        taskEmoji: String? = nil,
        cadence: DayPlanCadence = DayPlanCadence(),
        linkedGoalID: UUID? = nil,
        order: Int = 0,
        isComplete: Bool = false,
        completedDayKeys: Set<Int> = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.dayKey = dayKey
        self.title = title
        self.detail = detail
        self.kind = kind
        self.customKind = customKind
        self.categoryID = categoryID
        self.colorID = colorID
        self.tracking = tracking
        self.taskSymbol = taskSymbol
        self.taskEmoji = taskEmoji
        self.cadence = cadence
        self.linkedGoalID = linkedGoalID
        self.order = order
        self.isComplete = isComplete
        self.completedDayKeys = completedDayKeys
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        dayKey = (try? c.decode(Int.self, forKey: .dayKey)) ?? 0
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        detail = (try? c.decode(String.self, forKey: .detail)) ?? ""
        kind = (try? c.decode(DayPlanKind.self, forKey: .kind)) ?? .personal
        customKind = (try? c.decode(String.self, forKey: .customKind)) ?? ""
        categoryID = try? c.decodeIfPresent(UUID.self, forKey: .categoryID)
        colorID = try? c.decodeIfPresent(String.self, forKey: .colorID)
        tracking = try? c.decodeIfPresent(ActivityTarget.self, forKey: .tracking)
        taskSymbol = try? c.decodeIfPresent(String.self, forKey: .taskSymbol)
        taskEmoji = try? c.decodeIfPresent(String.self, forKey: .taskEmoji)
        cadence = (try? c.decode(DayPlanCadence.self, forKey: .cadence)) ?? DayPlanCadence()
        hiddenDayKeys = (try? c.decode(Set<Int>.self, forKey: .hiddenDayKeys)) ?? []
        linkedGoalID = try? c.decodeIfPresent(UUID.self, forKey: .linkedGoalID)
        order = (try? c.decode(Int.self, forKey: .order)) ?? 0
        isComplete = (try? c.decode(Bool.self, forKey: .isComplete)) ?? false
        completedDayKeys = (try? c.decode(Set<Int>.self, forKey: .completedDayKeys)) ?? []
        if isComplete && completedDayKeys.isEmpty { completedDayKeys.insert(dayKey) }
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? Date()
    }
}

private enum DayPlanSection: CaseIterable {
    case daily, weekly

    var title: String {
        switch self {
        case .daily: "Για την ημέρα"
        case .weekly: "Για την εβδομάδα"
        }
    }

    // Keep the planner's saved order inside each section. The linked goal
    // owns its schedule, even if it used to be a task with a different one.
    static func groups(for items: [DayPlanItem], goals: [StreakGoal]) -> [(section: Self, rows: [DayPlanItem])] {
        let weeklyIDs = Set(goals.filter { $0.cadence.type == .weekly }.map(\.id))
        let rows = Dictionary(grouping: items.filter { $0.linkedGoalID != nil }) { item -> Self in
            item.linkedGoalID.map(weeklyIDs.contains) == true ? .weekly : .daily
        }
        return allCases.compactMap { section in
            rows[section].map { (section, $0) }
        }
    }
}

@MainActor
private final class TodayDayPlanStore: ObservableObject {
    static let shared = TodayDayPlanStore()

    @Published private(set) var items: [DayPlanItem] = []
    private let defaults: UserDefaults
    private let storageKey = "today.dayPlan.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([DayPlanItem].self, from: data) {
            // Older versions stored a separate row per link date. Keep the
            // earliest row as placement metadata and the goal as the schedule.
            var firstLink: [UUID: DayPlanItem] = [:]
            for row in decoded {
                guard let id = row.linkedGoalID else { continue }
                if let first = firstLink[id], first.dayKey <= row.dayKey { continue }
                firstLink[id] = row
            }
            items = decoded.filter { row in
                guard let id = row.linkedGoalID else { return true }
                return firstLink[id]?.id == row.id
            }
        }
    }

    // Anchor old Profile-only goals once, so today's row is still visible
    // tomorrow when reviewing history. Earlier dated links take precedence.
    func anchorLegacyGoals(_ goals: [StreakGoal], today: Date = Date()) {
        let linked = Set(items.compactMap(\.linkedGoalID))
        for goal in goals where goal.startsOn == nil && !linked.contains(goal.id) {
            let first = goal.record.activeDays.min() ?? StreakStore.dayStamp(today)
            let offset = min(0, first - StreakStore.dayStamp(today))
            addLinkedGoal(goal, on: Calendar.current.date(byAdding: .day, value: offset, to: today) ?? today)
        }
    }

    private static func includesGoal(_ goal: StreakGoal, placement: DayPlanItem?, on date: Date, key: Int) -> Bool {
        guard placement?.hiddenDayKeys.contains(key) != true, goal.isScheduled(on: date) else { return false }
        // Older goals had a planner placement but no explicit start date.
        if goal.startsOn != nil { return true }
        if let start = placement?.dayKey, key >= start { return true }
        let stamp = StreakStore.dayStamp(date)
        if goal.record.activeDays.contains(stamp) { return true }
        guard let archive = goal.archive else { return placement == nil && key >= dayKey(Date()) }
        // A legacy goal can be cancelled before Today has ever anchored it.
        // Keep only dates with recorded evidence when its start is unknown.
        return (archive.finalProgress > 0 && key == dayKey(archive.cancelledOn))
            || goal.record.plannerCompletedDays.contains(stamp)
            || goal.record.dailyItems[stamp]?.isEmpty == false
            || (goal.record.dailySeconds[stamp] ?? 0) > 0
    }

    var goalPlacements: [UUID: DayPlanItem] {
        Dictionary(uniqueKeysWithValues: items.compactMap { item in
            item.linkedGoalID.map { ($0, item) }
        })
    }

    // Use the same start dates and single-day visibility as Today. A standalone
    // task never becomes a reminder, even if it tracks the same activity.
    func remainingGoalLookup(streaks: StreakStore, selected: Set<UUID>?) -> (Date) -> LazyFilterSequence<[StreakGoal]> {
        let placements = goalPlacements
        let goals = selected.map { ids in streaks.goals.filter { ids.contains($0.id) } } ?? streaks.goals
        return { date in
            let key = Self.dayKey(date)
            return goals.lazy.filter { goal in
                Self.includesGoal(goal, placement: placements[goal.id], on: date, key: key)
                    && !streaks.isDone(goal, on: date)
            }
        }
    }

    // Index links once for the visible calendar. A dot only needs the first
    // match, without building and sorting a complete list for every cell.
    func scheduledDayLookup(goals: [StreakGoal]) -> (Date) -> Bool {
        let placements = goalPlacements
        return { date in
            let key = Self.dayKey(date)
            return goals.contains { Self.includesGoal($0, placement: placements[$0.id], on: date, key: key) }
        }
    }

    // Preserve unlinked records in storage for compatibility. Only actual
    // goals are projected onto Today, its calendar and widget snapshots.
    func items(on date: Date, goals: [StreakGoal] = []) -> [DayPlanItem] {
        let key = Self.dayKey(date)
        var rows: [DayPlanItem] = []
        let placements = goalPlacements
        var seen = Set<UUID>()
        let nextOrder = (items.map(\.order).max() ?? -1) + 1
        for (offset, goal) in goals.enumerated() where seen.insert(goal.id).inserted {
            let placement = placements[goal.id]
            guard Self.includesGoal(goal, placement: placement, on: date, key: key) else { continue }
            let start = goal.startsOn.map(Self.dayKey) ?? placement?.dayKey ?? Self.dayKey(Date())
            var row = placement ?? DayPlanItem(id: goal.id, dayKey: start, title: goal.title,
                detail: goal.subtitle, kind: .personal, linkedGoalID: goal.id,
                order: nextOrder + offset, createdAt: goal.startsOn ?? .distantPast)
            row.title = goal.title
            row.detail = goal.subtitle
            rows.append(row)
        }
        return rows.sorted { lhs, rhs in
            lhs.order == rhs.order ? lhs.createdAt < rhs.createdAt : lhs.order < rhs.order
        }
    }

    func addLinkedGoal(_ goal: StreakGoal, on date: Date) {
        let key = Self.dayKey(date)
        if let index = items.firstIndex(where: { $0.linkedGoalID == goal.id }) {
            guard items[index].hiddenDayKeys.contains(key) else { return }
            items[index].hiddenDayKeys.remove(key)
        } else {
            items.append(DayPlanItem(id: goal.id, dayKey: Self.dayKey(goal.startsOn ?? date),
                title: goal.title, detail: goal.subtitle, kind: .personal,
                linkedGoalID: goal.id, order: (items.map(\.order).max() ?? -1) + 1))
        }
        persist()
    }

    func remove(_ item: DayPlanItem, on date: Date) {
        guard item.linkedGoalID != nil else { return }
        var hidden = item
        hidden.hiddenDayKeys.insert(Self.dayKey(date))
        if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = hidden }
        else { items.append(hidden) }
        persist()
    }

    func move(_ movingID: UUID, before targetID: UUID, on date: Date, goals: [StreakGoal] = []) {
        var visible = items(on: date, goals: goals)
        guard let from = visible.firstIndex(where: { $0.id == movingID }),
              let to = visible.firstIndex(where: { $0.id == targetID }), from != to else { return }
        let moved = visible.remove(at: from)
        visible.insert(moved, at: to)
        let orders = Dictionary(uniqueKeysWithValues: visible.enumerated().map { ($0.element.id, $0.offset) })
        let storedIDs = Set(items.map(\.id))
        var updated = items + visible.filter { !storedIDs.contains($0.id) }
        for index in updated.indices {
            if let order = orders[updated[index].id] { updated[index].order = order }
        }
        items = updated
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func dayKey(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }
}

/// Gives every Today row an exact two-column geometry. Unlike a flexible
/// `HStack`, this never falls back to the cards' intrinsic content widths.
/// Apple's published Home Screen point sizes, not percentages of a card.
/// Unlisted/windowed sizes use the nearest profile, scaled down only to fit.
private struct TodayWidgetMetrics {
    let small: CGFloat
    let medium: CGFloat
    let mediumHeight: CGFloat
    let largeHeight: CGFloat
    var gap: CGFloat { medium - small * 2 }

    static func resolve(screen: CGSize, availableWidth: CGFloat) -> Self {
        let profiles: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (320, 568, 141, 292, 311), (375, 667, 148, 321, 324),
            (375, 812, 155, 329, 345), (390, 844, 158, 338, 354),
            (393, 852, 158, 338, 354), (414, 736, 159, 348, 357),
            (414, 896, 169, 360, 379), (428, 926, 170, 364, 382),
            (430, 932, 170, 364, 382)
        ]
        let portraitWidth = min(screen.width, screen.height)
        let portraitHeight = max(screen.width, screen.height)
        let profile = profiles.min {
            abs($0.0 - portraitWidth) * 10 + abs($0.1 - portraitHeight)
                < abs($1.0 - portraitWidth) * 10 + abs($1.1 - portraitHeight)
        }!
        let scale = min(1, max(0, availableWidth) / profile.3)
        return Self(small: profile.2 * scale, medium: profile.3 * scale,
                    mediumHeight: (profile.0 == 414 && profile.1 == 736 ? 157 : profile.2) * scale,
                    largeHeight: profile.4 * scale)
    }
}

private struct TodayWidgetRowLayout: Layout {
    let size: TodayWidgetSize
    let spacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let width = proposal.width ?? 0
        let metrics = TodayWidgetMetrics.resolve(screen: UIScreen.main.bounds.size, availableWidth: width)
        let height: CGFloat
        switch size {
        case .small: height = metrics.small
        case .wide: height = metrics.mediumHeight
        case .large: height = metrics.largeHeight
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let metrics = TodayWidgetMetrics.resolve(screen: UIScreen.main.bounds.size, availableWidth: bounds.width)
        let side = metrics.small
        let leading = bounds.minX + (bounds.width - metrics.medium) / 2
        if size == .small {
            for (index, subview) in subviews.enumerated() {
                subview.place(
                    at: CGPoint(x: leading + CGFloat(index) * (side + metrics.gap), y: bounds.minY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: side, height: side)
                )
            }
        } else {
            subviews.first?.place(
                at: CGPoint(x: leading, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: metrics.medium, height: bounds.height)
            )
        }
    }
}

private struct TodayWidgetBoardLayout: Layout {
    let sizes: [TodayWidgetSize]
    let spacing: CGFloat
    var slots: [Int] = []
    var pinnedIndex: Int?
    var pinnedFrame: CGRect?
    func frames(width: CGFloat) -> [CGRect] {
        let m = TodayWidgetMetrics.resolve(screen: UIScreen.main.bounds.size, availableWidth: width)
        let left = (width - m.medium) / 2
        var result: [CGRect] = []
        var y: CGFloat = 0
        var pendingSmall = false
        for size in sizes {
            if size == .small {
                result.append(CGRect(x: left + (pendingSmall ? m.small + m.gap : 0), y: y, width: m.small, height: m.small))
                if pendingSmall { y += m.small + spacing }
                pendingSmall.toggle()
            } else {
                if pendingSmall { y += m.small + spacing; pendingSmall = false }
                let height = size == .large ? m.largeHeight : m.mediumHeight
                result.append(CGRect(x: left, y: y, width: m.medium, height: height))
                y += height + spacing
            }
        }
        return result
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        return CGSize(width: width, height: frames(width: width).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let positions = frames(width: bounds.width)
        for (index, view) in subviews.enumerated() {
            let slot = slots.indices.contains(index) ? slots[index] : index
            guard positions.indices.contains(slot) else { continue }
            let frame = (index == pinnedIndex ? pinnedFrame : nil) ?? positions[slot]
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                       proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }
}

/// A flat edge shared by the dashboard and the gallery's size previews.
private struct TodayWidgetSurface: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        content.clipShape(shape)
            .overlay(shape.strokeBorder(Paper.hairline, lineWidth: 0.8).allowsHitTesting(false))
    }
}

// Gallery samples deliberately keep their content stable while the pager moves.
// In particular, calendar calculations and embedded maps must not rebuild for
// every change to the finger's horizontal position.
private struct WidgetGallerySample: View, Equatable {
    let identity: String
    let size: TodayWidgetSize
    let width: CGFloat
    let height: CGFloat
    let content: (TodayWidgetSize) -> AnyView
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.identity == rhs.identity && lhs.size == rhs.size && lhs.width == rhs.width && lhs.height == rhs.height
    }
    var body: some View {
        content(size)
            .frame(width: width, height: height)
            .modifier(TodayWidgetSurface())
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct WidgetGalleryPreview: View {
    let title: String
    let alreadyAdded: Bool
    let content: (TodayWidgetSize) -> AnyView
    let onAdd: (TodayWidgetSize) -> Void
    @State private var selected: TodayWidgetSize = .small
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.22))) private var swipe: CGFloat = 0
    var body: some View {
        GeometryReader { geometry in
            let metrics = TodayWidgetMetrics.resolve(screen: UIScreen.main.bounds.size, availableWidth: geometry.size.width - 40)
            VStack(spacing: 16) {
                Text("Σύρε για να διαλέξεις μέγεθος")
                    .font(.subheadline).foregroundStyle(.secondary)
                GeometryReader { pager in
                HStack(spacing: 0) {
                    ForEach(TodayWidgetSize.allCases) { size in
                        VStack(spacing: 16) {
                            Spacer(minLength: 0)
                            WidgetGallerySample(identity: title, size: size,
                                width: size == .small ? metrics.small : metrics.medium,
                                height: size == .large ? metrics.largeHeight : size == .small ? metrics.small : metrics.mediumHeight,
                                content: content).equatable()
                            Text(LocalizedStringKey(size.title)).font(.headline)
                            Spacer(minLength: 24)
                        }.frame(width: pager.size.width, height: pager.size.height)
                    }
                }
                .offset(x: -CGFloat(TodayWidgetSize.allCases.firstIndex(of: selected) ?? 0) * pager.size.width + swipe)
                .frame(width: pager.size.width, alignment: .leading)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 12)
                    .updating($swipe) { value, state, _ in
                        if abs(value.translation.width) > abs(value.translation.height) {
                            let atEdge = (selected == .small && value.translation.width > 0) || (selected == .large && value.translation.width < 0)
                            state = value.translation.width * (atEdge ? 0.25 : 1)
                        }
                    }
                    .onEnded { value in
                        guard abs(value.translation.width) > 35,
                              abs(value.translation.width) > abs(value.translation.height) else { return }
                        let index = TodayWidgetSize.allCases.firstIndex(of: selected) ?? 0
                        let next = min(2, max(0, index + (value.translation.width < 0 ? 1 : -1)))
                        withAnimation(.easeOut(duration: 0.22)) { selected = TodayWidgetSize.allCases[next] }
                    })
                .clipped()
                }
                HStack(spacing: 12) {
                    ForEach(TodayWidgetSize.allCases) { size in
                        Button { withAnimation(.easeOut(duration: 0.22)) { selected = size } } label: {
                            Text(LocalizedStringKey(size.title)).font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 8)
                                .background(selected == size ? Gild.accentForeground.opacity(0.12) : .clear, in: Capsule())
                        }.buttonStyle(.plain).foregroundStyle(selected == size ? Gild.accentForeground : Paper.inkMute)
                    }
                }
                Button { onAdd(selected) } label: {
                    Text(LocalizedStringKey(alreadyAdded ? "Εφαρμογή μεγέθους" : "Προσθήκη widget"))
                        .font(.headline).frame(maxWidth: .infinity).padding(16)
                }.buttonStyle(.borderedProminent).tint(Gild.accentForeground)
                    .padding(.horizontal, 24).padding(.bottom, 20)
            }.padding(.top, 20)
        }
        .background(Color(uiColor: .systemGroupedBackground)).navigationTitle(LocalizedStringKey(title)).navigationBarTitleDisplayMode(.inline)
    }
}

struct TodayView: View {
    @Environment(\.todayGuidance) private var tour
    @Environment(\.locale) private var locale
    @Environment(ScriptureStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceWidgetMotion
    @ObservedObject private var lessonProgress = LessonProgressStore.shared
    @StateObject private var streaks = StreakStore.shared
    @StateObject private var dailyClip = DailyClipStore()
    @ObservedObject private var shortStories = ShortStoriesStore.shared
    @AppStorage("today.widgetLayout.v3") private var savedWidgetLayout = ""
    @State private var showChurchMap = false
    @State private var churchPreviewScale = 0.05
    @State private var churchPreviewCamera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.9838, longitude: 23.7275),
        span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)))
    @State private var isEditingDashboard = false
    @State private var jiggle = false
    @State private var widgets = TodayWidgetConfig.defaultLayout
    @State private var feastCalendar = OrthodoxFeastCalendarService()
    @State private var upcomingLiturgies: [WidgetLiturgy] = []
    @AppStorage("today.dismissedLiturgyDay") private var dismissedLiturgyDay = ""
    @State private var now = Date()
    @Environment(\.todayWidgetZoom) private var widgetZoom
    @Namespace private var galleryZoom

    // Saints catalogue, only to resolve today's commemorations to their pages.
    @State private var saintsStore = SaintsStore.shared
    @State private var selectedSaint: SaintEntry?
    @State private var draggingWidget: TodayWidgetID?
    @State private var showWidgetGallery = false
    @State private var widgetBoardWidth: CGFloat = 0
    @State private var lift: WidgetLift?
    @State private var widgetHeaderCondensed = false
    @State private var plannerHeaderCondensed = false
    @State private var todayPage: TodayPage? = .widgets
    @State private var selectedJourneyDate = Calendar.current.startOfDay(for: Date())
    @State private var showJourneyCalendar = false
    @State private var pagerCoordinator = TodayPagerCoordinator()
    private let widgetSpacing: CGFloat = 20

    @State private var followedPlannerLink = false
    var showPlanner = false

    private var displayedWidgets: [TodayWidgetConfig] {
        widgets.filter { widget in
            return widget.isVisible && (isEditingDashboard || isWidgetAvailable(widget.id))
        }
    }

    private func isWidgetAvailable(_ id: TodayWidgetID) -> Bool {
        switch id {
        case .sundayLiturgy, .saints, .verse:
            return false
        case .continueReading:
            return store.continueReading() != nil
        default:
            return true
        }
    }

    private var activeVirtue: Virtue {
        Virtue.all.first { $0.isAvailable } ?? Virtue.all[0]
    }

    private var lessonSections: [LessonSection] {
        LessonContent.sections(forVirtue: activeVirtue.id)
    }

    private var ladderLessons: [LessonContent] {
        lessonSections.flatMap(\.lessons)
    }

    private var completedLessonCount: Int {
        ladderLessons.filter { lessonProgress.isCompleted($0.id) }.count
    }

    private var nextLesson: LessonContent? {
        ladderLessons.first { !lessonProgress.isCompleted($0.id) } ?? ladderLessons.last
    }

    private var lessonProgressFraction: Double {
        guard !ladderLessons.isEmpty else { return 0 }
        return Double(completedLessonCount) / Double(ladderLessons.count)
    }

    private func refreshToday(_ date: Date) {
        let calendar = Calendar.current
        if calendar.isDate(selectedJourneyDate, inSameDayAs: now) {
            selectedJourneyDate = calendar.startOfDay(for: date)
        }
        now = date
        syncPhoneWidgets()
    }

    var body: some View {
        todayPagerBody
        .toolbar(.hidden, for: .navigationBar)
        #if CHURCH_MAP
        .fullScreenCover(isPresented: $showChurchMap) {
            ChurchMapView()
                .cardZoom(from: "nearby", in: widgetZoom)
        }
        #endif
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            refreshToday(Date())
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            let date = Date()
            if !OrthodoxFeastCalendarService.calendar.isDate(now, inSameDayAs: date)
                || !Calendar.current.isDate(now, inSameDayAs: date) {
                refreshToday(date)
            }
        }
        .task {
            await feastCalendar.loadCalendar()
            syncPhoneWidgets()
        }
        .task {
            await saintsStore.load()
            syncPhoneWidgets()
        }
        .task {
            await shortStories.load()
            syncPhoneWidgets()
        }
        .task {
            guard tour == nil else { return }
            await dailyClip.load()
            syncPhoneWidgets()
        }
        .onChange(of: store.bible?.version) { _, _ in syncPhoneWidgets() }
        .task(id: LiturgicalDate.key(now)) {
            let date = now
            let services = await Task.detached(priority: .utility) {
                Self.scheduledLiturgies(from: date)
            }.value
            guard !Task.isCancelled else { return }
            withAnimation(reduceWidgetMotion ? nil : .smooth(duration: 0.3)) {
                upcomingLiturgies = services
            }
            syncPhoneWidgets()
        }
        .onAppear {
            widgets = loadSavedWidgets()
            syncPhoneWidgets()
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let index = args.firstIndex(of: "-UITestWidgetSize"), args.indices.contains(index + 1),
               let size = TodayWidgetSize(rawValue: args[index + 1]) {
                // Visual QA only: never migrate or overwrite the saved layout.
                widgets = TodayWidgetID.selectable.map {
                    TodayWidgetConfig(id: $0, size: size)
                }
                if let focus = args.firstIndex(of: "-UITestWidgetFocus"), args.indices.contains(focus + 1) {
                    widgets = widgets.filter { $0.id.rawValue == args[focus + 1] }
                }
            }
            print("[Klimax][Today] premium glass home active")
            #endif
        }
        .onChange(of: isEditingDashboard) { _, editing in
            if editing {
                withAnimation(.easeInOut(duration: 0.14).repeatForever(autoreverses: true)) {
                    jiggle.toggle()
                }
            } else {
                if let lift { finishWidgetDrag(lift.id, cancelled: true) }
                draggingWidget = nil
                jiggle = false
                saveWidgets(widgets)
            }
        }
        .sheet(isPresented: $showWidgetGallery) {
            widgetGallery
                .presentationDetents([.large])
                .presentationCornerRadius(30)
                .presentationDragIndicator(.visible)
        }
        .onChange(of: streaks.globalCurrentStreak) { _, _ in syncPhoneWidgets() }
        .onChange(of: streaks.completedGoalsToday) { _, _ in syncPhoneWidgets() }
        .onChange(of: streaks.goals.map { streaks.progressToday($0) }) { _, _ in syncPhoneWidgets() }
        .sheet(item: $selectedSaint) { saint in
            NavigationStack {
                SaintDetailView(saint: saint)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Κλείσιμο") { selectedSaint = nil }
                                .foregroundStyle(Paper.gold)
                        }
                    }
            }
            .cardZoom(from: "saints", in: widgetZoom)
        }
    }

    private var todayPagerBody: some View {
        GeometryReader { geometry in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    dashboardPage
                        .safeAreaPadding(.bottom, geometry.safeAreaInsets.bottom)
                        .containerRelativeFrame(.horizontal)
                        .id(TodayPage.widgets)
                    TodayPlannerPage(selectedJourneyDate: $selectedJourneyDate,
                                     showCalendar: $showJourneyCalendar,
                                     headerCondensed: $plannerHeaderCondensed,
                                     bottomInset: geometry.safeAreaInsets.bottom)
                        .containerRelativeFrame(.horizontal)
                        .id(TodayPage.planner)
                        .allowsHitTesting(tour == nil || (tour?.onSave != nil && tour?.savedID == nil))
                        .accessibilityHidden(tour != nil && (tour?.onSave == nil || tour?.savedID != nil))
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .defaultScrollAnchor(showPlanner ? .trailing : .leading, for: .initialOffset)
            .scrollPosition(id: $todayPage, anchor: .center)
            .task {
                guard showPlanner, !followedPlannerLink else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                followedPlannerLink = true
                todayPage = .planner
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                let x = geometry.contentOffset.x + geometry.contentInsets.leading
                return min(1, max(0, x / max(1, geometry.containerSize.width)))
            } action: { _, progress in
                pagerCoordinator.progress = progress
            }
            .ignoresSafeArea(.container, edges: .bottom)
            .overlay(alignment: .top) { todayHeader(page: todayPage ?? .widgets) }
            .background { Color(uiColor: .systemBackground).ignoresSafeArea() }
            .onChange(of: todayPage) { _, page in
                if page == .planner && isEditingDashboard { isEditingDashboard = false }
            }
            #if DEBUG
            .task {
                let args = ProcessInfo.processInfo.arguments
                let twice = args.contains("-UITestTodayTransitionTwice")
                guard (twice || args.contains("-UITestTodayTransition") || args.contains("-UITestPlannerPerformance")),
                      !TodayTransitionAutomation.shared.didRun else { return }
                TodayTransitionAutomation.shared.didRun = true
                do {
                    try await Task.sleep(for: .seconds(1))
                    for destination in twice ? [TodayPage.planner, .widgets] : [.planner] {
                        TodayTransitionFrameProbe.shared.start()
                        selectTodayPage(destination)
                        try await Task.sleep(for: .milliseconds(500))
                        TodayTransitionFrameProbe.shared.stop()
                        try await Task.sleep(for: .milliseconds(500))
                    }
                } catch { TodayTransitionFrameProbe.shared.stop() }
            }
            #endif
        }
    }

    private func selectTodayPage(_ page: TodayPage) {
        guard page != todayPage else { return }
        if let tour {
            if page == .planner { tour.openGoals?(tour.pickDate == nil) }
            return
        }
        withAnimation(reduceWidgetMotion ? nil : .smooth(duration: 0.34)) { todayPage = page }
    }

    private var hasGuidedDay: Bool {
        displayedWidgets.contains { $0.id == .fasting && $0.size == .wide }
    }

    @ViewBuilder private var dashboardPage: some View {
        if tour?.openGoals != nil {
            ScrollViewReader { reader in
                widgetPage.task(id: displayedWidgets.map(\.id)) {
                    guard tour?.pickDate != nil, hasGuidedDay else { return }
                    await Task.yield()
                    if !Task.isCancelled { reader.scrollTo(TodayWidgetID.fasting, anchor: .center) }
                }
            }
        } else {
            widgetPage
        }
    }

    private var widgetPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !isEditingDashboard, let service = upcomingLiturgies.first,
                   LiturgicalDate.calendar.isDate(service.date, inSameDayAs: now),
                   dismissedLiturgyDay != LiturgicalDate.key(service.date) {
                    liturgyNotice(service)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if isEditingDashboard {
                    Text("Σύρε, κρύψε ή άλλαξε μέγεθος.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Paper.inkSoft)
                        .padding(.horizontal, 24)
                    Button { showWidgetGallery = true } label: {
                        Label("Προσθήκη widget", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 18).padding(.vertical, 10)
                            .background(Paper.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(Paper.hairline))
                    }
                    .buttonStyle(.plain).foregroundStyle(Gild.accentForeground)
                    .padding(.horizontal, 24)
                }

                widgetBoard.padding(.horizontal, 20)
                Spacer(minLength: 34)
            }
            .padding(.top, TodayPage.headerHeight + 26)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 28
        } action: { _, condensed in
            widgetHeaderCondensed = condensed
        }
    }

    /// Γράφει στὸ App Group τὸ ἴδιο περιεχόμενο ποὺ βλέπει ὁ χρήστης στὴ
    /// σελίδα «Σήμερα». Τὸ Widget Extension διαβάζει μόνο αὐτὸ τὸ μικρὸ
    /// στιγμιότυπο καὶ ἔτσι παραμένει γρήγορο καὶ λειτουργεῖ offline.
    private func syncPhoneWidgets() {
        guard tour == nil || tour?.savedID != nil else { return }
        // Coalesce startup notifications and goal changes. Never rebuild the
        // extension snapshot in the middle of the completion/fade animation.
        pagerCoordinator.widgetRefreshTask?.cancel()
        pagerCoordinator.widgetRefreshTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            let upcoming = UpcomingFeast.rows(in: feastCalendar, after: now, limit: 10)
            let days = [feastCalendar.day(for: now)].compactMap { $0 } + upcoming.prefix(7).map(\.day)
            let assets = Set(days.flatMap(\.feasts).compactMap { feast in
                feast.saintId.flatMap { saintsStore.saint(byId: $0)?.icon }
            })
            let portraits = await CardArtworkLoader.shared.exportWidgetPortraits(assets)
            let catalog = SaintSayingsCatalog.bundled
            let photos = catalog.map { collection in
                collection.dailySayings(on: now, limit: 3).map { collection.photo(for: $0).asset }
            } ?? []
            let backgrounds = await CardArtworkLoader.shared.exportWidgetPortraits(Set(photos), edge: 840)
            guard !Task.isCancelled else { return }
            writePhoneWidgetSnapshot(upcoming: upcoming, portraits: portraits, sayingPhotos: backgrounds)
        }
    }

    private func writePhoneWidgetSnapshot(upcoming: [UpcomingFeast], portraits: [String: String],
                                          sayingPhotos: [String: String]) {
        var cards = PhoneWidgetCard.sampleCards

        if let audio = AthosAudioWidgetBridge.card(daily: dailyClip.clip) {
            cards[TodayWidgetID.didaches.rawValue] = audio
        } else {
            cards.removeValue(forKey: TodayWidgetID.didaches.rawValue)
        }

        if let catalog = SaintSayingsCatalog.bundled {
            let sayings = catalog.dailySayings(on: now, limit: 3).map { saying in
                let photo = catalog.photo(for: saying)
                return PhoneWidgetItem(symbol: "quote.opening", title: saying.text,
                    detail: catalog.saint(for: saying).shortName, category: catalog.category(for: saying).title,
                    imageFileName: sayingPhotos[photo.asset])
            }
            if let first = sayings.first {
                cards[TodayWidgetID.saintSayings.rawValue] = .init(
                    eyebrow: "ΛΟΓΟΙ ΑΓΙΩΝ", title: first.title, detail: first.detail, symbol: first.symbol,
                    secondaryDetail: first.category, date: Calendar.current.startOfDay(for: now),
                    backgroundImageFileName: first.imageFileName, sayings: sayings)
            }
        }

        let dailyStories = shortStories.daily(count: 3)
        if let story = dailyStories.first {
            cards[TodayWidgetID.dailyStories.rawValue] = .init(
                eyebrow: "ΓΕΡΟΝΤΙΚΟΝ",
                title: story.theme ?? story.father ?? "Ρητά της ημέρας",
                detail: story.text,
                symbol: "text.quote",
                value: "\(dailyStories.count)",
                secondaryDetail: "Τρείς μικρές στάσεις από το Γεροντικόν.",
                items: dailyStories.map {
                    .init(symbol: "quote.opening", title: $0.theme ?? $0.father ?? "Γεροντικόν", detail: $0.reference ?? "")
                }
            )
        }

        let level = FastingCalendar.shared.level(onLocalDate: now)
        cards[TodayWidgetID.fasting.rawValue] = PhoneWidgetCard(
            eyebrow: "ΝΗΣΤΕΙΑ", title: level.widgetTitle, detail: level.cardGuidance,
            symbol: level.cardIcon, themeKey: level.rawValue, date: Calendar.current.startOfDay(for: now)
        )

        var futureFeasts: [PhoneWidgetCard] = []
        if let day = feastCalendar.day(for: now), let feast = day.widgetFeast {
            let calendar = OrthodoxFeastCalendarService.calendar
            let start = calendar.startOfDay(for: now)
            func card(for day: OrthodoxCalendarDay, date: Date, title: String, offset: Int) -> PhoneWidgetCard {
                let tomorrow = calendar.date(byAdding: .day, value: 1, to: date)
                return PhoneWidgetCard(
                    eyebrow: "ΕΟΡΤΟΛΟΓΙΟ", title: title, detail: day.widgetCount,
                    symbol: "calendar", value: "\(day.day)",
                    items: upcoming.dropFirst(offset).prefix(3).map { row in
                        .init(symbol: "calendar.badge.clock", title: row.title,
                              detail: row.date == tomorrow ? "Αύριο" : row.label, date: row.date)
                    }, date: date, commemorations: day.widgetPages.map { page in
                        let asset = page.feast.saintId.flatMap { saintsStore.saint(byId: $0)?.icon }
                        return WidgetCommemoration(title: page.title, backgroundImageFileName:
                            asset.flatMap { portraits[$0] })
                    }
                )
            }
            var current = card(for: day, date: start, title: feast.title.interfaceGreek, offset: 0)
            current.backgroundImageFileName = current.commemorations?.first?.backgroundImageFileName
            cards[TodayWidgetID.feastCalendar.rawValue] = current
            futureFeasts = upcoming.prefix(7).enumerated().map { index, row in
                card(for: row.day, date: row.date, title: row.title, offset: index + 1)
            }
        }

        let planDays = TodayPlanWidget.cards(from: now)
        cards[TodayWidgetID.streaks.rawValue] = planDays.first
        #if CHURCH_MAP
        cards[TodayWidgetID.nearby.rawValue] = .init(
            eyebrow: "ΚΟΝΤΑ ΣΟΥ",
            title: "Ναοί κοντά σου",
            detail: "Άνοιγμα του χάρτη εκκλησιών",
            symbol: "mappin.circle.fill",
            secondaryDetail: "Βρές εκκλησίες στην περιοχή σου.",
            items: [
                .init(symbol: "location.fill", title: "Τρέχουσα περιοχή", detail: "Χρήση τοποθεσίας"),
                .init(symbol: "map.fill", title: "Χάρτης ναών", detail: "Άνοιγμα πλήρους χάρτη")
            ]
        )
        #endif

        let storyCards = dailyStories.map { story in
            PhoneWidgetCard(eyebrow: "ΓΕΡΟΝΤΙΚΟ", title: (story.theme ?? story.father ?? "Ιστορίες ημέρας").interfaceGreek,
                detail: story.text, symbol: "text.quote",
                value: story.theme != nil && story.theme != story.father ? story.father?.interfaceGreek : nil,
                secondaryDetail: story.reference,
                reflection: story.meaning)
        }
        WidgetSharedStore.updateTodayCards(cards, stories: storyCards,
                                           upcomingFeasts: futureFeasts, planDays: planDays)
    }

    private func todayHeader(page: TodayPage) -> some View {
        let condensed = page == .widgets ? widgetHeaderCondensed : plannerHeaderCondensed
        return VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image("OrthodoxWordmark")
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .foregroundStyle(Paper.ink)
                    .frame(width: condensed ? 132 : 154, height: condensed ? 36 : 42, alignment: .leading)
                    .accessibilityLabel("Orthodox Plus")

                Spacer(minLength: 4)

                if page == .planner {
                    Button { showJourneyCalendar = true } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar")
                                .font(.system(size: 14, weight: .bold))
                            Text(selectedJourneyDate.formatted(.dateTime.day()))
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(Paper.ink)
                        .padding(.horizontal, 13)
                        .frame(height: 40)
                        .glassCircleFallback(shape: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Άνοιγμα ημερολογίου")
                } else {
                    headerButton(
                        icon: isEditingDashboard ? "checkmark" : "slider.horizontal.3",
                        accessibilityLabel: isEditingDashboard ? "Τέλος προσαρμογής Σήμερα" : "Προσαρμογή Σήμερα",
                        highlighted: isEditingDashboard
                    ) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            isEditingDashboard.toggle()
                        }
                    }
                }
            }
            .frame(height: condensed ? 48 : 60)
            .allowsHitTesting(tour == nil)
            .accessibilityHidden(tour != nil)
            TodayPageTabs(page: page, coordinator: pagerCoordinator,
                          guidePlanner: tour?.openGoals != nil && (tour?.pickDate == nil || !hasGuidedDay),
                          select: selectTodayPage)
                .padding(.bottom, 10)
        }
        .padding(.horizontal, 20)
        .background { AppHeaderSurface(condensed: condensed) }
        .animation(reduceWidgetMotion ? nil : .smooth(duration: 0.24), value: condensed)
    }

    private func headerButton(
        icon: String,
        accessibilityLabel: String,
        highlighted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(highlighted ? Color.white : Paper.ink)
                .frame(width: 40, height: 40)
                .background(highlighted ? Paper.gold : Paper.card, in: Circle())
                .overlay(Circle().strokeBorder(Paper.hairline, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locale.orthodox(accessibilityLabel))
    }

    private var widgetBoard: some View {
        let order = displayedWidgets
        // Keep view identity, its gesture recognizer and the original grab
        // point fixed while the other cards animate to their preview slots.
        let source = lift?.source ?? order
        let slots = lift == nil ? [] : source.enumerated().map { index, widget in
            order.firstIndex(where: { $0.id == widget.id }) ?? index
        }
        let layout = TodayWidgetBoardLayout(sizes: order.map(\.size), spacing: widgetSpacing,
                                            slots: slots, pinnedIndex: lift?.index, pinnedFrame: lift?.frame)
        return layout {
            ForEach(source) { widget in
                if isEditingDashboard {
                    let moving = lift?.id == widget.id
                    widgetContainer(widget)
                        .modifier(WidgetLiftEffect(lift: moving ? lift : nil))
                        .zIndex(moving ? 2 : 0)
                } else if tour != nil {
                    widgetContainer(widget)
                        .allowsHitTesting(widget.id == .fasting && tour?.pickDate != nil)
                        .id(widget.id)
                } else {
                    widgetContainer(widget)
                        .onDrag {
                            draggingWidget = widget.id
                            return NSItemProvider(object: widget.id.rawValue as NSString)
                        }
                        .onDrop(of: [UTType.text], delegate: WidgetDropDelegate(
                            item: widget.id, widgets: $widgets, visible: order,
                            layout: layout, boardWidth: widgetBoardWidth,
                            dragging: $draggingWidget, onReorder: saveWidgets
                        ))
                }
            }
        }
        .background(alignment: .topLeading) {
            if let lift, let index = order.firstIndex(where: { $0.id == lift.id }) {
                let rect = layout.frames(width: widgetBoardWidth)[index]
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Gild.accentForeground.opacity(0.065))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Gild.accentForeground.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [5, 5])))
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
                    .allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            if let lift, width != widgetBoardWidth { finishWidgetDrag(lift.id, cancelled: true) }
            widgetBoardWidth = width
        }
        .onDisappear { if let lift { finishWidgetDrag(lift.id, cancelled: true) } }
    }

    private func moveWidget(_ id: TodayWidgetID, by delta: CGSize) {
        guard isEditingDashboard, widgetBoardWidth > 0 else { return }
        let visible = displayedWidgets
        guard let from = visible.firstIndex(where: { $0.id == id }) else { return }
        let frames = TodayWidgetBoardLayout(sizes: visible.map(\.size), spacing: widgetSpacing)
            .frames(width: widgetBoardWidth)
        if lift == nil {
            lift = WidgetLift(index: from, frame: frames[from], source: visible, original: widgets)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        guard let lift, lift.id == id else { return }
        lift.translation = delta
        let center = CGPoint(x: lift.frame.midX + delta.width, y: lift.frame.midY + delta.height)
        let to = WidgetReorder.destination(from: from, center: center, frames: frames)
        guard from != to else { return }
        withAnimation(reduceWidgetMotion ? nil : .snappy(duration: 0.22)) {
            widgets = previewOrder(widgets, visible: visible, from: from, to: to)
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func finishWidgetDrag(_ id: TodayWidgetID, cancelled: Bool) {
        guard let lift, lift.id == id else { return }
        withAnimation(reduceWidgetMotion ? nil : .snappy(duration: 0.24)) {
            if cancelled { widgets = lift.original }
            self.lift = nil
        }
        if !cancelled && widgets != lift.original { saveWidgets(widgets) }
    }

    private func widgetContainer(_ widget: TodayWidgetConfig) -> some View {
        GeometryReader { geometry in
        Group {
            if isEditingDashboard && (!widget.isVisible || !isWidgetAvailable(widget.id)) {
                widgetPlaceholder(widget)
            } else {
                dashboardWidget(widget)
                    .allowsHitTesting(!isEditingDashboard)
            }
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .background { if lift?.id == widget.id { Paper.card } }
        .modifier(TodayWidgetSurface())
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            if isEditingDashboard {
                // Disable the widget's links without disabling the editor's
                // drag surface. Keep resize/remove controls above this layer.
                WidgetBoardDragSurface(
                    moved: { moveWidget(widget.id, by: $0) },
                    finished: { finishWidgetDrag(widget.id, cancelled: $0) }
                )
                .accessibilityHidden(true)
            }
        }
        .opacity(widget.isVisible ? 1 : 0.42)
        .overlay {
            if isEditingDashboard && !widget.isVisible {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Paper.bg.opacity(0.58))
                Label("Κρυμμένο", systemImage: "eye.slash.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Paper.inkMute)
            }
        }
        .overlay(alignment: .topLeading) {
            if isEditingDashboard {
                removeBadge(widget).offset(x: -7, y: -7)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if isEditingDashboard && widget.isVisible && isWidgetAvailable(widget.id) {
                resizeBadge(widget).offset(x: -7, y: -7)
            }
        }
        .rotationEffect(.degrees(isEditingDashboard && lift?.id != widget.id && !reduceWidgetMotion ? (jiggle ? 0.55 : -0.55) : 0))
        .scaleEffect(isEditingDashboard ? 0.985 : 1)
        .contextMenu {
            if !isEditingDashboard && tour == nil {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { isEditingDashboard = true }
                } label: { Label("Προσαρμογή widgets", systemImage: "slider.horizontal.3") }
                Button { showWidgetGallery = true } label: {
                    Label("Προσθήκη widget", systemImage: "plus")
                }
            }
        }
        .animation(.easeInOut(duration: 0.14), value: jiggle)
        .cardZoomSource(widget.id.rawValue, in: widgetZoom)
        }
    }

    private func removeBadge(_ widget: TodayWidgetConfig) -> some View {
        Button { toggleWidgetVisibility(widget.id) } label: {
            Image(systemName: widget.isVisible ? "minus" : "plus")
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(Paper.ink)
                .frame(width: 26, height: 26)
                .background(Paper.card, in: Circle())
                .overlay(Circle().stroke(Paper.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func resizeBadge(_ widget: TodayWidgetConfig) -> some View {
        WidgetResizeHandle(size: widget.size) { size in
            guard let index = index(for: widget.id) else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                widgets[index].size = size
            }
            UISelectionFeedbackGenerator().selectionChanged()
            saveWidgets(widgets)
        }
    }

    private var widgetGallery: some View {
        NavigationStack {
            GeometryReader { geometry in
                let metrics = TodayWidgetMetrics.resolve(screen: UIScreen.main.bounds.size, availableWidth: geometry.size.width - 40)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Διάλεξε τι θέλεις να βλέπεις στο Σήμερα")
                        .font(.subheadline).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], alignment: .center, spacing: 24) {
                    ForEach(TodayWidgetID.selectable) { id in
                        let added = widgets.contains { $0.id == id && $0.isVisible }
                        NavigationLink {
                            WidgetGalleryPreview(title: id.title, alreadyAdded: added,
                                content: { gallerySample(id, size: $0) }, onAdd: { addWidget(id, size: $0) })
                                .cardZoom(from: id, in: galleryZoom)
                        } label: {
                        VStack(spacing: 10) {
                            WidgetGallerySample(identity: id.rawValue, size: .small,
                                width: metrics.small, height: metrics.small,
                                content: { gallerySample(id, size: $0) }).equatable()
                            HStack(spacing: 5) {
                                Text(locale.orthodox(id.title)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                                if added { Image(systemName: "checkmark.circle.fill").font(.caption) }
                            }
                            .foregroundStyle(Paper.ink)
                        }
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(locale.orthodox(id.title))
                        .accessibilityHint("Προεπισκόπηση μικρού, μεσαίου και μεγάλου widget")
                        .cardZoomSource(id, in: galleryZoom)
                    }
                }
                }.padding(20)
            }
            .scrollIndicators(.hidden)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .tint(Gild.accentForeground)
            .navigationTitle("Widgets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Τέλος") { showWidgetGallery = false }
            } }
        }
    }

    private func gallerySample(_ id: TodayWidgetID, size: TodayWidgetSize) -> AnyView {
        let config = TodayWidgetConfig(id: id, size: size)
        return AnyView(Group {
            if isWidgetAvailable(id) { dashboardWidget(config) }
            else { widgetPlaceholder(config) }
        })
    }

    private func addWidget(_ id: TodayWidgetID, size: TodayWidgetSize) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            if let index = widgets.firstIndex(where: { $0.id == id && $0.isVisible }) {
                widgets[index].size = size
            } else {
                widgets.removeAll { $0.id == id }
                widgets.append(TodayWidgetConfig(id: id, size: size))
            }
        }
        saveWidgets(widgets)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        showWidgetGallery = false
    }

    private func widgetPlaceholder(_ widget: TodayWidgetConfig) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            widgetGlyph(widget.id.icon)
            Spacer(minLength: 0)
            Text(locale.orthodox(widget.id.title))
                .font(.system(size: widget.size == .small ? 17 : 21, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.ink)
                .lineLimit(2)
            Text(locale.orthodox(isWidgetAvailable(widget.id) ? "Κρυμμένο από το Σήμερα" : "Δεν είναι διαθέσιμο τώρα"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Paper.inkMute)
                .lineLimit(1)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Paper.card)
    }

    private func index(for id: TodayWidgetID) -> Int? {
        widgets.firstIndex { $0.id == id }
    }

    private func cycleWidgetSize(_ id: TodayWidgetID) {
        guard let index = index(for: id) else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            switch widgets[index].size {
            case .small: widgets[index].size = .wide
            case .wide: widgets[index].size = .large
            case .large: widgets[index].size = .small
            }
        }
        saveWidgets(widgets)
    }

    private func toggleWidgetVisibility(_ id: TodayWidgetID) {
        guard let index = index(for: id) else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            widgets[index].isVisible.toggle()
        }
        saveWidgets(widgets)
    }

    @ViewBuilder private func dashboardWidget(_ widget: TodayWidgetConfig) -> some View {
        switch widget.id {
        case .sundayLiturgy:
            EmptyView() // Legacy saved layouts decode this ID. Today's notice lives above the board.
        case .didaches:
            didachesTodayWidget(size: widget.size)
        case .dailyStories:
            dailyStoriesWidget(size: widget.size)
        case .saintSayings:
            SaintSayingsTodayWidget(size: widget.size, day: Calendar.current.startOfDay(for: now))
        case .continueReading:
            if let route = store.continueReading(), let book = store.book(id: route.bookID) {
                NavigationLink {
                    ChapterReadingView(route: route)
                        .cardZoom(from: "continueReading", in: widgetZoom)
                } label: {
                    continueCard(book: book, route: route, size: widget.size)
                }
                .buttonStyle(CalmCardStyle())
            }
        case .verse:
            if let vod = store.verseOfTheDay() {
                NavigationLink {
                    ChapterReadingView(route: ChapterRoute(bookID: vod.book.id, chapterNumber: vod.chapter.number))
                        .cardZoom(from: "verse", in: widgetZoom)
                } label: {
                    verseOfTheDay(vod, size: widget.size)
                }.buttonStyle(.plain)
            }
        case .fasting:
            FastingDashboardCard(size: widget.size, now: now, widgetZoom: widgetZoom)
        case .feastCalendar:
            feastCalendarCard(size: widget.size)
        case .saints:
            todaySaintChips(size: widget.size)
        case .streaks:
            streakGlance(size: widget.size)
        case .nearby:
            churchMapCard(size: widget.size)
        }
    }

    private func didachesTodayWidget(size: TodayWidgetSize) -> some View {
        DidachesTodayWidget(size: size, clip: dailyClip.clip)
    }

    private func dailyStoriesWidget(size: TodayWidgetSize) -> some View {
        DailyStoriesTodayWidget(size: size)
    }

    private func widgetGlyph(_ icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Paper.gold)
            .frame(width: 42, height: 42)
            .background(Paper.gold.opacity(0.13), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Paper.gold.opacity(0.18), lineWidth: 1))
    }

    // Today's commemorations that exist in the catalogue, de-duplicated in order.
    private var todaysCatalogedSaints: [SaintEntry] {
        guard let feasts = feastCalendar.today()?.feasts else { return [] }
        var seen = Set<String>(); var result: [SaintEntry] = []
        for feast in feasts {
            guard let id = feast.saintId, !id.isEmpty, !seen.contains(id),
                  let saint = saintsStore.saint(byId: id) else { continue }
            seen.insert(id); result.append(saint)
        }
        return result
    }

    // A quiet, tappable row of the day's saints. Hidden when there are none.
    @ViewBuilder private func todaySaintChips(size: TodayWidgetSize) -> some View {
        let saints = todaysCatalogedSaints
        if !saints.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    widgetGlyph("seal.fill")
                    Spacer()
                    Text("\(saints.count)")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(Paper.ink)
                }

                Spacer(minLength: 0)

                if size == .small {
                    Text("Άγιοι ημέρας")
                        .font(.system(size: 17, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.ink)
                        .lineLimit(1)
                    Text(saints.first?.name ?? "")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Paper.inkMute)
                        .lineLimit(1)
                } else {
                    Text("ΑΓΙΟΙ ΤΗΣ ΗΜΕΡΑΣ")
                        .font(.system(size: 10, weight: .semibold)).tracking(2)
                        .foregroundStyle(Paper.gold)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(saints) { saint in
                                Button { selectedSaint = saint } label: { saintChip(saint) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    if size == .large, let featured = saints.first {
                        VStack(alignment: .leading, spacing: 4) {
                            if let rank = featured.rankTitle, !rank.isEmpty {
                                Text(rank)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Paper.gold)
                                    .lineLimit(1)
                            }
                            if let line = featured.bio?.first(where: { !$0.isEmpty }) {
                                Text(line)
                                    .font(.system(size: 14, design: .serif))
                                    .foregroundStyle(Paper.ink)
                                    .lineLimit(3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text("Ο βίος του →")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Paper.gold)
                        }
                        .padding(.top, 4)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(size == .large ? 18 : 16)
            .todayLiquidGlass(cornerRadius: 22, highlighted: size != .small)
        }
    }

    private func saintChip(_ saint: SaintEntry) -> some View {
        HStack(spacing: 8) {
            SaintChipGlyph(icon: saint.icon)
            Text(saint.name)
                .font(.system(size: 14, design: .serif)).foregroundStyle(Paper.ink)
                .lineLimit(1)
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Paper.gold.opacity(0.7))
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .background(Paper.card, in: Capsule())
        .overlay(Capsule().stroke(Paper.gold.opacity(0.30), lineWidth: 1))
    }

    private func continueCard(book: Book, route: ChapterRoute, size: TodayWidgetSize) -> some View {
        let cover = LogosObjectKind.scripture
        let captionInk = cover.ink.opacity(0.86)
        return VStack(alignment: size == .small ? .center : .leading, spacing: size == .small ? 5 : 10) {
            HStack(spacing: 7) {
                LogosOrthodoxCross()
                    .stroke(cover.accent, style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                    .frame(width: 16, height: 20).accessibilityHidden(true)
                Text(locale.orthodox(size == .small ? "Συνέχεια" : "Συνέχεια ανάγνωσης"))
                    .font(.caption2.weight(.bold)).foregroundStyle(captionInk)
                    .lineLimit(1).minimumScaleFactor(0.82)
            }
            if size == .small { Spacer(minLength: 0) }
            Text(locale.isOrthodoxEnglish ? locale.bibleBookName(book) : book.titleGreek)
                .font(.system(size: size == .small ? 18 : 23, weight: .semibold, design: .serif))
                .foregroundStyle(cover.ink).lineLimit(2).minimumScaleFactor(0.84)
                .multilineTextAlignment(size == .small ? .center : .leading)
            Text("Κεφάλαιο \(route.chapterNumber)")
                .font(.caption.weight(.medium)).foregroundStyle(captionInk)
            if size == .small { Spacer(minLength: 0) }
            if size != .small, let chapter = store.chapter(route) {
                Rectangle().fill(cover.accent.opacity(0.35)).frame(height: 1)
                if size == .wide, let verse = chapter.verses.first {
                    Text(verse.ancient).font(.system(size: 14, design: .serif))
                        .foregroundStyle(cover.ink).lineLimit(2)
                } else if size == .large {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(chapter.verses.prefix(4), id: \.number) { verse in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("\(verse.number)").font(.caption2.monospacedDigit())
                                        .foregroundStyle(captionInk)
                                    Text(verse.ancient).font(.system(size: 16, design: .serif))
                                        .foregroundStyle(cover.ink).lineSpacing(3)
                                }
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal, size == .small ? 16 : 21)
        .padding(.vertical, size == .small ? 16 : 17)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: size == .small ? .center : .leading)
        .background(cover.base)
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(cover.accent.opacity(0.54), lineWidth: 0.8)
                .padding(7).allowsHitTesting(false)
        }
    }

    // Match the Prayer calendar, including weekday feasts, the Presanctified
    // Liturgy and Holy Week. The Home Screen can roll forward while offline.
    private nonisolated static func scheduledLiturgies(from now: Date) -> [WidgetLiturgy] {
        guard let repository = try? LiturgicalRepository.load() else { return [] }
        let schedules = (try? LiturgicalYearSchedule.loadAvailable()) ?? []
        let calendar = LiturgicalDate.calendar
        let start = calendar.startOfDay(for: now)
        var services: [WidgetLiturgy] = []
        for offset in 0...28 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let midday = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day),
                  let event = LiturgicalDate.liturgyEvent(on: midday, schedules: schedules, repository: repository)
            else { continue }
            let occasion = LiturgicalDate.specialTitle(on: midday, repository: repository)
                ?? LiturgicalDate.featuredLiturgy(on: midday, schedules: schedules, repository: repository)?.title
            let gospel = LiturgicalDate.entry(on: midday, schedules: schedules)?.gospel?.displayEl
                ?? SundayResolver.resolve(midday, repository: repository)?.divineLiturgyGospel.displayEl
            services.append(WidgetLiturgy(date: midday, title: event.title, occasion: (occasion ?? event.title).interfaceGreek,
                                          detail: event.subtitle, gospel: gospel?.interfaceGreek))
            if services.count == 5 { break }
        }
        return services
    }

    private func liturgyNotice(_ service: WidgetLiturgy) -> some View {
        HStack(spacing: 0) {
            NavigationLink {
                DatedLiturgyView(date: service.date)
                    .cardZoom(from: "today.liturgy", in: widgetZoom)
            } label: {
                HStack(spacing: 12) {
                    DashboardLiturgyMark()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Σήμερα · \(service.title)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(LogosReadingPalette.saints)
                        Text(service.occasion == service.title ? service.detail : service.occasion)
                            .font(.system(size: 18, weight: .semibold, design: .serif))
                            .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        .foregroundStyle(Paper.inkSoft)
                }
                .padding(.leading, 14).padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .cardZoomSource("today.liturgy", in: widgetZoom)
            .accessibilityIdentifier("today.liturgy.open")

            Button {
                withAnimation(reduceWidgetMotion ? nil : .smooth(duration: 0.24)) {
                    dismissedLiturgyDay = LiturgicalDate.key(service.date)
                }
            } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Paper.inkSoft)
                    .frame(width: 26, height: 26).background(Paper.ink.opacity(0.06), in: Circle())
                    .frame(width: 46, height: 46).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Απόκρυψη για σήμερα")
            .accessibilityIdentifier("today.liturgy.dismiss")
        }
        .background(LogosReadingPalette.saints.opacity(0.055), in: RoundedRectangle(cornerRadius: 22))
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Paper.hairline, lineWidth: 0.75).allowsHitTesting(false))
        .padding(.horizontal, 20)
    }

    private func verseOfTheDay(_ vod: (book: Book, chapter: Chapter, verse: Verse), size: TodayWidgetSize) -> some View {
        VStack(alignment: .leading, spacing: size == .small ? 6 : 9) {
            Label("Χωρίο ημέρας", systemImage: "quote.opening")
                .font(.caption2.weight(.semibold)).foregroundStyle(Gild.accentForeground)
                .lineLimit(1).minimumScaleFactor(0.82)
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(Gild.accentForeground.opacity(0.07), in: Capsule())
            if size == .large {
                ScrollView {
                    Text(vod.verse.ancient).font(.system(size: 23, design: .serif))
                        .lineSpacing(5).foregroundStyle(Paper.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text(vod.verse.ancient)
                    .font(.system(size: size == .small ? 16 : 19, design: .serif))
                    .foregroundStyle(Paper.ink).lineSpacing(2)
                    .lineLimit(size == .small ? 4 : 3)
                Spacer(minLength: 0)
            }
            Text("\(vod.book.titleGreek) \(vod.chapter.number),\(vod.verse.number)")
                .font(.caption2.weight(.semibold)).foregroundStyle(Gild.accentForeground)
                .lineLimit(2).minimumScaleFactor(0.85).layoutPriority(1)
        }
        .padding(size == .small ? 14 : 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Paper.card)
    }

    @ViewBuilder private func streakGlance(size: TodayWidgetSize) -> some View {
        let summary = NavigationLink {
            StreakDashboardView(store: streaks)
                .cardZoom(from: "streaks", in: widgetZoom)
        } label: {
            streakContent(size: size)
        }
        .buttonStyle(CalmCardStyle())
        if size == .small {
            TodayCompactGoals(date: now, streaks: streaks, summary: summary)
        } else {
            summary
        }
    }

    private func streakContent(size: TodayWidgetSize) -> some View {
        let count = streaks.globalStreak(on: now)
        let due = streaks.goalStatuses(on: now).filter { $0.goal.isDue(on: now) }
        let daily = streaks.dailyGoalTally(on: now)
        let tally = daily.scheduled == 0 ? streaks.weeklyGoalTally(on: now) : daily
        let total = tally.scheduled
        let done = tally.completed
        let period = locale.orthodox(daily.scheduled == 0 ? "Στόχοι εβδομάδας" : "Στόχοι ημέρας")
        let compact = size == .small
        let unit = locale.orthodox(count == 1 ? "μέρα συνέπειας" : "μέρες συνέπειας")
        let flame = Image(systemName: "flame.fill")
            .font(.system(size: compact ? 25 : 22, weight: .medium))
            .foregroundStyle(LinearGradient(colors: [.orange, Gild.goldBright], startPoint: .top, endPoint: .bottom))
            .opacity(daily.isComplete ? 1 : 0.4)
            .accessibilityHidden(true)
        let number = Text(count.formatted())
            .font(.system(size: compact ? 42 : 34, weight: .semibold, design: .serif))
            .monospacedDigit().foregroundStyle(Paper.ink).lineLimit(1).minimumScaleFactor(0.65)
        let caption = Text(unit)
            .font(.system(size: compact ? 13 : 15, weight: .medium, design: .serif))
            .foregroundStyle(Paper.inkSoft).lineLimit(1).minimumScaleFactor(0.78)

        return VStack(spacing: compact ? 3 : size == .large ? 6 : 7) {
            HStack(spacing: 5) {
                Image(systemName: total > 0 && done == total ? "checkmark.seal.fill" : "checkmark.circle")
                    .accessibilityHidden(true)
                Text(total == 0 ? locale.orthodox("Στόχοι") : "\(period) · \(done)/\(total)")
                    .lineLimit(1).minimumScaleFactor(0.76)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Gild.accentForeground)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Gild.accentForeground.opacity(0.07), in: Capsule())
            .accessibilityLabel(total == 0 ? locale.orthodox("Στόχοι") : "\(period), \(locale.planProgress(done, of: String(total)))")

            if compact {
                Spacer(minLength: 0)
                flame
                number
                caption
                Spacer(minLength: 0)
            } else {
                ViewThatFits(in: .vertical) {
                    if size == .large {
                        VStack(spacing: 1) {
                            flame
                            number
                            caption
                        }
                    }
                    HStack(spacing: 8) {
                        flame
                        number
                        caption
                    }
                }
                streakWeek
                if size == .large {
                    Divider()
                    if due.isEmpty {
                        Text("Δεν έχεις προγραμματισμένους στόχους για σήμερα.")
                            .font(.subheadline).foregroundStyle(Paper.inkSoft)
                    } else {
                        ForEach(due.prefix(3), id: \.goal.id) { status in
                            let target = streaks.targetToday(status.goal)
                            let progress = status.isDone ? target : streaks.progressToday(status.goal, date: now)
                            VStack(spacing: 4) {
                                HStack(spacing: 5) {
                                    if status.goal.cadence.type == .weekly {
                                        Image(systemName: "calendar")
                                            .font(.caption2).foregroundStyle(Paper.inkSoft)
                                            .accessibilityLabel("Εβδομαδιαίος στόχος")
                                    }
                                    Text(status.goal.title).font(.subheadline.weight(.medium)).lineLimit(1)
                                    Spacer()
                                    Text("\(progress)/\(target)").font(.caption.monospacedDigit())
                                        .foregroundStyle(Paper.inkSoft)
                                }
                                ProgressView(value: Double(progress), total: Double(target))
                                    .tint(status.isDone ? LogosReadingPalette.saints : Gild.accentForeground)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    Label("Όλοι οι στόχοι", systemImage: "arrow.up.right")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(Paper.gold, in: Capsule())
                }
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, compact ? 10 : 17).padding(.vertical, size == .large ? 13 : 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Paper.card)
    }

    private var streakWeek: some View {
        HStack(spacing: 4) {
            ForEach(streaks.weekStatus(date: now), id: \.date) { day in
                VStack(spacing: 4) {
                    Text(weekdayLetter(day.date, locale: locale)).font(.system(size: 10, weight: .medium))
                    ZStack {
                        Circle().fill(day.isActive ? Paper.gold : Paper.ink.opacity(0.045))
                        if day.isActive {
                            Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                        } else {
                            Text(day.date.formatted(.dateTime.day())).font(.caption2)
                        }
                    }
                    .frame(width: 26, height: 26)
                    .overlay(Circle().strokeBorder(day.isToday ? Gild.accentForeground : .clear, lineWidth: 1))
                }
                .foregroundStyle(Paper.inkSoft).frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).locale(locale)))
                .accessibilityValue(day.isActive ? "Ολοκληρώθηκε" : "Χωρίς ολοκλήρωση")
            }
        }
    }

    private func ascentContent(lesson: LessonContent?, size: TodayWidgetSize) -> some View {
        ZStack(alignment: .bottomTrailing) {
            ascentBackdrop(size: size)

            if size == .small {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(Paper.gold)
                        .frame(width: 54, height: 54)
                        .shadow(color: Paper.gold.opacity(0.20), radius: 10, y: 4)
                    Spacer(minLength: 0)
                    Text("Άνοδος")
                        .font(.system(size: 18, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.ink)
                    Text("\(completedLessonCount) από \(max(ladderLessons.count, 1)) μαθήματα")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Paper.inkMute)
                        .lineLimit(1)
                }
                .padding(16)
            } else {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Paper.gold.opacity(0.10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .stroke(Paper.gold.opacity(0.18), lineWidth: 1)
                            )
                        Image(systemName: "chart.bar.fill")
                            .font(.system(size: size == .large ? 48 : 36, weight: .bold))
                            .foregroundStyle(Paper.gold)
                            .shadow(color: Paper.gold.opacity(0.18), radius: 10, y: 4)
                    }
                    .frame(width: size == .large ? 104 : 78, height: size == .large ? 112 : 84)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("ΆΝΟΔΟΣ ΣΟΥ")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(2)
                            .foregroundStyle(Paper.gold)
                        if size == .large {
                            HStack(spacing: 6) {
                                ForEach(0..<4, id: \.self) { step in
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(step < max(1, Int(ceil(lessonProgressFraction * 4.0))) ? Paper.gold : Paper.ink.opacity(0.10))
                                        .frame(width: 18, height: CGFloat(5 + step * 4))
                                }
                            }
                            Text(activeVirtue.title)
                                .font(.system(size: 16, weight: .regular, design: .serif))
                                .foregroundStyle(Paper.ink)
                                .lineLimit(1)
                        }
                        Text(lesson?.title ?? "Το κίνητρο")
                            .font(.system(size: size == .large ? 22 : 18, weight: .regular, design: .serif))
                            .foregroundStyle(Paper.ink)
                            .lineLimit(size == .large ? 2 : 1)
                        ProgressBar(fraction: max(0.06, lessonProgressFraction))
                            .frame(height: 4)
                        HStack(spacing: 6) {
                            Text("Συνέχισε")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Paper.gold)
                    }
                    Spacer(minLength: 0)
                }
                .padding(size == .large ? 18 : 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .todayLiquidGlass(cornerRadius: 22, highlighted: true, tint: Paper.gold.opacity(0.16))
    }

    private func ascentBackdrop(size: TodayWidgetSize) -> some View {
        ZStack(alignment: .bottomTrailing) {
            ForEach(0..<4, id: \.self) { step in
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Paper.gold.opacity(0.08 + Double(step) * 0.018))
                    .frame(width: size == .small ? 24 : 34, height: CGFloat(14 + step * 14))
                    .offset(x: CGFloat(-step * 18), y: CGFloat(-step * 7))
            }
            Circle()
                .fill(Paper.gold.opacity(0.08))
                .frame(width: size == .large ? 150 : 92, height: size == .large ? 150 : 92)
                .offset(x: size == .large ? 44 : 32, y: size == .large ? 52 : 34)
        }
        .allowsHitTesting(false)
    }

    private func feastCalendarCard(size: TodayWidgetSize) -> some View {
        TodayFeastWidget(service: feastCalendar, saints: saintsStore, now: now, size: size)
    }

    private func churchMapCard(size: TodayWidgetSize) -> some View {
        Button {
            showChurchMap = true
        } label: {
            ZStack {
                Map(position: $churchPreviewCamera, interactionModes: [])
                    .mapStyle(.standard(emphasis: .muted))
                    .allowsHitTesting(false)
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.28),
                    .init(color: .black.opacity(0.75), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: "map").font(.body.weight(.semibold))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Κοντά σου").font(.system(size: size == .small ? 18 : 23, weight: .semibold, design: .serif))
                        if size != .small { Text("Χάρτης ναών").font(.caption) }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right").font(.caption.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(size == .small ? 14 : 17)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.15), lineWidth: 0.75)
            )
        }
        .buttonStyle(CalmCardStyle())
        .overlay(alignment: .topTrailing) {
            if size == .large {
                VStack(spacing: 8) {
                    Button { zoomChurchPreview(by: 0.5) } label: {
                        Image(systemName: "plus").frame(width: 40, height: 40)
                    }.accessibilityLabel("Μεγέθυνση χάρτη")
                    Button { zoomChurchPreview(by: 2) } label: {
                        Image(systemName: "minus").frame(width: 40, height: 40)
                    }.accessibilityLabel("Σμίκρυνση χάρτη")
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Paper.ink).buttonStyle(.plain)
                .background(Paper.card, in: Capsule())
                .padding(16)
            }
        }
    }

    private func zoomChurchPreview(by factor: Double) {
        churchPreviewScale = min(0.4, max(0.003, churchPreviewScale * factor))
        churchPreviewCamera = .region(MKCoordinateRegion(center: previewRegion.center,
            span: MKCoordinateSpan(latitudeDelta: churchPreviewScale, longitudeDelta: churchPreviewScale)))
    }

    private var previewRegion: MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.9838, longitude: 23.7275),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )
    }

    private func loadSavedWidgets() -> [TodayWidgetConfig] {
        guard let data = savedWidgetLayout.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([TodayWidgetConfig].self, from: data),
              !decoded.isEmpty else {
            return TodayWidgetConfig.defaultLayout
        }
        let known = Set(TodayWidgetID.selectable)
        var seen = Set<TodayWidgetID>()
        let decodedKnown = decoded.filter { known.contains($0.id) && seen.insert($0.id).inserted }
        if decodedKnown.isEmpty || decodedKnown == TodayWidgetConfig.previousDefault {
            return TodayWidgetConfig.defaultLayout
        }
        return decodedKnown
    }

    private func saveWidgets(_ widgets: [TodayWidgetConfig]) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-UITestWidgetSize") { return }
        #endif
        guard let data = try? JSONEncoder().encode(widgets),
              let text = String(data: data, encoding: .utf8) else { return }
        savedWidgetLayout = text
    }
}

private struct TodayCompactGoals<Summary: View>: View {
    @Environment(\.locale) private var locale
    let date: Date
    @ObservedObject var streaks: StreakStore
    let summary: Summary
    @ObservedObject private var plan = TodayDayPlanStore.shared
    @Environment(\.todayWidgetZoom) private var widgetZoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected = 0
    @State private var forward = true

    var body: some View {
        let source = PlanWidgetSource(plan: plan, streaks: streaks)
        let goals = streaks.goals
        let linked = plan.items(on: date, goals: goals)
        let rows = DayPlanSection.groups(for: linked, goals: goals)
            .flatMap { $0.rows }.compactMap { source.item($0, on: date) }
        let page = GoalWidgetPage(items: rows, selected: selected, includeSummary: true)
        ZStack {
            if let item = page.item {
                NavigationLink {
                    StreakDashboardView(store: streaks)
                        .cardZoom(from: "streaks", in: widgetZoom)
                } label: {
                    Paper.card.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Όλοι οι στόχοι")
                DashboardGoalFace(item: item, accent: Gild.accentForeground) { ring in
                    if item.canCheckIn == true, let id = item.planID, let value = item.planProgress,
                       let target = item.planTarget, let next = item.planNextProgress {
                        Button {
                            guard Calendar.current.isDateInToday(date) else { return }
                            let change = PlanWidgetChange(id: id, date: date, progress: value, target: target, next: next)
                            StreakCelebrationCenter.shared.animateProgress(reduceMotion ? nil : .easeInOut(duration: 0.32)) {
                                source.apply(change, celebrate: true)
                            }
                        } label: { ring }
                        .buttonStyle(.plain)
                        .accessibilityLabel(locale.orthodox(item.progress == 1 ? "Αναίρεση" : "Καταγραφή") + ", " + item.title)
                        .accessibilityValue(item.detail)
                        .accessibilityIdentifier("today.goal.check")
                    } else {
                        ring.accessibilityElement(children: .ignore)
                            .accessibilityLabel(item.title).accessibilityValue(item.detail)
                    }
                }
                .padding(13)
                .foregroundStyle(Paper.ink)
                .id(item.planID)
                .transition(reduceMotion ? .opacity : .push(from: forward ? .trailing : .leading))
            } else {
                summary
            }
        }
        .overlay {
            if page.count > 1 {
                HStack {
                    arrow(-1, page)
                    Spacer(minLength: 0)
                    arrow(1, page)
                }
                .padding(.horizontal, 6)
            }
        }
        .contentShape(Rectangle())
        .gesture(PlannerHorizontalSwipe(allowLeft: page.count > 1, allowRight: page.count > 1) { x, ended, cancelled in
            // The pan has already cleared UIKit's slop and the horizontal
            // direction check. Accept short flicks across the compact ring.
            guard ended, !cancelled, abs(x) >= 12 else { return }
            move(x < 0 ? 1 : -1, page)
        })
        .onChange(of: page.count) { _, _ in selected = page.index }
        .onChange(of: date) { _, _ in selected = 0 }
    }

    private func arrow(_ direction: Int, _ page: GoalWidgetPage) -> some View {
        Button { move(direction, page) } label: {
            DashboardGoalArrow(direction: direction).foregroundStyle(Gild.accentForeground)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(page.moving(direction) == 0 ? "Μέρες συνέπειας" :
            (direction < 0 ? "Προηγούμενος στόχος" : "Επόμενος στόχος"))
        .accessibilityIdentifier(direction < 0 ? "today.goal.previous" : "today.goal.next")
    }

    private func move(_ direction: Int, _ page: GoalWidgetPage) {
        forward = direction > 0
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.26)) { selected = page.moving(direction) }
    }
}

private extension CardArtworkLoader {
    // Serialize thumbnail work away from the dashboard. The extension can
    // then advance through the whole week without decoding a full-size icon.
    func exportWidgetPortraits(_ assets: Set<String>, edge: Int = 320) -> [String: String] {
        guard let directory = WidgetSharedStore.containerURL else { return [:] }
        var names: [String: String] = [:]
        for asset in assets where !asset.isEmpty {
            guard !Task.isCancelled else { break }
            let key = Data(asset.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_")
            let name = edge == 320 ? "widget-icon-\(key).jpg" : "widget-saying-\(edge)-\(key).jpg"
            let url = directory.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: url.path) {
                guard let data = widgetThumbnail(asset, edge: edge)?.jpegData(compressionQuality: 0.85),
                      (try? data.write(to: url, options: .atomic)) != nil else { continue }
            }
            names[asset] = name
        }
        return names
    }

    func widgetThumbnail(_ asset: String, edge: Int) -> UIImage? {
        let key = "today:\(edge):\(asset)" as NSString
        let cache = CardArtworkCache.shared.images
        if let cached = cache.object(forKey: key) { return cached }
        guard !Task.isCancelled, let source = UIImage(named: asset),
              let image = source.preparingThumbnail(of: CGSize(width: edge, height: edge)) else { return nil }
        cache.setObject(image, forKey: key, cost: image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0)
        return image
    }
}

private struct TodayWidgetArt: View {
    let asset: String
    var edge = 240
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { Color.clear }
        }
        .task(id: asset) {
            let result = await CardArtworkLoader.shared.widgetThumbnail(asset, edge: edge)
            if !Task.isCancelled { image = result }
        }
        .accessibilityHidden(true)
    }
}

private extension OrthodoxCalendarDay {
    var widgetFeast: OrthodoxFeast? { majorFeast ?? feasts.first }
    var widgetCount: String {
        switch feasts.count {
        case 0: "Εορτολόγιο"
        case 1: "1 μνήμη"
        default: "\(feasts.count) μνήμες"
        }
    }
    var widgetPages: [(feast: OrthodoxFeast, title: String)] {
        guard let main = widgetFeast else { return [] }
        return ([main] + feasts.filter { $0.id != main.id }).flatMap { feast in
            WidgetCommemoration.pages(for: feast.title.interfaceGreek).map { (feast, $0) }
        }
    }
}

private struct UpcomingFeast: Identifiable {
    let day: OrthodoxCalendarDay
    var id: String { day.date }
    let date: Date
    let label: String
    let title: String

    @MainActor
    static func rows(in service: OrthodoxFeastCalendarService, after today: Date, limit: Int,
                     locale: Locale = Locale(identifier: "el_GR")) -> [Self] {
        let calendar = OrthodoxFeastCalendarService.calendar
        guard service.isLoaded, let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return [] }
        return service.upcomingFeasts(limit: limit, from: tomorrow).compactMap { day in
            guard let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)),
                  let feast = day.widgetFeast else { return nil }
            let label = calendar.isDate(date, inSameDayAs: tomorrow)
                ? locale.orthodox("Αύριο") : CalendarMonthLayout.label(date, format: "d MMM", calendar: calendar, locale: locale)
            return Self(day: day, date: date, label: label, title: feast.title.interfaceGreek)
        }
    }
}

/// The feast calendar uses the church calendar's civil day, including for
/// previews which cross midnight or the end of the year.
private struct TodayFeastWidget: View {
    @Environment(\.locale) private var locale
    let service: OrthodoxFeastCalendarService
    let saints: SaintsStore
    let now: Date
    let size: TodayWidgetSize
    @Environment(\.todayWidgetZoom) private var zoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected = 0
    private var calendar: Calendar { OrthodoxFeastCalendarService.calendar }
    private var compact: Bool { size == .small }
    private var large: Bool { size == .large }
    private var gold: Color { Color(red: 0.84, green: 0.57, blue: 0.21) }

    private func label(_ date: Date, _ format: String) -> String {
        CalendarMonthLayout.label(date, format: format, calendar: calendar, locale: locale)
    }

    var body: some View {
        GeometryReader { proxy in
            content(tight: proxy.size.width < (compact ? 154 : 322))
        }
    }

    private func content(tight: Bool) -> some View {
        let day = service.day(for: now)
        let pages = day?.widgetPages ?? []
        let index = min(selected, max(0, pages.count - 1))
        let page = pages.isEmpty ? nil : pages[index]
        let title = locale.orthodox(page?.title ?? "Εορτολόγιο")
        return VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) {
                NavigationLink {
                    destination(now)
                } label: {
                    VStack(alignment: .leading, spacing: compact ? 2 : 5) {
                        dateLabel(tight: tight)
                            .padding(.trailing, compact ? (tight ? 36 : 48) : pages.count > 1 ? 100 : 0)
                            .frame(height: compact ? (tight ? 38 : 55) : 38)
                        Text(title)
                            .font(.system(size: compact ? (tight ? 14 : 16) : large ? 22 : 18, weight: .semibold, design: .serif))
                            .lineLimit(compact || large ? 4 : 3)
                            .minimumScaleFactor(0.70)
                            .id(title).transition(.opacity)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                    .padding(.trailing, compact ? 0 : large ? (tight ? 75 : 102) : (tight ? 60 : 80))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .overlay(alignment: compact ? .topTrailing : .trailing) {
                        icon(for: page?.feast, tight: tight).id(page?.feast.id).transition(.opacity)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Εορτολόγιο, \(label(now, "EEEE d MMMM")), \(title)")
                .accessibilityValue(pages.count > 1 ? "\(index + 1) / \(pages.count)" : "")
                .accessibilityIdentifier("today.feast.open")
                .overlay(alignment: .topTrailing) {
                    if !compact, pages.count > 1 {
                        pager(index, count: pages.count)
                            .padding(.trailing, large ? (tight ? 75 : 102) : (tight ? 60 : 80))
                            .padding(.top, 2)
                    }
                }
                if compact, pages.count > 1 { pager(index, count: pages.count) }
            }
            .padding(.horizontal, compact ? (tight ? 8 : 12) : (tight ? 10 : 16))
            .padding(.top, compact ? 7 : 10)
            .padding(.bottom, compact ? 4 : 10)
            .contentShape(Rectangle())
            .gesture(PlannerHorizontalSwipe(allowLeft: pages.count > 1, allowRight: pages.count > 1) { x, ended, cancelled in
                guard ended, !cancelled, abs(x) >= 24 else { return }
                turn(x > 0 ? 1 : -1, count: pages.count)
            })
            if !compact, service.isLoaded { upcoming }
        }
        .onChange(of: day?.date) { _, _ in selected = 0 }
        .buttonStyle(.plain)
        .multilineTextAlignment(.leading)
        .foregroundStyle(Paper.ink)
        .background(LinearGradient(colors: [gold.opacity(0.22), gold.opacity(0.06), .clear],
                                   startPoint: .topTrailing, endPoint: .bottom))
        .background(Paper.card.opacity(0.97))
    }

    private func dateLabel(tight: Bool) -> some View {
        HStack(spacing: 6) {
            Text(label(now, "d"))
                .font(.system(size: tight ? 28 : compact ? 35 : 38, weight: .bold, design: .serif))
                .foregroundStyle(Gild.accentForeground)
                .fixedSize(horizontal: true, vertical: false)
            ViewThatFits(in: .horizontal) {
                if !compact { dayAndMonth(short: false).fixedSize(horizontal: true, vertical: false) }
                dayAndMonth(short: true)
            }
        }.lineLimit(1).minimumScaleFactor(0.75)
    }

    private func dayAndMonth(short: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label(now, short ? "EEE" : "EEEE").capitalized)
                .font(.system(size: compact ? 11 : 13, weight: .semibold))
            Text(label(now, short ? "MMM" : "MMMM").capitalized)
                .font(.system(size: compact ? 11 : 13)).foregroundStyle(Paper.inkSoft)
        }
    }

    private func turn(_ delta: Int, count: Int) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.24)) {
            selected = WidgetCommemoration.index(selected, by: delta, count: count)
        }
    }

    private func pager(_ index: Int, count: Int) -> some View {
        HStack(spacing: 1) {
            arrow(-1, count: count)
            Text("\(index + 1) / \(count)")
                .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(minWidth: 28, maxWidth: compact ? .infinity : nil)
                .contentTransition(.numericText())
                .accessibilityHidden(true)
            arrow(1, count: count)
        }
        .foregroundStyle(Gild.accentForeground)
    }

    private func arrow(_ delta: Int, count: Int) -> some View {
        Button { turn(delta, count: count) } label: {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .frame(width: 25, height: 25)
                .background(Gild.accentForeground.opacity(0.08), in: Circle())
                .frame(width: 34, height: 34).contentShape(Rectangle())
        }
        .accessibilityLabel(delta < 0 ? "Προηγούμενη μνήμη" : "Επόμενη μνήμη")
        .accessibilityIdentifier(delta < 0 ? "today.feast.back" : "today.feast.next")
    }

    private func icon(for feast: OrthodoxFeast?, tight: Bool) -> some View {
        let asset = feast?.saintId.flatMap { saints.saint(byId: $0)?.icon }
        let width: CGFloat = compact ? (tight ? 26 : 42) : large ? (tight ? 60 : 82) : (tight ? 44 : 62)
        let arch = UnevenRoundedRectangle(topLeadingRadius: width / 2, bottomLeadingRadius: 5,
                                          bottomTrailingRadius: 5, topTrailingRadius: width / 2,
                                          style: .circular)
        return ZStack {
            arch.fill(gold.opacity(0.24))
            LogosOrthodoxCross()
                .stroke(Gild.accentForeground, style: StrokeStyle(lineWidth: compact ? 2 : 3, lineCap: .round))
                .frame(width: width * 0.48, height: width * 0.64)
            if let asset, !asset.isEmpty {
                TodayWidgetArt(asset: asset, edge: 340).id(asset)
            }
        }
        .frame(width: width, height: width * 1.30)
        .clipShape(arch)
        .overlay(arch.strokeBorder(gold, lineWidth: 1))
        .padding(3)
        .overlay(arch.strokeBorder(gold.opacity(0.55), lineWidth: 0.8))
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private var upcoming: some View {
        let days = UpcomingFeast.rows(in: service, after: now, limit: large ? 3 : 1, locale: locale)
        return VStack(alignment: .leading, spacing: 0) {
            if large {
                Text("Τις επόμενες ημέρες").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Gild.accentForeground).padding(.vertical, 6)
            }
            ForEach(days) { day in
                NavigationLink {
                    destination(day.date)
                } label: {
                    HStack(spacing: 9) {
                        Text(day.label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Gild.accentForeground)
                            .lineLimit(1).minimumScaleFactor(0.82)
                            .frame(width: 58, height: 26)
                            .background(Gild.accentForeground.opacity(0.075), in: Capsule())
                        Text(locale.orthodox(day.title))
                            .font(.system(size: large ? 14 : 12, weight: .medium))
                            .lineLimit(2).minimumScaleFactor(0.86)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption2.bold()).foregroundStyle(Paper.inkSoft)
                    }
                    .frame(height: large ? 49 : 42)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("today.feast.\(day.id)")
            }
        }
        .padding(.horizontal, 14).padding(.bottom, large ? 8 : 5)
        .background(Paper.card.opacity(0.78))
    }

    private func destination(_ date: Date) -> some View {
        OrthodoxFeastCalendarView(service: service, initialDate: date)
            .cardZoom(from: "feastCalendar", in: zoom)
    }
}

/// Roll each shaped glyph through the same baseline, with a slight stagger.
/// The source stays a single Greek Text for line breaking and VoiceOver.
private struct FastingWordChange: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.textRenderer(Letters(phase: phase.value))
    }

    private struct Letters: TextRenderer {
        var phase: Double
        var animatableData: Double {
            get { phase }
            set { phase = newValue }
        }

        func draw(layout: Text.Layout, in context: inout GraphicsContext) {
            for line in layout {
                for run in line {
                    if phase == 0 {
                        context.draw(run)
                        continue
                    }
                    for (index, glyph) in run.enumerated() {
                        let step = Double(index % 4) * 0.035
                        let distance = min(1, abs(phase) / (0.56 + step))
                        var letter = context
                        letter.opacity = 1 - distance
                        letter.translateBy(x: 0, y: (phase < 0 ? 1 : -1) * distance * 9)
                        letter.draw(glyph)
                    }
                }
            }
        }
    }
}

private struct FastingDashboardCard: View {
    @Environment(\.todayGuidance) private var tour
    @Environment(\.locale) private var locale
    let size: TodayWidgetSize
    let now: Date
    let widgetZoom: Namespace.ID?
    @State private var fastingSelectedDate: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceWidgetMotion

    private func select(_ date: Date) {
        withAnimation(reduceWidgetMotion ? nil : .smooth(duration: 0.42)) { fastingSelectedDate = date }
        tour?.pickDate?()
    }

    var body: some View {
        let calendar = Calendar.current
        let selectedDate = fastingSelectedDate ?? now
        let level = FastingCalendar.shared.level(onLocalDate: selectedDate)
        let isToday = calendar.isDate(selectedDate, inSameDayAs: now)
        let artWidth: CGFloat = size == .small ? 34 : size == .wide ? 54 : 66

        return VStack(alignment: .leading, spacing: 0) {
            NavigationLink {
                FastingCalendarView(date: selectedDate)
                    .cardZoom(from: "fasting", in: widgetZoom)
            } label: {
                VStack(alignment: .leading, spacing: size == .wide ? 3 : 5) {
                    Text(isToday ? locale.orthodox("ΝΗΣΤΕΙΑ") : fastingDayLabel(selectedDate, locale: locale))
                        .font(.system(size: 11, weight: .bold))
                        .tracking(isToday ? 1.1 : 0.2)
                        .foregroundStyle(level.widgetTint.mix(with: Paper.ink, by: 0.52))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.trailing, size == .small ? artWidth + 3 : 0)
                        .frame(height: size == .small ? 22 : 17)
                        .id(calendar.startOfDay(for: selectedDate))
                        .transition(reduceWidgetMotion ? .identity : .opacity.combined(with: .offset(y: 3)))
                    Text(locale.orthodox(level.widgetTitle))
                        .font(.system(size: size == .large ? 24 : size == .wide ? 21 : 18, weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.ink).lineLimit(size == .small ? 2 : 1)
                        .minimumScaleFactor(0.8)
                        .id(level)
                        .transition(FastingWordChange())
                    Text(locale.orthodox(level.cardGuidance))
                        .font(.system(size: size == .large ? 13 : size == .small ? 11 : 12))
                        .foregroundStyle(Paper.inkSoft)
                        .lineLimit(size == .small ? 4 : 2, reservesSpace: size != .small)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                        .id(level)
                        .transition(.opacity)
                }
                .padding(.trailing, size == .small ? 0 : artWidth + 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .topTrailing) {
                    DashboardFastingFood(symbol: level.cardIcon, tint: level.widgetTint, width: artWidth)
                        .offset(y: size == .small ? -4 : 0)
                        .id(level).transition(.opacity)
                }
                .padding(.horizontal, size == .small ? 15 : 18)
                .padding(.top, size == .wide ? 12 : 16)
                .padding(.bottom, size == .wide ? 4 : 10)
                .frame(maxWidth: .infinity, maxHeight: size == .small ? .infinity : nil, alignment: .topLeading)
                .contentShape(Rectangle())
            }.buttonStyle(.plain)

            if size == .large {
                fastingMonthGrid(selectedDate: selectedDate)
                    .padding(.horizontal, 14).padding(.top, 3).padding(.bottom, 12)
            } else if size == .wide {
                HStack(spacing: 2) {
                    ForEach(0..<7, id: \.self) { offset in
                        let date = calendar.date(byAdding: .day, value: offset, to: now) ?? now
                        fastingDayPill(date: date, selectedDate: selectedDate)
                            .accessibilityIdentifier("fasting.day.\(offset)")
                            .guideFocus(tour?.pickDate != nil && offset == 1, radius: 12)
                            .guideCue(tour?.pickDate != nil && offset == 1 ? "Πάτησε την αυριανή ημέρα για να δεις τη νηστεία." : nil)
                    }
                }
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            DashboardFastingWash(tint: level.widgetTint)
                .id(level).transition(.opacity)
                .allowsHitTesting(false)
        }
        .background(Paper.card.opacity(0.95))
        .animation(reduceWidgetMotion ? nil : .smooth(duration: 0.42), value: selectedDate)
        .onChange(of: calendar.startOfDay(for: now)) { _, _ in fastingSelectedDate = nil }
    }

    private func fastingMonthGrid(selectedDate: Date) -> some View {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .month, for: selectedDate)?.start ?? selectedDate
        let days = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        let leading = (calendar.component(.weekday, from: start) + 5) % 7
        let cells = ((leading + days + 6) / 7) * 7
        return VStack(spacing: 5) {
            HStack {
                Button { shiftFastingMonth(-1, from: start) } label: {
                    Image(systemName: "chevron.left").frame(width: 30, height: 26)
                }.accessibilityLabel("Προηγούμενος μήνας")
                Spacer(minLength: 0)
                Text(start.formatted(.dateTime.month(.wide).year().locale(locale)))
                    .font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
                Button { shiftFastingMonth(1, from: start) } label: {
                    Image(systemName: "chevron.right").frame(width: 30, height: 26)
                }.accessibilityLabel("Επόμενος μήνας")
            }.buttonStyle(.plain).foregroundStyle(Gild.accentForeground)
            HStack(spacing: 4) {
                ForEach(Array(locale.mondayFirstWeekdays.enumerated()), id: \.offset) { _, day in
                    Text(day).font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Paper.inkMute).frame(maxWidth: .infinity)
                }
            }
            GeometryReader { geometry in
                let gap: CGFloat = cells == 42 ? 2 : 4
                let height = max(14, (geometry.size.height - CGFloat(cells / 7 - 1) * gap) / CGFloat(cells / 7))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: gap) {
                    ForEach(0..<cells, id: \.self) { cell in
                        if cell >= leading, cell < leading + days {
                            let date = calendar.date(byAdding: .day, value: cell - leading, to: start) ?? start
                            let level = FastingCalendar.shared.level(onLocalDate: date)
                            let selected = calendar.isDate(date, inSameDayAs: selectedDate)
                            Button { select(date) } label: {
                                DashboardFastingDay(date: date, selected: selected, weekday: false,
                                                    height: height, tint: level.widgetTint)
                            }.buttonStyle(.plain)
                                .accessibilityLabel("\(fastingDayLabel(date, locale: locale)), \(locale.orthodox(level.widgetTitle))")
                                .accessibilityAddTraits(selected ? .isSelected : [])
                        } else {
                            Color.clear.frame(height: height)
                        }
                    }
                }
            }
        }
    }

    private func shiftFastingMonth(_ offset: Int, from date: Date) {
        if let next = Calendar.current.date(byAdding: .month, value: offset, to: date) {
            select(next)
        }
    }

    private func fastingDayPill(date: Date, selectedDate: Date) -> some View {
        let level = FastingCalendar.shared.level(onLocalDate: date)
        let isSelected = Calendar.current.isDate(date, inSameDayAs: selectedDate)
        return Button {
            select(date)
        } label: {
            DashboardFastingDay(date: date, selected: isSelected, weekday: true,
                                height: 43, tint: level.widgetTint)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(fastingDayLabel(date, locale: locale)), \(locale.orthodox(level.widgetTitle))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

}

private func fastingDayLabel(_ date: Date, locale: Locale = Locale(identifier: "el_GR")) -> String {
    let f = DateFormatter()
    f.locale = locale
    f.dateFormat = "EEE d"
    return f.string(from: date)
}

private func weekdayLetter(_ date: Date, locale: Locale = Locale(identifier: "el_GR")) -> String {
    date.formatted(.dateTime.weekday(.narrow).locale(locale))
}

private struct TodayWidgetAtmosphere: View {
    var asset: String? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Paper.card.opacity(0.86)
                if let asset {
                    TodayWidgetArt(asset: asset, edge: 32).id(asset)
                        .frame(width: proxy.size.width + 48, height: proxy.size.height + 48)
                        .blur(radius: 22).saturation(0.64)
                        .opacity(scheme == .dark ? 0.21 : 0.18)
                        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                }
            }.frame(width: proxy.size.width, height: proxy.size.height).clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct SaintSayingsTodayWidget: View {
    @Environment(\.locale) private var locale
    @Environment(\.todayWidgetZoom) private var widgetZoom
    let size: TodayWidgetSize
    let day: Date
    @State private var page = 0
    @State private var showsReader = false
    @State private var artwork: UIImage?
    @AppStorage(SaintSayingFavorites.storageKey) private var favoriteData = Data()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let catalog = SaintSayingsCatalog.bundled
    private var favorites: Binding<Set<String>> {
        Binding(get: { SaintSayingFavorites.decode(favoriteData) },
                set: { favoriteData = SaintSayingFavorites.encode($0) })
    }

    var body: some View {
        let sayings = catalog?.dailySayings(on: day, limit: 3) ?? []
        let index = min(page, max(0, sayings.count - 1))
        let current = sayings.isEmpty ? nil : sayings[index]
        let photo = current.flatMap { catalog?.photo(for: $0) }
        let saint = current.flatMap { catalog?.saint(for: $0).shortName }
        let large = size == .large
        return VStack(alignment: .leading, spacing: 4) {
            Button { showsReader = true } label: {
                DashboardSayingContent(image: artwork, quote: current?.text ?? locale.orthodox("Λόγια που μένουν"),
                    saint: saint ?? "", category: current.flatMap { catalog?.category(for: $0).title },
                    small: size == .small, large: large)
            }
            .buttonStyle(.plain).disabled(current == nil)
            HStack {
                Text("\(sayings.isEmpty ? 0 : index + 1) / \(sayings.count)")
                    .font(.caption2.monospacedDigit()).foregroundStyle(large ? Color.white : Paper.inkSoft)
                Spacer()
                Button {
                    guard sayings.count > 1 else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { page = (index + 1) % sayings.count }
                } label: {
                    Image(systemName: "arrow.right").font(.caption.weight(.semibold))
                        .foregroundStyle(large ? Color.black : Color.white)
                        .frame(width: large ? 30 : 32, height: large ? 30 : 24)
                        .background(large ? Color.white : Paper.gold, in: Capsule())
                }.buttonStyle(.plain).accessibilityLabel("Επόμενος λόγος").disabled(sayings.count < 2)
            }
        }
        .padding(size == .small ? 13 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { DashboardSayingBackground(image: artwork, large: large) }
        .task(id: "\(photo?.asset ?? "")-\(large)") {
            guard let asset = photo?.asset else { artwork = nil; return }
            let loaded = await CardArtworkLoader.shared.widgetThumbnail(asset, edge: large ? 840 : 144)
            guard !Task.isCancelled else { return }
            artwork = loaded
        }
        .onChange(of: day) { _, _ in page = 0 }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Paper.hairline, lineWidth: 0.75).allowsHitTesting(false))
        .gesture(PlannerHorizontalSwipe(allowLeft: sayings.count > 1, allowRight: sayings.count > 1) { x, ended, cancelled in
            guard ended, !cancelled, abs(x) >= 24, sayings.count > 1 else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                page = (index + (x < 0 ? 1 : sayings.count - 1)) % sayings.count
            }
        })
        .fullScreenCover(isPresented: $showsReader) {
            if let catalog, let current {
                SaintSayingReader(catalog: catalog, sayings: sayings, initialID: current.id, favoriteIDs: favorites)
                    .presentationBackground(.clear)
                    .cardZoom(from: "saintSayings", in: widgetZoom)
            }
        }
    }
}

private struct DidachesTodayWidget: View {
    @Environment(\.locale) private var locale
    @Environment(\.todayWidgetZoom) private var widgetZoom
    @ObservedObject private var player = HomilyPlayer.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let size: TodayWidgetSize
    let clip: Homily?
    @State private var lastListened: Homily?
    @State private var page = 0
    @State private var scrubTime: Double?

    private var canSwitch: Bool {
        guard let clip, let lastListened else { return false }
        return clip.id != lastListened.id
    }

    private var selection: Homily? {
        page == 1 ? lastListened ?? clip : clip ?? lastListened
    }

    private func canResume(_ item: Homily) -> Bool {
        guard !item.isVideo else { return false }
        return item.isAudioAvailable || HomilyDownloads.shared.isSaved(item)
    }

    private var source: String {
        if selection?.id == player.current?.id, player.current != nil {
            return locale.orthodox(player.isPlaying ? "Τώρα παίζει" : "Σε παύση")
        }
        return locale.orthodox(selection?.id == clip?.id ? "Ομιλία ημέρας" : "Συνέχεια ακρόασης")
    }

    var body: some View {
        Group {
            if let homily = selection {
                content(homily)
            } else {
                libraryLink
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, size == .large ? 17 : 12)
        .padding(.vertical, size == .large ? 15 : size == .wide ? 8 : 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            TodayWidgetAtmosphere(asset: selection.map { AthosAudioCoverLibrary.assetName(for: $0.subject) })
        }
        .onChange(of: player.current?.id, initial: true) { _, _ in
            // A queue advance or playback started elsewhere takes priority.
            let recent = player.current ?? LastListened.load()?.homily
            if let recent, canResume(recent) {
                lastListened = recent
                page = recent.id == clip?.id ? 0 : 1
            } else {
                lastListened = nil
                page = 0
            }
        }
        .onChange(of: clip?.id) { _, id in
            if id == lastListened?.id { page = 0 }
        }
        .onChange(of: selection?.id) { scrubTime = nil }
    }

    private func content(_ homily: Homily) -> some View {
        let current = player.current?.id == homily.id
        let duration = current && player.duration > 0 ? player.duration : Double(homily.durationSeconds ?? 0)
        let elapsed = current ? player.currentTime : PlaybackProgress.seconds(for: homily.id)
        let large = size == .large
        return VStack(spacing: large ? 9 : size == .wide ? 6 : 4) {
            if large {
                HStack {
                    Label("Athos Audio", systemImage: "waveform")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Gild.accentForeground)
                    Spacer()
                    libraryLink
                }
            }
            if size == .small {
                HStack(spacing: 2) {
                    openButton(homily) { cover(homily, side: 45) }
                    Spacer(minLength: 0)
                    if canSwitch { switchButton }
                    playButton(homily, current: current)
                }
                openButton(homily) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(homily.title).font(.system(size: 14, weight: .semibold))
                            .lineLimit(2).minimumScaleFactor(0.84).layoutPriority(1)
                        Text(source).font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Paper.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .gesture(audioSwipe)
                Spacer(minLength: 0)
            } else {
                HStack(spacing: 9) {
                    openButton(homily) {
                        HStack(spacing: large ? 14 : 10) {
                            cover(homily, side: large ? 90 : 52)
                            VStack(alignment: .leading, spacing: large ? 5 : 2) {
                                Text(source).font(.caption2.weight(.semibold))
                                    .foregroundStyle(Gild.accentForeground).lineLimit(1)
                                Text(homily.title)
                                    .font(.system(size: large ? 19 : 15, weight: .semibold))
                                    .lineLimit(large ? 3 : 1).minimumScaleFactor(0.85)
                                Text(homily.speakerNames.first ?? homily.subject)
                                    .font(.system(size: large ? 13 : 11))
                                    .foregroundStyle(Paper.inkSoft).lineLimit(large ? 2 : 1)
                                    .minimumScaleFactor(0.86)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    if canSwitch && (!large || (current && player.hasNext)) { switchButton }
                }
                .gesture(audioSwipe)
            }

            timeline(homily, elapsed: elapsed, duration: duration, current: current)
            if size != .small {
                HStack(spacing: 2) {
                    if large { speedMenu.disabled(!current) }
                    skipButton(backward: true, homily: homily, enabled: current && elapsed > 0)
                    playButton(homily, current: current)
                    skipButton(backward: false, homily: homily, enabled: current && (duration <= 0 || elapsed < duration))
                    if large { sleepMenu.disabled(!current) }
                }
                .frame(maxWidth: large ? .infinity : 210)
            }
            if large {
                Spacer(minLength: 0)
                Divider()
                footer(homily, current: current)
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.23), value: homily.id)
    }

    private var libraryLink: some View {
        NavigationLink {
            DidachesLibraryView().cardZoom(from: "didaches", in: widgetZoom)
        } label: {
            Label("Όλες οι ομιλίες", systemImage: "square.stack")
                .font(.caption.weight(.semibold)).foregroundStyle(Gild.accentForeground)
                .padding(.horizontal, 9).frame(minHeight: 30)
                .background(Gild.accentForeground.opacity(0.07), in: Capsule())
        }
    }

    private func cover(_ homily: Homily, side: CGFloat) -> some View {
        let asset = AthosAudioCoverLibrary.assetName(for: homily.subject)
        return ZStack {
            Paper.ink.opacity(0.07)
            Image(systemName: "waveform").foregroundStyle(Gild.accentForeground)
            // Athos Audio covers have the illustration on the right and space for a title on the left.
            TodayWidgetArt(asset: asset, edge: size == .large ? 400 : 200).id(asset)
                .frame(width: side, height: side, alignment: .trailing)
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: size == .large ? 16 : 10, style: .continuous))
        .accessibilityHidden(true)
    }

    private func openButton<Label: View>(_ homily: Homily, @ViewBuilder label: () -> Label) -> some View {
        Button {
            if player.current?.id == homily.id {
                // Opening the now-playing view must preserve pause, history and queue.
                player.fullScreenHomily = homily
            } else {
                let context = source
                player.present(homily, context: context)
            }
        } label: {
            label().multilineTextAlignment(.leading).contentShape(Rectangle())
        }
        .accessibilityLabel("Άνοιγμα ομιλίας, \(homily.title)")
        .accessibilityIdentifier("today.audio.open")
    }

    private var switchButton: some View {
        Button { page = 1 - page } label: {
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Gild.accentForeground)
                .frame(width: 30, height: 36).contentShape(Rectangle())
        }
        .accessibilityLabel(page == 0 ? "Συνέχεια ακρόασης" : "Ομιλία ημέρας")
        .accessibilityIdentifier("today.audio.switch")
    }

    // Keep the scrubber out of the horizontal gesture area. At either end
    // of the two recordings, swipes continue to the other Today page.
    private var audioSwipe: PlannerHorizontalSwipe {
        PlannerHorizontalSwipe(allowLeft: page == 0 && lastListened != nil && canSwitch,
                               allowRight: page == 1 && canSwitch) { x, ended, cancelled in
            guard ended, !cancelled, abs(x) > 36, canSwitch else { return }
            page = x < 0 ? 1 : 0
        }
    }

    private func timeline(_ homily: Homily, elapsed: Double, duration: Double, current: Bool) -> some View {
        let total = duration.isFinite && duration > 0 ? duration : 0
        let position = max(0, scrubTime ?? elapsed)
        let shown = total > 0 ? min(position, total) : position
        let fraction = total > 0 ? shown / total : 0
        let remaining = total.rounded(.down) - shown.rounded(.down)
        return VStack(spacing: size == .large ? 3 : 4) {
            if size == .large, current, total > 0 {
                Slider(value: Binding(get: { shown }, set: { scrubTime = $0 }), in: 0...total) { editing in
                    guard !editing else { return }
                    if let scrubTime, player.current?.id == homily.id {
                        player.seek(to: scrubTime)
                    }
                    scrubTime = nil
                }
                .tint(Paper.gold).frame(height: 28)
                .accessibilityLabel("Θέση αναπαραγωγής")
                .accessibilityValue(timeLabel(shown))
                .accessibilityIdentifier("today.audio.scrub")
            } else {
                ProgressBar(fraction: fraction, tint: Gild.accentForeground)
                    .frame(height: size == .large ? 6 : 4)
                    .frame(height: size == .large ? 28 : 4)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 4) {
                Text(timeLabel(shown))
                    .accessibilityLabel("Ακούστηκαν \(timeLabel(shown))")
                    .accessibilityIdentifier("today.audio.elapsed")
                Spacer(minLength: 0)
                if total > 0 {
                    Text("−\(timeLabel(remaining))")
                        .accessibilityLabel("Απομένουν \(timeLabel(remaining))")
                        .accessibilityIdentifier("today.audio.remaining")
                }
            }
            .font(.system(size: size == .large ? 12 : 10, weight: .medium, design: .rounded))
            .monospacedDigit().lineLimit(1).foregroundStyle(Paper.inkSoft)
        }
    }

    private func playButton(_ homily: Homily, current: Bool) -> some View {
        let diameter: CGFloat = size == .large ? 52 : 38
        return Button {
            if player.current?.id == homily.id {
                player.toggle()
            } else {
                // Keep the listener's queue when switching to the daily recording.
                player.removeFromQueue(homily)
                player.open(homily, context: source)
            }
        } label: {
            Image(systemName: current ? player.playbackSymbol : "play.fill")
                .font(.system(size: size == .large ? 22 : 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: diameter, height: diameter)
                .background(Paper.gold, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(current ? player.playbackLabel : "Αναπαραγωγή")
        .accessibilityIdentifier("today.audio.play")
    }

    private func skipButton(backward: Bool, homily: Homily, enabled: Bool) -> some View {
        Button {
            guard player.current?.id == homily.id else { return }
            if backward { player.skipBackward() } else { player.skipForward() }
        } label: {
            Image(systemName: backward ? "gobackward.15" : "goforward.30")
                .font(.system(size: size == .large ? 24 : 20, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .disabled(!enabled)
        .accessibilityLabel(backward ? "Πίσω 15 δευτερόλεπτα" : "Μπροστά 30 δευτερόλεπτα")
        .accessibilityIdentifier(backward ? "today.audio.back" : "today.audio.forward")
    }

    private var speedMenu: some View {
        Menu {
            ForEach([Float(0.75), 1, 1.25, 1.5, 1.75, 2], id: \.self) { rate in
                Button { player.setRate(rate) } label: {
                    Text(String(format: "%g×", rate))
                    if player.rate == rate { Image(systemName: "checkmark") }
                }
            }
        } label: {
            Text(String(format: "%g×", player.rate))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 44)
        }.accessibilityLabel("Ταχύτητα αναπαραγωγής")
    }

    private var sleepMenu: some View {
        Menu {
            Button("Απενεργοποίηση") { player.setSleep(.off) }
            ForEach([5, 10, 15, 30, 60], id: \.self) { minutes in
                Button("\(minutes) λεπτά") { player.setSleep(.minutes(minutes)) }
            }
            Button("Στο τέλος της ομιλίας") { player.setSleep(.endOfTrack) }
        } label: {
            Image(systemName: player.sleepMode == .off ? "moon.zzz" : "moon.zzz.fill")
                .font(.system(size: 18))
                .frame(maxWidth: .infinity, minHeight: 44)
        }.accessibilityLabel("Χρονοδιακόπτης ύπνου")
    }

    @ViewBuilder private func footer(_ homily: Homily, current: Bool) -> some View {
        let next = current ? player.queue.first : nil
        let alternate = canSwitch ? (page == 0 ? lastListened : clip) : nil
        if let item = next ?? alternate {
            Button {
                if let next {
                    guard player.current?.id == homily.id, player.queue.first?.id == next.id else { return }
                    player.nextTrack()
                } else {
                    page = 1 - page
                }
            } label: {
                HStack(spacing: 10) {
                    cover(item, side: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(locale.orthodox(next != nil ? "Επόμενη ομιλία" : page == 0 ? "Συνέχεια ακρόασης" : "Ομιλία ημέρας"))
                            .font(.caption.weight(.medium)).foregroundStyle(Paper.inkSoft)
                        Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: next == nil ? "chevron.right" : "forward.end.fill")
                }.contentShape(Rectangle())
            }
        } else {
            Label(homily.subject, systemImage: "square.stack")
                .font(.subheadline.weight(.medium)).foregroundStyle(Paper.inkSoft)
                .lineLimit(2).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        }
    }
}

private struct DailyStoriesTodayWidget: View {
    @Environment(\.locale) private var locale
    @Environment(\.todayWidgetZoom) private var widgetZoom
    let size: TodayWidgetSize
    @ObservedObject private var store = ShortStoriesStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var openReader = false
    private var stories: [PatericStory] { store.daily(count: 3) }
    private var selectedIndex: Int { min(page, max(0, stories.count - 1)) }
    private var story: PatericStory? { stories.isEmpty ? nil : stories[selectedIndex] }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Γεροντικό", systemImage: "text.quote")
                    .font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text("\(stories.isEmpty ? 0 : selectedIndex + 1)/\(stories.count)")
                    .font(.caption2.monospacedDigit())
                if size == .large {
                    Button { openReader = true } label: {
                        Image(systemName: "arrow.up.right").frame(width: 28, height: 28)
                    }.buttonStyle(.plain).disabled(stories.isEmpty)
                        .accessibilityLabel("Άνοιγμα ιστορίας")
                }
            }.foregroundStyle(LogosReadingPalette.stories)

            Group {
                if size == .large {
                    ScrollView { storyContent }
                        .id(selectedIndex)
                } else {
                    Button { openReader = true } label: {
                        storyContent.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .contentShape(Rectangle())
                    }
                        .buttonStyle(.plain).disabled(stories.isEmpty)
                        .accessibilityHint("Ανοίγει ολόκληρη την επιλεγμένη ιστορία")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack(spacing: 4) {
                ForEach(stories.indices, id: \.self) { index in
                    Button { select(index) } label: {
                        Capsule().fill(index == selectedIndex ? LogosReadingPalette.stories : Paper.ink.opacity(0.15))
                            .frame(width: index == selectedIndex ? 16 : 5, height: 5)
                            .frame(minWidth: 24, minHeight: 30)
                    }.buttonStyle(.plain)
                        .accessibilityLabel("Ιστορία \(index + 1) από \(stories.count)")
                        .accessibilityAddTraits(index == selectedIndex ? .isSelected : [])
                }
                Spacer(minLength: 0)
                Button { select((selectedIndex + 1) % max(1, stories.count)) } label: {
                    Image(systemName: "arrow.right").font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 25)
                        .background(Paper.gold, in: Capsule())
                        .frame(height: 30)
                }.buttonStyle(.plain)
                    .accessibilityLabel("Επόμενη ιστορία").disabled(stories.count < 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LogosReadingPalette.stories.opacity(0.06))
        .background(Paper.card)
        .gesture(PlannerHorizontalSwipe(allowLeft: selectedIndex + 1 < stories.count, allowRight: selectedIndex > 0) { x, ended, cancelled in
            guard ended, !cancelled, abs(x) >= 24 else { return }
            select(selectedIndex + (x < 0 ? 1 : -1))
        })
        .fullScreenCover(isPresented: $openReader) {
            StoryReaderView(stories: stories, startIndex: selectedIndex) { openReader = false }
                .cardZoom(from: "dailyStories", in: widgetZoom)
        }
    }

    private var storyContent: some View {
    VStack(alignment: .leading, spacing: 8) {
        Text((story?.theme ?? story?.father ?? locale.orthodox("Ιστορίες ημέρας")).interfaceGreek)
            .font(.system(size: size == .large ? 24 : size == .small ? 15 : 17, weight: .semibold, design: .serif))
            .foregroundStyle(Paper.ink).lineLimit(size == .large ? nil : size == .wide ? 1 : 3)
            .minimumScaleFactor(0.9).layoutPriority(1)
        if size == .small, let father = story?.father, father != story?.theme, story?.theme != nil {
            Text(father.interfaceGreek).font(.caption2).foregroundStyle(Paper.inkSoft).lineLimit(2)
        }
        if size != .small {
            Text(story?.text ?? locale.orthodox("Φόρτωση ιστοριών…"))
                .font(.system(size: size == .large ? 17 : 13, design: .serif))
                .foregroundStyle(Paper.inkSoft)
                .lineSpacing(size == .large ? 5 : 2)
                .lineLimit(size == .large ? nil : 2)
        }
        if size == .large, let source = story?.reference {
            Text(source).font(.caption).foregroundStyle(Paper.inkMute).lineLimit(2)
        }
        if size == .large, let meaning = story?.meaning, !meaning.isEmpty {
            Divider()
            Text("ΓΙΑ ΣΚΕΨΗ").font(.system(size: 9, weight: .bold)).tracking(1)
                .foregroundStyle(LogosReadingPalette.stories)
            Text(meaning).font(.system(size: 13, design: .serif))
                .foregroundStyle(Paper.inkSoft)
        }
    }
    }

    private func select(_ index: Int) {
        guard stories.indices.contains(index) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { page = index }
    }
}


/// A small, local drawing for the planner. The sun travels up as the day's
/// list is completed. The landscape has no timers or scroll-driven state.
struct PlannerHorizon: View, Animatable {
    @Environment(\.colorScheme) private var scheme
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let night = scheme == .dark
        Canvas { context, size in
            let scale = min(size.height / 144, size.width / 338)
            context.translateBy(x: size.width - scale * 220, y: size.height - scale * 144)
            context.scaleBy(x: scale, y: scale)
            draw(in: &context, night: night)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(in c: inout GraphicsContext, night: Bool) {
        func pigment(_ day: UInt32, _ evening: UInt32) -> Color {
            let rgb = night ? evening : day
            return Color(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
                         blue: Double(rgb & 255) / 255)
        }
        func polygon(_ points: [(CGFloat, CGFloat)], _ color: Color) {
            var path = Path()
            path.move(to: CGPoint(x: points[0].0, y: points[0].1))
            for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.0, y: point.1)) }
            path.closeSubpath()
            c.fill(path, with: .color(color))
        }
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
            c.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
            c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
        }
        let warm = pigment(0xF5B04B, 0xF7DEAB)
        let sunY: CGFloat = 65 - 29 * progress
        let center = CGPoint(x: 98, y: sunY)
        c.fill(Path(ellipseIn: CGRect(x: 16, y: sunY-82, width: 164, height: 164)),
               with: .radialGradient(Gradient(colors: [warm.opacity(night ? 0.18 : 0.48), .clear]),
                                      center: center, startRadius: 12, endRadius: 82))
        for radius: CGFloat in [24, 30, 37] {
            let circle = Path(ellipseIn: CGRect(x: 98-radius, y: sunY-radius, width: 2*radius, height: 2*radius))
            c.stroke(circle, with: .color(warm.opacity(night ? 0.16 : 0.4)), lineWidth: 0.55)
        }
        oval(80, sunY-18, 36, 36, pigment(0xFFF6CC, 0xFFE7BB))
        if night {
            for (x, y) in [(53, 32), (122, 14), (168, 28), (149, 42), (198, 17), (36, 57)] {
                oval(CGFloat(x), CGFloat(y), 1.5, 1.5, warm)
            }
        } else {
            for (x, y) in [(131, 27), (142, 22), (149, 31)] {
                var wing = Path()
                let p = CGPoint(x: CGFloat(x), y: CGFloat(y))
                wing.move(to: CGPoint(x: p.x-4, y: p.y-2))
                wing.addQuadCurve(to: p, control: CGPoint(x: p.x-1, y: p.y-2))
                wing.addQuadCurve(to: CGPoint(x: p.x+4, y: p.y-3), control: CGPoint(x: p.x+1, y: p.y-3))
                c.stroke(wing, with: .color(Color(red: 0.49, green: 0.28, blue: 0.25)), lineWidth: 0.9)
            }
        }

        // The far shore and the narrow band of reflected light.
        polygon([(0,99),(21,92),(39,91),(58,80),(67,83),(84,76),(91,77),(117,63),
                 (124,65),(133,60),(166,77),(196,51),(220,56),(220,144),(0,144)], pigment(0xF4D8B9, 0x4C506B))
        polygon([(0,101),(48,93),(61,89),(73,92),(88,86),(114,96),(138,84),
                 (166,72),(180,78),(220,61),(220,144),(0,144)], pigment(0xEAB89F, 0x393F5C))
        rect(0, 99, 220, 45, pigment(0xF5D5B0, 0x4F5267))
        for (i, length) in [24, 38, 19, 31, 16, 11, 21, 8].enumerated() {
            rect(98 - CGFloat(length) * 0.5 + (i.isMultiple(of: 2) ? 2 : -4),
                 100 + CGFloat(i) * 2.6, CGFloat(length), 1, pigment(0xFFF2D6, 0xB6A397))
        }
        let ridge = pigment(0xA55249, 0x2F273C)
        let earth = pigment(0x76333A, 0x201F32)
        let dark = pigment(0x481625, 0x111421)
        polygon([(35,144),(91,124),(108,123),(132,109),(158,103),(182,96),
                 (202,82),(220,80),(220,144)], pigment(0xCE8064, 0x343045))
        func cypress(_ x: CGFloat, _ y: CGFloat, _ height: CGFloat, _ color: Color) {
            let w = height * 0.10
            var p = Path()
            p.move(to: CGPoint(x: x, y: y-height))
            p.addCurve(to: CGPoint(x: x, y: y-3), control1: CGPoint(x: x-w, y: y-height*0.77),
                       control2: CGPoint(x: x-1.7*w, y: y-3))
            p.addCurve(to: CGPoint(x: x, y: y-height), control1: CGPoint(x: x+w*1.5, y: y-3),
                       control2: CGPoint(x: x+w, y: y-height*0.65))
            c.fill(p, with: .color(color))
            rect(x-0.7, y-7, 1.4, 8, color)
        }
        cypress(204, 94, 56, earth)
        cypress(213, 94, 42, ridge)
        cypress(142, 104, 42, ridge)
        cypress(133, 107, 30, earth)

        // Whitewashed chapel with a tiled dome and a recessed, arched doorway.
        let wall = pigment(0xFFF2CB, 0xDDC49F)
        let shade = pigment(0xE6AA7D, 0x8F7369)
        let opening = pigment(0x76333A, 0xFFE086)
        oval(160, 56, 21, 21, ridge)
        rect(161, 66, 19, 15, wall)
        rect(172, 66, 8, 15, shade)
        rect(159, 65, 23, 2, earth)
        rect(170, 45, 1.4, 12, earth)
        rect(167, 48, 7.4, 1.4, earth)
        rect(168.6, 51, 4.2, 1, earth)
        for x: CGFloat in [164,169,175] {
            oval(x, 69, 2.3, 5.5, opening)
        }
        rect(150, 85, 44, 19, shade)
        polygon([(150,85),(161,75),(173,85),(173,104),(150,104)],wall)
        polygon([(147,86),(161,73),(184,73),(198,86),(172,86),(161,77),(150,86)],ridge)
        polygon([(147,86),(161,73),(175,86),(171,86),(161,77),(150,86)],earth)
        oval(158, 90, 7, 10, opening)
        rect(158, 95, 7, 9, opening)
        oval(160, 82, 3, 3, ridge)
        for x: CGFloat in [177,185] {
            oval(x, 89, 3.6, 8, opening)
        }
        polygon([(76,144),(120,118),(137,110),(149,100),(178,99),(197,90),
                 (220,91),(220,144)], earth)
        cypress(196, 104, 41, dark)
        cypress(188, 110, 29, earth)
        cypress(126, 124, 34, earth)
        cypress(115, 132, 26, dark)
        polygon([(34,144),(101,132),(125,119),(145,118),(165,111),(189,113),
                 (211,101),(220,99),(220,144)], ridge)
        polygon([(81,144),(137,134),(157,125),(173,123),(187,115),
                 (199,116),(220,105),(220,144)],dark)
    }
}

/// A suggestion only opens content. The reader or player records the work when it happens.
private enum PlannerActivity: Hashable {
    case chapter(ChapterRoute)
    case library(LogosSection)
    case prayer(GoalSource, Set<String>)
    case audio
}

private struct PlannerActivityPage: View {
    let activity: PlannerActivity
    let prayers: PrayerStore
    @State private var audioSection = "Ανακάλυψε"

    var body: some View {
        switch activity {
        case .chapter(let route):
            ChapterReadingView(route: route)
        case .library(let section):
            LogosSectionDestination(section: section)
        case .prayer(let source, let ids):
            PlannerPrayerDestination(source: source, allowedIDs: ids, store: prayers)
        case .audio:
            if AthosConnection.shared.isOffline {
                AthosAudioDownloadsView()
            } else {
                AthosAudioView(browseSection: $audioSection)
                    .navigationTitle("Athos Audio")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
            }
        }
    }
}

/// Keep completed goal shortcuts legible without a solid red button on the mint glass.
struct PlannerShortcutStyle {
    let completed: Bool
    var tint: Color { completed ? LogosReadingPalette.saints : PlannerPaper.accentText }
    var foreground: Color { completed ? LogosReadingPalette.saints : Gild.onGold }
    var fill: Color { completed ? LogosReadingPalette.saints.opacity(0.13) : PlannerPaper.accent }
}

/// Keep player notifications here. The planner and its calendar don't need playback clock updates.
private struct PlannerAudioRow: View {
    @Environment(\.locale) private var locale
    let date: Date
    let completedIDs: Set<String>
    let style: PlannerShortcutStyle
    let library: () -> Void
    private let player = HomilyPlayer.shared
    @State private var suggestions: [PlannerAudioSuggestion] = []
    @State private var page = 0
    @State private var playingID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var ink: Color { Paper.ink }
    private var secondary: Color { Paper.inkSoft }
    private var tint: Color { style.tint }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if suggestions.count > 1 {
                // Both directions cycle between two choices. Reserve just the
                // recording area so the goal header can still swipe to delete.
                ZStack {
                    ForEach(Array(suggestions.enumerated()), id: \.element.homily.id) { index, suggestion in
                        recording(suggestion)
                            .opacity(index == page ? 1 : 0)
                            .offset(x: reduceMotion || page == index ? 0 : (index < page ? -16 : 16))
                            .allowsHitTesting(index == page)
                            .accessibilityHidden(index != page)
                    }
                }
                .contentShape(Rectangle())
                .gesture(PlannerHorizontalSwipe(allowLeft: true, allowRight: true) { x, ended, cancelled in
                    guard ended, !cancelled, abs(x) > 30 else { return }
                    show(1 - page)
                })
            } else if let only = suggestions.first {
                recording(only)
            }

            HStack(spacing: 0) {
                Button(action: library) {
                    Label(locale.orthodox(AthosConnection.shared.isOffline ? "Λήψεις" : "Όλες οι ομιλίες"),
                          systemImage: "headphones")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("today.planner.audio.library")

                if suggestions.count > 1 {
                    Spacer(minLength: 4)
                    ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
                        Button { show(index) } label: {
                            Circle()
                                .fill(index == page ? tint : secondary.opacity(0.35))
                                .frame(width: 8, height: 8)
                                .padding(.horizontal, 5)
                                .frame(width: 44, height: 44, alignment: index == 0 ? .trailing : .leading)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel(caption(suggestion))
                        .accessibilityValue(suggestion.homily.title.interfaceGreek)
                        .accessibilityAddTraits(index == page ? .isSelected : [])
                        .accessibilityIdentifier("today.planner.audio.page.\(index)")
                    }
                }
            }
        }
        .plannerShortcutArea()
        .task {
            await HomilyStore.shared.loadLocalIfNeeded()
            refresh()
        }
        .onChange(of: date) { refresh() }
        .onChange(of: completedIDs) { refresh() }
        .onReceive(player.$current.dropFirst().receive(on: RunLoop.main)) { _ in refresh() }
        .onReceive(player.$playbackRequested.removeDuplicates().dropFirst().receive(on: RunLoop.main)) { _ in refresh() }
        .onReceive(player.$playbackFailed.removeDuplicates().dropFirst().receive(on: RunLoop.main)) { _ in refresh() }
        .onReceive(HomilyStore.shared.$audioIndex.dropFirst().receive(on: RunLoop.main)) { _ in refresh() }
        .onReceive(AthosConnection.shared.$isOffline.dropFirst().receive(on: RunLoop.main)) { _ in refresh() }
        .onReceive(HomilyDownloads.shared.$savedFiles.dropFirst().receive(on: RunLoop.main)) { _ in refresh() }
    }

    private func show(_ index: Int) {
        guard suggestions.indices.contains(index) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { page = index }
    }

    private func recording(_ suggestion: PlannerAudioSuggestion) -> some View {
        let episode = suggestion.homily
        let playing = playingID == episode.id
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                 : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Button {
                if player.current?.id == episode.id {
                    player.fullScreenHomily = episode
                } else {
                    suggestion.play()
                }
            } label: {
                AthosPodcastCover(title: episode.subject, showsTitle: false, fades: false)
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
            }
            .accessibilityLabel("Άνοιγμα ομιλίας, \(episode.title)")
            .accessibilityIdentifier("today.planner.audio.open")

            VStack(alignment: .leading, spacing: 4) {
                Text(caption(suggestion))
                    .font(.caption.weight(.medium)).foregroundStyle(tint)
                NavigationLink(value: AthosAudioPage.subject(episode.subject, episodeID: episode.id)) {
                    Text(episode.title.interfaceGreek)
                        .foregroundStyle(ink).font(.subheadline.weight(.semibold))
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .multilineTextAlignment(.leading)
                }
                .accessibilityHint("Άνοιγμα στο άλμπουμ")
                .accessibilityIdentifier("today.planner.audio.album")
                byline(episode).font(.caption).foregroundStyle(secondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                if player.current?.id == episode.id, player.playbackRequested {
                    player.pause()
                } else {
                    suggestion.play(present: false)
                }
            } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(style.foreground)
                    .frame(width: 44, height: 44)
                    .background(style.fill, in: Circle())
            }
            .accessibilityLabel(playing ? "Παύση" : "Αναπαραγωγή")
            .accessibilityIdentifier("today.planner.audio.play")
        }
    }

    private func refresh() {
        let next = PlannerAudioSuggestion.current(on: date, completedIDs: completedIDs)
        // A newly started suggestion becomes the first (now playing) page.
        // Keep its play/pause button in view when the order changes.
        if next.first?.homily.id != suggestions.first?.homily.id || next.count < 2 {
            page = 0
        }
        suggestions = next
        playingID = player.playbackRequested ? player.current?.id : nil
    }

    private func caption(_ suggestion: PlannerAudioSuggestion) -> String {
        if playingID == suggestion.homily.id { return locale.orthodox("Τώρα παίζει") }
        switch suggestion.reason {
        case .resume:
            guard suggestion.resumeSeconds > 0 else { return locale.orthodox("Συνέχεια ακρόασης") }
            return locale.orthodox("Συνέχεια από") + " " + timeLabel(suggestion.resumeSeconds)
        case .next: return locale.orthodox("Επόμενη ομιλία")
        case .suggested:
            if suggestions.first?.reason == .suggested, suggestions.first?.homily.id != suggestion.homily.id {
                return locale.orthodox("Άλλη πρόταση")
            }
            return locale.orthodox("Πρόταση ημέρας")
        }
    }

    @ViewBuilder private func byline(_ episode: Homily) -> some View {
        let speakers = episode.speakerNames.filter { !$0.isEmpty }
        if let speaker = speakers.first, speakers.count == 1 {
            NavigationLink(value: AthosAudioPage.speaker(speaker)) {
                Text(speaker.interfaceGreek).multilineTextAlignment(.leading)
            }
            .accessibilityIdentifier("today.planner.audio.speaker")
        } else if let names = episode.speakerByline {
            Menu {
                ForEach(speakers, id: \.self) { speaker in
                    NavigationLink(speaker.interfaceGreek, value: AthosAudioPage.speaker(speaker))
                }
            } label: { Text(names).multilineTextAlignment(.leading) }
        } else {
            Text(episode.subject.interfaceGreek)
        }
    }
}

// Progress and recurrence are stored independently of the interface language.
extension GoalSource {
    func amountLabel(_ count: Int, metric: GoalMetric, locale: Locale) -> String {
        guard locale.isOrthodoxEnglish else { return amountLabel(count, metric: metric) }
        let unit: (one: String, many: String)
        if metric == .minutes {
            unit = ("minute", "minutes")
        } else {
            switch self {
            case .prayer: unit = ("prayer", "prayers")
            case .stories: unit = ("story", "stories")
            case .scripture: unit = ("chapter", "chapters")
            case .games: unit = ("lesson", "lessons")
            case .didaches: unit = ("episode", "episodes")
            case .sayings: unit = ("saying", "sayings")
            case .saints: unit = ("life", "lives")
            case .prayerRope: unit = ("round", "rounds")
            case .psalter: unit = ("reading", "readings")
            case .services: unit = ("service", "services")
            case .manual, .church: unit = ("time", "times")
            }
        }
        return "\(count) \(count == 1 ? unit.one : unit.many)"
    }
}

extension Locale {
    var mondayFirstWeekdays: [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = self
        let names = calendar.veryShortStandaloneWeekdaySymbols
        return GoalCadence.weekdayOptions.map { names[$0.value - 1] }
    }

    func planProgress(_ progress: Int, of target: String) -> String {
        String(format: orthodox("%lld από %@"), locale: self, Int64(progress), target)
    }

    func planSchedule(_ title: String, weekdays: Set<Int>) -> String {
        guard isOrthodoxEnglish, !weekdays.isEmpty else { return orthodox(title) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = self
        let names = calendar.shortWeekdaySymbols
        return GoalCadence.weekdayOptions.compactMap { option in
            weekdays.contains(option.value) ? names[option.value - 1] : nil
        }.joined(separator: ", ")
    }
}

private struct PlannerStories: Identifiable {
    let stories: [PatericStory]
    var id: String { stories[0].id }
}

/// Planner changes stay in this subtree instead of rebuilding the hidden widgets.
private struct TodayPlannerPage: View {
    @Environment(\.todayGuidance) private var tour
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var prayers = PrayerStore()
    @State private var activity: PlannerActivity?
    @State private var readingStories: PlannerStories?
    @StateObject private var dayPlan = TodayDayPlanStore.shared
    @ObservedObject private var streaks = StreakStore.shared
    @ObservedObject private var categories = PlannerCategoryStore.shared
    @Binding var selectedJourneyDate: Date
    @Binding var showCalendar: Bool
    @Binding var headerCondensed: Bool
    let bottomInset: CGFloat
    @State private var showDayAddMenu = false
    @State private var inspectingDayGoal: DayPlanItem?
    @State private var draggingDayItem: (id: UUID, section: DayPlanSection)?

    var body: some View {
        dailyJourneyPage
        .navigationDestination(item: $activity) { destination in
            PlannerActivityPage(activity: destination, prayers: prayers)
        }
        .fullScreenCover(item: $readingStories) { selection in
            StoryReaderView(stories: selection.stories, startIndex: 0)
        }
        .onAppear {
            guard tour == nil else { return }
            dayPlan.anchorLegacyGoals(streaks.goals)
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            let existing = dayPlan.items(on: selectedJourneyDate, goals: streaks.goals)
            if arguments.contains("-UITestSeedLongDayPlan"), existing.count < 30 {
                let samples = ["Πρωινή προσευχή", "Δέκα λεπτά ανάγνωσης", "Περίπατος στη φύση", "Τηλέφωνο στην οικογένεια", "Λίγη ησυχία", "Σημειώσεις από τη μελέτη"]
                for index in 0..<36 {
                    _ = streaks.addGoal(title: samples[index % samples.count], subtitle: "Μία μικρή στάση μέσα στην ημέρα.",
                                        cadence: .daily, source: .manual, icon: "flag", tintIndex: 0, startsOn: selectedJourneyDate)
                }
            } else if arguments.contains("-UITestSeedDayPlan"), existing.isEmpty {
                _ = streaks.addGoal(title: "Ένα λεπτό ησυχίας", subtitle: "Σταμάτησε, ανάσανε και φύλαξε μία στιγμή.",
                                    cadence: .daily, source: .manual, icon: "pause.circle.fill", tintIndex: 0, startsOn: selectedJourneyDate)
            }
            #endif
        }
        .sheet(isPresented: $showCalendar) {
            DayPlanDateSheet(title: "Στόχοι", date: $selectedJourneyDate, goals: streaks.allGoals)
        }
        .sheet(isPresented: $showDayAddMenu) {
            TodayDayComposerSheet(
                date: selectedJourneyDate,
                goals: streaks.goals.filter { $0.isScheduled(on: selectedJourneyDate) }
                    .map { $0.ruleSnapshot(on: selectedJourneyDate) },
                linkedGoalIDs: Set(editableItems.compactMap(\.linkedGoalID)),
                hideGoals: { ids in
                    for row in editableItems where row.linkedGoalID.map(ids.contains) == true {
                        dayPlan.remove(row, on: selectedJourneyDate)
                    }
                },
                guiding: tour?.onSave != nil
            ) { goals, firstDay in
                for goal in goals where streaks.goals.contains(where: { $0.id == goal.id }) {
                    dayPlan.addLinkedGoal(goal, on: selectedJourneyDate)
                }
                if let firstDay { selectedJourneyDate = firstDay }
                if let created = goals.first { tour?.onSave?(created) }
            }
        }
        .sheet(item: $inspectingDayGoal, onDismiss: {
            StreakCelebrationCenter.shared.didDismiss(.goalDetails)
        }) { item in
            if let goalID = item.linkedGoalID {
                GoalDetailsView(goalID: goalID, date: selectedJourneyDate, store: streaks)
            }
        }
    }

    // MARK: - Your Day

    private var previewingFutureDay: Bool { StreakStore.isFuture(selectedJourneyDate) }

    private func journeyTally(for rows: [DayPlanItem], goals: [UUID: StreakGoal]) -> DailyGoalTally {
        var tally = DailyGoalTally()
        guard !previewingFutureDay else { return tally }
        for item in rows {
            // A partial cancellation date is visible without being an obligation.
            guard let id = item.linkedGoalID, let goal = goals[id], goal.isDue(on: selectedJourneyDate) else { continue }
            tally.scheduled += 1
            if streaks.isDone(goal, on: selectedJourneyDate) { tally.completed += 1 }
        }
        return tally
    }

    private var dailyJourneyPage: some View {
        let goals = streaks.allGoals.map { $0.ruleSnapshot(on: selectedJourneyDate) }
        let items = dayPlan.items(on: selectedJourneyDate, goals: goals)
        let byID = Dictionary(goals.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let groups = DayPlanSection.groups(for: items, goals: goals).map { group in
            (section: group.section, rows: group.rows, tally: journeyTally(for: group.rows, goals: byID))
        }
        let needsPrayers = items.contains { item in
            guard let id = item.linkedGoalID, let goal = byID[id] else { return false }
            return !goal.isArchived && !goal.selectedPrayerIDs.isEmpty
        }
        return ScrollViewReader { scroll in
        ScrollView {
            // A single lazy container keeps off-screen rows out of the render
            // tree, including on days with many goals.
            LazyVStack(alignment: .leading, spacing: 12) {
                Color.clear.frame(height: TodayPage.headerHeight + 2).id("planner.start")
                PlannerDateRail(selectedJourneyDate: $selectedJourneyDate, showCalendar: $showCalendar,
                                showDayAddMenu: $showDayAddMenu, scheduled: dayPlan.scheduledDayLookup(goals: streaks.allGoals),
                                guiding: tour?.onSave != nil && tour?.savedID == nil)
                if groups.isEmpty {
                    EmptyJourney()
                } else {
                    ForEach(groups, id: \.section) { group in
                        sectionHeading(group.section, completed: group.tally.completed, total: group.tally.scheduled)
                        ForEach(group.rows) { item in
                            journeyPlanRow(item, goal: item.linkedGoalID.flatMap { byID[$0] },
                                           section: group.section)
                                .allowsHitTesting(tour == nil)
                                .accessibilityHidden(tour != nil)
                                .padding(.horizontal, 20)
                        }
                    }
                    if items.count > 4 { manageJourneyButton.padding(.top, 8) }
                }
                // This is scrollable trailing space, not a viewport cutoff:
                // content still flows behind glass, while the last control can
                // be lifted above the expanded native tab bar.
                Color.clear.frame(height: max(bottomInset, 90) + 16).id("planner.end")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .task(id: needsPrayers) { if needsPrayers { await prayers.load() } }
        .task(id: tour?.savedID) {
            guard let saved = tour?.savedID,
                  let row = items.first(where: { $0.linkedGoalID == saved }) else { return }
            await Task.yield()
            if !Task.isCancelled { scroll.scrollTo(row.id, anchor: .center) }
        }
        .onScrollPhaseChange { old, new, context in
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-UITestPlannerPerformance") {
                if !old.isScrolling && new.isScrolling { TodayTransitionFrameProbe.shared.start(name: "todayPlannerScroll") }
                if old.isScrolling && !new.isScrolling {
                    TodayTransitionFrameProbe.shared.stop()
                    UserDefaults.standard.set(context.geometry.contentOffset.y, forKey: "debug.todayPlannerScroll.offsetY")
                    UserDefaults.standard.set(context.geometry.contentSize.height, forKey: "debug.todayPlannerScroll.contentHeight")
                    UserDefaults.standard.set(context.geometry.containerSize.height, forKey: "debug.todayPlannerScroll.viewportHeight")
                }
            }
            #endif
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 28
        } action: { _, condensed in
            headerCondensed = condensed
        }
        #if DEBUG
        .overlay(alignment: .topTrailing) {
            if ProcessInfo.processInfo.arguments.contains("-UITestPlannerPerformance") {
                HStack {
                    Button("QA ↑") { withAnimation(.linear(duration: 0.8)) { scroll.scrollTo("planner.start", anchor: .top) } }
                        .accessibilityLabel("QA planner top")
                    Button("QA ↓") { withAnimation(.linear(duration: 0.8)) { scroll.scrollTo("planner.end", anchor: .bottom) } }
                        .accessibilityLabel("QA planner bottom")
                }
                .font(.system(size: 10)).padding(8).background(Paper.card)
                .padding(.top, TodayPage.headerHeight).padding(.trailing, 20)
            }
        }
        #endif
        }
    }

    private var editableItems: [DayPlanItem] {
        dayPlan.items(on: selectedJourneyDate, goals: streaks.goals)
    }

    private func sectionHeading(_ section: DayPlanSection, completed: Int, total: Int) -> some View {
        let finished = completed == total
        let accent = finished ? journeySuccess : PlannerPaper.accentText
        return HStack(spacing: 10) {
            Text(locale.orthodox(section.title).uppercased(with: locale))
                .font(.caption.weight(.semibold))
                .tracking(1.25)
                .foregroundStyle(Paper.inkSoft)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if total > 0 {
                HStack(spacing: 6) {
                    ZStack {
                        Circle().stroke(accent.opacity(0.16), lineWidth: 2.5)
                        Circle()
                            .trim(from: 0, to: CGFloat(completed) / CGFloat(total))
                            .stroke(accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        if finished { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)) }
                    }
                    .frame(width: 15, height: 15)
                    Text("\(completed)/\(total)")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(completed)))
                }
                .foregroundStyle(accent)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Ολοκληρώθηκαν \(completed) από \(total)")
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    @ViewBuilder
    private func journeyPlanRow(_ item: DayPlanItem, goal: StreakGoal?, section: DayPlanSection) -> some View {
        if let goal, goal.isArchived {
            // History opens for corrections only. It cannot be reordered or resumed.
            archivedGoalRow(item, goal: goal)
        } else if let goal {
            SwipeDeleteContainer {
                withAnimation(.smooth(duration: 0.22)) { dayPlan.remove(item, on: selectedJourneyDate) }
            } content: {
                journeyLinkedGoalRow(item, goal: goal)
                    .onDrag {
                        draggingDayItem = (item.id, section)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        return NSItemProvider(object: item.id.uuidString as NSString)
                    }
            }
            .onDrop(of: [UTType.text], delegate: DayPlanDropDelegate(
                targetID: item.id, section: section, date: selectedJourneyDate,
                dragging: $draggingDayItem, store: dayPlan, goals: streaks.goals
            ))
        }
    }

    private func archivedGoalRow(_ item: DayPlanItem, goal: StreakGoal) -> some View {
        let complete = streaks.isDone(goal, on: selectedJourneyDate)
        let target = streaks.targetToday(goal)
        let progress = complete ? target : streaks.progressToday(goal, date: selectedJourneyDate)
        let category = categories.category(id: item.categoryID)
        return journeyCard(item, icon: category?.symbol ?? goal.icon, emoji: category?.emoji,
                           complete: complete, open: nil,
                           status: locale.orthodox("Στο αρχείο") + " · " + locale.planProgress(progress, of: goal.source.amountLabel(target, metric: goal.metric, locale: locale))) {
            Image(systemName: complete ? "checkmark.circle.fill" : "archivebox")
                .font(.title2)
                .foregroundStyle(complete ? journeySuccess : Paper.inkSoft)
                .frame(width: 44, height: 44)
                .accessibilityLabel(complete ? "Ολοκληρώθηκε" : "Χωρίς ολοκλήρωση")
        }
        .contentShape(Rectangle())
        .onTapGesture { inspectingDayGoal = item }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Προβολή και διόρθωση καταγραφής")
        .accessibilityAction { inspectingDayGoal = item }
    }

    private func selectedPrayerName(for rule: ActivityTarget, title: String) -> String? {
        guard rule.source == .prayer, rule.allowedItemIDs.count == 1,
              let prayer = prayers.categories.lazy.flatMap(\.prayers).first(where: { rule.allowedItemIDs.contains($0.id) })
        else { return nil }
        let name = locale.orthodox(prayer.titleGreek).interfaceGreek
        return name.localizedCaseInsensitiveCompare(title) == .orderedSame ? nil : name
    }

    // Opening a reader or the player never marks a goal complete. Their normal
    // activity records drive both the shortcuts and the ring.
    @ViewBuilder
    private func journeyShortcuts(_ rule: ActivityTarget, goal: StreakGoal?, weekly: Bool, since: Date?,
                                  style: PlannerShortcutStyle) -> some View {
        let completed: Set<String> = {
            if let goal, !goal.selectedPrayerIDs.isEmpty {
                return streaks.completedPrayerIDs(for: goal, on: selectedJourneyDate)
            }
            return streaks.completedItemIDs(for: rule.source, on: selectedJourneyDate, weekly: weekly, since: since)
        }()
        switch rule.source {
        case .didaches:
            PlannerAudioRow(date: selectedJourneyDate, completedIDs: completed, style: style) { activity = .audio }
        case .scripture, .stories:
            PlannerReadingShortcut(source: rule.source, completedIDs: completed, style: style,
                                   openChapter: { activity = .chapter($0) },
                                   openStories: { stories in
                                       if !stories.isEmpty { readingStories = PlannerStories(stories: stories) }
                                   },
                                   library: { activity = .library(rule.source == .scripture ? .scripture : .gerontikon) })
        case .prayer:
            PlannerPrayerShortcuts(store: prayers, allowedIDs: rule.allowedItemIDs, completedIDs: completed, style: style) {
                activity = .prayer(.prayer, $0)
            }
        case .prayerRope, .services, .psalter, .saints, .sayings:
            let reading = rule.source == .saints || rule.source == .sayings
            Button {
                if reading {
                    activity = .library(rule.source == .saints ? .saints : .sayings)
                } else {
                    activity = .prayer(rule.source, rule.allowedItemIDs)
                }
            } label: {
                Label(locale.orthodox(reading ? "Διάβασε" : rule.source == .prayerRope ? "Ξεκίνα" : "Άνοιξε"),
                      systemImage: reading ? "book.fill" : "arrow.up.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(style.foreground)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(style.fill, in: Capsule())
                    .contentShape(Capsule())
            }
            .accessibilityIdentifier("today.planner.activity.\(rule.source.rawValue)")
        case .manual, .church, .games:
            EmptyView()
        }
    }

    private func journeyLinkedGoalRow(_ item: DayPlanItem, goal: StreakGoal) -> some View {
        let preview = previewingFutureDay
        let complete = !preview && streaks.isDone(goal, on: selectedJourneyDate)
        let target = streaks.targetToday(goal)
        let progress = preview ? 0 : (complete ? target : streaks.progressToday(goal, date: selectedJourneyDate))
        let canUndo = streaks.canUndoCheckIn(goal, on: selectedJourneyDate)
        let detailsOnly = complete && !canUndo
        let category = categories.category(id: item.categoryID)

        let rule = ActivityTarget(source: goal.source, target: target, metric: goal.metric, allowedItemIDs: goal.allowedItemIDs)
        let amount = goal.source.amountLabel(target, metric: goal.metric, locale: locale)
        let single = goal.source.isManualEntry && target == 1
        let status = preview
            ? (single ? locale.orthodox("Στο πρόγραμμα") : locale.orthodox("Στο πρόγραμμα") + " · " + amount)
            : (single ? locale.orthodox("Στόχος") : locale.planProgress(progress, of: amount))
        return journeyCard(item, icon: category?.symbol ?? goal.icon, emoji: category?.emoji,
                           complete: complete, open: { inspectingDayGoal = item },
                           status: status, rule: rule, goal: goal, weekly: goal.cadence.type == .weekly,
                           since: goal.ruleStart(on: selectedJourneyDate)) {
            if preview {
                Image(systemName: "calendar")
                    .font(.title3).foregroundStyle(Paper.inkSoft)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
            } else if goal.selectedPrayerIDs.count <= 1 {
                Button {
                    if detailsOnly {
                        inspectingDayGoal = item
                        return
                    }
                    beginCompletionProbe()
                    StreakCelebrationCenter.shared.animateProgress(reduceMotion ? nil : .easeInOut(duration: 0.36)) {
                        streaks.toggleCheckIn(goalID: goal.id, on: selectedJourneyDate,
                                              celebrate: Calendar.current.isDateInToday(selectedJourneyDate))
                    }
                    if !complete && (goal.metric == .minutes || progress + 1 >= target) { completionHaptic() }
                } label: {
                    journeyCheckmark(complete: complete, progress: CGFloat(progress) / CGFloat(target),
                                     increment: goal.metric == .count && target > 1 && !detailsOnly)
                }
                .accessibilityLabel(detailsOnly ? locale.orthodox("Λεπτομέρειες στόχου") :
                    complete ? locale.orthodox("Αναίρεση καταγραφής") :
                    (goal.metric == .minutes || target == 1 ? locale.orthodox("Ολοκλήρωση") :
                        String(format: locale.orthodox("Προσθήκη · %@"), goal.source.amountLabel(1, metric: goal.metric, locale: locale))))
                .accessibilityValue(locale.planProgress(progress, of: amount))
                .accessibilityIdentifier(detailsOnly ? "dayGoal.details" : complete ? "dayGoal.undo" : "dayGoal.increment")
            }
        }
        .contextMenu {
            Button { inspectingDayGoal = item } label: { Label("Λεπτομέρειες", systemImage: "info.circle") }
            if canUndo && !complete && !detailsOnly {
                Button { streaks.undoManualCheckIn(goalID: goal.id, on: selectedJourneyDate) } label: {
                    Label("Αναίρεση καταγραφής", systemImage: "arrow.uturn.backward")
                }
            }
            Button { dayPlan.remove(item, on: selectedJourneyDate) } label: {
                Label("Αφαίρεση από την ημέρα", systemImage: "calendar.badge.minus")
            }
            StopGoalButton(goal: goal, store: streaks, displayedDate: selectedJourneyDate)
        }
    }

    private func journeyPrayerChecks(_ goal: StreakGoal) -> some View {
        let date = selectedJourneyDate
        let today = Calendar.current.isDateInToday(date)
        let read: ((String) -> Void)? = today ? { id in activity = .prayer(.prayer, [id]) } : nil
        let completed = streaks.completedPrayerIDs(for: goal, on: date)
        return PrayerGoalChecklist(prayers: prayers, goal: goal, completed: completed, read: read) { id in
            beginCompletionProbe()
            StreakCelebrationCenter.shared.animateProgress(reduceMotion ? nil : .smooth(duration: 0.24)) {
                streaks.togglePrayerCheckIn(goalID: goal.id, itemID: id, on: date, celebrate: today)
            }
            if !completed.contains(id), streaks.isDone(goal, on: date) { completionHaptic() }
        }
    }

    private var journeySuccess: Color {
        Color.adaptive(Color(red: 0.12, green: 0.49, blue: 0.31),
                       Color(red: 0.50, green: 0.83, blue: 0.63))
    }

    private func journeyCard<Check: View>(
        _ item: DayPlanItem, icon: String, emoji: String?, complete: Bool,
        open: (() -> Void)?, status: String, rule: ActivityTarget? = nil, goal: StreakGoal? = nil,
        weekly: Bool = false, since: Date? = nil, @ViewBuilder check: () -> Check
    ) -> some View {
        // Readers report progress against the actual day, never a browsed calendar date.
        let shortcuts = open != nil && Calendar.current.isDateInToday(selectedJourneyDate) ? rule : nil
        let tint = complete ? journeySuccess : PlannerPaper.accentText
        let details = VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                PlannerCategoryGlyph(symbol: item.taskSymbol ?? icon,
                                    emoji: item.taskEmoji ?? (item.taskSymbol == nil ? emoji : nil) ?? "")
                    .accessibilityHidden(true)
                if !status.isEmpty {
                    Text(status.uppercased(with: locale))
                        .tracking(1)
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(tint)
            Text(item.title)
                .font(.system(size: 21, weight: .medium, design: .serif))
                .foregroundStyle(Paper.ink)
            if let shortcuts, let name = selectedPrayerName(for: shortcuts, title: item.title) {
                Text(name).font(.subheadline).foregroundStyle(Paper.inkSoft)
            }
            if !item.detail.isEmpty {
                Text(item.detail).font(.subheadline).foregroundStyle(Paper.inkSoft).lineLimit(3)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if let open {
                    Button(action: open) { details }
                        .accessibilityHint("Λεπτομέρειες στόχου")
                        .accessibilityIdentifier("dayGoal.open.\(item.id)")
                } else {
                    details
                }
                check()
                if open != nil { journeyDragHandle(tint: Paper.inkSoft) }
            }
            if let goal, goal.selectedPrayerIDs.count > 1, !previewingFutureDay {
                journeyPrayerChecks(goal)
            } else if let shortcuts {
                journeyShortcuts(shortcuts, goal: goal, weekly: weekly, since: since,
                                 style: PlannerShortcutStyle(completed: complete))
            }
        }
        .buttonStyle(.plain)
        .plannerSelectionGlass()
        .goalCompletionGlow(isComplete: complete, cornerRadius: 23)
    }

    private func journeyCheckmark(complete: Bool, progress: CGFloat = 0,
                                  increment: Bool = false) -> some View {
        let tint = PlannerPaper.accentText
        return ZStack {
            if complete {
                Circle().fill(Color(red: 0, green: 0.48, blue: 0.27))
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.white)
                    .transition(.scale.combined(with: .opacity))
            } else {
                Circle().strokeBorder(Paper.inkSoft.opacity(0.44), lineWidth: 1.6)
                Circle().inset(by: 1.5)
                    .trim(from: 0, to: max(0, min(1, progress)))
                    .stroke(tint, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: progress)
                if increment {
                    Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(tint)
                }
            }
        }
        .frame(width: increment ? 33 : 27, height: increment ? 33 : 27)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }

    private func beginCompletionProbe() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-UITestPlannerPerformance") {
            TodayTransitionFrameProbe.shared.start(name: "todayPlannerCompletion")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) { TodayTransitionFrameProbe.shared.stop() }
        }
        #endif
    }

    private func completionHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    private func journeyDragHandle(tint: Color) -> some View {
        Image(systemName: "arrow.up.arrow.down")
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(tint.opacity(0.78))
            .frame(width: 18, height: 44)
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }

    private var manageJourneyButton: some View {
        Button { showDayAddMenu = true } label: {
            Label("Προσθήκη στόχου", systemImage: "plus")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(PlannerPaper.accentText)
                .frame(maxWidth: .infinity, minHeight: 46)
                .glassCircleFallback(shape: Capsule())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
    }

}

private struct EmptyJourney: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "sun.horizon")
                .font(.system(size: 31, weight: .light))
                .foregroundStyle(Gild.accentForeground)
                .frame(height: 50)
            Text("Ελεύθερη ημέρα")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(Paper.ink)
            Text("Δεν έχεις προγραμματισμένους στόχους για αυτή την ημέρα.")
                .font(.subheadline)
                .foregroundStyle(Paper.inkSoft)
                .frame(maxWidth: 250)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .padding(26)
        .frame(maxWidth: .infinity)
        .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 24), interactive: false)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

}

private struct PlannerDateRail: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var daySelection
    @Binding var selectedJourneyDate: Date
    @Binding var showCalendar: Bool
    @Binding var showDayAddMenu: Bool
    let scheduled: (Date) -> Bool
    var guiding = false

    var body: some View {
        let weekday = CalendarMonthLayout.label(selectedJourneyDate, format: "EEEE", calendar: .current, locale: locale)
        let caption = [journeyRelativeDateTitle, weekday].compactMap { $0 }.joined(separator: " · ")
        return VStack(spacing: 12) {
            HStack(spacing: 8) {
                Button { showCalendar = true } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(caption.uppercased(with: locale))
                            .font(.caption.weight(.medium))
                            .tracking(1.3)
                            .foregroundStyle(Paper.inkSoft)
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text(CalendarMonthLayout.label(selectedJourneyDate, format: "d MMMM", calendar: .current, locale: locale))
                                .font(.system(.largeTitle, design: .serif, weight: .medium))
                                .foregroundStyle(Paper.ink)
                            Text(CalendarMonthLayout.label(selectedJourneyDate, format: "yyyy", calendar: .current, locale: locale))
                                .font(.system(.headline, design: .serif, weight: .regular))
                                .fixedSize()
                            Image(systemName: "chevron.down")
                                .font(.caption2.weight(.bold))
                                .baselineOffset(2)
                                .fixedSize()
                        }
                        .foregroundStyle(Paper.inkSoft)
                    }
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(journeyLongDate)
                .accessibilityHint("Άνοιγμα μηνιαίου ημερολογίου")
                .accessibilityIdentifier("today.planner.calendar")
                .disabled(guiding)

                if !Calendar.current.isDateInToday(selectedJourneyDate) {
                    Button {
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) {
                            selectedJourneyDate = Calendar.current.startOfDay(for: Date())
                        }
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.body.weight(.medium))
                            .foregroundStyle(PlannerPaper.accentText)
                            .frame(width: 44, height: 44)
                            .glassCircleFallback(shape: Circle())
                    }
                    .accessibilityLabel("Σήμερα")
                }
                Button { showDayAddMenu = true } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(PlannerPaper.accentText)
                        .frame(width: 46, height: 46)
                        .glassCircleFallback(shape: Circle())
                }
                .overlay {
                    if guiding && !showDayAddMenu {
                        Circle().fill(Gild.gold)
                            .overlay { Image(systemName: "plus").font(.title2.bold()).foregroundStyle(.white) }
                            .allowsHitTesting(false)
                    }
                }
                .guideFocus(guiding && !showDayAddMenu, radius: 26)
                .guideCue(guiding && !showDayAddMenu ? "Πάτησε το + πάνω δεξιά για να προσθέσεις τον δικό σου στόχο." : nil)
                .accessibilityLabel("Προσθήκη στόχου")
                .accessibilityIdentifier(guiding ? "guide.goal.add" : "today.planner.add")
            }
            .buttonStyle(.plain)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 22)
            HStack(spacing: 0) {
                weekArrow(forward: false)
                ForEach(journeyRailDates, id: \.self) { date in
                    journeyDayButton(date, scheduled: scheduled(date))
                }
                weekArrow(forward: true)
            }
            .disabled(guiding)
            .padding(.horizontal, 8)
        }
        .padding(.top, 6)
    }

    private func weekArrow(forward: Bool) -> some View {
        Button { shiftJourneyDate(forward ? 7 : -7) } label: {
            Image(systemName: forward ? "chevron.right" : "chevron.left")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Paper.inkSoft)
                .frame(width: 32, height: 62)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(forward ? "Επόμενη εβδομάδα" : "Προηγούμενη εβδομάδα")
    }

    private var journeyRailDates: [Date] {
        let calendar = GoalCadence.weekCalendar
        let start = calendar.dateInterval(of: .weekOfYear, for: selectedJourneyDate)?.start ?? selectedJourneyDate
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func journeyDayButton(_ date: Date, scheduled: Bool) -> some View {
        let selected = Calendar.current.isDate(date, inSameDayAs: selectedJourneyDate)
        let isToday = Calendar.current.isDateInToday(date)
        return Button {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) {
                selectedJourneyDate = Calendar.current.startOfDay(for: date)
            }
        } label: {
            VStack(spacing: 4) {
                Text(date.formatted(.dateTime.weekday(.abbreviated).locale(locale)).prefix(2))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(selected ? Color.white.opacity(0.86) : Paper.inkSoft)
                Text(date.formatted(.dateTime.day()))
                    .font(.system(size: 20, weight: selected || isToday ? .semibold : .regular, design: .serif))
                    .foregroundStyle(selected ? .white : isToday ? PlannerPaper.accentText : Paper.ink)
                Capsule()
                    .fill(selected ? .white : PlannerPaper.accentText)
                    .frame(width: 14, height: 3)
                    .opacity(scheduled ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background {
                let tile = RoundedRectangle(cornerRadius: 14, style: .continuous)
                if selected {
                    tile.fill(PlannerPaper.accent)
                        .matchedGeometryEffect(id: "selectedDay", in: daySelection)
                } else if isToday {
                    tile.strokeBorder(PlannerPaper.accentText.opacity(0.55), lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale)))
        .accessibilityValue(scheduled ? locale.orthodox("Στο πρόγραμμα") : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var journeyRelativeDateTitle: String? {
        if Calendar.current.isDateInToday(selectedJourneyDate) { return locale.orthodox("Σήμερα") }
        if Calendar.current.isDateInYesterday(selectedJourneyDate) { return locale.orthodox("Χθες") }
        if Calendar.current.isDateInTomorrow(selectedJourneyDate) { return locale.orthodox("Αύριο") }
        return nil
    }

    private var journeyLongDate: String {
        selectedJourneyDate.formatted(
            .dateTime.day().month(.wide).year().locale(locale)
        )
    }

    private func shiftJourneyDate(_ days: Int) {
        guard let date = Calendar.current.date(byAdding: .day, value: days, to: selectedJourneyDate) else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) {
            selectedJourneyDate = Calendar.current.startOfDay(for: date)
        }
    }

}

private struct DayPlanDateSheet: View {
    @Environment(\.locale) private var locale
    let title: String
    @Binding var date: Date
    let goals: [StreakGoal]

    var body: some View {
        let dayPlan = TodayDayPlanStore.shared
        let scheduled = dayPlan.scheduledDayLookup(goals: goals)
        ScrollingCalendarSheet(title: title, date: date, plannerStyle: true, indicators: { day in
            scheduled(day) ? [CalendarDayIndicator(color: PlannerPaper.accentText, label: locale.orthodox("Στο πρόγραμμα"))] : []
        }, detail: { day in
            let rows = dayPlan.items(on: day, goals: goals)
            guard !rows.isEmpty else { return locale.orthodox("Ελεύθερη ημέρα") }
            let titles = rows.prefix(2).map(\.title).joined(separator: " · ")
            return rows.count > 2 ? "\(titles) · +\(rows.count - 2)" : titles
        }) { date = $0 }
    }
}

private enum DayEntryRoute: Hashable { case goal, existing }

private struct TodayDayComposerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let date: Date
    var goals: [StreakGoal] = []
    var linkedGoalIDs: Set<UUID> = []
    var hideGoals: (Set<UUID>) -> Void = { _ in }
    var guiding = false
    let onSave: ([StreakGoal], Date?) -> Void
    @State private var entry: DayEntryRoute?
    private static let compact = PresentationDetent.height(280)
    @State private var selectedHeight = TodayDayComposerSheet.compact
    @Environment(\.layoutDirection) private var layoutDirection

    private var entryTransition: AnyTransition {
        guard !reduceMotion else { return .identity }
        return .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.19).delay(0.09)),
                           removal: .opacity.animation(.easeIn(duration: 0.09)))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if let entry {
                    destination(entry).transition(entryTransition)
                } else {
                    menu.transition(entryTransition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Paper.bg.ignoresSafeArea())
            .overlay(alignment: .leading) {
                if entry != nil {
                    Color.clear.frame(width: 16).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 16).onEnded { drag in
                            let inward = drag.translation.width * (layoutDirection == .leftToRight ? 1 : -1)
                            if inward > 50 && inward > abs(drag.translation.height) { showEntry(nil) }
                        })
                        .accessibilityHidden(true)
                }
            }
            .navigationTitle(LocalizedStringKey(rootTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if entry != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showEntry(nil) } label: { Image(systemName: "chevron.backward").fontWeight(.semibold) }
                            .accessibilityLabel("Πίσω").accessibilityIdentifier("dayComposer.back")
                    }
                } else {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)) }
                            .accessibilityLabel("Κλείσιμο")
                    }
                }
            }
            .accessibilityAction(.escape) {
                if entry != nil { showEntry(nil) } else { dismiss() }
            }
            .navigationDestination(for: DayEntryRoute.self) { destination($0) }
        }
        .tint(Paper.ink)
        .guideCanvas(enabled: guiding)
        .presentationDetents([Self.compact, .large], selection: $selectedHeight)
        .presentationContentInteraction(.scrolls)
        .presentationBackground(Paper.bg)
        .presentationDragIndicator(.visible).presentationCornerRadius(34)
    }

    private var rootTitle: String {
        switch entry {
        case .goal: return "Νέος στόχος"
        case .existing: return "Οι στόχοι σου"
        case nil: return "Προσθήκη στόχου"
        }
    }

    private func showEntry(_ next: DayEntryRoute?) {
        // A navigation push snapshots its destination at the compact height.
        // Keep the sheet's root live while the system moves it between heights.
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.38)) {
            selectedHeight = next == nil ? Self.compact : .large
            entry = next
        }
    }

    @ViewBuilder private func destination(_ route: DayEntryRoute) -> some View {
        switch route {
        case .goal:
            DayEntryEditor(date: date, goalStore: .shared, guiding: guiding) { goals in
                onSave(goals, goals.first?.firstScheduledDay)
                dismiss()
            }
        case .existing:
            DayExistingGoalsPicker(goals: goals, linkedGoalIDs: linkedGoalIDs) { additions, hidden in
                hideGoals(hidden)
                onSave(additions, nil)
                dismiss()
            }
        }
    }

    private var menu: some View {
        ScrollView {
            VStack(spacing: 0) {
                menuRow(.goal, icon: "flag", title: "Νέος στόχος",
                        subtitle: "Διάλεξε δραστηριότητα και πρόγραμμα.")
                    .background {
                        if guiding {
                            RoundedRectangle(cornerRadius: 18).fill(Gild.accentForeground.opacity(0.08))
                                .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Gild.accentForeground, lineWidth: 2) }
                        }
                    }
                    .guideFocus(guiding)
                    .guideCue(guiding ? "Πάτησε «Νέος στόχος» για να διαλέξεις δραστηριότητα." : nil)
                Divider().padding(.leading, 64)
                menuRow(.existing, icon: "arrow.down.to.line", title: "Από τους στόχους μου",
                        subtitle: "Διάλεξε ποιοι στόχοι θα φαίνονται αυτή την ημέρα.")
                    .disabled(guiding)
            }
            .padding(.horizontal, 14)
            .goalEditorCard()
            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden).background(Paper.bg.ignoresSafeArea())
        .accessibilityIdentifier("dayMenu")
    }

    private func menuRow(_ route: DayEntryRoute, icon: String, title: String, subtitle: String) -> some View {
        Button { showEntry(route) } label: {
            HStack(spacing: 16) {
                Image(systemName: icon).font(.system(size: 25, weight: .light))
                    .frame(width: 48, height: 54).foregroundStyle(Paper.ink)
                VStack(alignment: .leading, spacing: 5) {
                    Text(LocalizedStringKey(title)).font(.system(size: 18, weight: .semibold))
                    Text(LocalizedStringKey(subtitle)).font(.subheadline).foregroundStyle(Paper.inkSoft)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium)).foregroundStyle(Paper.inkMute)
            }.foregroundStyle(Paper.ink).frame(minHeight: 88).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("dayMenu.\(route)")
    }

}

private extension Array where Element == StreakGoal {
    var goalStartDays: Set<Date> {
        Set(compactMap(\.firstScheduledDay).map { Calendar.current.startOfDay(for: $0) })
    }
}

struct GoalCalendarView: View {
    @Environment(\.locale) private var locale
    @ObservedObject var store: StreakStore
    @State private var month: Date
    @State private var selected: Date
    @State private var adding = false

    init(store: StreakStore, date: Date) {
        self.store = store
        _month = State(initialValue: CalendarMonthLayout.start(of: date, calendar: .current))
        _selected = State(initialValue: Calendar.current.startOfDay(for: date))
    }

    var body: some View {
        let starts = store.allGoals.goalStartDays
        let days = CalendarMonthLayout.cells(for: month, calendar: .current).compactMap { $0 }
        let completed = Set(days.filter { store.dailyGoalTally(on: $0).isComplete })
        let startMark = CalendarDayIndicator(color: PlannerPaper.accentText, label: locale.orthodox("Έναρξη στόχου"))
        let completeMark = CalendarDayIndicator(color: LogosReadingPalette.saints, label: locale.orthodox("Ημέρα συνέπειας"))
        let legend = [starts.isDisjoint(with: days) ? nil : startMark, completed.isEmpty ? nil : completeMark].compactMap { $0 }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                LiturgicalMonthCalendar(month: $month, selected: $selected, calendar: .current) { day in
                    [starts.contains(day) ? startMark : nil, completed.contains(day) ? completeMark : nil].compactMap { $0 }
                }
                if !legend.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 18) { calendarKey(legend) }
                        VStack(alignment: .leading, spacing: 8) { calendarKey(legend) }
                    }
                }
                CalendarDayAgenda(date: selected, calendar: .current) {
                    GoalDayHistory(store: store, date: selected)
                }
            }
            .padding(20)
        }
        .background(PlannerPaper.background.ignoresSafeArea())
        .navigationTitle("Ημερολόγιο στόχων")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CalendarTodayButton(month: $month, selected: $selected, calendar: .current)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            let date = CalendarMonthLayout.label(selected, format: "d MMM yyyy", calendar: .current, locale: locale)
            DayEntrySaveButton(title: String(format: locale.orthodox("Νέος στόχος από %@"), date), enabled: true) { adding = true }
            .accessibilityIdentifier("goalCalendar.confirm")
        }
        .sheet(isPresented: $adding) { GoalComposerView(store: store, date: selected) }
    }

    private func calendarKey(_ marks: [CalendarDayIndicator]) -> some View {
        ForEach(marks, id: \.label) { mark in
            HStack(spacing: 6) {
                Capsule().fill(mark.color).frame(width: 14, height: 3)
                Text(mark.label).font(.caption).foregroundStyle(Paper.inkSoft)
            }
        }
    }
}

/// Profile presents the same editor that Today embeds in its expanding sheet.
struct GoalComposerView: View {
    let store: StreakStore
    var goal: StreakGoal? = nil
    var date: Date = Date()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            DayEntryEditor(date: date, goalStore: store, goal: goal) { _ in dismiss() }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)) }
                            .accessibilityLabel("Κλείσιμο")
                    }
                }
        }
        .tint(Paper.ink)
        .presentationDetents([.large]).presentationDragIndicator(.visible).presentationCornerRadius(34)
        .presentationBackground(Paper.bg)
    }
}

/// An empty selection while choosing specific prayers is an unfinished draft,
/// not a request to count any prayer. Keep both choices until confirmation.
private struct PrayerGoalDraft {
    var specific: Bool
    var ids: Set<String>
    var quantity: Int

    init(_ rule: ActivityTarget = ActivityTarget()) {
        ids = rule.selectedPrayerIDs
        specific = !ids.isEmpty
        quantity = rule.amount
    }

    var valid: Bool { !specific || !ids.isEmpty }
    var amount: Int { specific ? ids.count : quantity }
}

private struct DayEntryEditor: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let goalStore: StreakStore
    let guiding: Bool
    let goal: StreakGoal?
    let onSave: ([StreakGoal]) -> Void
    private var creatingGoal: Bool { goal == nil }
    private var hasMeasureStep: Bool {
        rule.source == .prayer || rule.source.supportsMinutes || rule.source.isManualEntry
    }
    @State private var showGoalSetup = false
    @State private var showMeasure = false
    @State private var showPrayers = false
    @State private var prayerQuery = ""
    @State private var prayerDraft = PrayerGoalDraft()
    @State private var otherAudioAmount = 1
    @State private var prayerStore = PrayerStore()
    @State private var title: String
    @State private var note: String
    @State private var rule: ActivityTarget
    @State private var symbol: String?
    @State private var cadence: GoalCadenceType?
    @State private var weekdays: Set<Int>
    @State private var entryStart: Date
    @State private var showStartCalendar = false
    @State private var showSymbol = false
    @State private var saving = false
    @FocusState private var writingTitle: Bool

    init(date: Date, goalStore: StreakStore, goal: StreakGoal? = nil, guiding: Bool = false,
         onSave: @escaping ([StreakGoal]) -> Void) {
        self.goalStore = goalStore
        self.guiding = guiding
        self.goal = goal
        self.onSave = onSave
        _entryStart = State(initialValue: Calendar.current.startOfDay(for: goal?.startsOn ?? date))
        _title = State(initialValue: goal?.title ?? "")
        _note = State(initialValue: goal?.subtitle ?? "")
        _rule = State(initialValue: goal?.trackingRule ?? ActivityTarget())
        _symbol = State(initialValue: goal.flatMap { $0.icon == $0.source.icon ? nil : $0.icon })
        _cadence = State(initialValue: goal?.cadence.type)
        _weekdays = State(initialValue: goal?.cadence.weekdays ?? [])
    }

    private var glyph: String { symbol ?? (rule.source == .manual ? "flag" : rule.source.icon) }
    private var validSchedule: Bool { cadence != nil && (cadence != .weekdays || !weekdays.isEmpty) }
    private var canSave: Bool {
        !saving && validSchedule && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private static let automaticSources = GoalSource.allCases.filter { !$0.isManualEntry && $0 != .games }

    var body: some View {
        if creatingGoal {
            activityStep
                .navigationDestination(isPresented: $showGoalSetup) {
                    editor
                        .navigationDestination(isPresented: $showMeasure) { measurementStep }
                }
        } else {
            editor
        }
    }

    private var activityStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                stepHeading(1, "Τι θέλεις να κάνεις;")
                if guiding {
                    Text("Διάλεξε όποια δραστηριότητα θέλεις. Ο στόχος σου θα προστεθεί στο «Σήμερα» όταν τον αποθηκεύσεις.")
                        .font(.subheadline).foregroundStyle(Paper.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                sourceButton(.manual).goalEditorCard()
                Text("Αυτόματη καταγραφή").font(.headline).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(Self.automaticSources) { source in
                        if source != Self.automaticSources.first { Divider().padding(.leading, 64) }
                        sourceButton(source)
                    }
                }
                .goalEditorCard()
            }
            .padding(20)
        }
        .foregroundStyle(Paper.ink).background(Paper.bg.ignoresSafeArea())
        .navigationTitle("Νέος στόχος").navigationBarTitleDisplayMode(.inline)
    }

    private func sourceButton(_ source: GoalSource) -> some View {
        Button {
            selectSource(source)
            prayerQuery = ""
            showGoalSetup = true
        } label: {
            activityRow(icon: source.isManualEntry ? "hand.tap" : source.icon,
                        title: locale.orthodox(source.isManualEntry ? "Προσωπικός στόχος" : source.title),
                        detail: locale.orthodox(source.subtitle), accessory: "chevron.right")
                .padding(.horizontal, 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dayComposer.source.\(source.rawValue)")
    }

    private func stepHeading(_ step: Int, _ title: LocalizedStringKey) -> some View {
        // The number of steps is known only after the activity is chosen.
        let total = step == 1 ? 1 : (hasMeasureStep ? 3 : 2)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 5) {
                ForEach(1...total, id: \.self) { index in
                    Capsule().fill(index <= step ? PlannerPaper.accentText : Paper.ink.opacity(0.1))
                        .frame(width: 20, height: 4)
                        .accessibilityHidden(true)
                }
                Group {
                    if step == 1 { Text("Βήμα 1") }
                    else { Text("Βήμα \(step) από \(total)") }
                }
                .font(.caption.weight(.medium)).foregroundStyle(Paper.inkSoft).padding(.leading, 4)
            }
            Text(title).font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        }
    }

    private var activityTitle: String {
        locale.orthodox(rule.source.isManualEntry ? "Προσωπικός στόχος" : rule.source.title)
    }

    @ViewBuilder private var measurementStep: some View {
        if rule.source == .prayer {
            prayerPicker
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    stepHeading(3, measurePrompt)
                    if rule.source.isManualEntry { nameField }
                    quantityCard
                    noteField
                }
                .padding(20)
            }
            .foregroundStyle(Paper.ink).background(Paper.bg.ignoresSafeArea())
            .navigationTitle(activityTitle).navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showSymbol) { symbolPicker }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) { saveButton }
        }
    }

    private var quantityCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            amountControl
            Divider()
            Text(measureHint).font(.subheadline).foregroundStyle(Paper.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16).goalEditorCard()
    }

    private var measurePrompt: LocalizedStringKey {
        switch rule.source {
        case .manual, .church: "Τι θα σημειώνεις;"
        case .prayer: "Ποιες προσευχές θα μετρούν;"
        case .didaches: "Πώς θα μετράς την ακρόαση;"
        case .scripture: "Πόσα κεφάλαια θα διαβάζεις;"
        case .stories: "Πόσες ιστορίες θα διαβάζεις;"
        case .sayings: "Πόσους λόγους Αγίων;"
        case .saints: "Πόσους βίους Αγίων;"
        case .psalter: "Πόσα Καθίσματα θα διαβάζεις;"
        case .prayerRope: "Πόσους κύκλους θα κάνεις;"
        case .services: "Πόσες ακολουθίες θα διαβάζεις;"
        case .games: "Πόσα μαθήματα;"
        }
    }

    private var measureHint: LocalizedStringKey {
        switch rule.source {
        case .manual, .church: "Σημείωνε κάθε ολοκλήρωση στην κάρτα του στόχου."
        case .prayer: "Μετρά κάθε ολοκλήρωση, ακόμη κι αν επαναλάβεις την ίδια προσευχή."
        case .didaches where rule.metric == .minutes: "Μετρά ο χρόνος που ακούς, ακόμη κι αν συνεχίσεις το επεισόδιο αργότερα."
        case .didaches: "Άκουσε τουλάχιστον το 90% του επεισοδίου. Η καταγραφή γίνεται στο τελευταίο 10%."
        case .scripture: "Διάβασε μέχρι το τέλος ή πάτησε «Το διάβασα». Κάθε κεφάλαιο μετρά μία φορά την ημέρα."
        case .stories: "Μείνε για 5 δευτερόλεπτα στο τέλος της ιστορίας. Κάθε ιστορία μετρά μία φορά την ημέρα."
        case .sayings: "Πάτησε «Το διάβασα» στον λόγο του Αγίου. Κάθε λόγος μετρά μία φορά την ημέρα."
        case .saints: "Πάτησε «Το διάβασα» στον βίο του Αγίου. Κάθε βίος μετρά μία φορά την ημέρα."
        case .psalter: "Στο τέλος του Καθίσματος πάτησε «Σημείωση προσευχής». Κάθε Κάθισμα μετρά μία φορά την ημέρα."
        case .services: "Στο τέλος του κειμένου πάτησε «Το διάβασα» ή «Σημείωση προσευχής»."
        case .prayerRope: "Κάθε φορά που φτάνεις στον σταυρό, καταγράφεται ένας πλήρης κύκλος."
        case .games: LocalizedStringKey(rule.source.subtitle)
        }
    }

    private var editor: some View {
        let continues = creatingGoal && hasMeasureStep
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if creatingGoal {
                    stepHeading(2, "Πότε θα το κάνεις;")
                    if guiding && !validSchedule {
                        Text("Διάλεξε το πρόγραμμα που σου ταιριάζει.")
                            .font(.subheadline).foregroundStyle(Paper.inkSoft)
                    }
                } else {
                    goalActivity
                }
                schedule
                if validSchedule {
                    if !continues {
                        if rule.source == .prayer {
                            choosePrayersButton
                                .padding(.horizontal, 14).goalEditorCard()
                        } else {
                            quantityCard
                        }
                    }
                    if !continues || !rule.source.isManualEntry { nameField }
                    if !continues || rule.source == .prayer { noteField }
                }
            }
            .padding(20)
        }
        .task(id: rule.source) {
            if !creatingGoal && rule.source == .prayer { await prayerStore.load() }
        }
        .foregroundStyle(Paper.ink).scrollDismissesKeyboard(.interactively)
        .background(Paper.bg.ignoresSafeArea())
        .navigationTitle(creatingGoal ? activityTitle : locale.orthodox("Επεξεργασία στόχου"))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if continues {
                DayEntrySaveButton(title: "Συνέχεια", enabled: rule.source.isManualEntry ? validSchedule : canSave) {
                    writingTitle = false
                    showMeasure = true
                }
                .accessibilityIdentifier("dayComposer.next")
            } else {
                saveButton
            }
        }
        .navigationDestination(isPresented: $showPrayers) { prayerPicker }
        .sheet(isPresented: $showStartCalendar) {
            let starts = goalStore.goals.goalStartDays
            ScrollingCalendarSheet(title: "Ημερομηνία έναρξης", date: entryStart, plannerStyle: true, indicators: { day in
                starts.contains(day) ? [CalendarDayIndicator(color: PlannerPaper.accentText, label: locale.orthodox("Έναρξη στόχου"))] : []
            }, detail: { day in
                let goals = goalStore.goals.filter { $0.isScheduled(on: day) }
                return goals.isEmpty ? nil : goals.map(\.title).joined(separator: " · ")
            }) { entryStart = $0 }
        }
        .navigationDestination(isPresented: $showSymbol) { symbolPicker }
    }

    private var saveButton: some View {
        DayEntrySaveButton(title: creatingGoal ? "Δημιουργία στόχου" : "Αποθήκευση", enabled: canSave) { save() }
            .accessibilityIdentifier("dayComposer.save")
    }

    private var symbolPicker: some View {
        PlannerSymbolPicker(symbol: $symbol, fallbackSymbol: glyph)
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Σημείωση (προαιρετική)").font(.subheadline.weight(.medium)).foregroundStyle(Paper.inkSoft)
            TextField("Πρόσθεσε μια σημείωση", text: $note, axis: .vertical)
                .font(.body).lineLimit(1...6).padding(14).goalEditorCard()
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Όνομα στόχου").font(.headline).accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                Button { showSymbol = true } label: {
                    Image(systemName: glyph)
                        .font(.system(size: 22, weight: .medium)).foregroundStyle(Gild.accentForeground)
                        .frame(width: 46, height: 46)
                        .background(Paper.gold.opacity(0.09), in: Circle())
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "pencil.circle.fill").font(.system(size: 12, weight: .semibold))
                                .symbolRenderingMode(.palette).foregroundStyle(Paper.card, Gild.accentForeground)
                                .accessibilityHidden(true)
                        }
                }
                .buttonStyle(.plain).accessibilityLabel("Αλλαγή εικονιδίου")
                .accessibilityIdentifier("dayComposer.icon")
                TextField("Τίτλος", text: $title,
                          prompt: Text("Τι θέλεις να πετύχεις;").foregroundStyle(Paper.inkSoft))
                    .font(.body.weight(.medium)).submitLabel(.done).focused($writingTitle)
                    .accessibilityLabel("Τίτλος").accessibilityIdentifier("dayComposer.title")
            }
            .padding(8)
            .goalEditorCard(focused: writingTitle)
        }
    }

    private var schedule: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !creatingGoal { Text("Πρόγραμμα").font(.headline).accessibilityAddTraits(.isHeader) }
            ForEach(GoalCadenceType.allCases) { option in
                let icon = option == .daily ? "sun.max" : option == .weekly ? "calendar" : "calendar.badge.checkmark"
                choicePill(locale.orthodox(option.title), icon: icon, selected: cadence == option) {
                    writingTitle = false
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.22)) { cadence = option }
                }
                .accessibilityIdentifier("dayComposer.repeat.\(option.rawValue)")
            }
            if cadence == .weekdays {
                TodayWeekdayPicker(selection: $weekdays)
                Text(weekdays.isEmpty ? "Διάλεξε τουλάχιστον μία ημέρα." : "Ο στόχος ισχύει χωριστά για κάθε ημέρα που διάλεξες.")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
            } else if cadence == .weekly {
                Text("Οι καταγραφές αθροίζονται από τη Δευτέρα μέχρι την Κυριακή.")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
            }
            if cadence != nil && (goal == nil || (goal?.startsOn ?? .distantPast) > Date()) {
                Button {
                    writingTitle = false
                    showStartCalendar = true
                } label: {
                    PlannerSettingRow(symbol: "calendar", title: locale.orthodox("Έναρξη"),
                        value: CalendarMonthLayout.label(entryStart, format: "EEE, d MMM yyyy", calendar: .current, locale: locale))
                        .padding(.horizontal, 15)
                }
                .buttonStyle(.plain)
                .glassCircleFallback(shape: Capsule(), interactive: false)
                .accessibilityIdentifier("dayComposer.startDate")
            }
        }
    }

    private func choicePill(_ title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 22)
                Text(title).font(.body.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(selected ? Gild.accentForeground : Paper.inkMute.opacity(0.65))
            }
            .foregroundStyle(selected ? Gild.accentForeground : Paper.ink)
            .padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 55)
            .background(Paper.gold.opacity(selected ? 0.085 : 0), in: Capsule())
            .glassCircleFallback(shape: Capsule(), interactive: false)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var goalActivity: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Δραστηριότητα").font(.headline).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                Menu {
                    Button {
                        // Keep the source of an existing manually recorded church goal.
                        if !rule.source.isManualEntry { selectSource(.manual) }
                    } label: {
                        Label("Το σημειώνω εγώ", systemImage: rule.source.isManualEntry ? "checkmark" : "hand.tap")
                    }
                    .accessibilityIdentifier("dayComposer.source.manual")
                    Section("Αυτόματα από την εφαρμογή") {
                        ForEach(Self.automaticSources) { source in
                            Button { selectSource(source) } label: {
                                Label(LocalizedStringKey(source.title), systemImage: rule.source == source ? "checkmark" : source.icon)
                            }
                            .accessibilityIdentifier("dayComposer.source.\(source.rawValue)")
                        }
                    }
                } label: {
                    activityRow(
                        icon: rule.source == .manual ? "hand.tap" : rule.source.icon,
                        title: locale.orthodox(rule.source == .manual ? "Το σημειώνω εγώ" : rule.source.title),
                        detail: locale.orthodox(rule.source == .manual ? "Ή διάλεξε δραστηριότητα για αυτόματη καταγραφή" :
                            rule.selectedPrayerIDs.isEmpty ? rule.source.subtitle : "Αυτόματη καταγραφή για τις επιλεγμένες προσευχές"),
                        accessory: "chevron.up.chevron.down"
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dayComposer.activity")
            }
            .padding(.horizontal, 14)
            .goalEditorCard()
            if let goal, goalStore.progressToday(goal) > 0,
               goal.source != rule.source || goal.metric != rule.metric || goal.allowedItemIDs != rule.allowedItemIDs {
                Text(!goal.selectedPrayerIDs.isEmpty && !rule.selectedPrayerIDs.isEmpty
                     ? "Θα μετρήσουν μόνο οι προσευχές της νέας επιλογής."
                     : "Η πρόοδος θα υπολογιστεί ξανά. Οι χειροκίνητες καταγραφές της τρέχουσας περιόδου δεν θα μεταφερθούν.")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
            }
        }
    }

    private func activityRow(icon: String, title: String, detail: String, accessory: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.body.weight(.medium))
                .foregroundStyle(Gild.accentForeground).frame(width: 38, height: 38)
                .background(Paper.gold.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.medium))
                Text(detail).font(.footnote).foregroundStyle(Paper.inkSoft)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: accessory).font(.caption.weight(.semibold)).foregroundStyle(Paper.inkSoft)
        }
        .padding(.vertical, 13).contentShape(Rectangle())
    }

    private var choosePrayersButton: some View {
        Button {
            writingTitle = false
            prayerQuery = ""
            prayerDraft = PrayerGoalDraft(rule)
            showPrayers = true
        } label: {
            activityRow(icon: "checklist", title: amountDescription,
                        detail: chosenPrayerNames, accessory: "chevron.right")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dayComposer.choosePrayers")
    }

    private var chosenPrayerNames: String {
        let ids = rule.selectedPrayerIDs
        guard !ids.isEmpty else { return locale.orthodox("Οποιαδήποτε προσευχή") }
        let names = prayerStore.categories.flatMap(\.prayers)
            .filter { ids.contains($0.id) }.map { locale.orthodox($0.titleGreek).interfaceGreek }
        return names.isEmpty ? amountDescription : names.joined(separator: " · ")
    }

    @ViewBuilder private var prayerPickerHeading: some View {
        if creatingGoal { stepHeading(3, measurePrompt) }
        else { Text(measurePrompt).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader) }
        prayerOptions
    }

    private var prayerPicker: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                prayerPickerHeading
                if prayerDraft.specific {
                    PrayerLibrarySearchField(placeholder: "Αναζήτηση προσευχής", text: $prayerQuery)
                        .accessibilityIdentifier("dayComposer.prayerSearch")
                    prayerList
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        let layout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                            : AnyLayout(HStackLayout(spacing: 8))
                        layout {
                            Text(amountDescription(prayerDraft.quantity))
                                .font(.body.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            PlannerAmountControl(value: $prayerDraft.quantity)
                        }
                        Divider()
                        Text(measureHint).font(.subheadline).foregroundStyle(Paper.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16).goalEditorCard()

                }
            }
            .padding(20)
        }
        .task(id: prayerDraft.specific) {
            if prayerDraft.specific { await prayerStore.load() }
        }
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Paper.ink).background(Paper.bg.ignoresSafeArea())
        .navigationTitle("Προσευχές").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { prayerFooter }
    }

    private var prayerOptions: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            ForEach([false, true], id: \.self) { specific in
                let selected = specific == prayerDraft.specific
                Button {
                    if !selected {
                        prayerQuery = ""
                        prayerDraft.specific = specific
                    }
                } label: {
                    Text(specific ? "Συγκεκριμένες" : "Οποιεσδήποτε")
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(selected ? Gild.onGold : Paper.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 6)
                        .background(selected ? Paper.gold : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier(specific ? "dayComposer.specificPrayers" : "dayComposer.anyPrayer")
            }
        }
        .padding(4)
        .goalEditorCard()
    }

    @ViewBuilder private var prayerList: some View {
        let groups = prayerStore.categories.compactMap { category -> (category: PrayerCategory, prayers: [Prayer])? in
            let prayers = category.prayers.filter { $0.matchesMenuSearch(prayerQuery, locale: locale, category: category) }
            return prayers.isEmpty ? nil : (category, prayers)
        }
        if prayerStore.loadError != nil && prayerStore.categories.isEmpty {
            Text("Δεν φορτώθηκαν οι προσευχές.").foregroundStyle(Paper.inkSoft)
        } else if prayerStore.categories.isEmpty {
            ProgressView().frame(maxWidth: .infinity, minHeight: 44)
        } else if groups.isEmpty {
            ContentUnavailableView.search(text: prayerQuery)
        } else {
            ForEach(groups, id: \.category.id) { group in
                prayerGroup(group.category, prayers: group.prayers)
            }
        }
    }

    private func prayerGroup(_ category: PrayerCategory, prayers: [Prayer]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if category.prayers.count != 1 || category.titleGreek.interfaceGreek != category.prayers.first?.titleGreek.interfaceGreek {
                Text(locale.orthodox(category.titleGreek).interfaceGreek)
                    .font(.headline).accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                ForEach(prayers) { prayer in
                    let selected = prayerDraft.ids.contains(prayer.id)
                    if prayer.id != prayers.first?.id { Divider().padding(.leading, 32) }
                    Button {
                        if selected { prayerDraft.ids.remove(prayer.id) }
                        else { prayerDraft.ids.insert(prayer.id) }
                    } label: {
                        prayerChoice(locale.orthodox(prayer.titleGreek).interfaceGreek, selected: selected)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dayComposer.prayer.\(prayer.id)")
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 4).goalEditorCard()
        }
    }

    private var prayerFooter: some View {
        VStack(spacing: 0) {
            if prayerDraft.specific {
                Text(prayerDraft.valid ? amountDescription(prayerDraft.amount) : locale.orthodox("Διάλεξε τουλάχιστον μία προσευχή."))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 20).padding(.top, 12)
                    .accessibilityIdentifier("dayComposer.prayerTarget")
            }
            DayEntrySaveButton(title: creatingGoal ? "Δημιουργία στόχου" : "Έτοιμο",
                               enabled: prayerDraft.valid && (!creatingGoal || canSave)) {
                guard prayerDraft.valid else { return }
                rule.allowedItemIDs = prayerDraft.specific ? prayerDraft.ids : []
                rule.target = prayerDraft.amount
                if creatingGoal { save() } else { showPrayers = false }
            }
            .accessibilityIdentifier(creatingGoal ? "dayComposer.save" : "dayComposer.prayersDone")
        }
        .background(Paper.bg.ignoresSafeArea())
    }

    private func prayerChoice(_ title: String, selected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title3).foregroundStyle(selected ? Gild.accentForeground : Paper.inkMute)
                .accessibilityHidden(true)
            Text(title).foregroundStyle(Paper.ink).multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var amountControl: some View {
        VStack(alignment: .leading, spacing: 8) {
            if rule.source.supportsMinutes {
                Picker("Μονάδα μέτρησης", selection: audioMetric) {
                    Text("Επεισόδια").tag(GoalMetric.count)
                    Text("Λεπτά").tag(GoalMetric.minutes)
                }.pickerStyle(.segmented).accessibilityIdentifier("dayComposer.audioMetric")
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Text(amountDescription).font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                PlannerAmountControl(value: $rule.target)
            }
            if rule.source.supportsMinutes && rule.metric == .minutes {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 6) {
                    ForEach([5, 10, 15, 30], id: \.self) { minutes in
                        let selected = rule.target == minutes
                        Button { rule.target = minutes } label: {
                            Text("\(minutes)′").font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .foregroundStyle(selected ? Gild.onGold : Paper.ink)
                                .background(selected ? Paper.gold : Paper.ink.opacity(0.055), in: Capsule())
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(rule.source.amountLabel(minutes, metric: .minutes, locale: locale))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("dayComposer.minutes.\(minutes)")
                    }
                }
            }
        }
    }

    private var audioMetric: Binding<GoalMetric> {
        return Binding(get: { rule.metric }, set: { metric in
            guard metric != rule.metric else { return }
            // A duration should not turn into the same number of episodes.
            let previous = rule.target
            rule.target = otherAudioAmount
            otherAudioAmount = previous
            rule.metric = metric
        })
    }

    private var amountDescription: String { amountDescription(rule.amount) }

    private func amountDescription(_ value: Int) -> String {
        let amount = rule.source.amountLabel(value, metric: rule.metric, locale: locale)
        switch cadence {
        case nil: return amount
        case .daily: return String(format: locale.orthodox("%@ την ημέρα"), amount)
        case .weekly: return String(format: locale.orthodox("%@ την εβδομάδα"), amount)
        case .weekdays: return String(format: locale.orthodox("%@ κάθε επιλεγμένη ημέρα"), amount)
        }
    }

    private func selectSource(_ source: GoalSource) {
        guard source != rule.source else { return }
        writingTitle = false
        if creatingGoal {
            cadence = nil
            weekdays.removeAll()
        }
        if goal == nil, title.isEmpty || (rule.isAutomatic && title == locale.orthodox(rule.source.title)) {
            title = source.isManualEntry ? "" : locale.orthodox(source.title)
        }
        otherAudioAmount = 1
        if creatingGoal || (rule.metric == .minutes && !source.supportsMinutes) { rule.target = 1 }
        rule.source = source
        rule.allowedItemIDs = []
        if source == .prayer { prayerDraft = PrayerGoalDraft(rule) }
        if !source.supportsMinutes { rule.metric = .count }
    }

    private func save() {
        guard canSave, let cadence else { return }
        saving = true
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let goalCadence = GoalCadence(type: cadence, weekdays: cadence == .weekdays ? weekdays : [])
        if var updated = goal {
            updated.title = trimmed
            updated.subtitle = note.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.icon = glyph
            updated.cadence = goalCadence
            if let start = updated.startsOn, start > Date() { updated.startsOn = entryStart }
            updated.source = rule.source
            updated.targetPerDay = rule.amount
            updated.metric = rule.metric
            updated.allowedItemIDs = rule.allowedItemIDs
            goalStore.updateGoal(updated)
            onSave([])
        } else {
            guard let created = goalStore.addGoal(title: trimmed, subtitle: note, cadence: goalCadence,
                source: rule.source, icon: glyph, tintIndex: 0, targetPerDay: rule.amount,
                metric: rule.metric, allowedItemIDs: rule.allowedItemIDs, startsOn: entryStart) else {
                saving = false
                return
            }
            onSave([created])
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

private extension View {
    func goalEditorCard(focused: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 23, style: .continuous)
        return glassCircleFallback(shape: shape, interactive: false)
            .overlay {
                if focused { shape.strokeBorder(Gild.accentForeground.opacity(0.6)) }
            }
    }
}

private struct DayExistingGoalsPicker: View {
    @Environment(\.locale) private var locale
    let goals: [StreakGoal]
    let linkedGoalIDs: Set<UUID>
    let onSave: ([StreakGoal], Set<UUID>) -> Void
    @State private var changedIDs: Set<UUID> = []
    @State private var query = ""
    @State private var saving = false
    private var additions: [StreakGoal] { goals.filter { changedIDs.contains($0.id) && !linkedGoalIDs.contains($0.id) } }
    private var filtered: [StreakGoal] { goals.filter { query.isEmpty || $0.title.localizedStandardContains(query) } }

    var body: some View {
        Group {
            if goals.isEmpty {
                ContentUnavailableView {
                    VStack(spacing: 14) {
                        Image(systemName: "flag").font(.title.weight(.regular))
                            .frame(width: 64, height: 64).foregroundStyle(Gild.accentForeground)
                            .background(Paper.gold.opacity(0.09), in: Circle()).accessibilityHidden(true)
                        Text("Δεν υπάρχουν στόχοι για αυτή την ημέρα").font(.title3.weight(.semibold))
                    }
                } actions: {
                    NavigationLink(value: DayEntryRoute.goal) {
                        Label("Δημιουργία στόχου", systemImage: "plus")
                            .font(.headline).foregroundStyle(Gild.onGold)
                            .padding(.horizontal, 20).frame(minHeight: 48)
                            .background(Paper.gold, in: Capsule())
                    }.buttonStyle(.plain)
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        Text("Ποιοι στόχοι θα φαίνονται;")
                            .font(.title2.weight(.semibold)).padding(.bottom, 6)
                        Text("Οι αλλαγές αφορούν μόνο αυτή την ημέρα. Το πρόγραμμα και η πρόοδός σου διατηρούνται.")
                            .font(.subheadline).foregroundStyle(Paper.inkSoft).padding(.bottom, 18)
                        if goals.count > 6 {
                            HStack {
                                Image(systemName: "magnifyingglass").foregroundStyle(Paper.inkMute)
                                TextField("Αναζήτηση στόχου", text: $query).submitLabel(.search)
                            }.padding(12).goalEditorCard()
                                .padding(.bottom, 8)
                        }
                        ForEach(filtered) { goal in
                            goalRow(goal).goalEditorCard().padding(.bottom, 12)
                        }
                        if filtered.isEmpty {
                            Text("Δεν βρέθηκε στόχος.").font(.subheadline).foregroundStyle(Paper.inkSoft).padding(.top, 24)
                        }
                    }.padding(.horizontal, 20).padding(.vertical, 18)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Paper.ink).background(Paper.bg.ignoresSafeArea())
        .navigationTitle("Οι στόχοι σου").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !goals.isEmpty {
                DayEntrySaveButton(title: "Αποθήκευση", enabled: !changedIDs.isEmpty && !saving) {
                    saving = true
                    onSave(additions, changedIDs.intersection(linkedGoalIDs))
                }
            }
        }
    }

    private func goalRow(_ goal: StreakGoal) -> some View {
        let chosen = linkedGoalIDs.contains(goal.id) != changedIDs.contains(goal.id)
        return Button {
            if !changedIDs.insert(goal.id).inserted { changedIDs.remove(goal.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: goal.icon).font(.title3).frame(width: 42, height: 42)
                    .foregroundStyle(chosen ? Gild.accentForeground : Paper.inkSoft)
                    .background(chosen ? Paper.gold.opacity(0.1) : Paper.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(goal.title).font(.body.weight(.medium))
                    Text("\(goal.source.amountLabel(goal.targetPerDay, metric: goal.metric, locale: locale)) · \(locale.planSchedule(goal.cadence.title, weekdays: goal.cadence.type == .weekdays ? goal.cadence.weekdays : []))")
                        .font(.caption).foregroundStyle(Paper.inkSoft)
                }
                Spacer(minLength: 6)
                Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(chosen ? Gild.accentForeground : Paper.inkMute)
            }
            .padding(.horizontal, 10).padding(.vertical, 10)
            .background(chosen ? Paper.gold.opacity(0.055) : .clear, in: RoundedRectangle(cornerRadius: 23, style: .continuous))
            .contentShape(Rectangle()).foregroundStyle(Paper.ink)
        }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

private struct DayEntrySaveButton: View {
    let title: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                Text(LocalizedStringKey(title)).font(.headline)
                    .foregroundStyle(enabled ? Gild.onGold : Paper.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.glassProminent).controlSize(.large)
            .tint(enabled ? Paper.gold : Paper.ink.opacity(0.065))
            .disabled(!enabled)
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background {
                LinearGradient(stops: [
                    .init(color: Paper.bg.opacity(0), location: 0),
                    .init(color: Paper.bg, location: 0.30)
                ], startPoint: .top, endPoint: .bottom)
                // Keep the action's accessibility frame above the keyboard.
                .padding(.top, -14)
                .ignoresSafeArea(.container, edges: .bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        } else {
            Button(action: action) {
                Text(LocalizedStringKey(title)).font(.headline).foregroundStyle(enabled ? Gild.onGold : Paper.inkSoft)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(enabled ? Paper.gold : Paper.ink.opacity(0.065), in: Capsule())
            }.buttonStyle(.plain).disabled(!enabled)
            .padding(.horizontal, 20).padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial)
            .overlay(alignment: .top) { Rectangle().fill(Paper.hairline).frame(height: 0.5).allowsHitTesting(false) }
        }
    }
}

private struct TodayWeekdayPicker: View {
    @Environment(\.locale) private var locale
    @Binding var selection: Set<Int>
    private var days: [(value: Int, label: String, name: String)] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let full = calendar.standaloneWeekdaySymbols
        let short = calendar.veryShortStandaloneWeekdaySymbols
        return GoalCadence.weekdayOptions.map { day in
            (day.value, short[day.value - 1], full[day.value - 1])
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            ForEach(days, id: \.value) { day in
                let selected = selection.contains(day.value)
                Button {
                    if selected { selection.remove(day.value) } else { selection.insert(day.value) }
                } label: {
                    Text(day.label)
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Color.white : Paper.inkMute)
                        .background(selected ? Paper.gold : Paper.inkMute.opacity(0.07), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.name)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
    }
}

// A swipe beginning on a player must never delete the goal, even at the
// edge of its carousel. Measure in the row's coordinates so scrolling and
// Dynamic Type don't change which touches belong to the player.
private struct PlannerShortcutTop: PreferenceKey {
    static var defaultValue: CGFloat? { nil }
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = nextValue() ?? value
    }
}

private extension View {
    func plannerShortcutArea() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: PlannerShortcutTop.self,
                                       value: proxy.frame(in: .named("planner.row")).minY)
            }
        }
    }
}

private struct SwipeDeleteContainer<Content: View>: View {
    let onDelete: () -> Void
    private let content: Content
    @State private var revealed = false
    @State private var dragOffset: CGFloat = 0
    @State private var shortcutTop: CGFloat?

    init(onDelete: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.onDelete = onDelete
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            content
                .coordinateSpace(name: "planner.row")
                .onPreferenceChange(PlannerShortcutTop.self) { shortcutTop = $0 }
                .contentShape(Rectangle())
                .gesture(PlannerHorizontalSwipe(allowLeft: true, allowRight: revealed, beforeY: shortcutTop) { translation, ended, cancelled in
                    if ended {
                        if cancelled {
                            withAnimation(.smooth(duration: 0.2)) { dragOffset = 0 }
                        } else if translation < -132 {
                            dragOffset = 0
                            onDelete()
                        } else {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                revealed = (revealed ? -74 : 0) + translation < -44
                                dragOffset = 0
                            }
                        }
                    } else {
                        dragOffset = translation
                    }
                })
                // Move the hit region with the card, not just its drawing.
                .offset(x: max(-88, min(0, (revealed ? -74 : 0) + dragOffset)))

            if revealed || dragOffset < -1 {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 74)
                        .frame(maxHeight: .infinity)
                        .background(Color.red, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .zIndex(1)
                .accessibilityLabel("Διαγραφή από την ημέρα")
            }
        }
        // Clip the sliding row at the delete action, leaving room for the glass shadow at rest.
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .inset(by: revealed || dragOffset < -1 ? 0 : -48))
        .onAppear { revealed = false }
        .accessibilityAction(named: Text("Διαγραφή από την ημέρα")) { onDelete() }
    }
}

/// Reject vertical pans before recognition, rather than after a SwiftUI drag
/// has already competed with the scroll view's gesture.
private struct PlannerHorizontalSwipe: UIGestureRecognizerRepresentable {
    let allowLeft: Bool
    let allowRight: Bool
    var beforeY: CGFloat? = nil
    let onChange: (CGFloat, Bool, Bool) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var allowLeft = false
        var allowRight = false
        var beforeY: CGFloat?
        var converter: CoordinateSpaceConverter?

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let beforeY, let converter else { return true }
            return converter.convert(globalPoint: touch.location(in: nil), to: .local).y < beforeY
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            guard abs(velocity.x) > abs(velocity.y) * 1.4 else { return false }
            return velocity.x < 0 ? allowLeft : allowRight
        }

        // Give a carousel or an open delete action first refusal. When it
        // cannot move in that direction the outer pager handles the swipe.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let scroll = other.view as? UIScrollView else { return false }
            return other === scroll.panGestureRecognizer && scroll.contentSize.width > scroll.bounds.width
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        updateUIGestureRecognizer(pan, context: context)
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.allowLeft = allowLeft
        context.coordinator.allowRight = allowRight
        context.coordinator.beforeY = beforeY
        context.coordinator.converter = context.converter
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            onChange(recognizer.translation(in: recognizer.view).x, false, false)
        case .ended:
            onChange(recognizer.translation(in: recognizer.view).x, true, false)
        case .cancelled, .failed:
            onChange(0, true, true)
        default: break
        }
    }
}

private struct DayPlanDropDelegate: DropDelegate {
    let targetID: UUID
    let section: DayPlanSection
    let date: Date
    @Binding var dragging: (id: UUID, section: DayPlanSection)?
    let store: TodayDayPlanStore
    let goals: [StreakGoal]

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging.section == section, dragging.id != targetID else { return }
        withAnimation(.smooth(duration: 0.18)) {
            store.move(dragging.id, before: targetID, on: date, goals: goals)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: dragging?.section == section ? .move : .forbidden)
    }

    func performDrop(info: DropInfo) -> Bool {
        defer { dragging = nil }
        return dragging?.section == section
    }
}

struct AppAtmosphere: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if colorScheme == .light {
            YouAtmosphere()
        } else {
            ZStack {
                Paper.bg

                LinearGradient(
                    colors: [
                        Color.adaptive(
                            Color(red: 0.93, green: 0.95, blue: 0.94),
                            Color(red: 0.055, green: 0.071, blue: 0.096)
                        ),
                        Paper.bg,
                        Color.adaptive(
                            Color(red: 0.95, green: 0.92, blue: 0.87),
                            Color(red: 0.075, green: 0.068, blue: 0.088)
                        )
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [Paper.gold.opacity(0.09), Paper.gold.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: 210
                )
                    .frame(width: 420, height: 420)
                    .offset(x: 170, y: -190)

                RadialGradient(
                    colors: [
                        Color.adaptive(
                            Color(red: 0.44, green: 0.63, blue: 0.63).opacity(0.11),
                            Color(red: 0.18, green: 0.30, blue: 0.34).opacity(0.17)
                        ),
                        .clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: 195
                )
                    .frame(width: 390, height: 390)
                    .offset(x: -180, y: 260)

                LinearGradient(
                    colors: [.white.opacity(0.12), .clear, Paper.gold.opacity(0.025)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .allowsHitTesting(false)
        }
    }
}

/// The same translucent continuation of `AppAtmosphere` on every root tab.
/// Keeping this in one place prevents Logos and Prayer from looking like a
/// separate sheet pasted over their content.
struct AppHeaderSurface: View {
    let condensed: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            Rectangle().fill(.ultraThinMaterial)
            LinearGradient(
                colors: [
                    Color.adaptive(
                        Color.white.opacity(condensed ? 0.58 : 0.30),
                        Color(red: 0.055, green: 0.071, blue: 0.096).opacity(condensed ? 0.58 : 0.30)
                    ),
                    Paper.bg.opacity(condensed ? 0.52 : 0.24)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Rectangle().fill(Paper.hairline).frame(height: 0.75)
        }
        .ignoresSafeArea(edges: .top)
    }
}

private enum TodayPage: CaseIterable {
    case widgets, planner

    static let headerHeight: CGFloat = 60 + 44 + 10
    var title: String { self == .widgets ? "Widgets" : "Στόχοι" }
    var symbol: String { self == .widgets ? "square.grid.2x2.fill" : "checklist" }
}

// Only the selection capsule needs to redraw on every frame of a swipe.
@MainActor @Observable
private final class TodayPagerCoordinator {
    var progress: CGFloat = 0
    @ObservationIgnored var widgetRefreshTask: Task<Void, Never>?
}

private struct TodayPageTabs: View {
    let page: TodayPage
    let coordinator: TodayPagerCoordinator
    var guidePlanner = false
    let select: (TodayPage) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(TodayPage.allCases, id: \.self) { section in
                Button { select(section) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: section.symbol)
                        Text(LocalizedStringKey(section.title))
                    }
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(page == section ? Paper.ink : Paper.inkSoft)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(LocalizedStringKey(section.title))
                .accessibilityAddTraits(page == section ? .isSelected : [])
                .accessibilityIdentifier(section == .widgets ? "today.widgets" : "today.planner")
                .guideFocus(guidePlanner && section == .planner, radius: 22)
                .guideCue(guidePlanner && section == .planner ? "Πάτησε «Στόχοι» για να δημιουργήσεις τον δικό σου στόχο." : nil)
            }
        }
        .background {
            GeometryReader { geometry in
                let half = geometry.size.width / 2
                Capsule()
                    .fill(Color.adaptive(.white, Color.white.opacity(0.16)))
                    .overlay(Capsule().strokeBorder(Paper.hairline, lineWidth: 0.5))
                    .padding(3)
                    .frame(width: half)
                    .offset(x: half * coordinator.progress)
            }
        }
        .background(Paper.ink.opacity(0.065), in: Capsule())
    }
}

#if DEBUG
@MainActor
private final class TodayTransitionAutomation {
    static let shared = TodayTransitionAutomation()
    var didRun = false
}

/// Debug-only regression probe used by the simulator transition test. A gap
/// larger than one refresh interval means work on the main run loop skipped a
/// frame; this keeps the performance claim measurable rather than subjective.
@MainActor
private final class TodayTransitionFrameProbe: NSObject {
    static let shared = TodayTransitionFrameProbe()

    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var intervals: [CFTimeInterval] = []
    private var name = "todayTransition"

    func start(name: String = "todayTransition") {
        self.name = name
        displayLink?.invalidate()
        intervals.removeAll(keepingCapacity: true)
        lastTimestamp = nil
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        let milliseconds = intervals.map { $0 * 1_000 }
        let maximum = milliseconds.max() ?? 0
        let average = milliseconds.isEmpty ? 0 : milliseconds.reduce(0, +) / Double(milliseconds.count)
        let missed = milliseconds.filter { $0 > 20 }.count
        UserDefaults.standard.set(milliseconds.count, forKey: "debug.\(name).frameCount")
        UserDefaults.standard.set(average, forKey: "debug.\(name).averageMilliseconds")
        UserDefaults.standard.set(maximum, forKey: "debug.\(name).maximumMilliseconds")
        UserDefaults.standard.set(missed, forKey: "debug.\(name).intervalsOver20Milliseconds")
        print(String(format: "[Klimax][\(name)] frames=%d average=%.2fms maximum=%.2fms intervalsOver20ms=%d", milliseconds.count, average, maximum, missed))
    }

    @objc private func tick(_ link: CADisplayLink) {
        if let lastTimestamp {
            intervals.append(link.timestamp - lastTimestamp)
        }
        lastTimestamp = link.timestamp
    }
}
#endif

private struct TodayWidgetGlyph: View {
    let icon: String
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Paper.gold)
            .frame(width: 42, height: 42)
            .background(Paper.gold.opacity(0.13), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Paper.gold.opacity(0.18), lineWidth: 1))
    }
}

private struct SaintChipGlyph: View {
    let icon: String?
    var body: some View {
        ZStack {
            Circle().fill(Paper.gold.opacity(0.14)).frame(width: 24, height: 24)
            if let icon, !icon.isEmpty, UIImage(named: icon) != nil {
                Image(icon).resizable().scaledToFill().frame(width: 24, height: 24).clipShape(Circle())
            } else {
                Image(systemName: "seal").font(.system(size: 11)).foregroundStyle(Paper.gold)
            }
        }
    }
}

private struct WidgetResizeHandle: View {
    @Environment(\.locale) private var locale
    let size: TodayWidgetSize
    var onResize: (TodayWidgetSize) -> Void
    @GestureState private var translation = CGSize.zero
    @State private var startingSize: TodayWidgetSize?

    private func target(_ delta: CGSize) -> TodayWidgetSize {
        switch startingSize ?? size {
        case .small:
            if delta.height > 65 { return .large }
            return delta.width > 35 ? .wide : .small
        case .wide:
            if delta.height > 35 { return .large }
            return delta.width < -35 ? .small : .wide
        case .large:
            if delta.width < -65 { return .small }
            return delta.height < -35 ? .wide : .large
        }
    }

    var body: some View {
        Image(systemName: "arrow.down.right.and.arrow.up.left")
            .font(.system(size: 12, weight: .bold)).foregroundStyle(Paper.ink)
            .frame(width: 36, height: 36)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            .overlay(alignment: .topTrailing) {
                if translation != .zero {
                    Text(locale.orthodox(target(translation).title)).font(.caption.weight(.semibold))
                        .padding(6).background(.regularMaterial, in: Capsule()).offset(y: -30)
                }
            }
            .offset(x: min(18, max(-18, translation.width * 0.15)), y: min(18, max(-18, translation.height * 0.15)))
            .highPriorityGesture(DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .updating($translation) { value, state, _ in state = value.translation }
                .onChanged { value in
                    if startingSize == nil { startingSize = size }
                    let next = target(value.translation)
                    if next != size { onResize(next) }
                }
                .onEnded { value in
                    let next = target(value.translation)
                    if next != size { onResize(next) }
                    startingSize = nil
                })
            .onTapGesture {
                let sizes = TodayWidgetSize.allCases
                onResize(sizes[((sizes.firstIndex(of: size) ?? 0) + 1) % sizes.count])
            }
            .accessibilityLabel("Μέγεθος widget")
            .accessibilityValue(locale.orthodox(size.title))
            .accessibilityHint("Σύρε τη γωνία προς τα έξω ή προς τα μέσα")
            .accessibilityAdjustableAction { direction in
                let sizes = TodayWidgetSize.allCases
                let index = sizes.firstIndex(of: size) ?? 0
                let next = direction == .increment ? min(index + 1, sizes.count - 1) : max(index - 1, 0)
                onResize(sizes[next])
            }
            .contextMenu {
                ForEach(TodayWidgetSize.allCases) { option in
                    Button(locale.orthodox(option.title), systemImage: option.icon) { onResize(option) }
                }
            }
    }
}

private func previewOrder(_ all: [TodayWidgetConfig], visible: [TodayWidgetConfig],
                          from: Int, to: Int) -> [TodayWidgetConfig] {
    var result = visible
    result.insert(result.remove(at: from), at: to)
    let ids = Set(visible.map(\.id))
    var next = result.makeIterator()
    return all.map { ids.contains($0.id) ? (next.next() ?? $0) : $0 }
}

@Observable
private final class WidgetLift {
    let index: Int
    let frame: CGRect
    let source: [TodayWidgetConfig]
    let original: [TodayWidgetConfig]
    var id: TodayWidgetID { source[index].id }
    var translation: CGSize = .zero
    init(index: Int, frame: CGRect, source: [TodayWidgetConfig], original: [TodayWidgetConfig]) {
        self.index = index
        self.frame = frame
        self.source = source
        self.original = original
    }
}

private struct WidgetLiftEffect: ViewModifier {
    let lift: WidgetLift?
    func body(content: Content) -> some View {
        content
            .shadow(color: .black.opacity(lift == nil ? 0 : 0.15), radius: 14, y: 8)
            .offset(lift?.translation ?? .zero)
    }
}

/// This surface is present only during editing and sits below the corner
/// controls. Track the finger in window space so a row moving cannot change
/// the measured translation. Scroll the vertical container at either edge.
private struct WidgetBoardDragSurface: UIViewRepresentable {
    var moved: (CGSize) -> Void
    var finished: (Bool) -> Void

    func makeUIView(context: Context) -> Surface { Surface() }
    func updateUIView(_ view: Surface, context: Context) {
        view.moved = moved
        view.finished = finished
    }

    final class Surface: UIView, UIGestureRecognizerDelegate {
        var moved: ((CGSize) -> Void)?
        var finished: ((Bool) -> Void)?
        private weak var scroll: UIScrollView?
        private var startOffset: CGFloat = 0
        private var link: CADisplayLink?
        private lazy var pan = UIPanGestureRecognizer(target: self, action: #selector(drag))

        override init(frame: CGRect) {
            super.init(frame: frame)
            pan.maximumNumberOfTouches = 1
            pan.delegate = self
            addGestureRecognizer(pan)
        }
        required init?(coder: NSCoder) { nil }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let view = other.view as? UIScrollView else { return false }
            return other === view.panGestureRecognizer && isDescendant(of: view)
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { stop(cancelled: true) }
        }

        @objc private func drag() {
            switch pan.state {
            case .began:
                var parent = superview
                while let view = parent {
                    if let container = view as? UIScrollView {
                        scroll = container
                        break
                    }
                    parent = view.superview
                }
                startOffset = scroll?.contentOffset.y ?? 0
                let timer = CADisplayLink(target: self, selector: #selector(scrollAtEdge))
                link = timer
                timer.add(to: .main, forMode: .common)
                track()
            case .changed: track()
            case .ended:
                track()
                stop(cancelled: false)
            case .cancelled, .failed: stop(cancelled: true)
            default: break
            }
        }

        private func track() {
            let shift = pan.translation(in: window)
            let scrolled = (scroll?.contentOffset.y ?? startOffset) - startOffset
            moved?(CGSize(width: shift.x, height: shift.y + scrolled))
        }

        @objc private func scrollAtEdge(_ timer: CADisplayLink) {
            guard let scroll, let window else { return }
            let bounds = scroll.convert(scroll.bounds, to: window)
            let finger = pan.location(in: window).y
            let top = max(bounds.minY, window.safeAreaInsets.top) + TodayPage.headerHeight
            let bottom = min(bounds.maxY, window.bounds.height - window.safeAreaInsets.bottom) - 48
            let edge = min(64, (bottom - top) / 4)
            guard edge > 0 else { return }
            let speed = min(1, max(0, (finger - bottom + edge) / edge))
                - min(1, max(0, (top + edge - finger) / edge))
            guard speed != 0 else { return }
            let minY = -scroll.adjustedContentInset.top
            let maxY = max(minY, scroll.contentSize.height - bounds.height + scroll.adjustedContentInset.bottom)
            let delta = 390 * speed * min(1 / 30, timer.targetTimestamp - timer.timestamp)
            let y = max(minY, min(maxY, scroll.contentOffset.y + delta))
            guard abs(y - scroll.contentOffset.y) > 0.1 else { return }
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: y), animated: false)
            track()
        }

        private func stop(cancelled: Bool) {
            guard let link else { return }
            link.invalidate()
            self.link = nil
            scroll = nil
            finished?(cancelled)
        }
    }
}

private struct WidgetDropDelegate: DropDelegate {
    let item: TodayWidgetID
    @Binding var widgets: [TodayWidgetConfig]
    let visible: [TodayWidgetConfig]
    let layout: TodayWidgetBoardLayout
    let boardWidth: CGFloat
    @Binding var dragging: TodayWidgetID?
    var onReorder: ([TodayWidgetConfig]) -> Void

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging != item,
              let from = visible.firstIndex(where: { $0.id == dragging }),
              let target = visible.firstIndex(where: { $0.id == item }) else { return }
        let to = WidgetReorder.dropIndex(from: from, over: target, frames: layout.frames(width: boardWidth))
        guard from != to else { return }
        withAnimation(.snappy(duration: 0.22)) {
            widgets = previewOrder(widgets, visible: visible, from: from, to: to)
        }
        onReorder(widgets)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        onReorder(widgets)
        return true
    }
}

private extension View {
    // The real thing: native iOS 26 Liquid Glass, the same material as the floating
    // tab bar. A gentle tint keeps sacred text legible over it. Falls back to a plain
    // parchment surface on iOS 18.
    @ViewBuilder
    func todayLiquidGlass(
        cornerRadius: CGFloat,
        highlighted: Bool = false,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        if cornerRadius <= 0 {
            self
        } else {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            let base = tint ?? Paper.card
            if !interactive {
                // Static surfaces keep widget text crisp and avoid a separate
                // live glass compositor for every tile while scrolling.
                self
                    .background {
                        shape.fill(Paper.card.opacity(0.78))
                            .overlay(shape.fill(LinearGradient(
                                colors: [(tint ?? Paper.gold).opacity(tint == nil ? 0.025 : 0.10), .clear],
                                startPoint: .topLeading, endPoint: .bottomTrailing)))
                    }
                    .overlay(shape.stroke(Paper.hairline, lineWidth: 0.75))
            } else if #available(iOS 26.0, *) {
                if interactive {
                    self
                        .glassEffect(
                            .regular
                                .tint(base.opacity(highlighted ? 0.25 : 0.17))
                                .interactive(),
                            in: shape
                        )
                } else {
                    self
                        .glassEffect(
                            .regular.tint(base.opacity(highlighted ? 0.55 : 0.42)),
                            in: shape
                        )
                }
            } else {
                self
                    .background(shape.fill(base.opacity(highlighted ? 0.94 : 0.88)))
                    .overlay(shape.stroke(Paper.hairline.opacity(highlighted ? 0.8 : 0.6),
                                          lineWidth: highlighted ? 1 : 0.75))
                    .shadow(color: .black.opacity(highlighted ? 0.06 : 0.025),
                            radius: highlighted ? 10 : 4, x: 0, y: highlighted ? 5 : 2)
            }
        }
    }
}

// Published by the app so a reader opened from any tab can refresh the Home Screen.
extension ScriptureStore {
    var readingWidgetCard: PhoneWidgetCard? {
        guard let route = continueReading(), let book = book(id: route.bookID),
              let chapter = chapter(route), let opening = chapter.verses.first else { return nil }
        return PhoneWidgetCard(
            eyebrow: "ΣΥΝΕΧΕΙΑ ΑΝΑΓΝΩΣΗΣ",
            title: "\(book.titleGreek) \(route.chapterNumber)",
            detail: opening.ancient,
            symbol: "book.fill",
            secondaryDetail: "Συνέχισε από το κεφάλαιο \(route.chapterNumber).",
            expandedText: chapter.verses.prefix(4).map { "\($0.number). \($0.ancient)" }.joined(separator: "\n\n"),
            bookID: book.id, bookTitle: book.titleGreek, chapterNumber: chapter.number
        )
    }
}
