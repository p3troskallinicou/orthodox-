//
//  ProgressionStore.swift
//  Klimax
//

import Foundation
import SwiftUI

struct ProgressionTier: Identifiable, Hashable {
    let id: Int
    let name: String
    let threshold: Int

    var style: ProgressionTierStyle {
        ProgressionTierStyle.style(for: id)
    }

    var assetName: String {
        "rank_badge_\(name.lowercased())"
    }
}

struct ProgressionTierStyle {
    let base: Color
    let dark: Color
    let light: Color
    let ring: Color

    var readable: Color {
        Color.adaptive(dark, light)
    }

    var readableAccent: Color {
        Color.adaptive(base, ring)
    }

    var readableSoft: Color {
        Color.adaptive(dark.opacity(0.72), light.opacity(0.84))
    }

    static func style(for id: Int) -> ProgressionTierStyle {
        switch id {
        case 1:
            ProgressionTierStyle(base: Color(red: 0.64, green: 0.37, blue: 0.18),
                                 dark: Color(red: 0.32, green: 0.18, blue: 0.08),
                                 light: Color(red: 0.88, green: 0.57, blue: 0.32),
                                 ring: Color(red: 0.95, green: 0.70, blue: 0.44))
        case 2:
            ProgressionTierStyle(base: Color(red: 0.47, green: 0.50, blue: 0.52),
                                 dark: Color(red: 0.22, green: 0.24, blue: 0.26),
                                 light: Color(red: 0.74, green: 0.77, blue: 0.80),
                                 ring: Color(red: 0.86, green: 0.88, blue: 0.90))
        case 3:
            ProgressionTierStyle(base: Color(red: 0.73, green: 0.76, blue: 0.79),
                                 dark: Color(red: 0.36, green: 0.39, blue: 0.43),
                                 light: Color(red: 0.96, green: 0.97, blue: 0.98),
                                 ring: Color(red: 0.92, green: 0.94, blue: 0.96))
        case 4:
            ProgressionTierStyle(base: Gild.gold,
                                 dark: Gild.goldRing,
                                 light: Gild.goldBright,
                                 ring: Color(red: 1.00, green: 0.88, blue: 0.42))
        case 5:
            ProgressionTierStyle(base: Color(red: 0.13, green: 0.62, blue: 0.39),
                                 dark: Color(red: 0.04, green: 0.28, blue: 0.18),
                                 light: Color(red: 0.34, green: 0.92, blue: 0.64),
                                 ring: Color(red: 0.56, green: 1.00, blue: 0.76))
        case 6:
            ProgressionTierStyle(base: Color(red: 0.13, green: 0.42, blue: 0.82),
                                 dark: Color(red: 0.04, green: 0.14, blue: 0.38),
                                 light: Color(red: 0.39, green: 0.70, blue: 1.00),
                                 ring: Color(red: 0.56, green: 0.82, blue: 1.00))
        case 7:
            ProgressionTierStyle(base: Color(red: 0.52, green: 0.28, blue: 0.80),
                                 dark: Color(red: 0.22, green: 0.08, blue: 0.38),
                                 light: Color(red: 0.78, green: 0.52, blue: 1.00),
                                 ring: Color(red: 0.88, green: 0.70, blue: 1.00))
        case 8:
            ProgressionTierStyle(base: Color(red: 0.72, green: 0.10, blue: 0.20),
                                 dark: Color(red: 0.34, green: 0.04, blue: 0.09),
                                 light: Color(red: 1.00, green: 0.30, blue: 0.42),
                                 ring: Color(red: 1.00, green: 0.58, blue: 0.64))
        case 9:
            ProgressionTierStyle(base: Color(red: 0.68, green: 0.72, blue: 0.78),
                                 dark: Color(red: 0.32, green: 0.36, blue: 0.44),
                                 light: Color(red: 0.93, green: 0.96, blue: 1.00),
                                 ring: Color(red: 0.82, green: 0.90, blue: 1.00))
        case 10:
            ProgressionTierStyle(base: Color(red: 0.64, green: 0.90, blue: 0.96),
                                 dark: Color(red: 0.20, green: 0.42, blue: 0.50),
                                 light: Color(red: 0.92, green: 1.00, blue: 1.00),
                                 ring: Color(red: 0.84, green: 0.98, blue: 1.00))
        case 11:
            ProgressionTierStyle(base: Color(red: 0.86, green: 0.56, blue: 0.98),
                                 dark: Color(red: 0.32, green: 0.14, blue: 0.50),
                                 light: Color(red: 1.00, green: 0.78, blue: 1.00),
                                 ring: Color(red: 1.00, green: 0.86, blue: 1.00))
        default:
            ProgressionTierStyle(base: Color(red: 0.96, green: 0.86, blue: 0.58),
                                 dark: Color(red: 0.42, green: 0.30, blue: 0.10),
                                 light: Color(red: 1.00, green: 0.97, blue: 0.78),
                                 ring: Color(red: 1.00, green: 0.91, blue: 0.48))
        }
    }
}

enum ProgressionCapScope: String, Codable {
    case day
    case week
    case once
}

struct XPEvent: Identifiable, Hashable {
    let id: String
    let title: String
    let value: Int
    let cap: Int
    let scope: ProgressionCapScope
    let icon: String
    let subtitle: String
    let milestoneKey: String?

    init(
        id: String,
        title: String,
        value: Int,
        cap: Int,
        scope: ProgressionCapScope,
        icon: String,
        subtitle: String,
        milestoneKey: String? = nil
    ) {
        self.id = id
        self.title = title
        self.value = value
        self.cap = cap
        self.scope = scope
        self.icon = icon
        self.subtitle = subtitle
        self.milestoneKey = milestoneKey
    }
}

enum ProgressionSacrament: String, Codable, CaseIterable, Identifiable {
    case communion
    case confession

    var id: String { rawValue }

    var title: String {
        switch self {
        case .communion: "Θεία Κοινωνία"
        case .confession: "Εξομολόγηση"
        }
    }
}

private struct ProgressionSave: Codable {
    var totalXP: Int
    var logs: [ProgressionLogEntry]

    static func seeded(from existingXP: Int) -> ProgressionSave {
        ProgressionSave(totalXP: max(0, existingXP), logs: [])
    }
}

struct ProgressionLogEntry: Identifiable, Codable, Hashable {
    let id: UUID
    let eventID: String
    let scopeKey: String
    let title: String
    let date: Date
    let xpAwarded: Int
    let isSacrament: Bool

    init(eventID: String, scopeKey: String, title: String, date: Date, xpAwarded: Int, isSacrament: Bool = false) {
        self.id = UUID()
        self.eventID = eventID
        self.scopeKey = scopeKey
        self.title = title
        self.date = date
        self.xpAwarded = xpAwarded
        self.isSacrament = isSacrament
    }
}

@MainActor
final class ProgressionStore: ObservableObject {
    static let shared = ProgressionStore()

    static let tiers: [ProgressionTier] = [
        ProgressionTier(id: 1, name: "Bronze", threshold: 0),
        ProgressionTier(id: 2, name: "Iron", threshold: 300),
        ProgressionTier(id: 3, name: "Silver", threshold: 1200),
        ProgressionTier(id: 4, name: "Gold", threshold: 3000),
        ProgressionTier(id: 5, name: "Emerald", threshold: 7000),
        ProgressionTier(id: 6, name: "Sapphire", threshold: 15000),
        ProgressionTier(id: 7, name: "Amethyst", threshold: 30000),
        ProgressionTier(id: 8, name: "Ruby", threshold: 55000),
        ProgressionTier(id: 9, name: "Platinum", threshold: 100000),
        ProgressionTier(id: 10, name: "Diamond", threshold: 180000),
        ProgressionTier(id: 11, name: "Celestial", threshold: 350000),
        ProgressionTier(id: 12, name: "Ascendant", threshold: 700000)
    ]

    static let dailyEvents: [XPEvent] = [
        XPEvent(id: "divine_liturgy", title: "Θεία Λειτουργία", value: 300, cap: 1, scope: .day, icon: "building.columns.fill", subtitle: "Όριο μία φορά την ημέρα"),
        XPEvent(id: "church_service", title: "Εσπερινός, Όρθρος, ακολουθία σε ναό", value: 100, cap: 1, scope: .day, icon: "bell.fill", subtitle: "Η παρουσία σε ναό μετρά μία φορά"),
        XPEvent(id: "mercy_work", title: "Έργο ελέους", value: 50, cap: 1, scope: .day, icon: "hands.sparkles.fill", subtitle: "Όριο μία φορά την ημέρα"),
        XPEvent(id: "fast_day", title: "Ημέρα νηστείας", value: 40, cap: 1, scope: .day, icon: "leaf.fill", subtitle: "Όριο μία φορά την ημέρα"),
        XPEvent(id: "home_service", title: "Ακολουθία στο σπίτι", value: 40, cap: 1, scope: .day, icon: "house.fill", subtitle: "Μόνο για ιδιωτική προσευχή"),
        XPEvent(id: "morning_rule", title: "Πρωινός κανόνας προσευχής", value: 35, cap: 1, scope: .day, icon: "sunrise.fill", subtitle: "Όριο μία φορά την ημέρα"),
        XPEvent(id: "evening_rule", title: "Βραδινός κανόνας προσευχής", value: 35, cap: 1, scope: .day, icon: "moon.stars.fill", subtitle: "Όριο μία φορά την ημέρα"),
        XPEvent(id: "scripture_daily", title: "Ημερήσια περικοπή Γραφής", value: 20, cap: 1, scope: .day, icon: "book.closed.fill", subtitle: "Όριο μία φορά την ημέρα"),
        XPEvent(id: "gerontikon_saying", title: "Ρήση Γεροντικού", value: 10, cap: 2, scope: .day, icon: "quote.bubble.fill", subtitle: "Όριο δύο φορές την ημέρα"),
        XPEvent(id: "review_sm2", title: "Συνεδρία επαναλήψεως", value: 10, cap: 1, scope: .day, icon: "arrow.triangle.2.circlepath", subtitle: "Όριο μία φορά την ημέρα"),
        XPEvent(id: "game_activity", title: "Δραστηριότητα παιχνιδιού", value: 5, cap: 2, scope: .day, icon: "sparkles", subtitle: "Όριο δύο φορές την ημέρα")
    ].sorted { $0.value > $1.value }

    static let milestoneEvents: [XPEvent] = [
        XPEvent(id: "section_complete", title: "Ολοκλήρωση Ενότητος", value: 75, cap: 1, scope: .once, icon: "checkmark.seal.fill", subtitle: "Μία φορά για κάθε Ενότητα", milestoneKey: "section"),
        XPEvent(id: "rung_complete", title: "Ολοκλήρωση σκαλιού", value: 250, cap: 1, scope: .once, icon: "flag.checkered", subtitle: "Μία φορά για κάθε σκαλί", milestoneKey: "rung")
    ].sorted { $0.value > $1.value }

    @Published private(set) var totalXP: Int
    @Published private var logs: [ProgressionLogEntry]

    private let defaults: UserDefaults
    private let storageKey = "klimax.progression.v1"
    private let calendar = Calendar(identifier: .gregorian)

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let save = try? JSONDecoder().decode(ProgressionSave.self, from: data) {
            let actualXP = PlayerProgressStore.shared.totalXP
            let wasEmeraldMock = save.totalXP == 8200 && save.logs.isEmpty && actualXP < 7000
            totalXP = wasEmeraldMock ? actualXP : save.totalXP
            logs = save.logs
            if wasEmeraldMock {
                self.save()
            }
        } else {
            let seed = ProgressionSave.seeded(from: PlayerProgressStore.shared.totalXP)
            totalXP = seed.totalXP
            logs = seed.logs
            if let data = try? JSONEncoder().encode(seed) {
                defaults.set(data, forKey: storageKey)
            }
        }
    }

    var currentTier: ProgressionTier {
        Self.tiers.last(where: { totalXP >= $0.threshold }) ?? Self.tiers[0]
    }

    var nextTier: ProgressionTier? {
        Self.tiers.first(where: { $0.threshold > totalXP })
    }

    var xpIntoTier: Int {
        totalXP - currentTier.threshold
    }

    var xpToNextTier: Int {
        guard let nextTier else { return 0 }
        return max(0, nextTier.threshold - totalXP)
    }

    var currentBathmos: Int {
        Self.level(forXP: totalXP)
    }

    var xpToNextBathmos: Int {
        guard currentBathmos < 100 else { return 0 }
        return max(0, Self.cumulativeXPForLevel(currentBathmos + 1) - totalXP)
    }

    var progressToNextBathmos: Double {
        guard currentBathmos < 100 else { return 1 }
        let start = Self.cumulativeXPForLevel(currentBathmos)
        let end = Self.cumulativeXPForLevel(currentBathmos + 1)
        return Double(totalXP - start) / Double(max(1, end - start))
    }

    var progressToNextTier: Double {
        guard let nextTier else { return 1 }
        let span = max(1, nextTier.threshold - currentTier.threshold)
        return Double(totalXP - currentTier.threshold) / Double(span)
    }

    @discardableResult
    func award(_ event: XPEvent, date: Date = Date()) -> Int {
        let key = scopeKey(for: event, date: date)
        logs.append(ProgressionLogEntry(eventID: event.id, scopeKey: key, title: event.title, date: date, xpAwarded: 0))
        save()
        #if DEBUG
        print("[ProgressionStore] recorded \(event.id) without XP")
        #endif
        return 0
    }

    func syncWithPlayerXP(_: Int) {
        // Legacy no-op. The journey surface no longer syncs lesson activity into XP.
    }

    func record(_ sacrament: ProgressionSacrament, date: Date = Date()) {
        logs.append(
            ProgressionLogEntry(
                eventID: sacrament.id,
                scopeKey: dayKey(for: date),
                title: sacrament.title,
                date: date,
                xpAwarded: 0,
                isSacrament: true
            )
        )
        save()
        #if DEBUG
        print("[ProgressionStore] sacrament \(sacrament.id) total \(totalXP)")
        #endif
    }

    func recentLogs(limit: Int = 30) -> [ProgressionLogEntry] {
        Array(logs.sorted { $0.date > $1.date }.prefix(limit))
    }

    private func save() {
        let save = ProgressionSave(totalXP: totalXP, logs: logs)
        guard let data = try? JSONEncoder().encode(save) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private func scopeKey(for event: XPEvent, date: Date) -> String {
        switch event.scope {
        case .day:
            return dayKey(for: date)
        case .week:
            return weekKey(for: date)
        case .once:
            return "\(event.id)_\(event.milestoneKey ?? "single")"
        }
    }

    private func dayKey(for date: Date) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(comps.year ?? 0)\(String(format: "%02d", comps.month ?? 0))\(String(format: "%02d", comps.day ?? 0))"
    }

    private func weekKey(for date: Date) -> String {
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(comps.yearForWeekOfYear ?? 0)W\(String(format: "%02d", comps.weekOfYear ?? 0))"
    }

    static func cumulativeXPForLevel(_ level: Int) -> Int {
        Int(38.5 * pow(Double(max(1, level)), 2.13))
    }

    static func level(forXP xp: Int) -> Int {
        min(100, max(1, Int(floor(pow(Double(max(0, xp)) / 38.5, 1.0 / 2.13)))))
    }
}

private func progressionNumber(_ value: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSeparator = ","
    formatter.locale = Locale(identifier: "en_US_POSIX")
    return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
}

private struct ProgressionSaying {
    let text: String
    let attribution: String
}

private func saying(for tier: ProgressionTier) -> ProgressionSaying {
    switch tier.id {
    case 5:
        return ProgressionSaying(
            text: "Ὕπαγε, κάθου εἰς τὸ κελλίον σου, καὶ τὸ κελλίον σου διδάξει σε τὰ πάντα.",
            attribution: "Ἀββᾶς Μωυσῆς"
        )
    default:
        // TODO: assign verified Gerontikon sayings for every tier when the local dataset is added.
        return ProgressionSaying(
            text: "Πρόσεχε σεαυτῷ.",
            attribution: "Γεροντικόν"
        )
    }
}

enum StreakKind: String, CaseIterable, Codable, Identifiable {
    case prayer
    case church
    case games
    case stories
    case scripture
    case didaches
    case sayings, psalter, services, prayerRope, saints

    var id: String { rawValue }

    var title: String {
        switch self {
        case .prayer: "Prayer"
        case .church: "Church"
        case .games: "Bible Path"
        case .stories: "Stories"
        case .scripture: "Scripture"
        case .didaches: "Athos Audio"
        case .sayings: "Λόγοι Αγίων"
        case .psalter: "Ψαλτήρι"
        case .services: "Ακολουθίες"
        case .prayerRope: "Κομποσχοίνι"
        case .saints: "Βίοι Αγίων"
        }
    }

    var subtitle: String {
        switch self {
        case .prayer: "Morning or evening prayer"
        case .church: "Service or liturgy"
        case .games: "Lesson or practice"
        case .stories: "Gerontikon reading"
        case .scripture: "Daily Scripture"
        case .didaches: "Homily listening"
        case .sayings: "Λόγοι που διάβασες"
        case .psalter: "Ανάγνωση Ψαλτηρίου"
        case .services: "Ανάγνωση ακολουθιών"
        case .prayerRope: "Ολοκληρωμένοι κύκλοι"
        case .saints: "Βίοι που διάβασες"
        }
    }

    var icon: String {
        switch self {
        case .prayer: "hands.sparkles.fill"
        case .church: "building.columns.fill"
        case .games: "figure.stairs"
        case .stories: "text.quote"
        case .scripture: "book.closed.fill"
        case .didaches: "waveform"
        case .sayings: "quote.bubble.fill"
        case .psalter: "book.pages.fill"
        case .services: "text.book.closed.fill"
        case .prayerRope: "circle.dotted"
        case .saints: "person.crop.square"
        }
    }

    var tint: Color {
        switch self {
        case .prayer: Color(red: 0.55, green: 0.63, blue: 1.00)
        case .church: Color(red: 0.95, green: 0.70, blue: 0.28)
        case .games: Color(red: 0.28, green: 0.78, blue: 0.50)
        case .stories: Color(red: 0.82, green: 0.55, blue: 0.26)
        case .scripture: Color(red: 0.32, green: 0.68, blue: 0.92)
        case .didaches: Color(red: 0.78, green: 0.50, blue: 1.00)
        case .sayings, .psalter, .services, .prayerRope, .saints: Paper.ink
        }
    }
}

struct StreakRecord: Codable, Hashable {
    // Corrections belong to the goal. The same reading/listening session may
    // legitimately count for another goal, or for the reader's collection.
    struct ExcludedActivity: Codable, Hashable {
        let source: GoalSource
        var completionIDs: Set<String> = []
        var listeningSeconds: [String: Double] = [:]
    }

    var current: Int = 0
    var best: Int = 0
    var lastDayStamp: Int?
    var activeDays: Set<Int> = []
    // Per day stamp progress. activeDays stays the single source of truth for
    // completed days (target met). These hold the partial progress for today.
    var dailyItems: [Int: Set<String>] = [:]   // distinct item ids counted (count metric)
    var dailySeconds: [Int: Double] = [:]      // accumulated listened seconds (minutes metric)
    var plannerCompletedDays: Set<Int> = []    // explicit completions from the Today planner
    var excludedActivity: [Int: ExcludedActivity] = [:]

    init(current: Int = 0,
         best: Int = 0,
         lastDayStamp: Int? = nil,
         activeDays: Set<Int> = [],
         dailyItems: [Int: Set<String>] = [:],
         dailySeconds: [Int: Double] = [:],
         plannerCompletedDays: Set<Int> = []) {
        self.current = current
        self.best = best
        self.lastDayStamp = lastDayStamp
        self.activeDays = activeDays
        self.dailyItems = dailyItems
        self.dailySeconds = dailySeconds
        self.plannerCompletedDays = plannerCompletedDays
    }
}

extension StreakRecord {
    enum CodingKeys: String, CodingKey {
        case current, best, lastDayStamp, activeDays, dailyItems, dailySeconds, plannerCompletedDays, excludedActivity
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        current = (try? c.decode(Int.self, forKey: .current)) ?? 0
        best = (try? c.decode(Int.self, forKey: .best)) ?? 0
        lastDayStamp = (try? c.decodeIfPresent(Int.self, forKey: .lastDayStamp)) ?? nil
        activeDays = (try? c.decode(Set<Int>.self, forKey: .activeDays)) ?? []
        dailyItems = (try? c.decode([Int: Set<String>].self, forKey: .dailyItems)) ?? [:]
        dailySeconds = (try? c.decode([Int: Double].self, forKey: .dailySeconds)) ?? [:]
        plannerCompletedDays = (try? c.decode(Set<Int>.self, forKey: .plannerCompletedDays)) ?? []
        excludedActivity = (try? c.decode([Int: ExcludedActivity].self, forKey: .excludedActivity)) ?? [:]
    }
}

enum GoalMetric: String, CaseIterable, Codable, Hashable, Identifiable {
    case count      // distinct completed items per day
    case minutes    // accumulated listening minutes per day

    var id: String { rawValue }
}

enum GoalCadenceType: String, CaseIterable, Codable, Identifiable {
    case daily
    case weekly
    case weekdays

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily: "Κάθε μέρα"
        case .weekly: "Κάθε εβδομάδα"
        case .weekdays: "Συγκεκριμένες ημέρες"
        }
    }
}

struct GoalCadence: Codable, Hashable {
    var type: GoalCadenceType
    var weekdays: Set<Int>

    static let daily = GoalCadence(type: .daily, weekdays: [])
    static let weekly = GoalCadence(type: .weekly, weekdays: [])

    // Match the Monday–Sunday rail in Today, including in Sunday-first locales.
    static var weekCalendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }

    var title: String {
        switch type {
        case .daily:
            return "Κάθε μέρα"
        case .weekly:
            return "Κάθε εβδομάδα"
        case .weekdays:
            let names = Self.weekdaySymbols
            let selected = weekdays.sorted().compactMap { names[$0] }
            return selected.isEmpty ? "Συγκεκριμένες ημέρες" : selected.joined(separator: ", ")
        }
    }

    func isScheduled(on date: Date) -> Bool {
        switch type {
        case .daily, .weekly:
            return true
        case .weekdays:
            let weekday = Calendar.current.component(.weekday, from: date)
            return weekdays.contains(weekday)
        }
    }

    static let weekdayOptions: [(value: Int, label: String)] = [
        (2, "Δευ"), (3, "Τρί"), (4, "Τετ"), (5, "Πέμ"), (6, "Παρ"), (7, "Σάβ"), (1, "Κυρ")
    ]

    private static let weekdaySymbols: [Int: String] = [
        1: "Κυρ", 2: "Δευ", 3: "Τρί", 4: "Τετ", 5: "Πέμ", 6: "Παρ", 7: "Σάβ"
    ]
}

enum GoalSource: String, CaseIterable, Codable, Identifiable {
    case manual
    case prayer
    case church
    case games
    case stories
    case scripture
    case didaches
    case sayings, psalter, services, prayerRope, saints

    var id: String { rawValue }

    var title: String {
        switch self {
        case .manual: "Προσωπικός στόχος"
        case .prayer: "Προσευχή"
        case .church: "Εκκλησιασμός"
        case .games: "Βιβλική Πορεία"
        case .stories: "Γεροντικό"
        case .scripture: "Αγία Γραφή"
        case .didaches: "Athos Audio"
        case .sayings: "Λόγοι Αγίων"
        case .psalter: "Ψαλτήρι"
        case .services: "Ακολουθίες / Λειτουργίες"
        case .prayerRope: "Κομποσχοίνι"
        case .saints: "Βίοι Αγίων"
        }
    }

    var subtitle: String {
        switch self {
        case .manual: "Το σημειώνεις εσύ όταν τελειώσεις"
        case .prayer: "Κάθε προσευχή που ολοκληρώνεις"
        case .church: "Σημείωσε την παρουσία σου στον ναό"
        case .games: "Με κάθε ολοκληρωμένο μάθημα"
        case .stories: "Με τις ιστορίες που διαβάζεις"
        case .scripture: "Με τα κεφάλαια που διαβάζεις"
        case .didaches: "Επεισόδια ή λεπτά ακρόασης"
        case .sayings: "Όταν σημειώνεις ότι διάβασες τον λόγο"
        case .psalter: "Όταν ολοκληρώνεις την ανάγνωση"
        case .services: "Ανάγνωση κειμένων, όχι παρουσία στον ναό"
        case .prayerRope: "Κάθε πλήρης κύκλος μετρά αυτόματα"
        case .saints: "Όταν σημειώνεις ότι διάβασες τον βίο"
        }
    }

    var icon: String {
        switch self {
        case .manual: "checkmark.seal.fill"
        case .prayer: "hands.sparkles.fill"
        case .church: "building.columns.fill"
        case .games: "figure.stairs"
        case .stories: "text.quote"
        case .scripture: "book.closed.fill"
        case .didaches: "waveform"
        case .sayings: "quote.bubble.fill"
        case .psalter: "book.pages.fill"
        case .services: "text.book.closed.fill"
        case .prayerRope: "circle.dotted"
        case .saints: "person.crop.square"
        }
    }

    var appKind: StreakKind? {
        switch self {
        case .manual: nil
        case .prayer: .prayer
        case .church: .church
        case .games: .games
        case .stories: .stories
        case .scripture: .scripture
        case .didaches: .didaches
        case .sayings: .sayings
        case .psalter: .psalter
        case .services: .services
        case .prayerRope: .prayerRope
        case .saints: .saints
        }
    }

    init(kind: StreakKind) {
        switch kind {
        case .prayer: self = .prayer
        case .church: self = .church
        case .games: self = .games
        case .stories: self = .stories
        case .scripture: self = .scripture
        case .didaches: self = .didaches
        case .sayings: self = .sayings
        case .psalter: self = .psalter
        case .services: self = .services
        case .prayerRope: self = .prayerRope
        case .saints: self = .saints
        }
    }

    // Sources with no in app action of their own: they advance by tapping the card.
    var isManualEntry: Bool { self == .manual || self == .church }

    // Sources where a minutes based listening target makes sense.
    var supportsMinutes: Bool { self == .didaches }
}

private enum GoalPalette {
    static let colors: [Color] = [
        Color(red: 1.00, green: 0.42, blue: 0.25),
        Color(red: 0.28, green: 0.78, blue: 0.50),
        Color(red: 0.32, green: 0.68, blue: 0.92),
        Color(red: 0.78, green: 0.50, blue: 1.00),
        Color(red: 0.95, green: 0.70, blue: 0.28),
        Color(red: 0.55, green: 0.63, blue: 1.00)
    ]

    static func color(_ index: Int) -> Color {
        colors[max(0, min(index, colors.count - 1))]
    }
}

struct StreakGoal: Codable, Hashable, Identifiable {
    // Keep a compact rule only when tracking changes. The live goal keeps
    // one UUID and one activity history for its planner rows and reminders.
    struct PriorRule: Codable, Hashable {
        let until: Date   // local midnight, exclusive
        let cadence: GoalCadence
        let tracking: ActivityTarget
    }

    struct Archive: Codable, Hashable {
        let cancelledOn: Date
        // A partial final day stays visible without becoming a missed deadline.
        let finalProgress: Int
        let lastDeadline: Date?
        // Later readings that day must not change the frozen checklist.
        var finalPrayerIDs: Set<String>?
    }

    var id: UUID = UUID()
    var title: String
    var subtitle: String
    var icon: String
    var tintIndex: Int
    var cadence: GoalCadence
    var source: GoalSource
    // Old saves did not store a start date. Keep their existing history accessible.
    var startsOn: Date?
    var record: StreakRecord = StreakRecord()
    var targetPerDay: Int = 1
    var metric: GoalMetric = .count
    var allowedItemIDs: Set<String> = []   // empty means any item of the source counts
    var archive: Archive?
    var priorRules: [PriorRule] = []
    var isArchived: Bool { archive != nil }
    var trackingRule: ActivityTarget {
        ActivityTarget(source: source, target: targetPerDay, metric: metric, allowedItemIDs: allowedItemIDs)
    }
    var selectedPrayerIDs: Set<String> { trackingRule.selectedPrayerIDs }

    /// Display a dated rule, without overwriting the live editor's settings.
    func ruleSnapshot(on date: Date) -> StreakGoal {
        guard let prior = priorRules.first(where: { date < $0.until }) else { return self }
        var goal = self
        goal.cadence = prior.cadence
        goal.source = prior.tracking.source
        goal.metric = prior.tracking.metric
        goal.targetPerDay = prior.tracking.amount
        goal.allowedItemIDs = prior.tracking.allowedItemIDs
        return goal
    }

    func ruleStart(on date: Date) -> Date? {
        priorRules.last(where: { $0.until <= date })?.until ?? startsOn
    }

    var tint: Color { Paper.ink }
    var firstScheduledDay: Date? {
        guard let startsOn else { return nil }
        for start in [startsOn] + priorRules.map(\.until) {
            for offset in 0..<7 {
                if let day = Calendar.current.date(byAdding: .day, value: offset, to: start),
                   isScheduled(on: day) { return day }
            }
        }
        return nil
    }

    func isScheduled(on date: Date) -> Bool {
        if let startsOn, Calendar.current.compare(date, to: startsOn, toGranularity: .day) == .orderedAscending {
            return false
        }
        if let archive {
            switch Calendar.current.compare(date, to: archive.cancelledOn, toGranularity: .day) {
            case .orderedDescending: return false
            case .orderedSame: return archive.finalProgress > 0
            case .orderedAscending: break
            }
        }
        return ruleSnapshot(on: date).cadence.isScheduled(on: date)
    }

    func isDue(on date: Date) -> Bool {
        if let archive {
            guard let last = archive.lastDeadline,
                  Calendar.current.compare(date, to: last, toGranularity: .day) != .orderedDescending else { return false }
        }
        return isScheduled(on: date)
    }
}

extension StreakGoal {
    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, icon, tintIndex, cadence, source, startsOn, record
        case targetPerDay, metric, allowedItemIDs, archive, priorRules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        subtitle = (try? c.decode(String.self, forKey: .subtitle)) ?? ""
        icon = (try? c.decode(String.self, forKey: .icon)) ?? "checkmark.seal.fill"
        tintIndex = (try? c.decode(Int.self, forKey: .tintIndex)) ?? 0
        cadence = (try? c.decode(GoalCadence.self, forKey: .cadence)) ?? .daily
        source = (try? c.decode(GoalSource.self, forKey: .source)) ?? .manual
        startsOn = try? c.decodeIfPresent(Date.self, forKey: .startsOn)
        record = (try? c.decode(StreakRecord.self, forKey: .record)) ?? StreakRecord()
        targetPerDay = max(1, (try? c.decode(Int.self, forKey: .targetPerDay)) ?? 1)
        metric = (try? c.decode(GoalMetric.self, forKey: .metric)) ?? .count
        allowedItemIDs = (try? c.decode(Set<String>.self, forKey: .allowedItemIDs)) ?? []
        archive = try c.decodeIfPresent(Archive.self, forKey: .archive)
        priorRules = try c.decodeIfPresent([PriorRule].self, forKey: .priorRules) ?? []
    }
}

/// A source rule independent of a goal. Empty item filters accept every item.
struct ActivityTarget: Codable, Hashable {
    var source: GoalSource = .manual
    var target: Int = 1
    var metric: GoalMetric = .count
    var allowedItemIDs: Set<String> = []
    var isAutomatic: Bool { !source.isManualEntry }
    var selectedPrayerIDs: Set<String> { source == .prayer ? allowedItemIDs : [] }
    var amount: Int { selectedPrayerIDs.isEmpty ? max(1, target) : selectedPrayerIDs.count }
}

/// Events are deduplicated by completion identity, but retain the content ID for filters.
/// Prayer sessions may repeat; reading the same chapter/story counts once per day.
struct ActivityDay: Codable {
    var completions: [String: String] = [:]
    var listeningSeconds: [String: Double] = [:]
    var playedSeconds: [String: Double]? = nil

    func progress(for rule: ActivityTarget) -> Double {
        func accepts(_ id: String) -> Bool { rule.allowedItemIDs.isEmpty || rule.allowedItemIDs.contains(id) }
        if !rule.selectedPrayerIDs.isEmpty {
            return Double(rule.selectedPrayerIDs.intersection(completions.values).count)
        }
        if rule.metric == .minutes {
            return listeningSeconds.filter { accepts($0.key) }.values.reduce(0, +) / 60
        }
        return Double(completions.values.filter(accepts).count)
    }
}

private struct StreakSave: Codable {
    var goals: [StreakGoal]
    var archivedGoals: [StreakGoal] = []
    var freezesEquipped: Int
    var lastCelebrationDay: Int?
    var activity: [String: [Int: ActivityDay]] = [:]
    var mediaCompletedPlayback: [String: Double] = [:]
    var countsDistinctPrayers = true
    static let empty = StreakSave(goals: [], freezesEquipped: 2)

    enum CodingKeys: String, CodingKey { case goals, archivedGoals, freezesEquipped, activity, mediaCompletedPlayback, lastCelebrationDay, countsDistinctPrayers }
    init(goals: [StreakGoal], freezesEquipped: Int) {
        self.goals = goals; self.freezesEquipped = freezesEquipped
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        goals = try c.decode([StreakGoal].self, forKey: .goals)
        archivedGoals = try c.decodeIfPresent([StreakGoal].self, forKey: .archivedGoals) ?? []
        freezesEquipped = try c.decode(Int.self, forKey: .freezesEquipped)
        lastCelebrationDay = try c.decodeIfPresent(Int.self, forKey: .lastCelebrationDay)
        activity = try c.decodeIfPresent([String: [Int: ActivityDay]].self, forKey: .activity) ?? [:]
        mediaCompletedPlayback = try c.decodeIfPresent([String: Double].self, forKey: .mediaCompletedPlayback) ?? [:]
        countsDistinctPrayers = try c.decodeIfPresent(Bool.self, forKey: .countsDistinctPrayers) ?? false
        if !c.contains(.activity) { seedActivityFromLegacyGoals() }
    }
    mutating func seedActivityFromLegacyGoals() {
        for goal in goals where !goal.source.isManualEntry {
            for (stamp, items) in goal.record.dailyItems {
                for id in items where !id.hasPrefix("manual:\(stamp):") { activity[goal.source.rawValue, default: [:]][stamp, default: ActivityDay()].completions[id] = id }
            }
            // Legacy minutes have no content identity; retain them in the goal record.
            // Do not invent attribution to particular homilies in the shared history.
        }
    }
}

private struct LegacyStreakSave: Codable {
    var records: [StreakKind: StreakRecord]
    var freezesEquipped: Int
}

@MainActor
final class StreakStore: ObservableObject {
    static let shared = StreakStore()

    @Published private var save: StreakSave {
        didSet { dailyTallies.removeAll(keepingCapacity: true) }
    }
    // The dashboard, calendar and seven widget entries often ask for the same day.
    private var dailyTallies: [Int: DailyGoalTally] = [:]

    private let defaults: UserDefaults
    private let storageKey = "klimax.streaks.v1"
    private var lastListeningPersist = Date.distantPast

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(StreakSave.self, from: data) {
            save = decoded
            if !decoded.countsDistinctPrayers || allGoals.contains(where: { $0.targetPerDay != $0.trackingRule.amount }) {
                migratePrayerSelections()
            }
        } else if let data = defaults.data(forKey: storageKey),
                  let legacy = try? JSONDecoder().decode(LegacyStreakSave.self, from: data) {
            save = Self.migrate(legacy)
            persist()
        } else {
            save = .empty
        }
    }

    var goals: [StreakGoal] { save.goals }
    // Calendars include history. Editors, notifications and check-ins use active goals only.
    var allGoals: [StreakGoal] { save.goals + save.archivedGoals }

    // The diary stores readings by day. The collection needs lifetime, distinct chapters.
    private var scriptureChapterCache: [String: Set<Int>]?
    var completedScriptureChapters: [String: Set<Int>] {
        if let scriptureChapterCache { return scriptureChapterCache }
        var chapters: [String: Set<Int>] = [:]
        for day in save.activity[GoalSource.scripture.rawValue, default: [:]].values {
            for id in day.completions.values {
                let parts = id.split(separator: ":")
                if parts.count == 2, let number = Int(parts[1]), number > 0 {
                    chapters[String(parts[0]), default: []].insert(number)
                }
            }
        }
        scriptureChapterCache = chapters
        return chapters
    }

    var globalCurrentStreak: Int { globalStreak(on: Date()) }

    // Future dates are for planning only. Use local calendar days so a tap
    // later today is valid, including on days with a daylight-saving change.
    static func isFuture(_ date: Date) -> Bool {
        Calendar.current.startOfDay(for: date) > Date()
    }

    // A flexible weekly quota has no daily deadline. Rebuild credit from the
    // actual goals for this date, including saves made before the all-goal rule.
    func dailyGoalTally(on date: Date) -> DailyGoalTally {
        let stamp = Self.dayStamp(date)
        if Self.isFuture(date) {
            // Never cache a preview as the actual result when midnight passes.
            return goalTally(on: date, stamp: stamp, weekly: false, preview: true)
        }
        if let cached = dailyTallies[stamp] { return cached }
        let tally = goalTally(on: date, stamp: stamp, weekly: false)
        dailyTallies[stamp] = tally
        return tally
    }

    func weeklyGoalTally(on date: Date) -> DailyGoalTally {
        goalTally(on: date, stamp: Self.dayStamp(date), weekly: true)
    }

    private func goalTally(on date: Date, stamp: Int, weekly: Bool, preview: Bool = false) -> DailyGoalTally {
        var tally = DailyGoalTally()
        for goal in allGoals where (goal.ruleSnapshot(on: date).cadence.type == .weekly) == weekly && goal.isDue(on: date) {
            tally.scheduled += 1
            if !preview && hasMetTarget(goal, on: date, stamp: stamp) { tally.completed += 1 }
        }
        return tally
    }

    // Each schedule repeats within a week. Between schedules there may be
    // months with no goals at all, so jump directly to the last archived due day.
    private func previousScheduledDay(before day: Date, calendar: Calendar, for goal: StreakGoal? = nil) -> Date? {
        for offset in 1...7 {
            guard let earlier = calendar.date(byAdding: .day, value: -offset, to: day),
                  earlier < day else { return nil }
            if goal?.isDue(on: earlier) ?? (dailyGoalTally(on: earlier).scheduled > 0) {
                return earlier
            }
        }
        // A schedule change can put more than seven days between deadlines,
        // e.g. switching from a Monday goal to a flexible weekly quota.
        let candidates = goal.map { [$0] } ?? allGoals
        var nearest: Date?
        for candidate in candidates {
            func counts(_ date: Date) -> Bool {
                (goal != nil || candidate.ruleSnapshot(on: date).cadence.type != .weekly)
                    && candidate.isDue(on: date)
            }
            if let last = candidate.archive?.lastDeadline, last < day, counts(last) {
                nearest = max(nearest ?? last, last)
            }
            for rule in candidate.priorRules.reversed() where rule.until <= day {
                if let nearest, nearest >= rule.until { break }
                for offset in 1...7 {
                    if let prior = calendar.date(byAdding: .day, value: -offset, to: rule.until), counts(prior) {
                        nearest = max(nearest ?? prior, prior)
                        break
                    }
                }
            }
        }
        return nearest
    }

    // Weekly goals do not earn a day or block its celebration. Every Sunday
    // crossed by a run must have been complete, including across long rest periods.
    private func metWeeklyDeadlines(from earlier: Date, to later: Date) -> Bool {
        let calendar = GoalCadence.weekCalendar
        guard let start = calendar.dateInterval(of: .weekOfYear, for: later)?.start, earlier < start,
              allGoals.contains(where: { goal in
                  goal.cadence.type == .weekly || goal.priorRules.contains { $0.cadence.type == .weekly }
              }) else { return true }
        var boundary = start
        while earlier < boundary {
            guard let sunday = calendar.date(byAdding: .day, value: -1, to: boundary) else { break }
            let tally = weeklyGoalTally(on: sunday)
            if tally.completed < tally.scheduled { return false }
            guard let previous = calendar.date(byAdding: .day, value: -7, to: boundary) else { break }
            boundary = previous
        }
        return true
    }

    func globalStreak(on date: Date) -> Int {
        // A rest day preserves the run. Today's deadline is still open.
        let calendar = Calendar.current
        var day = calendar.startOfDay(for: date)
        var count = dailyGoalTally(on: day).isComplete ? 1 : 0
        while let previous = previousScheduledDay(before: day, calendar: calendar),
              dailyGoalTally(on: previous).isComplete,
              metWeeklyDeadlines(from: previous, to: day) {
            count += 1
            day = previous
        }
        return count
    }

    var globalBestStreak: Int {
        let calendar = Calendar.current
        let reference = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        let today = Self.dayStamp(Date())
        var candidates = Set<Int>()
        for goal in allGoals where goal.cadence.type != .weekly || goal.priorRules.contains(where: { $0.cadence.type != .weekly }) {
            candidates.formUnion(goal.record.activeDays)
            candidates.formUnion(goal.record.plannerCompletedDays)
            candidates.formUnion(goal.record.dailyItems.keys)
            candidates.formUnion(goal.record.dailySeconds.keys)
            let sources = Set(goal.priorRules.map(\.tracking.source) + [goal.source])
            for source in sources {
                if let activity = save.activity[source.rawValue] { candidates.formUnion(activity.keys) }
            }
        }
        var previous: Int?
        var run = 0
        var best = 0
        for stamp in candidates.sorted() where stamp <= today {
            guard let day = calendar.date(byAdding: .day, value: stamp, to: reference),
                  dailyGoalTally(on: day).isComplete else { continue }
            if let previous, let due = previousScheduledDay(before: day, calendar: calendar),
               Self.dayStamp(due) == previous, metWeeklyDeadlines(from: due, to: day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = stamp
        }
        return best
    }

    var completedToday: Bool { dailyGoalTally(on: Date()).isComplete }

    var completedGoalsToday: Int {
        save.goals.filter { isDoneToday($0) }.count
    }

    /// Past-day views never include later activity.
    static func periodStamps(on date: Date, weekly: Bool) -> [Int] {
        let end = dayStamp(date)
        guard weekly, let start = GoalCadence.weekCalendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [end] }
        return Array(dayStamp(start)...end)
    }

    func completedItemIDs(for source: GoalSource, on date: Date,
                          weekly: Bool = false, since: Date? = nil) -> Set<String> {
        guard let days = save.activity[source.rawValue] else { return [] }
        let start = since.map(Self.dayStamp) ?? Int.min
        return Self.periodStamps(on: date, weekly: weekly).reduce(into: Set<String>()) { ids, stamp in
            if stamp >= start, let day = days[stamp] { ids.formUnion(day.completions.values) }
        }
    }

    func activityProgress(_ rule: ActivityTarget, on date: Date, weekly: Bool = false, since: Date? = nil) -> Int {
        guard rule.isAutomatic else { return 0 }
        if !rule.selectedPrayerIDs.isEmpty {
            let completed = completedItemIDs(for: .prayer, on: date, weekly: weekly, since: since)
            return rule.selectedPrayerIDs.intersection(completed).count
        }
        let days = save.activity[rule.source.rawValue] ?? [:]
        let start = since.map(Self.dayStamp) ?? Int.min
        let stamps = Self.periodStamps(on: date, weekly: weekly).filter { $0 >= start }
        return Int(stamps.reduce(0.0) { $0 + (days[$1]?.progress(for: rule) ?? 0) })
    }

    private func activity(for goal: StreakGoal, stamp: Int) -> ActivityDay? {
        guard var day = save.activity[goal.source.rawValue]?[stamp] else { return nil }
        if let excluded = goal.record.excludedActivity[stamp], excluded.source == goal.source {
            for id in excluded.completionIDs { day.completions.removeValue(forKey: id) }
            for (id, seconds) in excluded.listeningSeconds {
                day.listeningSeconds[id] = max(0, (day.listeningSeconds[id] ?? 0) - seconds)
            }
        }
        return day
    }

    private func stamps(for goal: StreakGoal, through date: Date) -> [Int] {
        let start = goal.ruleStart(on: date).map(Self.dayStamp) ?? Int.min
        let weekly = goal.ruleSnapshot(on: date).cadence.type == .weekly
        return Self.periodStamps(on: date, weekly: weekly).filter { $0 >= start }
    }

    private func periodEnd(for goal: StreakGoal, on date: Date) -> Date {
        guard goal.ruleSnapshot(on: date).cadence.type == .weekly,
              let week = GoalCadence.weekCalendar.dateInterval(of: .weekOfYear, for: date) else { return date }
        let nextRule = goal.priorRules.first { date < $0.until }?.until
        return min(nextRule ?? week.end, week.end).addingTimeInterval(-1)
    }

    // A named prayer counts once in the entire period, across the reader,
    // explicit checkmarks and older per-goal records. Old anonymous taps are
    // kept as separate units instead of guessing which prayer the reader meant.
    private func prayerProgress(for goal: StreakGoal, through date: Date) -> (ids: Set<String>, unassigned: Int) {
        let goal = goal.ruleSnapshot(on: date)
        let selected = goal.selectedPrayerIDs
        guard !selected.isEmpty, goal.isScheduled(on: date) else { return ([], 0) }
        if let archive = goal.archive, let ids = archive.finalPrayerIDs,
           Calendar.current.isDate(date, inSameDayAs: archive.cancelledOn) {
            return (ids, max(0, archive.finalProgress - ids.count))
        }
        var ids = Set<String>()
        var unassigned = 0
        for stamp in stamps(for: goal, through: date) {
            if let day = activity(for: goal, stamp: stamp) { ids.formUnion(day.completions.values) }
            let prefix = "manual:\(stamp):prayer:"
            for item in goal.record.dailyItems[stamp] ?? [] {
                if item.hasPrefix(prefix) {
                    ids.insert(String(item.dropFirst(prefix.count)))
                } else if item.hasPrefix("manual:\(stamp):") {
                    unassigned += 1
                } else {
                    ids.insert(item)
                }
            }
        }
        ids.formIntersection(selected)
        return (ids, unassigned)
    }

    func completedPrayerIDs(for goal: StreakGoal, on date: Date) -> Set<String> {
        prayerProgress(for: goal, through: date).ids
    }

    func unassignedPrayerCount(for goal: StreakGoal, on date: Date) -> Int {
        prayerProgress(for: goal, through: date).unassigned
    }

    func progressToday(_ goal: StreakGoal, date: Date = Date()) -> Int {
        let goal = goal.ruleSnapshot(on: date)
        guard goal.isScheduled(on: date) else { return 0 }
        if let archive = goal.archive, Calendar.current.isDate(date, inSameDayAs: archive.cancelledOn) {
            return archive.finalProgress
        }
        if !goal.selectedPrayerIDs.isEmpty {
            let progress = prayerProgress(for: goal, through: date)
            // Legacy taps may overlap the named sessions. Never stack them.
            return min(targetToday(goal), max(progress.ids.count, progress.unassigned))
        }
        let stamps = stamps(for: goal, through: date)
        if !goal.record.plannerCompletedDays.isDisjoint(with: stamps) { return targetToday(goal) }
        let rule = goal.trackingRule
        let amount = stamps.reduce(0.0) { total, stamp in
            let shared = rule.isAutomatic ? (activity(for: goal, stamp: stamp)?.progress(for: rule) ?? 0) : 0
            if goal.metric == .minutes {
                return total + (goal.record.dailySeconds[stamp] ?? 0) / 60 + shared
            }
            // Legacy automatic IDs may already be in the shared activity log.
            // A manual check-in is additional work local to this goal only.
            let items = goal.record.dailyItems[stamp] ?? []
            let manual = items.filter { $0.hasPrefix("manual:\(stamp):") }.count
            return total + Double(manual) + max(Double(items.count - manual), shared)
        }
        return Int(amount)
    }

    func isManuallyCompleted(_ goal: StreakGoal, on date: Date) -> Bool {
        !goal.record.plannerCompletedDays.isDisjoint(with: stamps(for: goal, through: date))
    }

    func targetToday(_ goal: StreakGoal) -> Int {
        goal.trackingRule.amount
    }

    func isDoneToday(_ goal: StreakGoal) -> Bool {
        isDone(goal, on: Date())
    }

    // A period total is also used to suppress reminders and populate future
    // widget timelines. A future calendar preview must not show it as a check-in.
    func isDone(_ goal: StreakGoal, on date: Date) -> Bool {
        guard goal.isScheduled(on: date) else { return false }
        return hasMetTarget(goal, on: date, stamp: Self.dayStamp(date))
    }

    private func hasMetTarget(_ goal: StreakGoal, on date: Date, stamp: Int) -> Bool {
        if goal.record.activeDays.contains(stamp) { return true }
        let goal = goal.ruleSnapshot(on: date)
        if goal.cadence.type == .weekly,
           !goal.record.activeDays.isDisjoint(with: stamps(for: goal, through: date)) { return true }
        // One recorded activity can finish multiple linked goals in the same update.
        return progressToday(goal, date: date) >= targetToday(goal)
    }

    func goalStatuses(on date: Date) -> [(goal: StreakGoal, isDone: Bool)] {
        let preview = Self.isFuture(date)
        return allGoals.filter { $0.isScheduled(on: date) }.map {
            ($0.ruleSnapshot(on: date), !preview && isDone($0, on: date))
        }
    }

    struct GoalDay {
        let date: Date
        let scheduled: Bool
        let weekly: Bool
        let amount: Int
        let target: Int
        let completed: Bool

        /// A weekly calendar cell represents only the amount added on that date.
        var calendarProgress: Double? {
            guard scheduled else { return nil }
            return min(1, max(0, Double(amount) / Double(max(1, target))))
        }
    }

    static func profileDays(ending date: Date) -> [Date] {
        let calendar = Calendar.current
        return (-6...0).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: date).map(calendar.startOfDay(for:))
        }
    }

    static let profilePeriodLimit = 7

    /// The profile card follows the goal's schedule. Each weekly quota gets
    /// one result as of the last applicable date, even in a partial week.
    func profilePeriods(for goal: StreakGoal, through date: Date) -> [GoalDay] {
        let calendar = GoalCadence.weekCalendar
        let end = calendar.startOfDay(for: min(date, Date()))
        guard var before = calendar.date(byAdding: .day, value: 1, to: end) else { return [] }
        let start = goal.startsOn.map(calendar.startOfDay(for:)) ?? .distantPast
        var periods: [GoalDay] = []
        var lastWeeklyStart: Date?
        while periods.count < Self.profilePeriodLimit, before > start,
              let day = previousScheduledDay(before: before, calendar: calendar, for: goal),
              day >= start, day < before {
            before = day
            let rule = goal.ruleSnapshot(on: day)
            guard rule.cadence.type == .weekly else {
                periods.append(profileDay(for: goal, on: day))
                continue
            }
            guard let week = calendar.dateInterval(of: .weekOfYear, for: day) else { break }
            // Preserve any daily opportunities preceding a midweek change.
            before = max(week.start, goal.ruleStart(on: day) ?? week.start)
            guard lastWeeklyStart != week.start else { continue }
            lastWeeklyStart = week.start
            let done = isDone(goal, on: day)
            let target = targetToday(rule)
            periods.append(GoalDay(date: day, scheduled: true, weekly: true,
                                   amount: done ? target : progressToday(goal, date: day),
                                   target: target, completed: done))
        }
        return periods.reversed()
    }

    func profileDay(for goal: StreakGoal, on date: Date) -> GoalDay {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        let rule = goal.ruleSnapshot(on: day)
        let weekly = rule.cadence.type == .weekly
        let target = targetToday(rule)
        guard goal.isScheduled(on: day) else {
            return GoalDay(date: day, scheduled: false, weekly: weekly, amount: 0, target: target, completed: false)
        }
        if Self.isFuture(day) {
            return GoalDay(date: day, scheduled: true, weekly: weekly, amount: 0, target: target, completed: false)
        }
        if !weekly {
            let done = isDone(goal, on: day)
            return GoalDay(date: day, scheduled: true, weekly: false,
                           amount: done ? target : progressToday(goal, date: day), target: target, completed: done)
        }

        // A weekly dot marks new credit on this day. Compare cumulative totals
        // only within the same week and rule, including partial starting weeks.
        func cumulative(_ date: Date) -> Int {
            max(progressToday(goal, date: date), isDone(goal, on: date) ? target : 0)
        }
        var amount = cumulative(day)
        if stamps(for: goal, through: day).count > 1,
           let previous = calendar.date(byAdding: .day, value: -1, to: day) {
            amount = max(0, amount - cumulative(previous))
        }
        return GoalDay(date: day, scheduled: true, weekly: true,
                       amount: amount, target: target, completed: amount > 0)
    }

    func weekStatus(for goalID: UUID? = nil, date: Date = Date()) -> [(date: Date, isActive: Bool, isToday: Bool)] {
        let calendar = GoalCadence.weekCalendar
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        let days = goalID.flatMap { id in allGoals.first(where: { $0.id == id })?.record.activeDays }
        let actualToday = Self.dayStamp(Date())
        return (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: start) ?? date
            let stamp = Self.dayStamp(day)
            let active = stamp <= actualToday && (days?.contains(stamp) ?? dailyGoalTally(on: day).isComplete)
            return (day, active, stamp == actualToday)
        }
    }

    func recordPrayer(itemID: String, categoryID: String, occurrenceID: String, date: Date = Date()) {
        record(.prayer, itemID: itemID, occurrenceID: occurrenceID, date: date)
        if categoryID == "psaltirion" {
            record(.psalter, itemID: itemID, date: date)
        } else if ["akolouthiai", "orologion", "theotokos", "parakliseis", "megali-evdomada", "mystiria"].contains(categoryID) {
            record(.services, itemID: itemID, date: date)
        }
    }

    /// Record once at the activity boundary, even when no goal exists yet.
    func record(_ kind: StreakKind, itemID: String, occurrenceID: String? = nil, date: Date = Date()) {
        guard !itemID.isEmpty, !Self.isFuture(date) else { return }
        let stamp = Self.dayStamp(date)
        let source = GoalSource(kind: kind)
        let eventID = occurrenceID.map { "session:\($0)" } ?? itemID
        var day = save.activity[source.rawValue]?[stamp] ?? ActivityDay()
        guard day.completions[eventID] == nil else { return }
        if kind == .scripture { scriptureChapterCache = nil }
        day.completions[eventID] = itemID
        save.activity[source.rawValue, default: [:]][stamp] = day
        for index in save.goals.indices where save.goals[index].ruleSnapshot(on: date).source == source {
            finalizeIfComplete(index: index, date: date, celebrate: true)
        }
        persist()
    }

    // Persist the ledger even with no listening goal. One publication per five
    // seconds keeps per-second player callbacks from invalidating the whole planner.
    private var pendingListening: [Int: [String: Double]] = [:]
    private var pendingPlayback: [Int: [String: Double]] = [:]
    func addListeningSeconds(_ delta: Double, itemID: String, playbackSeconds: Double? = nil, date: Date = Date()) {
        guard delta.isFinite, delta > 0, delta <= 5, !itemID.isEmpty, !Self.isFuture(date) else { return }
        let played = playbackSeconds ?? delta
        guard played.isFinite, played > 0, played <= 10 else { return }
        pendingListening[Self.dayStamp(date), default: [:]][itemID, default: 0] += delta
        pendingPlayback[Self.dayStamp(date), default: [:]][itemID, default: 0] += played
        if date.timeIntervalSince(lastListeningPersist) >= 5 {
            flushListeningProgress(date: date)
        }
    }

    func flushListeningProgress(date: Date = Date()) {
        guard !pendingListening.isEmpty else { return }
        var next = save
        for (stamp, items) in pendingListening {
            for (id, seconds) in items {
                var day = next.activity[GoalSource.didaches.rawValue]?[stamp] ?? ActivityDay()
                day.listeningSeconds[id, default: 0] += seconds
                var played = day.playedSeconds ?? [:]
                played[id, default: 0] += pendingPlayback[stamp]?[id] ?? 0
                day.playedSeconds = played
                next.activity[GoalSource.didaches.rawValue, default: [:]][stamp] = day
            }
        }
        let affectedDays = pendingListening.keys.sorted()
        pendingListening.removeAll()
        pendingPlayback.removeAll()
        save = next
        lastListeningPersist = date
        let calendar = Calendar.current
        let reference = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        for stamp in affectedDays {
            guard let activityDate = calendar.date(byAdding: .day, value: stamp, to: reference) else { continue }
            for index in save.goals.indices where save.goals[index].ruleSnapshot(on: activityDate).source == .didaches {
                finalizeIfComplete(index: index, date: activityDate, celebrate: calendar.isDate(activityDate, inSameDayAs: date))
            }
        }
        persist()
    }

    /// Seeking to the end must not count as listening to a whole episode.
    @discardableResult
    func recordMediaCompletion(itemID: String, duration: Double, date: Date = Date()) -> Bool {
        guard duration.isFinite, duration > 0, !Self.isFuture(date) else { return false }
        let stamp = Self.dayStamp(date)
        if save.activity[GoalSource.didaches.rawValue]?[stamp]?.completions[itemID] != nil { return true }
        let pending = pendingPlayback.filter { $0.key <= stamp }.values.reduce(0.0) { $0 + ($1[itemID] ?? 0) }
        let played = (save.activity[GoalSource.didaches.rawValue] ?? [:])
            .filter { $0.key <= stamp }.values.reduce(0.0) { $0 + ($1.playedSeconds?[itemID] ?? 0) }
        guard played + pending - (save.mediaCompletedPlayback[itemID] ?? 0) >= duration * 0.9 else { return false }
        flushListeningProgress(date: date)
        save.mediaCompletedPlayback[itemID] = played + pending
        record(.didaches, itemID: itemID, date: date)
        return true
    }

    func refreshForCurrentDate() {
        dailyTallies.removeAll(keepingCapacity: true)
        objectWillChange.send()
    }

    // An explicit tap adds one unit, even for goals that also track in-app activity.
    @discardableResult
    func record(goalID: UUID, date: Date = Date(), celebrate: Bool = true) -> StreakGoal? {
        guard !Self.isFuture(date) else { return nil }
        let today = Self.dayStamp(date)
        guard let index = save.goals.firstIndex(where: { $0.id == goalID }) else { return nil }
        guard save.goals[index].isScheduled(on: date) else { return save.goals[index] }
        let rule = save.goals[index].ruleSnapshot(on: date)
        guard rule.metric == .count else { return save.goals[index] }
        if isDone(save.goals[index], on: date) { return save.goals[index] }
        let selected = rule.selectedPrayerIDs
        guard selected.count <= 1 else { return save.goals[index] }
        var items = save.goals[index].record.dailyItems[today] ?? []
        let item = selected.first.map { "prayer:\($0)" } ?? UUID().uuidString
        items.insert("manual:\(today):\(item)")
        save.goals[index].record.dailyItems[today] = items
        finalizeIfComplete(index: index, date: date, celebrate: celebrate)
        persist()
        return save.goals[index]
    }

    func canUndoCheckIn(_ goal: StreakGoal, on date: Date) -> Bool {
        guard !Self.isFuture(date) else { return false }
        let goal = goal.ruleSnapshot(on: date)
        guard !goal.isArchived, goal.selectedPrayerIDs.count <= 1 else { return false }
        if isManuallyCompleted(goal, on: date) { return true }
        guard lastManualCheckIn(for: goal, on: date) != nil else { return false }
        if let id = goal.selectedPrayerIDs.first {
            // A later reader session may have independently confirmed a tap.
            // Only the explicit prayer checklist can uncheck both together.
            return !stamps(for: goal, through: date).contains {
                activity(for: goal, stamp: $0)?.completions.values.contains(id) == true
            }
        }
        return true
    }

    // Both surfaces act on the live record. An automatic activity is never a manual tap.
    func toggleCheckIn(goalID: UUID, on date: Date = Date(), celebrate: Bool = true) {
        guard !Self.isFuture(date), let goal = goals.first(where: { $0.id == goalID })?.ruleSnapshot(on: date),
              goal.isScheduled(on: date) else { return }
        guard goal.selectedPrayerIDs.count <= 1 else { return }
        if isManuallyCompleted(goal, on: date) {
            setPlannerCompletion(goalID: goalID, completed: false, date: date)
        } else if isDone(goal, on: date) {
            undoManualCheckIn(goalID: goalID, on: date)
        } else if goal.metric == .minutes {
            // Tapping a time goal confirms the duration without inventing playback events.
            setPlannerCompletion(goalID: goalID, completed: true, date: date, celebrate: celebrate)
        } else {
            record(goalID: goalID, date: date, celebrate: celebrate)
        }
    }

    /// A named correction is local to this goal. Remove only the sessions
    /// already seen for this prayer, so a later reading can count again.
    func togglePrayerCheckIn(goalID: UUID, itemID: String, on date: Date, celebrate: Bool = true) {
        guard !Self.isFuture(date), let index = save.goals.firstIndex(where: { $0.id == goalID }) else { return }
        var goal = save.goals[index].ruleSnapshot(on: date)
        guard goal.isScheduled(on: date), goal.selectedPrayerIDs.contains(itemID) else { return }
        let period = stamps(for: goal, through: date)
        if completedPrayerIDs(for: goal, on: date).contains(itemID) {
            for stamp in period {
                goal.record.dailyItems[stamp]?.remove("manual:\(stamp):prayer:\(itemID)")
                goal.record.dailyItems[stamp]?.remove(itemID)
                excludeActivity(for: &goal, stamp: stamp, itemID: itemID)
            }
            save.goals[index].record = goal.record
            repairAfterUndo(index: index, from: period.first ?? Self.dayStamp(date), on: date)
        } else {
            let stamp = Self.dayStamp(date)
            goal.record.dailyItems[stamp, default: []].insert("manual:\(stamp):prayer:\(itemID)")
            save.goals[index].record = goal.record
            finalizeIfComplete(index: index, date: date, celebrate: celebrate)
        }
        persist()
    }

    func lastManualCheckIn(for goal: StreakGoal, on date: Date) -> (stamp: Int, id: String)? {
        let goal = goal.ruleSnapshot(on: date)
        guard goal.metric == .count, goal.isScheduled(on: date) else { return nil }
        var named: (stamp: Int, id: String)?
        for stamp in stamps(for: goal, through: date).reversed() {
            for id in goal.record.dailyItems[stamp] ?? [] where id.hasPrefix("manual:\(stamp):") {
                if !id.hasPrefix("manual:\(stamp):prayer:") { return (stamp, id) }
                if named == nil { named = (stamp, id) }
            }
        }
        return named
    }

    func undoManualCheckIn(goalID: UUID, on date: Date) {
        guard !Self.isFuture(date), let index = save.goals.firstIndex(where: { $0.id == goalID }) else { return }
        let goal = save.goals[index]
        guard !isManuallyCompleted(goal, on: date), let entry = lastManualCheckIn(for: goal, on: date) else { return }
        save.goals[index].record.dailyItems[entry.stamp]?.remove(entry.id)

        repairAfterUndo(index: index, from: entry.stamp, on: date)
        persist()
    }

    private func excludeActivity(for goal: inout StreakGoal, stamp: Int, itemID: String? = nil) {
        guard let day = save.activity[goal.source.rawValue]?[stamp] else { return }
        var excluded = goal.record.excludedActivity[stamp] ?? .init(source: goal.source)
        if excluded.source != goal.source { excluded = .init(source: goal.source) }
        let allowed = goal.allowedItemIDs
        if goal.metric == .minutes {
            for (id, seconds) in day.listeningSeconds where allowed.isEmpty || allowed.contains(id) {
                excluded.listeningSeconds[id] = seconds
            }
        } else {
            for (event, item) in day.completions where allowed.isEmpty || allowed.contains(item) {
                if itemID == nil || item == itemID { excluded.completionIDs.insert(event) }
            }
        }
        goal.record.excludedActivity[stamp] = excluded
    }

    /// Clear a single scheduled day or one flexible weekly quota, even after
    /// stopping the goal. The shared reading and listening ledger stays intact.
    func clearGoalProgress(goalID: UUID, on date: Date) {
        guard !Self.isFuture(date) else { return }
        flushListeningProgress()
        guard var goal = allGoals.first(where: { $0.id == goalID }),
              goal.isScheduled(on: date) else { return }
        let end = min(periodEnd(for: goal, on: date), Date())
        var history = goal.ruleSnapshot(on: date)
        let period = stamps(for: goal, through: min(end, goal.archive?.cancelledOn ?? end))
        for stamp in period {
            history.record.dailyItems.removeValue(forKey: stamp)
            history.record.dailySeconds.removeValue(forKey: stamp)
            excludeActivity(for: &history, stamp: stamp)
        }
        goal.record = history.record
        goal.record.activeDays.subtract(period)
        goal.record.plannerCompletedDays.subtract(period)
        if let archive = goal.archive, period.contains(Self.dayStamp(archive.cancelledOn)) {
            setArchive(for: &goal, on: archive.cancelledOn, progress: 0)
        }
        refreshStats(for: &goal)
        if let index = save.goals.firstIndex(where: { $0.id == goalID }) {
            save.goals[index] = goal
        } else if let index = save.archivedGoals.firstIndex(where: { $0.id == goalID }) {
            if goal.archive == nil { save.archivedGoals.remove(at: index) }
            else { save.archivedGoals[index] = goal }
        }
        StreakCelebrationCenter.shared.cancelPending(for: goalID)
        persist()
    }

    private func refreshStats(for goal: inout StreakGoal) {
        goal.record.lastDayStamp = goal.record.activeDays.max()
        goal.record.current = currentStreak(for: goal)
        goal.record.best = bestStreak(for: goal)
    }

    private func repairAfterUndo(index: Int, from first: Int, on date: Date) {
        // An edit on a past date can move the day a weekly target was reached.
        let goal = save.goals[index]
        let calendar = GoalCadence.weekCalendar
        let day = calendar.startOfDay(for: date)
        let lastStamp = Self.dayStamp(min(periodEnd(for: goal, on: day), Date()))
        guard first <= lastStamp else { return }
        let affected = first...lastStamp
        save.goals[index].record.activeDays.subtract(affected)
        for stamp in affected {
            if let candidate = calendar.date(byAdding: .day, value: stamp - Self.dayStamp(day), to: day) {
                finalizeIfComplete(index: index, date: candidate, celebrate: false)
            }
        }
        save.goals[index].record.lastDayStamp = save.goals[index].record.activeDays.max()
        save.goals[index].record.current = currentStreak(for: save.goals[index])
        if !isDone(save.goals[index], on: date) {
            StreakCelebrationCenter.shared.cancelPending(for: goal.id)
        }
        if goal.record.activeDays != save.goals[index].record.activeDays {
            save.goals[index].record.best = bestStreak(for: save.goals[index])
        }
    }

    // Undo may have removed a new personal best. Compare consecutive
    // scheduled dates (or week starts), skipping unscheduled weekdays.
    private func bestStreak(for goal: StreakGoal) -> Int {
        let calendar = GoalCadence.weekCalendar
        let reference = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        var previous: Int?
        var previousWasWeekly = false
        var run = 0
        var best = 0
        for stamp in goal.record.activeDays.sorted() {
            guard let day = calendar.date(byAdding: .day, value: stamp, to: reference),
                  goal.isScheduled(on: day) else { continue }
            let goal = goal.ruleSnapshot(on: day)
            let weekly = goal.cadence.type == .weekly
            if previousWasWeekly != weekly { previous = nil }
            previousWasWeekly = weekly
            var current = stamp
            var distance = 1
            if weekly, let week = calendar.dateInterval(of: .weekOfYear, for: day) {
                current = Self.dayStamp(week.start)
                distance = 7
            } else if goal.cadence.type == .weekdays {
                let weekday = calendar.component(.weekday, from: day)
                distance = (1...7).first { goal.cadence.weekdays.contains((weekday + 6 - $0) % 7 + 1) } ?? 1
            }
            if previous == current { continue }
            run = previous == current - distance ? run + 1 : 1
            best = max(best, run)
            previous = current
        }
        return best
    }

    /// Keeps an explicitly linked Today item and its Goal in one reversible state.
    func setPlannerCompletion(goalID: UUID, completed: Bool, date: Date = Date(), celebrate: Bool = false) {
        guard !Self.isFuture(date) else { return }
        let stamp = Self.dayStamp(date)
        guard let index = save.goals.firstIndex(where: { $0.id == goalID }) else { return }
        let goal = save.goals[index].ruleSnapshot(on: date)
        guard goal.isScheduled(on: date) else { return }
        if !goal.selectedPrayerIDs.isEmpty {
            guard goal.selectedPrayerIDs.count == 1 else { return }
            if completed { record(goalID: goalID, date: date, celebrate: celebrate) }
            else { undoManualCheckIn(goalID: goalID, on: date) }
            return
        }
        if completed {
            save.goals[index].record.plannerCompletedDays.insert(stamp)
            finalizeIfComplete(index: index, date: date, celebrate: celebrate)
        } else {
            let period = stamps(for: goal, through: date)
            save.goals[index].record.plannerCompletedDays.subtract(period)
            repairAfterUndo(index: index, from: period.first ?? stamp, on: date)
        }
        persist()
    }

    // When today's progress reaches the target, mark the day complete once and
    // recompute the streak. Celebration fires only on this crossing.
    private func finalizeIfComplete(index: Int, date: Date, celebrate: Bool) {
        guard !Self.isFuture(date) else { return }
        let today = Self.dayStamp(date)
        var goal = save.goals[index].ruleSnapshot(on: date)
        guard goal.isScheduled(on: date),
              goal.record.activeDays.isDisjoint(with: stamps(for: goal, through: date)) else { return }
        guard progressToday(goal, date: date) >= targetToday(goal) else { return }
        goal.record.activeDays.insert(today)
        goal.record.current = currentStreak(for: goal, date: date)
        goal.record.best = max(goal.record.best, goal.record.current)
        goal.record.lastDayStamp = today
        save.goals[index].record = goal.record
        if celebrate, goal.cadence.type != .weekly, completedGoalCountForCelebration(on: date) != nil {
            StreakCelebrationCenter.shared.showDay(in: self, date: date, finishingGoalID: goal.id)
        }
    }

    private func completedGoalCountForCelebration(on date: Date) -> Int? {
        guard save.lastCelebrationDay != Self.dayStamp(date) else { return nil }
        let tally = dailyGoalTally(on: date)
        return tally.isComplete ? tally.scheduled : nil
    }

    // Recheck after the animation or sheet dismissal. An interrupted check-in
    // must not consume today's one celebration.
    fileprivate func takeDailyCelebration(on date: Date) -> StreakCelebration? {
        guard let total = completedGoalCountForCelebration(on: date) else { return nil }
        let streak = globalStreak(on: date)
        guard streak > 0 else { return nil }
        save.lastCelebrationDay = Self.dayStamp(date)
        persist()
        return StreakCelebration(goalCount: total, count: streak)
    }

    @discardableResult
    func addGoal(title: String,
                 subtitle: String,
                 cadence: GoalCadence,
                 source: GoalSource,
                 icon: String,
                 tintIndex: Int,
                 targetPerDay: Int = 1,
                 metric: GoalMetric = .count,
                 allowedItemIDs: Set<String> = [],
                 startsOn: Date = Date()) -> StreakGoal? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var goal = StreakGoal(
            title: trimmed,
            subtitle: subtitle.trimmingCharacters(in: .whitespacesAndNewlines),
            icon: icon,
            tintIndex: tintIndex,
            cadence: cadence,
            source: source,
            startsOn: Calendar.current.startOfDay(for: startsOn),
            targetPerDay: max(1, targetPerDay),
            metric: source.supportsMinutes ? metric : .count,
            allowedItemIDs: allowedItemIDs
        )
        goal.targetPerDay = targetToday(goal)
        save.goals.insert(goal, at: 0)
        let now = Date()
        if !Calendar.current.isDateInToday(startsOn) && startsOn < now {
            finalizeIfComplete(index: 0, date: startsOn, celebrate: false)
        }
        finalizeIfComplete(index: 0, date: now, celebrate: false)
        persist()
        return save.goals[0]
    }

    func updateGoal(_ updated: StreakGoal, date: Date = Date()) {
        guard let index = save.goals.firstIndex(where: { $0.id == updated.id }) else { return }
        let old = save.goals[index]
        var goal = updated
        goal.title = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !goal.title.isEmpty else { return }
        if !goal.source.supportsMinutes { goal.metric = .count }
        goal.targetPerDay = targetToday(goal)
        goal.record = old.record
        goal.priorRules = old.priorRules
        let changedRule = old.source != goal.source || old.metric != goal.metric || old.allowedItemIDs != goal.allowedItemIDs
        let recompute = changedRule || old.targetPerDay != goal.targetPerDay || old.cadence != goal.cadence
        if recompute {
            // A weekly quota is edited as one period. Switching between
            // cadences starts today and cannot absorb earlier daily entries.
            let calendar = GoalCadence.weekCalendar
            let sameWeek = old.cadence.type == .weekly && goal.cadence.type == .weekly
            let start = sameWeek ? calendar.dateInterval(of: .weekOfYear, for: date)?.start : nil
            let boundary = max(start ?? calendar.startOfDay(for: date), old.priorRules.last?.until ?? .distantPast)
            if boundary <= date, old.priorRules.last?.until != boundary,
               old.startsOn.map({ calendar.startOfDay(for: $0) < boundary }) ?? true {
                goal.priorRules.append(.init(until: boundary, cadence: old.cadence, tracking: old.trackingRule))
            }
            let first = Self.dayStamp(boundary)
            let period = Self.periodStamps(on: date, weekly: sameWeek).filter { $0 >= first }
            goal.record.activeDays.subtract(period)
            goal.record.plannerCompletedDays.subtract(period)
            if changedRule {
                for day in period {
                    if !old.selectedPrayerIDs.isEmpty, !goal.selectedPrayerIDs.isEmpty {
                        let prefix = "manual:\(day):prayer:"
                        let kept = goal.selectedPrayerIDs
                        goal.record.dailyItems[day] = goal.record.dailyItems[day]?.filter {
                            kept.contains($0) || ($0.hasPrefix(prefix) && kept.contains(String($0.dropFirst(prefix.count))))
                        }
                    } else {
                        goal.record.dailyItems.removeValue(forKey: day)
                    }
                    goal.record.dailySeconds.removeValue(forKey: day)
                }
            }
            refreshStats(for: &goal)
        }
        save.goals[index] = goal
        finalizeIfComplete(index: index, date: date, celebrate: false)
        persist()
    }

    func deleteGoal(_ goal: StreakGoal, on date: Date = Date()) {
        guard let index = save.goals.firstIndex(where: { $0.id == goal.id }) else { return }
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        var ended = save.goals[index]
        let done = isDone(ended, on: day)
        let amount = max(progressToday(ended, date: day), done ? targetToday(ended) : 0)
        setArchive(for: &ended, on: day, progress: amount)
        var updated = save
        updated.goals.remove(at: index)
        if ended.isArchived { updated.archivedGoals.append(ended) }
        save = updated
        StreakCelebrationCenter.shared.cancelPending(for: goal.id)
        persist()
    }

    private func setArchive(for goal: inout StreakGoal, on day: Date, progress: Int) {
        // The stopping day is a deadline only if the goal was actually met.
        // Look up the previous due date without the old cancellation boundary.
        goal.archive = nil
        let last = progress >= targetToday(goal) ? day :
            previousScheduledDay(before: day, calendar: .current, for: goal)
        if last != nil || progress > 0 {
            var checked: Set<String>?
            if !goal.selectedPrayerIDs.isEmpty {
                let ids = completedPrayerIDs(for: goal, on: day)
                // Older archives retained only the amount. If the journal
                // contains more names now, the original ones are unknown.
                checked = ids.count <= progress ? ids : []
            }
            goal.archive = .init(cancelledOn: day, finalProgress: progress, lastDeadline: last, finalPrayerIDs: checked)
        }
    }

    func currentStreak(for goal: StreakGoal, date: Date = Date()) -> Int {
        if goal.ruleSnapshot(on: date).cadence.type == .weekly {
            let lastDaily = goal.priorRules.last { $0.until <= date && $0.cadence.type != .weekly }
            let start = lastDaily.map { Self.dayStamp($0.until) } ?? Int.min
            return weeklyStreak(from: goal.record.activeDays.filter { $0 >= start }, date: date)
        }
        return scheduledDayStreak(goal: goal, date: date)
    }

    private func scheduledDayStreak(goal: StreakGoal, date: Date) -> Int {
        let calendar = Calendar.current
        var day = calendar.startOfDay(for: date)
        var count = goal.isScheduled(on: day) && goal.record.activeDays.contains(Self.dayStamp(day)) ? 1 : 0
        while let previous = previousScheduledDay(before: day, calendar: calendar, for: goal),
              goal.ruleSnapshot(on: previous).cadence.type != .weekly,
              goal.record.activeDays.contains(Self.dayStamp(previous)) {
            count += 1
            day = previous
        }
        return count
    }

    private func weeklyStreak(from days: Set<Int>, date: Date) -> Int {
        guard !days.isEmpty else { return 0 }
        let calendar = GoalCadence.weekCalendar
        let activeWeeks = Set(days.compactMap { day -> Int? in
            guard let activeDate = calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))),
                  let start = calendar.dateInterval(of: .weekOfYear, for: activeDate)?.start else { return nil }
            return Self.dayStamp(start)
        })
        guard var cursor = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return 0 }
        var cursorStamp = Self.dayStamp(cursor)
        if !activeWeeks.contains(cursorStamp) {
            cursor = calendar.date(byAdding: .day, value: -7, to: cursor) ?? cursor
            cursorStamp = Self.dayStamp(cursor)
        }
        var count = 0
        while activeWeeks.contains(cursorStamp) {
            count += 1
            cursor = calendar.date(byAdding: .day, value: -7, to: cursor) ?? cursor
            cursorStamp = Self.dayStamp(cursor)
        }
        return count
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(save) else { return }
        defaults.set(data, forKey: storageKey)
    }

    static func dayStamp(_ date: Date) -> Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        let reference = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        return calendar.dateComponents([.day], from: reference, to: start).day ?? 0
    }

    // Older versions cached a completion as soon as the numerical target
    // was met, even if it was just one of several selected prayers. Repair
    // that cache once, including any frozen final day of a stopped goal.
    private func migratePrayerSelections() {
        var updated = save
        updated.countsDistinctPrayers = true
        let calendar = Calendar.current
        let reference = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        let prayerDays = Set(save.activity[GoalSource.prayer.rawValue, default: [:]].keys)
        func migrateSelection(_ old: StreakGoal) -> StreakGoal {
            guard !old.selectedPrayerIDs.isEmpty else { return old }
            var goal = old
            goal.targetPerDay = targetToday(goal)
            goal.metric = .count
            let marked = old.record.activeDays.union(old.record.plannerCompletedDays)
            var candidates = prayerDays.union(marked).union(old.record.dailyItems.keys)
            let lastDay = old.archive.map { Self.dayStamp($0.cancelledOn) }
            if let lastDay { candidates.insert(lastDay) }
            goal.record.activeDays.removeAll()
            goal.record.plannerCompletedDays.removeAll()
            for stamp in candidates.sorted() {
                guard let day = calendar.date(byAdding: .day, value: stamp, to: reference),
                      old.isScheduled(on: day) else { continue }
                let progress = prayerProgress(for: goal, through: day)
                var amount = max(progress.ids.count, progress.unassigned)
                if amount == 0, marked.contains(stamp) || stamp == lastDay {
                    // A legacy manual confirmation had a quantity but no
                    // named items. Keep its units individually reversible.
                    let recorded = stamp == lastDay ? old.archive?.finalProgress : nil
                    amount = min(recorded ?? old.targetPerDay, goal.targetPerDay)
                    for unit in 0..<amount {
                        goal.record.dailyItems[stamp, default: []].insert("manual:\(stamp):legacy:\(unit)")
                    }
                }
                if let archive = old.archive, stamp == lastDay {
                    amount = min(archive.finalProgress, amount)
                    setArchive(for: &goal, on: day, progress: amount)
                }
                if amount >= goal.targetPerDay, goal.record.activeDays.isDisjoint(with: stamps(for: goal, through: day)) {
                    goal.record.activeDays.insert(stamp)
                }
            }
            refreshStats(for: &goal)
            return goal
        }
        updated.goals = save.goals.map(migrateSelection)
        updated.archivedGoals = save.archivedGoals.map(migrateSelection).filter(\.isArchived)
        let changed = updated.goals != save.goals || updated.archivedGoals != save.archivedGoals
        save = updated
        if changed { persist() }
    }

    private static func migrate(_ legacy: LegacyStreakSave) -> StreakSave {
        let goals = legacy.records.compactMap { kind, record -> StreakGoal? in
            guard !record.activeDays.isEmpty else { return nil }
            let source = GoalSource(kind: kind)
            let tintIndex = StreakKind.allCases.firstIndex(of: kind) ?? 0
            return StreakGoal(
                title: Bundle.main.localizedString(forKey: source.title, value: source.title, table: "Localizable"),
                subtitle: source.subtitle,
                icon: kind.icon,
                tintIndex: tintIndex,
                cadence: .daily,
                source: source,
                record: record
            )
        }
        var migrated = StreakSave(goals: goals, freezesEquipped: legacy.freezesEquipped)
        migrated.seedActivityFromLegacyGoals()
        return migrated
    }
}

struct ActivityReadButton: View {
    let kind: StreakKind
    let itemID: String
    var onImage = false
    @ObservedObject private var store = StreakStore.shared
    private var complete: Bool {
        store.activityProgress(ActivityTarget(source: GoalSource(kind: kind), allowedItemIDs: [itemID]), on: Date()) > 0
    }
    var body: some View {
        Button {
            store.record(kind, itemID: itemID)
        } label: {
            Label(LocalizedStringKey(complete ? "Διαβάστηκε" : "Το διάβασα"), systemImage: complete ? "checkmark.circle.fill" : "checkmark.circle")
                .font(.caption.weight(.medium)).padding(.horizontal, 12).frame(minHeight: 44)
                .foregroundStyle(complete ? Color.green : (onImage ? .white : Paper.ink))
                .background(onImage ? Color.black.opacity(0.25) : Paper.ink.opacity(0.06), in: Capsule())
        }
        .buttonStyle(.plain).disabled(complete)
        .accessibilityIdentifier("activity.read.\(itemID)")
    }
}

struct StreakCelebration: Identifiable {
    let id = UUID()
    let goalCount: Int
    let count: Int
    var previousCount: Int { max(0, count - 1) }
}

@MainActor
final class StreakCelebrationCenter: ObservableObject {
    static let shared = StreakCelebrationCenter()
    @Published private(set) var celebration: StreakCelebration?
    enum Presentation { case prayer, goalDetails }
    private var deferredBy: Presentation?
    var hasPendingCelebration: Bool { pending != nil }
    var pendingGoalID: UUID? { pending?.goalID }
    private var pending: (goalID: UUID, store: StreakStore, date: Date)?
    private var feedbackAnimations = Set<UUID>()

    private init() {}

    // Save on the tap, but keep the result behind both the checkmark
    // animation and any covering sheet. Taps can finish out of order.
    func animateProgress(_ animation: Animation?, changes: () -> Void, completion: @escaping () -> Void = {}) {
        let id = beginFeedback()
        withAnimation(animation, completionCriteria: .removed) {
            changes()
        } completion: {
            self.finishFeedback(id)
            completion()
        }
    }

    func beginFeedback() -> UUID {
        let id = UUID()
        feedbackAnimations.insert(id)
        return id
    }

    func finishFeedback(_ id: UUID) {
        guard feedbackAnimations.remove(id) != nil else { return }
        presentIfReady()
    }

    func cancelPending(for goalID: UUID) {
        if pending?.goalID == goalID { pending = nil }
    }

    func deferUntilDismissal(of presentation: Presentation) {
        deferredBy = presentation
    }

    func didDismiss(_ presentation: Presentation) {
        guard deferredBy == presentation else { return }
        deferredBy = nil
        presentIfReady()
    }

    func showDay(in store: StreakStore, date: Date, finishingGoalID: UUID) {
        pending = (finishingGoalID, store, date)
        presentIfReady()
    }

    private func presentIfReady() {
        guard deferredBy == nil, feedbackAnimations.isEmpty, let pending else { return }
        self.pending = nil
        if let result = pending.store.takeDailyCelebration(on: pending.date) {
            celebration = result
        }
    }

    func dismiss(_ id: UUID? = nil) {
        guard id == nil || celebration?.id == id else { return }
        celebration = nil
    }
}

struct StreakCelebrationView: View {
    @Environment(\.locale) private var locale
    let celebration: StreakCelebration
    let dismiss: () -> Void
    @ObservedObject private var store = StreakStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var advancedID: UUID?

    private var displayedCount: Int {
        reduceMotion || advancedID == celebration.id ? celebration.count : celebration.previousCount
    }

    private func unit(for count: Int) -> String {
        count == 1 ? "μέρα συνέπειας" : "μέρες συνέπειας"
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.27).ignoresSafeArea()
                .contentShape(Rectangle()).onTapGesture(perform: dismiss).accessibilityHidden(true)
            ViewThatFits(in: .vertical) {
                card
                ScrollView { card }.scrollIndicators(.hidden)
            }
            .frame(maxWidth: 420)
            .padding(18)
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, dismiss)
        .task(id: celebration.id) {
            guard !reduceMotion, celebration.previousCount != celebration.count else {
                advancedID = celebration.id
                return
            }
            // Let the previous value register while the card fades in.
            do { try await Task.sleep(for: .milliseconds(340)) } catch { return }
            withAnimation(.smooth(duration: 0.46)) {
                advancedID = celebration.id
            }
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.85)) {
                revealed = true
            }
        }
    }

    private var card: some View {
        VStack(spacing: 22) {
            Label("Στόχοι ημέρας · \(celebration.goalCount)/\(celebration.goalCount)", systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Gild.accentForeground)
                .multilineTextAlignment(.center)
                .padding(.vertical, 10).padding(.horizontal, 16)
                .background(Paper.gold.opacity(0.07), in: Capsule())
            VStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 42, weight: .medium))
                    .foregroundStyle(LinearGradient(colors: [Color.orange, Gild.goldBright],
                                                    startPoint: .top, endPoint: .bottom))
                    .scaleEffect(revealed || reduceMotion ? 1 : 0.75)
                    .accessibilityHidden(true)
                Text(displayedCount.formatted())
                    .font(.system(size: 74, weight: .semibold, design: .serif))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(displayedCount)))
                    .foregroundStyle(Paper.ink)
                Text(LocalizedStringKey(unit(for: displayedCount)))
                    .font(.system(.title3, design: .serif).weight(.medium))
                    .contentTransition(.opacity)
                    .foregroundStyle(Paper.inkSoft)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(celebration.count) \(unit(for: celebration.count))")

            HStack(spacing: 4) {
                ForEach(store.weekStatus(), id: \.date) { day in
                    VStack(spacing: 8) {
                        Text(day.date.formatted(.dateTime.weekday(.narrow).locale(locale)))
                            .font(.caption.weight(.medium)).foregroundStyle(Paper.inkSoft)
                        ZStack {
                            Circle().fill(day.isActive ? Paper.gold : Paper.ink.opacity(0.045))
                            if day.isActive {
                                Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(Gild.onGold)
                            } else {
                                Text(day.date.formatted(.dateTime.day().locale(locale))).font(.caption).foregroundStyle(Paper.inkSoft)
                            }
                        }
                        .frame(maxWidth: 34).aspectRatio(1, contentMode: .fit)
                        .overlay(Circle().strokeBorder(day.isToday ? Gild.accentForeground : .clear, lineWidth: 1))
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).locale(locale)))
                    .accessibilityValue(day.isActive ? locale.orthodox("Ολοκληρώθηκε") : "")
                }
            }
            Button(action: dismiss) {
                Text("Συνέχεια").font(.headline).foregroundStyle(Gild.onGold)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(Paper.gold, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Paper.card)
                .shadow(color: .black.opacity(0.12), radius: 24, y: 12)
        }
    }
}

struct StreakSummaryCard: View {
    @StateObject private var store = StreakStore.shared

    var body: some View {
        NavigationLink {
            StreakDashboardView(store: store)
        } label: {
            HStack(spacing: 14) {
                StreakFlame(size: 54, active: store.completedToday)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Goals")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(streakOrange)
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text("\(store.globalCurrentStreak)")
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .foregroundStyle(streakNumberGradient)
                        Text("goal streak")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(Paper.ink)
                    }
                    StreakWeekRail(days: store.weekStatus())
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Paper.inkMute.opacity(0.65))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .streakGlass(cornerRadius: 26, active: store.completedToday)
        }
        .buttonStyle(CalmCardStyle())
    }
}

struct StreakDashboardView: View {
    @ObservedObject var store: StreakStore
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingGoalComposer = false
    @State private var selectedDay: Date?

    var body: some View {
        let today = Date()
        let days = StreakStore.profileDays(ending: today)
        let week: [StreakWeekRail.Day] = days.map { day in
            (day, store.dailyGoalTally(on: day).isComplete, Calendar.current.isDate(day, inSameDayAs: today))
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                hero(today: today, week: week)
                if let selectedDay {
                    dayPanel(selectedDay)
                        .transition(.offset(y: -18).combined(with: .opacity))
                }
                overview(today: today)
            }
            .padding(.horizontal, KSpace.gutter)
            .padding(.top, KSpace.md)
            .padding(.bottom, KSpace.xxl)
        }
        .background(YouAtmosphere().ignoresSafeArea())
        .tint(Gild.accentForeground)
        .navigationTitle("Οι στόχοι σου")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                NavigationLink {
                    GoalCalendarView(store: store, date: selectedDay ?? Date())
                } label: {
                    Image(systemName: "calendar")
                }
                .accessibilityLabel("Ημερολόγιο στόχων")
                .accessibilityIdentifier("goals.calendar")
                Button { showingGoalComposer = true } label: {
                    Image(systemName: "plus").font(.system(size: 15, weight: .black))
                }
                .accessibilityLabel("Προσθήκη στόχου")
            }
        }
        .sheet(isPresented: $showingGoalComposer) {
            GoalComposerView(store: store)
                .presentationDetents([.large])
        }
    }

    private func hero(today: Date, week: [StreakWeekRail.Day]) -> some View {
        let count = store.globalStreak(on: today)
        let summary = HStack(spacing: 12) {
            Image(systemName: "flame.fill")
                .font(.system(size: 38, weight: .medium))
                .foregroundStyle(LinearGradient(colors: [.orange, Gild.goldBright], startPoint: .top, endPoint: .bottom))
                .opacity(count > 0 ? 1 : 0.4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(count.formatted())
                    .font(.system(size: 44, weight: .semibold, design: .serif))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(count)))
                    .foregroundStyle(Paper.ink)
                Text(LocalizedStringKey(count == 1 ? "μέρα συνέπειας" : "μέρες συνέπειας"))
                    .font(.system(.subheadline, design: .serif).weight(.medium))
                    .foregroundStyle(Paper.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)

        return VStack(alignment: .leading, spacing: 16) {
            if let start = week.first?.date, let end = week.last?.date {
                let range = Text((start..<end).formatted(.interval.day().month(.abbreviated).locale(locale)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Gild.accentForeground)
                    .monospacedDigit()
                ViewThatFits(in: .horizontal) {
                    HStack { summary; Spacer(minLength: 8); range }
                    VStack(alignment: .leading, spacing: 10) { summary; range }
                }
            }
            StreakWeekRail(days: week, selected: selectedDay, onSelect: toggleDay)
            NavigationLink {
                GoalCalendarView(store: store, date: selectedDay ?? today)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "calendar")
                    Text("Όλο το ημερολόγιο")
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Gild.onGold)
                .padding(.horizontal, 16).padding(.vertical, 6)
                .frame(minHeight: 46)
                .modifier(GoalCalendarGlass())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("goals.week.calendar")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 23, style: .continuous), interactive: false)
    }

    private func toggleDay(_ day: Date) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.34)) {
            selectedDay = selectedDay == day ? nil : day
        }
    }

    private func dayPanel(_ date: Date) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                CalendarSelectionHeading(date: date, calendar: .current)
                Spacer(minLength: 4)
                Button { toggleDay(date) } label: {
                    Label("Κλείσιμο", systemImage: "chevron.up")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Gild.accentForeground)
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .glassCircleFallback(shape: Capsule())
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Σύμπτυξη ημέρας")
                .accessibilityIdentifier("goals.week.collapse")
            }
            GoalDayHistory(store: store, date: date)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 23, style: .continuous), interactive: false)
    }

    @ViewBuilder private func overview(today: Date) -> some View {
        if store.goals.isEmpty {
            EmptyGoalsCard { showingGoalComposer = true }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                YouSectionHeading(title: "Όλοι οι στόχοι")
                LazyVStack(spacing: 12) {
                    ForEach(store.goals) { goal in
                        GoalWeekCard(goal: goal, store: store, today: today)
                    }
                }
                Label("Πάτησε έναν στόχο για να δεις την πορεία του ανά μήνα ή μια ημερομηνία στο πάνω μέρος για να διορθώσεις τις καταγραφές σου.", systemImage: "hand.tap")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

private struct GoalCalendarGlass: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(Paper.gold).interactive(), in: Capsule())
        } else {
            content.background(Paper.gold, in: Capsule())
        }
    }
}

private struct EmptyGoalsCard: View {
    let add: () -> Void

    var body: some View {
        Button(action: add) {
            VStack(alignment: .leading, spacing: 12) {
                Label("Ξεκίνα με κάτι μικρό", systemImage: "target")
                    .font(.system(.title3, design: .serif).weight(.semibold))
                    .foregroundStyle(Paper.ink)
                Text("Δώσε όνομα στον στόχο σου και διάλεξε τις ημέρες που θέλεις να τον ακολουθείς.")
                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                Label("Δημιουργία στόχου", systemImage: "plus")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Gild.onGold)
                    .frame(maxWidth: .infinity, minHeight: 44).padding(.horizontal, 12)
                    .background(Paper.gold, in: Capsule())
                    .padding(.top, 4)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 23, style: .continuous), interactive: false)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Δημιουργία στόχου")
    }
}

struct StopGoalButton: View {
    let goal: StreakGoal
    let store: StreakStore
    var displayedDate: Date = Date()

    var body: some View {
        Button(role: .destructive) { store.deleteGoal(goal) } label: {
            Label(LocalizedStringKey(Calendar.current.isDateInToday(displayedDate) ? "Διακοπή στόχου" : "Διακοπή στόχου από σήμερα"),
                  systemImage: "archivebox")
        }
    }
}

private struct GoalWeekCard: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    let goal: StreakGoal
    let store: StreakStore
    let today: Date
    @State private var editing = false

    private var schedule: String {
        let cadence = locale.planSchedule(goal.cadence.title, weekdays: goal.cadence.type == .weekdays ? goal.cadence.weekdays : [])
        if goal.source.isManualEntry && store.targetToday(goal) == 1 { return cadence }
        let amount = goal.source.amountLabel(store.targetToday(goal), metric: goal.metric, locale: locale)
        return "\(amount) · \(cadence)"
    }

    var body: some View {
        let samples = store.profilePeriods(for: goal, through: today)
        let count = samples.filter(\.completed).count
        let tint = Gild.accentForeground
        return VStack(alignment: .leading, spacing: 14) {
            NavigationLink {
                GoalStatisticsCalendar(store: store, goalID: goal.id, initial: today)
            } label: {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        if !typeSize.isAccessibilitySize {
                            Image(systemName: goal.icon)
                                .font(.system(size: 19, weight: .medium))
                                .foregroundStyle(tint)
                                .frame(width: 42, height: 42)
                                .background(tint.opacity(0.09), in: Circle())
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(goal.title).font(.body.weight(.semibold)).foregroundStyle(Paper.ink)
                            Text(schedule).font(.subheadline).foregroundStyle(Paper.inkSoft)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: 44)
                    .padding(.trailing, 52)
                    if !samples.isEmpty {
                        HStack(spacing: 0) {
                            // Keep the latest result on the right. Dots before the
                            // first scheduled period never enter the statistics.
                            ForEach(0..<(StreakStore.profilePeriodLimit - samples.count), id: \.self) { _ in
                                Circle().fill(Paper.inkSoft.opacity(0.28))
                                    .frame(width: 7, height: 7)
                                    .frame(maxWidth: .infinity)
                            }
                            ForEach(samples, id: \.date) { sample in
                                dayCircle(sample)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    HStack(spacing: 8) {
                        if let start = goal.firstScheduledDay,
                           Calendar.current.compare(start, to: today, toGranularity: .day) == .orderedDescending {
                            Text(String(format: locale.orthodox("Από %@"), start.formatted(.dateTime.day().month(.wide).year().locale(locale))))
                        } else {
                            Text(periodSummary(samples, completed: count))
                        }
                        Spacer(minLength: 4)
                        let streak = store.currentStreak(for: goal, date: today)
                        if streak > 0 {
                            Label(goal.cadence.type == .weekly
                                  ? (streak == 1 ? "1 εβδομάδα" : "\(streak) εβδομάδες")
                                  : (streak == 1 ? "1 ημέρα" : "\(streak) ημέρες"), systemImage: "flame.fill")
                        }
                        Image(systemName: "chevron.right").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.inkSoft).monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading).contentShape(Rectangle())
            }
            .accessibilityHint("Προβολή προόδου ανά μήνα")
            .accessibilityIdentifier("goal.details.\(goal.id)")
        }
        .overlay(alignment: .topTrailing) {
            Button { editing = true } label: {
                Image(systemName: "pencil")
                    .font(.body.weight(.medium)).foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .glassCircleFallback(shape: Circle())
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Επεξεργασία στόχου, \(goal.title)")
            .accessibilityIdentifier("goal.manage.\(goal.id)")
        }
        .buttonStyle(.plain)
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 23, style: .continuous), interactive: false)
        .sheet(isPresented: $editing) { GoalComposerView(store: store, goal: goal) }
        .contextMenu {
            Button { editing = true } label: { Label("Επεξεργασία στόχου", systemImage: "pencil") }
            StopGoalButton(goal: goal, store: store)
        }
    }

    private func periodSummary(_ periods: [StreakStore.GoalDay], completed: Int) -> String {
        guard let first = periods.first else { return "Χωρίς καταγραφές" }
        let unit: String
        if periods.contains(where: { $0.weekly != first.weekly }) {
            unit = "φορές"
        } else if first.weekly {
            unit = periods.count == 1 ? "εβδομάδα" : "εβδομάδες"
        } else {
            unit = periods.count == 1 ? "ημέρα" : "ημέρες"
        }
        return "\(completed) από \(periods.count) \(unit)"
    }

    private func dayCircle(_ sample: StreakStore.GoalDay) -> some View {
        let green = Color(red: 0, green: 0.48, blue: 0.27)
        return ZStack {
            if sample.completed {
                Circle().fill(green)
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Circle().strokeBorder(Paper.inkSoft.opacity(0.44), lineWidth: 2)
                if let progress = sample.calendarProgress, progress > 0 {
                    Circle().inset(by: 1.5)
                        .trim(from: 0, to: CGFloat(progress))
                        .stroke(green, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
        }
        .frame(maxWidth: 28).aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }
}

extension GoalSource {
    func amountLabel(_ count: Int, metric: GoalMetric) -> String {
        if metric == .minutes { return count == 1 ? "1 λεπτό" : "\(count) λεπτά" }
        let unit: (String, String)
        switch self {
        case .prayer: unit = ("προσευχή", "προσευχές")
        case .stories: unit = ("ιστορία", "ιστορίες")
        case .scripture: unit = ("κεφάλαιο", "κεφάλαια")
        case .games: unit = ("μάθημα", "μαθήματα")
        case .didaches: unit = ("επεισόδιο", "επεισόδια")
        case .sayings: unit = ("λόγος", "λόγοι")
        case .saints: unit = ("βίος", "βίοι")
        case .prayerRope: unit = ("κύκλος", "κύκλοι")
        case .psalter: unit = ("Κάθισμα", "Καθίσματα")
        case .services: unit = ("ακολουθία", "ακολουθίες")
        case .manual, .church: unit = ("φορά", "φορές")
        }
        return "\(count) \(count == 1 ? unit.0 : unit.1)"
    }
}

struct PlannerSettingRow: View {
    let symbol: String
    let title: String
    let value: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 17, weight: .regular)).frame(width: 25).foregroundStyle(Paper.inkMute)
            Text(title).font(.system(size: 14)).foregroundStyle(Paper.ink)
            Spacer(minLength: 8)
            Text(value).font(.system(size: 13, weight: .medium)).foregroundStyle(Paper.inkMute)
                .lineLimit(2).multilineTextAlignment(.trailing)
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(Paper.inkMute.opacity(0.6))
        }.frame(minHeight: 54).contentShape(Rectangle())
    }
}

struct PlannerAmountControl: View {
    @Binding var value: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            stepButton(increase: false)
            Text("\(value)").font(.body.weight(.semibold))
                .monospacedDigit().frame(minWidth: 32).contentTransition(.numericText())
                .accessibilityLabel("Ποσότητα").accessibilityValue("\(value)")
            stepButton(increase: true)
        }
        .fixedSize(horizontal: true, vertical: false)
        .foregroundStyle(Paper.ink)
        .background(Paper.ink.opacity(0.055), in: Capsule())
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: value)
    }

    private func stepButton(increase: Bool) -> some View {
        let atLimit = increase ? value >= 180 : value <= 1
        return Button {
            value = increase ? min(180, value + 1) : max(1, value - 1)
        } label: {
            Image(systemName: increase ? "plus" : "minus")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Gild.accentForeground.opacity(atLimit ? 0.32 : 1))
                .frame(width: 44, height: 44)
                // Include all the space above and below the thin minus glyph.
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(atLimit)
        .accessibilityLabel(increase ? "Περισσότερα" : "Λιγότερα")
        .accessibilityIdentifier(increase ? "dayComposer.increment" : "dayComposer.decrement")
    }
}

struct PlannerSymbolPicker: View {
    @Binding var symbol: String?
    let fallbackSymbol: String
    @Environment(\.dismiss) private var dismiss
    private let symbols: [(String, String)] = [
        ("sparkles", "Σπίθα"), ("checkmark", "Ολοκλήρωση"), ("hands.sparkles.fill", "Προσευχή"),
        ("book.closed.fill", "Βιβλίο"), ("text.quote", "Λόγος"), ("heart", "Αγάπη"),
        ("sun.max", "Πρωί"), ("moon", "Βράδυ"), ("figure.walk", "Περίπατος"),
        ("cup.and.saucer", "Διάλειμμα"), ("pencil", "Σημείωση"), ("star", "Αστέρι"),
        ("circle.dotted", "Κομποσχοίνι"), ("leaf", "Νηστεία"), ("house", "Σπίτι"),
        ("person.2", "Οικογένεια"), ("phone", "Τηλέφωνο"), ("music.note", "Μουσική"),
        ("waveform", "Ακρόαση"), ("building.columns", "Ναός")
    ]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: 14) {
                    Image(systemName: symbol ?? fallbackSymbol)
                        .font(.system(size: 30)).frame(width: 76, height: 76)
                        .background(Paper.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 24))
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Κάν' το δικό σου").font(.system(size: 22, weight: .medium, design: .serif))
                        Text("Διάλεξε ένα σύμβολο.").font(.subheadline).foregroundStyle(Paper.inkMute)
                    }
                }
                symbolGrid
            }.padding(24).foregroundStyle(Paper.ink)
        }
        .background(Paper.bg.ignoresSafeArea()).navigationTitle("Εικονίδιο").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Έτοιμο") { dismiss() }.tint(Paper.ink) } }
    }

    @ViewBuilder private var symbolGrid: some View {
        let grid = LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
            ForEach(symbols, id: \.0) { value, label in
                Button { symbol = value } label: {
                    Image(systemName: value).font(.system(size: 22, weight: .regular))
                        .frame(maxWidth: .infinity).frame(height: 54)
                        .background(Paper.ink.opacity((symbol ?? fallbackSymbol) == value ? 0.12 : 0.04), in: RoundedRectangle(cornerRadius: 17))
                }.buttonStyle(.plain).accessibilityLabel(LocalizedStringKey(label))
            }
        }
        grid.padding(12).glassCircleFallback(shape: RoundedRectangle(cornerRadius: 23, style: .continuous), interactive: false)
    }
}

struct StreakWeekRail: View {
    @Environment(\.locale) private var locale
    typealias Day = (date: Date, isActive: Bool, isToday: Bool)
    let days: [Day]
    var selected: Date?
    var onSelect: ((Date) -> Void)?
    private var compact: Bool { onSelect == nil }

    var body: some View {
        HStack(spacing: compact ? 4 : 0) {
            ForEach(days, id: \.date) { day in
                if let onSelect {
                    let chosen = day.date == selected
                    Button { onSelect(day.date) } label: {
                        dayLabel(day, chosen: chosen)
                            .padding(.vertical, 7)
                            .background(chosen ? Gild.accentForeground.opacity(0.10) : .clear, in: Capsule())
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityHint(chosen ? "Σύμπτυξη ημέρας" : "Προβολή στόχων ημέρας")
                    .accessibilityIdentifier("goals.week.day.\(StreakStore.dayStamp(day.date))")
                } else {
                    // The compact summary is already inside a navigation link.
                    dayLabel(day, chosen: false)
                }
            }
        }
    }

    private func dayLabel(_ day: Day, chosen: Bool) -> some View {
        VStack(spacing: compact ? 3 : 7) {
            Text(day.date.formatted(.dateTime.weekday(.narrow).locale(locale)))
                .font(.system(size: compact ? 9 : 12, weight: day.isToday || chosen ? .bold : .medium))
                .foregroundStyle(day.isToday || chosen ? Gild.accentForeground : Paper.inkSoft)
            ZStack {
                Circle().fill(day.isActive ? Paper.gold : Paper.ink.opacity(0.045))
                if day.isActive {
                    Image(systemName: "checkmark")
                        .font(.system(size: compact ? 9 : 12, weight: .bold)).foregroundStyle(Gild.onGold)
                } else {
                    Text(day.date.formatted(.dateTime.day().locale(locale)))
                        .font(.system(size: compact ? 9 : 13, weight: chosen ? .semibold : .regular))
                        .foregroundStyle(chosen ? Gild.accentForeground : Paper.inkSoft)
                }
            }
            .frame(maxWidth: compact ? 18 : 34).aspectRatio(1, contentMode: .fit)
            .overlay {
                if day.isToday {
                    Circle().strokeBorder(day.isActive ? Gild.onGold : Gild.accentForeground, lineWidth: 1)
                        .padding(day.isActive ? 2 : 0)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)))
        .accessibilityValue([day.isToday ? locale.orthodox("Σήμερα") : "", day.isActive ? locale.orthodox("Ολοκληρώθηκε") : ""]
            .filter { !$0.isEmpty }.joined(separator: ", "))
    }
}

private struct StreakFlame: View {
    let size: CGFloat
    let active: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(active ? 0.14 : 0.08))
                .frame(width: size * 0.64, height: size * 0.24)
                .blur(radius: size * 0.05)
                .offset(y: size * 0.34)
            Image(systemName: "flame.fill")
                .font(.system(size: size * 0.76, weight: .black))
                .symbolRenderingMode(.palette)
                .foregroundStyle(
                    active ? Color(red: 1.0, green: 0.82, blue: 0.0) : Paper.inkMute.opacity(0.34),
                    active ? Color(red: 1.0, green: 0.30, blue: 0.26) : Paper.inkMute.opacity(0.18)
                )
                .shadow(color: active ? Color(red: 1.0, green: 0.44, blue: 0.10).opacity(0.38) : .clear, radius: size * 0.14, y: size * 0.05)
        }
        .frame(width: size, height: size)
    }
}

private var streakOrange: Color {
    Color(red: 1.0, green: 0.42, blue: 0.25)
}

private var streakNumberGradient: LinearGradient {
    LinearGradient(
        colors: [
            Color(red: 1.0, green: 0.86, blue: 0.06),
            Color(red: 1.0, green: 0.52, blue: 0.12),
            Color(red: 1.0, green: 0.33, blue: 0.28)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}

private var streakBackground: Color {
    Color.adaptive(
        Color(red: 0.969, green: 0.949, blue: 0.910),
        Color(red: 0.045, green: 0.085, blue: 0.095)
    )
}

// Keep the optional profile screen separate from the shared progress and streak stores.
#if PROFILE_KELLI
struct ProgressionSummaryCard: View {
    @Environment(ScriptureStore.self) private var scripture
    @ObservedObject private var notes = NotebookStore.shared
    @AppStorage(ReadingState.lastBookKey) private var lastBookID = ""
    @AppStorage(ReadingState.lastChapterKey) private var lastChapter = 0

    private var remembranceLine: String {
        if let note = notes.notes.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
            return "Τελευταία σημείωση: \(note.title)"
        }

        if !lastBookID.isEmpty, lastChapter > 0, let book = scripture.book(id: lastBookID) {
            return "Τελευταία ανάγνωση: \(book.titleGreek) \(lastChapter)"
        }

        if let listened = LastListened.load() {
            return "Τελευταία ομιλία: \(listened.homily.title)"
        }

        return "Ένας ήσυχος τόπος για όσα συνάντησες."
    }

    var body: some View {
        NavigationLink {
            ProgressionView()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "lamp.desk.fill")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 28, height: 28)
                        .background(Paper.gold.opacity(0.13), in: Circle())
                    Text("Το κελλί")
                        .font(.system(size: 21, weight: .semibold, design: .serif))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Paper.inkMute.opacity(0.75))
                }
                .foregroundStyle(Gild.accentForeground)

                Text(remembranceLine)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Paper.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("Οι αναγνώσεις και οι ακροάσεις σου, για να συνεχίσεις από εκεί που έμεινες.")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Paper.inkMute)
                    .lineLimit(2)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(YouCardSurface(cornerRadius: 28))
        }
        .buttonStyle(CalmCardStyle())
    }
}

struct ProgressionView: View {
    @Environment(ScriptureStore.self) private var scripture
    @ObservedObject private var progress = PlayerProgressStore.shared
    @ObservedObject private var notes = NotebookStore.shared
    @State private var feastCalendar = OrthodoxFeastCalendarService()
    @AppStorage(ReadingState.lastBookKey) private var lastBookID = ""
    @AppStorage(ReadingState.lastChapterKey) private var lastChapter = 0

    private var today: Date { Date() }
    private var fasting: FastingStatus { FastingCalendar.shared.status(for: today) }
    private var calendarDay: OrthodoxCalendarDay? { feastCalendar.day(for: today) }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                header
                liturgicalTimeStrip
                seasonMeditationCard
                roadMemoryFlow
                returnInvitations
                anchorageCard
            }
            .padding(.horizontal, KSpace.gutter)
            .padding(.top, KSpace.lg)
            .padding(.bottom, KSpace.xxl)
        }
        .background(YouAtmosphere().ignoresSafeArea())
        .navigationTitle("Το κελλί")
        .navigationBarTitleDisplayMode(.inline)
        .task { await feastCalendar.loadCalendar() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Το κελλί")
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("«Κάθισε στὸ κελλί σου, καὶ τὸ κελλὶ θὰ σὲ διδάξει τὰ πάντα»")
                .font(.system(size: 20, weight: .regular, design: .serif))
                .lineSpacing(5)
                .foregroundStyle(Paper.inkMute)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    private var liturgicalTimeStrip: some View {
        NavigationLink {
            OrthodoxFeastCalendarView(service: feastCalendar)
        } label: {
            VStack(alignment: .leading, spacing: 13) {
                HStack {
                    Text("Ο λειτουργικός χρόνος")
                        .font(.system(.subheadline, design: .serif).weight(.semibold))
                        .foregroundStyle(Gild.accentForeground)
                    Spacer()
                    Image(systemName: "calendar")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Gild.accentForeground.opacity(0.9))
                }

                VStack(alignment: .leading, spacing: 8) {
                    CellTimeLine(icon: "sparkles", title: "Περίοδος", value: liturgicalPeriodTitle)
                    CellTimeLine(icon: fasting.level.cardIcon, title: "Νηστεία", value: fasting.label)
                    CellTimeLine(icon: "flame.fill", title: "Μνήμη", value: feastTitle)
                }
            }
            .padding(18)
            .modifier(YouCardSurface(cornerRadius: 24))
        }
        .buttonStyle(CalmCardStyle())
    }

    private var seasonMeditationCard: some View {
        let item = seasonalRecommendation
        return NavigationLink {
            item.destination
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: item.icon)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(item.tint)
                        .frame(width: 40, height: 40)
                        .background(item.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Για την περίοδο")
                            .font(.system(size: 11, weight: .black))
                            .tracking(2.4)
                            .foregroundStyle(Gild.accentForeground)
                        Text(item.source)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Paper.inkMute)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(item.verb)
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(item.tint)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 11)
                        .background(item.tint.opacity(0.12), in: Capsule())
                }

                Text(item.title)
                    .font(KType.title(25))
                    .foregroundStyle(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Text(item.body)
                    .font(.system(size: 15, weight: .semibold))
                    .lineSpacing(4)
                    .foregroundStyle(Paper.inkMute)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .modifier(YouCardSurface(cornerRadius: 26))
        }
        .buttonStyle(CalmCardStyle())
    }

    private var roadMemoryFlow: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Οι τελευταίες σου στιγμές")
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(Gild.accentForeground)

            VStack(spacing: 9) {
                ForEach(memoryItems) { item in
                    NavigationLink {
                        item.destination
                    } label: {
                        CellMemoryRow(item: item)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .modifier(YouCardSurface(cornerRadius: 24))
    }

    private var returnInvitations: some View {
        let invitations = returnItems
        return Group {
            if !invitations.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Πού να επιστρέψεις")
                        .font(.system(.title3, design: .serif).weight(.semibold))
                        .foregroundStyle(Gild.accentForeground)

                    ForEach(invitations) { item in
                        NavigationLink {
                            item.destination
                        } label: {
                            CellReturnInvitation(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var anchorageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: "anchor.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Gild.accentForeground)
                Text("Το αγκυροβόλιο")
                    .font(.system(size: 11, weight: .black))
                    .tracking(2.2)
                    .foregroundStyle(Gild.accentForeground)
            }

            Text(anchorText)
                .font(.system(size: 22, weight: .regular, design: .serif))
                .lineSpacing(7)
                .foregroundStyle(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("Εδώ δεν μετράμε για να κερδίσουμε. Κρατάμε μνήμη για να επιστρέφουμε με αγάπη.")
                .font(.system(size: 14, weight: .semibold))
                .lineSpacing(4)
                .foregroundStyle(Paper.inkMute)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .modifier(YouCardSurface(cornerRadius: 24))
    }

    private var liturgicalPeriodTitle: String {
        if let major = calendarDay?.majorFeast, major.importance == .great {
            return major.title
        }

        let calendar = Paschalion.cal
        let year = calendar.component(.year, from: today)
        let pascha = calendar.startOfDay(for: Paschalion.pascha(year: year))
        let day = calendar.startOfDay(for: today)
        let offset = calendar.dateComponents([.day], from: pascha, to: day).day ?? 0

        switch offset {
        case -70 ..< -48:
            return "Τριῴδιον"
        case -48 ..< 0:
            return "Μεγάλη Τεσσαρακοστή"
        case 0:
            return "Άγιον Πάσχα"
        case 1 ... 39:
            return "Πεντηκοστάριον"
        case 40:
            return "Ανάληψις"
        case 41 ... 56:
            return "Πεντηκοστάριον"
        default:
            return "Μετά την Πεντηκοστή"
        }
    }

    private var feastTitle: String {
        calendarDay?.majorFeast?.title
        ?? calendarDay?.feasts.first?.title
        ?? "Μνήμη των Αγίων της ημέρας"
    }

    private var seasonalRecommendation: CellSeasonRecommendation {
        CellSeasonRecommendation.pick(
            fasting: fasting,
            period: liturgicalPeriodTitle,
            feastTitle: feastTitle,
            hasFeast: calendarDay?.majorFeast != nil,
            calendar: feastCalendar
        )
    }

    private var memoryItems: [CellMemoryItem] {
        var items: [CellMemoryItem] = []

        #if BIBLE_JOURNEY
        if progress.lastPracticeDate != nil {
            items.append(
                CellMemoryItem(
                    icon: "map.fill",
                    title: "Συνέχισες τη Βιβλική Πορεία.",
                    subtitle: "Η μνήμη αυτή σε επιστρέφει στο επόμενο βιβλικό μάθημα.",
                    destination: AnyView(LadderView())
                )
            )
        }
        #endif

        if !lastBookID.isEmpty, lastChapter > 0, let book = scripture.book(id: lastBookID) {
            items.append(
                CellMemoryItem(
                    icon: "book.closed.fill",
                    title: "Στάθηκες στο \(book.titleGreek) \(lastChapter).",
                    subtitle: "Η ανάγνωση μένει ως τόπος επιστροφής.",
                    destination: AnyView(ChapterReadingView(route: ChapterRoute(bookID: lastBookID, chapterNumber: lastChapter)))
                )
            )
        }

        if let listened = LastListened.load() {
            items.append(
                CellMemoryItem(
                    icon: "waveform",
                    title: "Άκουσες την ομιλία «\(listened.homily.title)».",
                    subtitle: listened.context,
                    destination: AnyView(CellHomilyReturnView(homily: listened.homily, context: listened.context))
                )
            )
        }

        items.append(
            CellMemoryItem(
                icon: "flame.fill",
                title: "Η μέρα φέρνει τη μνήμη: \(feastTitle).",
                subtitle: "Άνοιξε το Εορτολόγιο για να δεις τη μνήμη της ημέρας.",
                destination: AnyView(OrthodoxFeastCalendarView(service: feastCalendar))
            )
        )

        if let note = notes.notes.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
            items.append(
                CellMemoryItem(
                    icon: "note.text",
                    title: "Κράτησες στο σημειωματάριο: \(note.title).",
                    subtitle: "Οι προσωπικές σημειώσεις μένουν ιδιωτικές.",
                    destination: AnyView(NotebookView())
                )
            )
        }

        if items.isEmpty {
            items.append(
                CellMemoryItem(
                    icon: "leaf.fill",
                    title: "Το κελλί θα κρατήσει όσα συναντήσεις.",
                    subtitle: "Άνοιξε μια ανάγνωση, μια ομιλία ή μια σημείωση και γύρισε εδώ.",
                    destination: AnyView(ScriptureLibraryView())
                )
            )
        }

        return Array(items.prefix(5))
    }

    private var returnItems: [CellMemoryItem] {
        var items: [CellMemoryItem] = []

        if !lastBookID.isEmpty, lastChapter > 0, let book = scripture.book(id: lastBookID) {
            items.append(
                CellMemoryItem(
                    icon: "text.book.closed.fill",
                    title: "Γύρισε στο \(book.titleGreek).",
                    subtitle: "Ένα κεφάλαιο μπορεί να ξαναδιαβαστεί σαν πρώτη φορά.",
                    destination: AnyView(ChapterReadingView(route: ChapterRoute(bookID: lastBookID, chapterNumber: lastChapter)))
                )
            )
        }

        if let listened = LastListened.load() {
            items.append(
                CellMemoryItem(
                    icon: "play.circle.fill",
                    title: "Άκου ξανά την ομιλία που έμεινε ανοιχτή.",
                    subtitle: listened.homily.title,
                    destination: AnyView(CellHomilyReturnView(homily: listened.homily, context: listened.context))
                )
            )
        }

        if items.isEmpty {
            items.append(
                CellMemoryItem(
                    icon: "quote.bubble.fill",
                    title: "Διάλεξε έναν λόγο και κάθισε μαζί του.",
                    subtitle: "Το Γεροντικόν ανοίγει χώρο για ήσυχη επιστροφή.",
                    destination: AnyView(ShortStoriesSectionView())
                )
            )
        }

        return Array(items.prefix(2))
    }

    private var anchorText: String {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: today) ?? 0
        if day.isMultiple(of: 2) {
            return "«Ὁ δοῦλος πράττει τὸ καλὸ ἀπὸ φόβο. Ὁ μισθωτὸς γιὰ τὴν ἀνταμοιβή. Ὁ υἱὸς ἀπὸ ἀγάπη.»"
        } else {
            return "«Πρόσεχε σεαυτῷ.»"
        }
    }
}

private struct CellTimeLine: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Gild.accentForeground)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Paper.inkMute)
                .frame(width: 66, alignment: .leading)
            Text(value)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct CellSeasonRecommendation {
    let icon: String
    let title: String
    let source: String
    let body: String
    let verb: String
    let tint: Color
    let destination: AnyView

    static func pick(
        fasting: FastingStatus,
        period: String,
        feastTitle: String,
        hasFeast: Bool,
        calendar: OrthodoxFeastCalendarService
    ) -> CellSeasonRecommendation {
        let rules: [CellSeasonRule] = [
            CellSeasonRule(
                matches: { $0.hasFeast },
                make: { context in
                    CellSeasonRecommendation(
                        icon: "flame.fill",
                        title: context.feastTitle,
                        source: "Εορτολόγιο",
                        body: "Η μέρα στέκεται πρώτα στη μνήμη που της δίνει η Εκκλησία.",
                        verb: "Δές",
                        tint: Gild.accentForeground,
                        destination: AnyView(OrthodoxFeastCalendarView(service: context.calendar))
                    )
                }
            ),
            CellSeasonRule(
                matches: { $0.fasting.isFast },
                make: { _ in
                    CellSeasonRecommendation(
                        icon: "leaf.fill",
                        title: "Ένας λόγος για την εγκράτεια",
                        source: "Γεροντικόν",
                        body: "Η νηστεία της ημέρας μπορεί να γίνει αφορμή για προσοχή και ησυχία.",
                        verb: "Κάθισε με αυτό",
                        tint: Color.adaptive(Color(red: 0.42, green: 0.52, blue: 0.32), Color(red: 0.68, green: 0.82, blue: 0.52)),
                        destination: AnyView(ShortStoriesSectionView())
                    )
                }
            ),
            CellSeasonRule(
                matches: { $0.period.contains("Τεσσαρακοστή") || $0.period.contains("Τριῴδιον") },
                make: { _ in
                    CellSeasonRecommendation(
                        icon: "hands.sparkles.fill",
                        title: "Μια προσευχή μετανοίας",
                        source: "Προσευχές",
                        body: "Η περίοδος καλεί σε επιστροφή, όχι σε βιασύνη.",
                        verb: "Δές",
                        tint: Color.adaptive(Color(red: 0.48, green: 0.42, blue: 0.62), Color(red: 0.74, green: 0.68, blue: 0.92)),
                        destination: AnyView(PrayerLibraryView())
                    )
                }
            )
        ]

        let context = CellSeasonContext(
            fasting: fasting,
            period: period,
            feastTitle: feastTitle,
            hasFeast: hasFeast,
            calendar: calendar
        )

        for rule in rules where rule.matches(context) {
            return rule.make(context)
        }

        return CellSeasonRecommendation(
            icon: "book.closed.fill",
            title: "Ένα κεφάλαιο για τη μέρα",
            source: "Αγία Γραφή",
            body: "Άνοιξε έναν λόγο της Γραφής χωρίς να τον κάνεις έργο προς ολοκλήρωση.",
            verb: "Δές",
            tint: Color.adaptive(Color(red: 0.22, green: 0.42, blue: 0.58), Color(red: 0.52, green: 0.72, blue: 0.92)),
            destination: AnyView(ScriptureLibraryView())
        )
    }
}

private struct CellSeasonContext {
    let fasting: FastingStatus
    let period: String
    let feastTitle: String
    let hasFeast: Bool
    let calendar: OrthodoxFeastCalendarService
}

private struct CellSeasonRule {
    let matches: (CellSeasonContext) -> Bool
    let make: (CellSeasonContext) -> CellSeasonRecommendation
}

private struct CellMemoryItem: Identifiable {
    var id: String { icon + ":" + title }
    let icon: String
    let title: String
    let subtitle: String
    let destination: AnyView
}

private struct CellMemoryRow: View {
    let item: CellMemoryItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Gild.accentForeground)
                .frame(width: 34, height: 34)
                .background(Paper.gold.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.subtitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Paper.inkMute)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Paper.inkMute.opacity(0.68))
                .padding(.top, 4)
        }
        .padding(12)
        .background(Paper.ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
    }
}

private struct CellReturnInvitation: View {
    let item: CellMemoryItem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Gild.accentForeground)
                    .frame(width: 38, height: 38)
                    .background(Paper.gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(item.title)
                    .font(KType.title(20))
                    .foregroundStyle(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            Text(item.subtitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Paper.inkMute)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .modifier(YouCardSurface(cornerRadius: 22))
    }
}

private struct CellHomilyReturnView: View {
    let homily: Homily
    let context: String
    @State private var didPresent = false

    var body: some View {
        DidachesLibraryView()
            .onAppear {
                guard !didPresent else { return }
                didPresent = true
                HomilyPlayer.shared.present(homily, context: context)
            }
    }
}

#endif

private struct JourneyMetricCard: View {
    let icon: String
    let title: String
    let value: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer(minLength: 0)
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Paper.inkMute)
            Text(value)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(Paper.ink)
            Text(subtitle)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Paper.inkMute)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 136, alignment: .leading)
        .background(Paper.ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(tint.opacity(0.16), lineWidth: 1))
    }
}

private struct JourneyObservationRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Paper.gold)
                .frame(width: 34, height: 34)
                .background(Paper.gold.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(KType.title(16))
                    .foregroundStyle(Paper.ink)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Paper.inkMute)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(12)
        .background(Paper.ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private extension View {
    func streakGlass(cornerRadius: CGFloat, active: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color.adaptive(
                                Color(red: 1.0, green: 0.77, blue: 0.24).opacity(active ? 0.24 : 0.12),
                                Color(red: 0.32, green: 0.15, blue: 0.06).opacity(active ? 0.42 : 0.24)
                            ),
                            Paper.card.opacity(0.76),
                            Color.adaptive(
                                Color(red: 1.0, green: 0.34, blue: 0.20).opacity(active ? 0.14 : 0.05),
                                Color(red: 0.95, green: 0.28, blue: 0.18).opacity(active ? 0.18 : 0.08)
                            )
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: [
                            Color.adaptive(.white.opacity(0.64), Color(red: 1.0, green: 0.62, blue: 0.20).opacity(active ? 0.28 : 0.12)),
                            Color(red: 1.0, green: 0.50, blue: 0.12).opacity(active ? 0.28 : 0.12),
                            Paper.hairline.opacity(0.60)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
    }

    func warmGlassCard(cornerRadius: CGFloat, goldOpacity: Double) -> some View {
        self
            .profileLiquidGlass(cornerRadius: cornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Paper.gold.opacity(goldOpacity))
                    .allowsHitTesting(false)
            )
    }

    func journeyGlass(cornerRadius: CGFloat, intensity: Double) -> some View {
        let green = Color.adaptive(Color(red: 0.35, green: 0.58, blue: 0.45), Color(red: 0.58, green: 0.95, blue: 0.72))
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .profileLiquidGlass(cornerRadius: cornerRadius)
            .background(
                shape.fill(
                    LinearGradient(
                        colors: [
                            Paper.gold.opacity(0.07 * intensity),
                            green.opacity(0.08 * intensity),
                            Paper.card.opacity(0.58)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .allowsHitTesting(false)
            )
            .overlay(
                ZStack {
                    RadialGradient(
                        colors: [
                            green.opacity(0.18 * intensity),
                            Paper.gold.opacity(0.08 * intensity),
                            .clear
                        ],
                        center: .topLeading,
                        startRadius: 8,
                        endRadius: 250
                    )
                    shape.stroke(
                        LinearGradient(
                            colors: [
                                Color.adaptive(.white.opacity(0.46), green.opacity(0.30 * intensity)),
                                Paper.hairline.opacity(0.62),
                                Paper.gold.opacity(0.20 * intensity)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                }
                .clipShape(shape)
                .allowsHitTesting(false)
            )
    }

    func journeyAura(intensity: Double) -> some View {
        let green = Color.adaptive(Color(red: 0.22, green: 0.48, blue: 0.34), Color(red: 0.44, green: 0.86, blue: 0.62))
        return self
            .background(
                GeometryReader { proxy in
                    ZStack {
                        Circle()
                            .fill(green.opacity(0.11 * intensity))
                            .frame(width: proxy.size.width * 1.00, height: proxy.size.width * 1.00)
                            .blur(radius: 36)
                            .offset(y: proxy.size.height * 0.08)
                        Circle()
                            .fill(Paper.gold.opacity(0.05 * intensity))
                            .frame(width: proxy.size.width * 0.66, height: proxy.size.width * 0.66)
                            .blur(radius: 28)
                            .offset(y: -proxy.size.height * 0.04)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    .allowsHitTesting(false)
                }
            )
    }

    func rankLiquidGlass(tier: ProgressionTier, cornerRadius: CGFloat, intensity: Double) -> some View {
        let style = tier.style
        return self
            .profileLiquidGlass(cornerRadius: cornerRadius)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                style.base.opacity(0.12 * intensity),
                                style.dark.opacity(0.06 * intensity),
                                Paper.gold.opacity(0.025)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .allowsHitTesting(false)
            )
            .overlay(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(style.base.opacity(0.050 * intensity))
                    RadialGradient(
                        colors: [
                            style.light.opacity(0.18 * intensity),
                            style.base.opacity(0.07 * intensity),
                            .clear
                        ],
                        center: .topLeading,
                        startRadius: 10,
                        endRadius: 240
                    )
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    style.light.opacity(0.36 * intensity),
                                    Paper.inkMute.opacity(0.20),
                                    style.ring.opacity(0.24 * intensity)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .allowsHitTesting(false)
            )
    }

    func rankAura(tier: ProgressionTier, intensity: Double) -> some View {
        let style = tier.style
        return self
            .background(
                GeometryReader { proxy in
                    ZStack {
                        Circle()
                            .fill(style.base.opacity(0.13 * intensity))
                            .frame(width: proxy.size.width * 0.96, height: proxy.size.width * 0.96)
                            .blur(radius: 34)
                            .offset(y: proxy.size.height * 0.06)
                        Circle()
                            .fill(style.dark.opacity(0.07 * intensity))
                            .frame(width: proxy.size.width * 1.10, height: proxy.size.width * 1.10)
                            .blur(radius: 44)
                            .offset(y: proxy.size.height * 0.14)
                        Circle()
                            .fill(style.light.opacity(0.045 * intensity))
                            .frame(width: proxy.size.width * 0.58, height: proxy.size.width * 0.58)
                            .blur(radius: 26)
                            .offset(y: -proxy.size.height * 0.03)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    .allowsHitTesting(false)
                }
            )
    }
}
