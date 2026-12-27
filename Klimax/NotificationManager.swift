import Foundation
import Combine
import UserNotifications

/// Wall-clock minutes survive a time-zone change. An absent key means off.
struct ReminderClock {
    static let preferenceKey = "orthodox.localReminderTimes.v1"
    static let prefix = "klimax.notification."
    static let prayer = "prayer."
    static let goal = "goal."
    static let budget = 60

    static func time(_ minute: Int, in calendar: Calendar) -> Date? {
        guard (0..<1440).contains(minute) else { return nil }
        // Use a stable day, even on the night the clock jumps forward.
        return calendar.date(from: DateComponents(year: 2001, month: 1, day: 15,
                                                 hour: minute / 60, minute: minute % 60))
    }

    static func minute(_ date: Date, in calendar: Calendar) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }

    static func futureTime(for day: Date, minute: Int, now: Date, calendar: Calendar) -> Date? {
        guard (0..<1440).contains(minute),
              let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0,
                                       of: day, matchingPolicy: .nextTime, repeatedTimePolicy: .first),
              calendar.isDate(date, inSameDayAs: day), date > now else { return nil }
        return date
    }
}

@MainActor
final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    private let center = UNUserNotificationCenter.current()
    private let feastCalendar = OrthodoxFeastCalendarService()
    private var calendar = Calendar(identifier: .gregorian)
    private var minutes: [String: Int]
    private var running = false
    private var dirty = false
    private var started = false
    // Resolve UI copy at scheduling time. Goal names are user text and stay verbatim.
    private var localize: (String) -> String = { $0 }

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @Published private(set) var requestingPermission = false
    @Published private(set) var times: [String: Date] = [:]
    @Published private(set) var errorMessage: String?

    enum Destination {
        case feast(Date), fasting(Date), goals, prayer(PrayerRoute)
    }
    // Retain a tap received before the root view has appeared on a cold launch.
    @Published var destination: Destination?

    static var prayers: [PrayerCategory] {
        (try? PrayerStore.loadBundled().categories.filter { PrayerStore.personalPrayerIDs.contains($0.id) }) ?? []
    }

    private override init() {
        minutes = (UserDefaults.standard.dictionary(forKey: ReminderClock.preferenceKey) as? [String: Int] ?? [:])
            .filter { (0..<1440).contains($0.value) }
        super.init()
        times = minutes.compactMapValues { ReminderClock.time($0, in: calendar) }
    }

    func start(localize: @escaping (String) -> String = { $0 }) {
        guard !started else { return }
        started = true
        self.localize = localize
        center.delegate = self
        GoalReminderSchedule.observeChanges { [weak self] in
            guard let self, self.minutes.keys.contains(where: { $0.hasPrefix(ReminderClock.goal) }) else { return }
            self.rebuild()
        }
    }

    /// A prior shared reminder applies only to the goals that already existed.
    /// Renaming a goal preserves its choice. Deleting and recreating it starts silent.
    private func reconcileGoals() {
        guard minutes["goals"] != nil || minutes.keys.contains(where: { $0.hasPrefix(ReminderClock.goal) }) else { return }
        let keys = Set(StreakStore.shared.goals.map { ReminderClock.goal + $0.id.uuidString })
        var current = minutes.filter { !$0.key.hasPrefix(ReminderClock.goal) || keys.contains($0.key) }
        if let previous = current.removeValue(forKey: "goals") {
            for key in keys where current[key] == nil { current[key] = previous }
        }
        guard current != minutes else { return }
        minutes = current
        times = current.compactMapValues { ReminderClock.time($0, in: calendar) }
        UserDefaults.standard.set(current, forKey: ReminderClock.preferenceKey)
    }

    func refreshAuthorizationStatus() async {
        let status = await center.notificationSettings().authorizationStatus
        if status != authorizationStatus { authorizationStatus = status }
    }

    func refresh() {
        calendar = Calendar(identifier: .gregorian)
        times = minutes.compactMapValues { ReminderClock.time($0, in: calendar) }
        if !minutes.isEmpty { rebuild() }
    }

    /// Only a deliberate opt-in may display the iOS permission sheet.
    func setTime(_ date: Date?, for key: String) {
        guard !requestingPermission else { return }
        errorMessage = nil
        let value = date.map { ReminderClock.minute($0, in: calendar) }
        if value != nil && authorizationStatus == .notDetermined {
            requestingPermission = true
            Task {
                defer { requestingPermission = false }
                do {
                    let granted = try await center.requestAuthorization(options: [.alert, .sound])
                    await refreshAuthorizationStatus()
                    if granted { save(value, for: key) }
                } catch {
                    await refreshAuthorizationStatus()
                    errorMessage = "Δεν ολοκληρώθηκε το αίτημα για ειδοποιήσεις. Δοκίμασε ξανά."
                }
            }
        } else if value == nil || authorizationStatus != .denied {
            save(value, for: key)
        }
    }

    private func save(_ minute: Int?, for key: String) {
        guard minutes[key] != minute else { return }
        minutes[key] = minute
        times[key] = minute.flatMap { ReminderClock.time($0, in: calendar) }
        UserDefaults.standard.set(minutes, forKey: ReminderClock.preferenceKey)
        rebuild()
    }

    // Serialize changes: an older asynchronous load cannot win over a later
    // toggle, completion, permission change or calendar refresh.
    private func rebuild() {
        dirty = true
        guard !running else { return }
        running = true
        Task {
            defer { running = false }
            while dirty {
                dirty = false
                await refreshAuthorizationStatus()
                let enabled = authorizationStatus == .authorized || authorizationStatus == .provisional
                    || authorizationStatus == .ephemeral
                errorMessage = nil
                if enabled && minutes["feast"] != nil { await feastCalendar.loadCalendar() }
                let pending = await center.pendingNotificationRequests()
                guard !dirty else { continue }
                reconcileGoals()
                let managed = pending.filter { $0.identifier.hasPrefix(ReminderClock.prefix) }
                let available = max(0, ReminderClock.budget - (pending.count - managed.count))
                let desired = enabled ? requests(now: Date(), capacity: available) : []
                let ids = Set(desired.map(\.identifier))
                let remove = managed.map(\.identifier).filter { !ids.contains($0) }
                if !remove.isEmpty { center.removePendingNotificationRequests(withIdentifiers: remove) }
                let existing = Dictionary(uniqueKeysWithValues: managed.map { ($0.identifier, $0) })
                for request in desired {
                    if dirty { break }
                    if let old = existing[request.identifier],
                       old.content.title == request.content.title, old.content.body == request.content.body,
                       let before = old.trigger as? UNCalendarNotificationTrigger,
                       let after = request.trigger as? UNCalendarNotificationTrigger,
                       before.repeats == after.repeats, before.dateComponents == after.dateComponents { continue }
                    do { try await center.add(request) }
                    catch { errorMessage = "Κάποιες ειδοποιήσεις δεν προγραμματίστηκαν. Δοκίμασε ξανά." }
                }
            }
        }
    }

    private func requests(now: Date, capacity: Int) -> [UNNotificationRequest] {
        var result: [UNNotificationRequest] = []
        func append(_ id: String, _ title: String, _ body: String, at components: DateComponents,
                    repeats: Bool = false) {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
            result.append(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }

        // A single daily request per prayer leaves room for date-specific reminders.
        if minutes.keys.contains(where: { $0.hasPrefix(ReminderClock.prayer) }) {
            for prayer in Self.prayers.flatMap(\.prayers) where prayer.isReadable {
                let key = ReminderClock.prayer + prayer.id
                guard let minute = minutes[key] else { continue }
                guard result.count < capacity else { return result }
                append(ReminderClock.prefix + key, localize("Ώρα για προσευχή"), localize(prayer.titleGreek.interfaceGreek),
                       at: DateComponents(hour: minute / 60, minute: minute % 60), repeats: true)
            }
        }

        let topics = ["feast", "fasting"].filter { minutes[$0] != nil }
        let selected = Set(minutes.keys.compactMap { key -> UUID? in
            guard key.hasPrefix(ReminderClock.goal) else { return nil }
            return UUID(uuidString: String(key.dropFirst(ReminderClock.goal.count)))
        })
        guard !topics.isEmpty || !selected.isEmpty else { return result }
        if minutes["feast"] != nil, !feastCalendar.isLoaded {
            errorMessage = "Δεν φορτώθηκε το Εορτολόγιο. Άνοιξε ξανά την εφαρμογή για να ενημερωθούν οι γιορτές."
        }
        let start = calendar.startOfDay(for: now)
        let days = (0...60).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let due = selected.isEmpty ? nil : GoalReminderSchedule.lookup(for: selected)
        for day in days {
            guard result.count < capacity else { return result }
            let civil = calendar.dateComponents([.year, .month, .day], from: day)
            let goals = due?(day) ?? []
            let byKey = Dictionary(goals.map { (ReminderClock.goal + $0.id.uuidString, $0) },
                                   uniquingKeysWith: { first, _ in first })
            let ordered = (topics + byKey.keys).sorted {
                let lhs = minutes[$0] ?? 0, rhs = minutes[$1] ?? 0
                return lhs == rhs ? $0 < $1 : lhs < rhs
            }
            for key in ordered {
                guard result.count < capacity else { return result }
                guard let minute = minutes[key],
                      let fire = ReminderClock.futureTime(for: day, minute: minute, now: now, calendar: calendar)
                else { continue }
                let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                let id = ReminderClock.prefix + key + "." + GoalReminderID.dayKey(day)
                switch key {
                case "feast":
                    guard let date = OrthodoxFeastCalendarService.calendar.date(from: civil),
                          let entry = feastCalendar.day(for: date) else { continue }
                    var seen = Set<String>()
                    let titles = ([entry.majorFeast].compactMap { $0 } + entry.feasts)
                        .map { $0.title.interfaceGreek.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty && seen.insert($0).inserted }
                    if !titles.isEmpty {
                        append(id, localize("Εορτολόγιο"), titles.map(localize).joined(separator: " · "), at: components)
                    }
                case "fasting":
                    guard let date = Paschalion.cal.date(from: civil) else { continue }
                    let level = FastingCalendar.shared.level(for: date)
                    if level.isFast {
                        append(id, localize("Νηστεία") + " · " + localize(level.cardTitle),
                               localize(level.cardGuidance), at: components)
                    }
                default:
                    guard let goal = byKey[key] else { continue }
                    append(GoalReminderID.forGoal(goal.id, on: day), localize("Υπενθύμιση στόχου"), goal.title, at: components)
                }
            }
        }
        return result
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        if let goalID = GoalReminderID.goalID(from: notification.request.identifier) {
            guard await GoalReminderSchedule.remaining(on: Date()).contains(where: { $0.id == goalID }) else { return [] }
        }
        return [.banner, .sound]
    }

    // UIKit can synchronously update the scene snapshot in this completion on
    // cold launch. The async protocol bridge may finish on a worker thread.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse, withCompletionHandler finish: @escaping @Sendable () -> Void) {
        let tapped = response.actionIdentifier == UNNotificationDefaultActionIdentifier
        let request = response.notification.request
        let id = request.identifier
        let components = (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents
        Task { @MainActor in
            if tapped { self.open(id, on: components) }
            finish()
        }
    }

    private func open(_ id: String, on components: DateComponents?) {
        guard id.hasPrefix(ReminderClock.prefix) else { return }
        let key = String(id.dropFirst(ReminderClock.prefix.count))
        if key.hasPrefix(ReminderClock.prayer) {
            let prayerID = String(key.dropFirst(ReminderClock.prayer.count))
            for category in Self.prayers {
                if let prayer = category.prayers.first(where: { $0.id == prayerID && $0.isReadable }) {
                    destination = .prayer(PrayerRoute(category: category, prayer: prayer))
                    return
                }
            }
        } else if id.hasPrefix(GoalReminderID.prefix) {
            destination = .goals
        } else if var civil = components {
            civil.hour = 12
            if key.hasPrefix("feast."), let date = OrthodoxFeastCalendarService.calendar.date(from: civil) {
                destination = .feast(date)
            } else if key.hasPrefix("fasting."), let date = calendar.date(from: civil) {
                destination = .fasting(date)
            }
        }
    }
}
