// Run with node Scripts/test-local-notifications.mjs. No app process or system alerts.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const scheduler = read('Klimax/NotificationManager.swift')
    .replace('import UserNotifications', '')
    .replaceAll('Date()', 'fixtureNow');
assert.doesNotMatch(scheduler, /import UserNotifications|Foundation\.UserDefaults/);
const ids = read('Widgets/WidgetSharedData.swift').match(/enum GoalReminderID \{[\s\S]*?(?=    static func finishedDays)/);
assert.ok(ids, 'Shared reminder ID definition moved');

const harness = String.raw`
${scheduler}
${ids[0]}}

// Local civil dates straddle the US daylight saving change. Calendar content
// comes from a separate zone, as in the app.
let local = Calendar(identifier: .gregorian)
let fixtureNow = local.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 9))!
enum UserDefaults {
    static let domain = "test.notifications." + UUID().uuidString
    static let standard = Foundation.UserDefaults(suiteName: domain)!
}
enum UNAuthorizationStatus { case notDetermined, denied, authorized, provisional, ephemeral }
enum Option { case alert, sound, banner }
typealias UNNotificationPresentationOptions = Set<Option>
enum Sound { case ` + '`default`' + String.raw` }
final class UNMutableNotificationContent { var title = "", body = ""; var sound: Sound? }
struct UNCalendarNotificationTrigger {
    let dateComponents: DateComponents, repeats: Bool
    init(dateMatching date: DateComponents, repeats: Bool) { dateComponents = date; self.repeats = repeats }
}
struct UNNotificationRequest {
    let identifier: String, content: UNMutableNotificationContent, trigger: Any?
    var clock: UNCalendarNotificationTrigger { trigger as! UNCalendarNotificationTrigger }
}
struct UNNotification { let request: UNNotificationRequest }
struct UNNotificationResponse { let notification: UNNotification, actionIdentifier: String }
let UNNotificationDefaultActionIdentifier = "open"
protocol UNUserNotificationCenterDelegate: AnyObject {}
@MainActor final class UNUserNotificationCenter {
    static let mock = UNUserNotificationCenter()
    static func current() -> UNUserNotificationCenter { mock }
    weak var delegate: UNUserNotificationCenterDelegate?
    var authorizationStatus = UNAuthorizationStatus.notDetermined
    var grant = false, prompts = 0
    var pending = [String: UNNotificationRequest](), writes = [String]()
    var beforeWrite: (() -> Void)?
    func notificationSettings() async -> UNUserNotificationCenter { self }
    func requestAuthorization(options: Set<Option>) async throws -> Bool {
        prompts += 1; authorizationStatus = grant ? .authorized : .denied; return grant
    }
    func pendingNotificationRequests() async -> [UNNotificationRequest] { Array(pending.values) }
    func removePendingNotificationRequests(withIdentifiers ids: [String]) { for id in ids { pending[id] = nil } }
    func add(_ request: UNNotificationRequest) async throws {
        await Task.yield()
        if let edit = beforeWrite { beforeWrite = nil; edit() }
        writes.append(request.identifier); pending[request.identifier] = request
    }
}
struct Prayer { let id: String, titleGreek: String, isReadable: Bool }
struct PrayerCategory { let id: String, prayers: [Prayer] }
struct PrayerRoute { let category: PrayerCategory, prayer: Prayer }
enum PrayerStore {
    static let personalPrayerIDs = ["daily"]
    static func loadBundled() throws -> (categories: [PrayerCategory], version: Int) {
        ([PrayerCategory(id: "daily", prayers: [
            Prayer(id: "morning", titleGreek: "Πρωί", isReadable: true),
            Prayer(id: "evening", titleGreek: "Βράδυ", isReadable: true)
        ])], 1)
    }
}
extension String { var interfaceGreek: String { self } }
enum Paschalion {
    static var cal: Calendar { var c = local; c.timeZone = TimeZone(identifier: "Europe/Nicosia")!; return c }
}
final class OrthodoxFeastCalendarService {
    static let calendar = Paschalion.cal
    struct Feast { let title: String }
    var isLoaded = false
    func loadCalendar() async { await Task.yield(); isLoaded = true }
    func day(for date: Date) -> (majorFeast: Feast?, feasts: [Feast])? {
        let day = Self.calendar.component(.day, from: date)
        let major = Feast(title: "Major \(day)"), other = Feast(title: "Other"), last = Feast(title: "Last")
        if day == 9 { return (nil, [other, last, other]) }
        return (major, [other, major, other, last, major])
    }
}
struct FastingCalendar {
    static let shared = FastingCalendar()
    func level(for date: Date) -> (isFast: Bool, cardTitle: String, cardGuidance: String) {
        ([4, 6].contains(Paschalion.cal.component(.weekday, from: date)), "Rule", "Guidance")
    }
}
struct StreakGoal { let id = UUID(); let title: String }
@MainActor final class StreakStore {
    static let shared = StreakStore()
    var goals = ["Reading", "Prayer", "No alert"].map { StreakGoal(title: $0) }
}
@MainActor enum GoalReminderSchedule {
    static var due = [UUID: Set<String>]()
    static var changed: (@MainActor () -> Void)?
    static func observeChanges(_ action: @escaping @MainActor () -> Void) { changed = action }
    static func remaining(on day: Date) -> [StreakGoal] {
        StreakStore.shared.goals.filter { due[$0.id]?.contains(GoalReminderID.dayKey(day)) == true }
    }
    static func lookup(for selected: Set<UUID>) -> (Date) -> [StreakGoal] {
        { day in remaining(on: day).filter { selected.contains($0.id) } }
    }
}

extension NotificationManager {
    func settle() async {
        for _ in 0..<10000 {
            if !running && !requestingPermission { return }
            await Task.yield()
        }
        fatalError("Scheduler did not settle")
    }
    static func regression() async {
        defer { UserDefaults.standard.removePersistentDomain(forName: UserDefaults.domain) }
        let m = NotificationManager(), center = UNUserNotificationCenter.mock, prefix = ReminderClock.prefix
        let goals = StreakStore.shared.goals, a = "goal." + goals[0].id.uuidString, b = "goal." + goals[1].id.uuidString
        assert(GoalReminderID.goalID(from: prefix + a + ".2026-02-29") == nil)
        assert(GoalReminderID.goalID(from: GoalReminderID.forDay(fixtureNow)) == nil)
        GoalReminderSchedule.due = [goals[0].id: ["2026-03-07", "2026-03-09", "2026-03-11"],
                                    goals[1].id: ["2026-03-07", "2026-03-11"],
                                    goals[2].id: ["2026-03-07", "2026-03-08"]]
        func set(_ key: String, _ minutes: Int?) {
            m.setTime(minutes.flatMap { ReminderClock.time($0, in: local) }, for: key)
        }
        func item(_ suffix: String) -> UNNotificationRequest { center.pending[prefix + suffix]! }
        func tap(_ key: String, _ action: String = UNNotificationDefaultActionIdentifier) async {
            m.destination = nil
            await withCheckedContinuation { done in
                m.userNotificationCenter(center, didReceive: .init(notification: .init(request: item(key)), actionIdentifier: action)) {
                    MainActor.preconditionIsolated()
                    done.resume()
                }
            }
        }
        m.start(); m.refresh(); await m.refreshAuthorizationStatus(); set("feast", nil)
        assert(center.prompts == 0 && center.pending.isEmpty && center.delegate === m)
        set("feast", 480); await m.settle(); set(a, 700)
        assert(center.prompts == 1 && m.times.isEmpty && center.pending.isEmpty && m.authorizationStatus == .denied)
        center.authorizationStatus = .notDetermined; center.grant = true; await m.refreshAuthorizationStatus()
        set("prayer.morning", 425); await m.settle()
        // A newer edit arrives while the center is still applying an older one.
        center.beforeWrite = { set("prayer.morning", 455) }
        set("prayer.evening", 1300); set("prayer.morning", 445); await m.settle()
        assert(center.prompts == 2 && center.pending.count == 2 && NotificationManager().times == m.times)
        for (key, hour, minute) in [("morning", 7, 35), ("evening", 21, 40)] {
            let trigger = item("prayer." + key).clock
            assert(trigger.repeats && trigger.dateComponents == DateComponents(hour: hour, minute: minute))
        }
        func unrelated(_ id: String) -> UNNotificationRequest {
            .init(identifier: id, content: UNMutableNotificationContent(), trigger: nil)
        }
        center.pending["other"] = unrelated("other"); center.writes = []
        set(a, 1090); set(b, 705); set("fasting", 435); set("feast", 525); await m.settle()
        let ids = center.writes
        assert(center.pending.count == 60 && ids.count == 57 && Set(ids).count == 57)
        assert(ids.prefix(10).map { String($0.dropFirst(prefix.count)) } == [
            b + ".2026-03-07", a + ".2026-03-07", "feast.2026-03-08", "feast.2026-03-09",
            a + ".2026-03-09", "feast.2026-03-10", "fasting.2026-03-11", "feast.2026-03-11",
            b + ".2026-03-11", a + ".2026-03-11"])
        let dates = ids.map { local.date(from: center.pending[$0]!.clock.dateComponents)! }
        assert(dates == dates.sorted() && dates.allSatisfy { $0 > fixtureNow })
        assert(local.timeZone.secondsFromGMT(for: dates[0]) != local.timeZone.secondsFromGMT(for: dates[2]))
        assert([dates[2], dates[3]].allSatisfy { ReminderClock.minute($0, in: local) == 525 })
        assert(ids.filter { $0.hasPrefix(GoalReminderID.prefix) }.count == 5)
        for (index, key, minute) in [(0, a, 1090), (1, b, 705)] {
            let request = item(key + ".2026-03-07")
            assert(GoalReminderID.goalID(from: request.identifier) == goals[index].id)
            assert(request.content.body == goals[index].title)
            assert(ReminderClock.minute(local.date(from: request.clock.dateComponents)!, in: local) == minute)
        }
        for (id, date) in zip(ids, dates) where id.hasPrefix(prefix + "fasting.") {
            assert([4, 6].contains(local.component(.weekday, from: date)) && center.pending[id]!.content.body == "Guidance")
        }
        assert(item("feast.2026-03-08").content.body == "Major 8 · Other · Last")
        assert(item("feast.2026-03-09").content.body == "Other · Last")
        m.refresh(); await m.settle(); assert(center.writes == ids)
        set(b, nil); await m.settle()
        assert(!center.pending.keys.contains { $0.hasPrefix(prefix + b) })
        assert(center.pending.keys.filter { $0.hasPrefix(prefix + a) }.count == 3)
        set(b, 705); await m.settle()
        assert(NotificationManager().times == m.times)
        await tap("prayer.evening", "dismiss"); assert(m.destination == nil)
        await tap("prayer.evening")
        guard case let .prayer(route)? = m.destination, route.prayer.id == "evening" else { fatalError("Prayer route") }
        await tap("feast.2026-03-08")
        guard case let .feast(feast)? = m.destination, Paschalion.cal.component(.day, from: feast) == 8 else { fatalError("Feast route") }
        await tap("fasting.2026-03-11")
        guard case let .fasting(fast)? = m.destination, local.component(.day, from: fast) == 11 else { fatalError("Fasting route") }
        await tap(a + ".2026-03-07")
        guard case .goals? = m.destination else { fatalError("Goals route") }
        let first = UNNotification(request: item(a + ".2026-03-07"))
        let second = UNNotification(request: item(b + ".2026-03-07"))
        GoalReminderSchedule.due[goals[0].id]?.remove("2026-03-07")
        GoalReminderSchedule.changed?(); await m.settle()
        let completed = await m.userNotificationCenter(center, willPresent: first)
        let outstanding = await m.userNotificationCenter(center, willPresent: second)
        assert(completed.isEmpty && center.pending[first.request.identifier] == nil)
        assert(outstanding.contains(.banner) && center.pending[second.request.identifier] != nil)
        StreakStore.shared.goals.remove(at: 1)
        GoalReminderSchedule.changed?(); await m.settle()
        assert(m.times[b] == nil && m.times[a] != nil && NotificationManager().times[b] == nil)
        assert(!center.pending.keys.contains { $0.hasPrefix(prefix + b) })
        center.authorizationStatus = .denied; m.refresh(); await m.settle()
        assert(center.pending.count == 1 && center.pending["other"] != nil && m.times.count == 5)
        center.authorizationStatus = .authorized; m.refresh(); await m.settle()
        assert(center.pending.count == 60 && center.prompts == 2)
        for n in 1...58 { center.pending["other\(n)"] = unrelated("other\(n)") }
        m.refresh(); await m.settle()
        assert(center.pending.count == 60, "Repeating prayers must also respect remaining capacity")
        for key in m.times.keys { set(key, nil) }
        await m.settle()
        assert(center.pending.count == 59 && center.pending.keys.allSatisfy { $0.hasPrefix("other") })
        assert(center.prompts == 2 && NotificationManager().times.isEmpty)
        // A previous explicit opt-in migrates only once, to the goals that exist now.
        UserDefaults.standard.set(["goals": 615], forKey: ReminderClock.preferenceKey)
        let migrated = NotificationManager()
        migrated.start(); migrated.refresh(); await migrated.settle()
        let expected = Set(StreakStore.shared.goals.map { "goal." + $0.id.uuidString })
        assert(Set(migrated.times.keys) == expected && migrated.times.values.allSatisfy { ReminderClock.minute($0, in: local) == 615 })
        StreakStore.shared.goals.append(goals[1])
        assert(Set(NotificationManager().times.keys) == expected && center.prompts == 2)
        print("PASS: opt-in, denial, revocation, concurrent edits, prayer and goal times, goal opt-outs, completion, deletion, migration, all feasts, eligible days, DST, ordering, deduplication, routing, capacity")
    }
}
await NotificationManager.regression()
`;

const run = spawnSync('swift', ['-module-cache-path', '/tmp/klimax-notification-test-cache', '-'], {
    input: harness, env: { ...process.env, TZ: 'America/Los_Angeles' }, encoding: 'utf8', timeout: 60000,
});
process.stdout.write(run.stdout ?? '');
process.stderr.write(run.stderr ?? '');
assert.equal(run.status, 0, run.error?.message ?? 'Local notification checks failed');
