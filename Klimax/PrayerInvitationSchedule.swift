import Foundation

enum PrayerInvitationKind: String, Codable, CaseIterable {
    case morning, evening

    var prayerID: String { self == .morning ? "prooimiaki" : "mikron-apodeipnon" }
    var title: String { self == .morning ? "Πρωινή προσευχή" : "Μικρό Απόδειπνο" }
    var coverTitle: String { self == .morning ? "Πρωινή\nπροσευχή" : "Μικρό\nΑπόδειπνο" }
    var subtitle: String {
        self == .morning ? "Ξεκίνα τη μέρα με μια στιγμή προσευχής." : "Κλείσε τη μέρα με μια στιγμή γαλήνης."
    }

    static func current(at date: Date, calendar: Calendar = .current) -> Self? {
        switch calendar.component(.hour, from: date) {
        case 4..<12: .morning
        case 19..<24: .evening
        default: nil
        }
    }

    /// Valid whole minutes for a reminder later in this local prayer window.
    func reminderTimes(after date: Date, calendar: Calendar = .current) -> ClosedRange<Date>? {
        guard Self.current(at: date, calendar: calendar) == self,
              let minute = calendar.dateInterval(of: .minute, for: date),
              let day = calendar.dateInterval(of: .day, for: date) else { return nil }
        let end = self == .morning ? calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) : day.end
        guard let last = end?.addingTimeInterval(-60), minute.end <= last else { return nil }
        return minute.end...last
    }

    var imageTitles: [String] {
        switch self {
        case .morning:
            ["Στο φως του Αιγαίου", "Το πέτρινο μονοπάτι", "Κεραμιδένιοι τρούλοι",
             "Πάνω από τη θάλασσα", "Ανάμεσα στις ελιές", "Πέτρα και φως",
             "Κάτω από τον ουρανό", "Στην ακροθαλασσιά", "Η παλιά αυλή", "Λευκό και γαλάζιο"]
        case .evening:
            ["Σκιές στο ψηφιδωτό", "Στο τελευταίο φως", "Χρυσή καμάρα", "Η ώρα του εσπερινού",
             "Στο βάθος του ναού", "Νυχτερινή σιγή", "Μπροστά στο τέμπλο", "Στην προσευχή"]
        }
    }

    func imageName(atIndex index: Int) -> String {
        "Prayer\(self == .morning ? "Morning" : "Evening")\(index + 1)"
    }

    func imageName(at date: Date, calendar: Calendar = .current) -> String {
        // Foundation can advance the day-in-era at UTC midnight. Use only
        // the local civil date so the invitation and a later award agree.
        let localDay = calendar.dateComponents([.era, .year, .month, .day], from: date)
        var utc = calendar
        utc.timeZone = .gmt
        let day = utc.date(from: localDay).flatMap { utc.ordinality(of: .day, in: .era, for: $0) } ?? 1
        return imageName(atIndex: day % imageTitles.count)
    }
}

/// Only two records are retained. Showing (not completing) consumes a window;
/// explicit snoozes are the only exception. Local calendar dates handle DST.
struct PrayerInvitationSchedule {
    private struct Record: Codable {
        var day: String
        var reminder: Date?
    }
    private let defaults: UserDefaults
    private let key = "klimax.prayer.invitation.v1"

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    private var records: [String: Record] {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode([String: Record].self, from: data) else { return [:] }
        return value
    }

    private func dayKey(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.era, .year, .month, .day], from: date)
        return "\(c.era ?? 0)-\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    func pending(at date: Date, calendar: Calendar = .current, allowFirstPresentation: Bool = true) -> PrayerInvitationKind? {
        guard let kind = PrayerInvitationKind.current(at: date, calendar: calendar) else { return nil }
        guard let record = records[kind.rawValue], record.day == dayKey(date, calendar) else {
            return allowFirstPresentation ? kind : nil
        }
        guard let reminder = nextReminder(at: date, calendar: calendar), reminder <= date else { return nil }
        return kind
    }

    func markPresented(_ kind: PrayerInvitationKind, at date: Date, calendar: Calendar = .current) {
        var saved = records
        saved[kind.rawValue] = Record(day: dayKey(date, calendar), reminder: nil)
        persist(saved)
    }

    @discardableResult
    func snooze(_ kind: PrayerInvitationKind, minutes: Int, at date: Date, calendar: Calendar = .current) -> Bool {
        snooze(kind, until: date.addingTimeInterval(Double(minutes) * 60), at: date, calendar: calendar)
    }

    @discardableResult
    func snooze(_ kind: PrayerInvitationKind, until reminder: Date, at date: Date, calendar: Calendar = .current) -> Bool {
        guard reminder > date, calendar.isDate(reminder, inSameDayAs: date),
              PrayerInvitationKind.current(at: date, calendar: calendar) == kind,
              PrayerInvitationKind.current(at: reminder, calendar: calendar) == kind else { return false }
        var saved = records
        saved[kind.rawValue] = Record(day: dayKey(date, calendar), reminder: reminder)
        persist(saved)
        return true
    }

    func nextReminder(at date: Date, calendar: Calendar = .current) -> Date? {
        guard let kind = PrayerInvitationKind.current(at: date, calendar: calendar),
              let record = records[kind.rawValue], record.day == dayKey(date, calendar),
              let reminder = record.reminder, calendar.isDate(reminder, inSameDayAs: date),
              PrayerInvitationKind.current(at: reminder, calendar: calendar) == kind else { return nil }
        return reminder
    }

    private func persist(_ records: [String: Record]) {
        if let data = try? JSONEncoder().encode(records) { defaults.set(data, forKey: key) }
    }
}
