import Foundation
import WidgetKit

// Κοινό στρώμα δεδομένων μεταξύ κύριας εφαρμογής και widget.
// ΠΡΟΣΟΧΗ: αυτό το αρχείο πρέπει να ανήκει ΚΑΙ στα δύο targets (Klimax και WidgetsExtension).
// Στο Xcode, στο File Inspector, τσέκαρε και τα δύο στο Target Membership.
// Η κύρια εφαρμογή γράφει το ημερήσιο στιγμιότυπο, το widget το διαβάζει.

// MARK: Ημερήσιο στιγμιότυπο

/// Ό,τι χρειάζονται και οι έξι κατηγορίες του widget για μία ημέρα.
struct KlimaxWidgetSnapshot: Codable, Equatable {
    var day: Date
    var fasting: FastingInfo
    var feast: FeastInfo
    var ladder: LadderInfo
    var gerontikon: GerontikonInfo
    var saintQuote: SaintQuoteInfo
    var saint: SaintInfo
    /// Συνοπτικὰ δεδομένα γιὰ τὰ πραγματικὰ widgets τῆς σελίδας «Σήμερα».
    /// Τὸ String key εἶναι σκόπιμο, ὥστε τὸ shared μοντέλο νὰ μὴν ἐξαρτᾶται
    /// ἀπὸ private enums τῆς κύριας εφαρμογῆς.
    var todayCards: [String: PhoneWidgetCard] = [:]
    /// Ἑπτὰ ἡμέρες νηστείας γιὰ τὰ διαδραστικὰ βέλη τοῦ widget.
    var fastingCards: [PhoneWidgetCard] = []
    /// Ἡ προσωπικὴ διάταξη τοῦ εἰκονοστασίου (1–6 εἰκόνες).
    var iconostasis: IconostasisWidgetInfo = .empty
    /// Ἡ τρέχουσα κατάσταση τῆς Βιβλικῆς Πορείας καὶ τῆς μασκότ της.
    /// Optional για να συνεχίσουν να διαβάζονται παλιότερα αποθηκευμένα snapshots.
    var scriptureJourney: ScriptureJourneyWidgetInfo? = nil
    /// Dated calendar entries, independent of the seven-day selector. Optional
    /// so snapshots written by older app versions continue to decode.
    var fastingCalendar: [PhoneWidgetCard]? = nil
    var stories: [PhoneWidgetCard]? = nil
    /// A week of upcoming commemorations for midnight updates while the app is closed.
    var upcomingFeasts: [PhoneWidgetCard]? = nil
    /// A rolling window lets WidgetKit change the checklist at local midnight.
    var planDays: [PhoneWidgetCard]? = nil

    func planCard(at date: Date, calendar: Calendar = .current) -> PhoneWidgetCard {
        if let card = planDays?.first(where: {
            $0.date.map { calendar.isDate($0, inSameDayAs: date) } == true
        }) { return card.goalsOnly }
        // Older versions only exported a single read-only streak card.
        if planDays == nil, calendar.isDate(day, inSameDayAs: date),
           let old = todayCards["streaks"] { return old.goalsOnly }
        if let last = planDays?.last, let lastDay = last.date, let until = last.streakRestUntil,
           date > lastDay, calendar.startOfDay(for: date) < until, !last.missedDeadline,
           let count = last.value {
            return PhoneWidgetCard(eyebrow: "ΣΤΟΧΟΙ", title: "Μέρες συνέπειας",
                detail: "Η συνέπειά σου παραμένει ίδια.", symbol: "flame.fill", value: count)
        }
        return PhoneWidgetCard(eyebrow: "ΣΗΜΕΡΑ", title: "Στόχοι",
            detail: "Άνοιξε το Σήμερα για ενημέρωση.", symbol: "checklist")
    }

    func feastCard(at date: Date) -> PhoneWidgetCard? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Nicosia")!
        let current = todayCards["feastCalendar"]
        guard let base = current?.date else { return current }
        if calendar.isDate(base, inSameDayAs: date) { return current }
        if let card = upcomingFeasts?.first(where: {
            $0.date.map { calendar.isDate($0, inSameDayAs: date) } == true
        }) { return card }
        // An expired snapshot must never pair a new date with an old feast.
        return PhoneWidgetCard(eyebrow: "ΕΟΡΤΟΛΟΓΙΟ", title: "Εορτολόγιο",
            detail: "Άνοιγμα ημερολογίου", symbol: "calendar",
            value: String(calendar.component(.day, from: date)), date: date)
    }

    /// Δείγμα για preview και για fallback όταν δεν υπάρχει ακόμη δεδομένο.
    /// Οι συμβολοσειρές αντικαθίστανται από τα πραγματικά δεδομένα των stores.
    static let sample = KlimaxWidgetSnapshot(
        day: Date(),
        fasting: FastingInfo(title: "Κατάλυσις εἰς πάντα", detail: "Ἡμέρα χωρὶς νηστεία.", isFastDay: false),
        feast: FeastInfo(title: "Ἰωάννου τοῦ τῆς Κλίμακος", rank: "Μνήμη"),
        ladder: LadderInfo(sectionTitle: "Ἐνότητα Α´· Ἀποταγή", rung: 1, progress: 0.35),
        gerontikon: GerontikonInfo(saying: "Ἀπὸ τοῦ πλησίον ἐστὶν ἡ ζωὴ καὶ ὁ θάνατος.", abba: "Ἀββᾶς Ἀντώνιος"),
        saintQuote: SaintQuoteInfo(quote: "Δὸς αἷμα καὶ λάβε Πνεῦμα.", saint: "Ἀββᾶς Λογγῖνος"),
        saint: SaintInfo(name: "Ἰωάννης ὁ τῆς Κλίμακος", line: "Συγγραφεὺς τῆς Κλίμακος.", iconAssetName: nil),
        todayCards: PhoneWidgetCard.sampleCards,
        iconostasis: .sample,
        scriptureJourney: .sample
    )
}

// MARK: - Widgets «Σήμερα» καὶ Εἰκονοστάσι

/// The same daily deadline applies in the app and while the widget runs alone.
struct DailyGoalTally: Codable, Equatable {
    var completed = 0
    var scheduled = 0
    var isComplete: Bool { scheduled > 0 && completed == scheduled }
}

/// Ἕνα μικρὸ, σταθερὸ payload ποὺ μπορεῖ νὰ σχεδιαστεῖ σὲ Home Screen
/// καὶ στὶς τρεῖς οἰκογένειες Lock Screen χωρὶς νὰ φορτώνει τὰ stores τοῦ app.
struct PhoneWidgetCard: Codable, Equatable {
    var eyebrow: String
    var title: String
    var detail: String
    var symbol: String
    var value: String?
    var progress: Double?
    /// Πρόσθετο context ποὺ χωρᾷ στὸ μεσαῖο/μεγάλο μέγεθος.
    var secondaryDetail: String? = nil
    /// Μικρὲς γραμμὲς πληροφορίας μόνο γιὰ τὸ μεγάλο μέγεθος.
    var items: [PhoneWidgetItem] = []
    /// Προαιρετικὸ style token (π.χ. free/fish/oil_wine/xerophagy).
    var themeKey: String? = nil
    var date: Date? = nil
    var expandedText: String? = nil
    var reflection: String? = nil
    /// Small artwork exported into the App Group; compatible with older snapshots.
    var backgroundImageFileName: String? = nil
    var bookID: String?
    var bookTitle: String?
    var chapterNumber: Int?
    var goalCountLabel: String?
    var weekActivity: [WidgetWeekDay]?
    var audio: WidgetAudioState?
    var commemorations: [WidgetCommemoration]? = nil
    var sayings: [PhoneWidgetItem]? = nil
    var liturgies: [WidgetLiturgy]? = nil
    var dailyGoals: DailyGoalTally? = nil
    var weeklyGoals: DailyGoalTally? = nil
    var streakRestUntil: Date? = nil

    static let sampleCards: [String: PhoneWidgetCard] = [
        "saintSayings": .init(eyebrow: "ΛΟΓΟΙ ΑΓΙΩΝ", title: "Λόγια που μένουν", detail: "Άνοιξε τη συλλογή Λόγων Αγίων", symbol: "quote.opening"),
        "didaches": .init(eyebrow: "ATHOS AUDIO", title: "Ομιλία της ημέρας", detail: "Άνοιγμα στο Athos Audio", symbol: "waveform"),
        "dailyStories": .init(eyebrow: "ΓΕΡΟΝΤΙΚΟ", title: "Ιστορίες ημέρας", detail: "Τρεις μικρές ιστορίες", symbol: "text.quote"),
        "continueReading": .init(eyebrow: "ΣΥΝΕΧΕΙΑ ΑΝΑΓΝΩΣΗΣ", title: "Κατὰ Ματθαῖον 1",
                                 detail: "Βίβλος γενέσεως Ἰησοῦ Χριστοῦ υἱοῦ Δαυίδ υἱοῦ Ἀβραάμ.",
                                 symbol: "book.fill", bookID: "matthew", bookTitle: "Κατὰ Ματθαῖον", chapterNumber: 1),
        "fasting": .init(eyebrow: "ΝΗΣΤΕΙΑ", title: "Χωρίς νηστεία", detail: "Επιτρέπονται όλες οι τροφές.", symbol: "fork.knife", themeKey: "free"),
        "feastCalendar": .init(eyebrow: "ΕΟΡΤΟΛΟΓΙΟ", title: "Η γιορτή της ημέρας", detail: "Σήμερα", symbol: "calendar"),
        "streaks": .init(eyebrow: "ΣΤΟΧΟΙ", title: "Συνέχισε την πορεία", detail: "Η σημερινή πρόοδος", symbol: "flame.fill", value: "0", progress: 0),
        "nearby": .init(eyebrow: "ΚΟΝΤΑ ΣΟΥ", title: "Ναοὶ κοντά σου", detail: "Ἄνοιγμα χάρτη", symbol: "mappin.circle.fill")
    ]
}

/// A dated service, independent of any individual parish's opening hours.
struct WidgetLiturgy: Codable, Equatable, Identifiable {
    let date: Date
    let title: String
    let occasion: String
    let detail: String
    let gospel: String?
    var id: Date { date }
    var link: URL {
        URL(string: "klimax://widget/sundayLiturgy/\(Int(date.timeIntervalSince1970))")!
    }

    static func upcoming(_ items: [Self], from date: Date, calendar: Calendar = .current) -> [Self] {
        let today = calendar.startOfDay(for: date)
        return items.filter { $0.date >= today }
    }
}

struct WidgetCommemoration: Codable, Equatable {
    let title: String
    let backgroundImageFileName: String?

    // Some commemorations name a whole group in a single calendar entry.
    // Keep every word, in order, and prefer breaks between names.
    static func pages(for title: String) -> [String] {
        var remaining = title.split(whereSeparator: \.isWhitespace).joined(separator: " ")[...]
        var result: [String] = []
        while remaining.count > 50 {
            let head = remaining.prefix(51)
            let spaces = head.indices.filter { head[$0] == " " }
            guard let end = spaces.last(where: { head[..<$0].last == "," && head[..<$0].count >= 20 })
                    ?? spaces.last ?? remaining.firstIndex(of: " ") else { break }
            result.append(String(remaining[..<end]))
            remaining = remaining[remaining.index(after: end)...]
        }
        if !remaining.isEmpty { result.append(String(remaining)) }
        return result
    }

    static func index(_ index: Int, by delta: Int, count: Int) -> Int {
        guard count > 1 else { return 0 }
        return (index % count + delta % count + count) % count
    }
}

struct WidgetWeekDay: Codable, Equatable {
    let label: String
    let active: Bool
    var date: Date? = nil
}

struct PhoneWidgetItem: Codable, Equatable, Identifiable {
    var id: String { "\(symbol)-\(title)-\(detail)" }
    var symbol: String
    var title: String
    var detail: String
    var category: String? = nil
    var excerpt: String? = nil
    var imageFileName: String? = nil
    var progress: Double? = nil
    var isWeekly: Bool? = nil
    var date: Date? = nil
    var saintID: String? = nil
    var planID: String? = nil
    var planProgress: Int? = nil
    var planTarget: Int? = nil
    var canCheckIn: Bool? = nil
    var isTask: Bool? = nil
    var planNextProgress: Int? = nil

    // Older snapshots can contain tasks alongside goals. Keep decoding the
    // flag, but only display and accept check-ins for explicit goal rows.
    var isPlanGoal: Bool { isTask != true && planID?.hasPrefix("goal:") == true }

    // Use the same integers that the check-in intent will commit. A goal with
    // a single repetition still has two distinct states, 0/1 and 1/1.
    var goalCount: String {
        guard let current = planProgress, let target = planTarget, target > 0 else { return detail }
        return "\(min(target, max(0, current)))/\(target)" + (detail.hasSuffix("′") ? "′" : "")
    }

    var goalFraction: Double {
        guard let current = planProgress, let target = planTarget, target > 0 else {
            return min(1, max(0, progress ?? 0))
        }
        return Double(min(target, max(0, current))) / Double(target)
    }
}

/// A small card shows one scheduled goal. Check-ins never reorder the pages.
struct GoalWidgetPage {
    let item: PhoneWidgetItem?
    let index: Int
    let count: Int

    init(items: [PhoneWidgetItem], selected: Int, includeSummary: Bool = false) {
        let goals = items.filter(\.isPlanGoal)
        let offset = includeSummary ? 1 : 0
        count = max(1, goals.count + offset)
        index = min(max(0, selected), count - 1)
        item = goals.indices.contains(index - offset) ? goals[index - offset] : nil
    }

    func moving(_ delta: Int) -> Int { (index + count + delta) % count }
}

/// Each size pages independently. Keep positions stable when a check mark
/// changes, and clamp to the last page when a row is removed.
struct WidgetPlanPage {
    let index: Int
    let count: Int
    let range: Range<Int>

    init(total: Int, capacity: Int, selected: Int) {
        let size = max(1, capacity)
        count = max(1, (total + size - 1) / size)
        index = max(0, min(count - 1, selected))
        range = (index * size)..<min(total, (index + 1) * size)
    }
}

struct IconostasisWidgetSaint: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    /// Ὄνομα PNG μέσα στὸ κοινὸ App Group, ὄχι asset-catalog name.
    var imageFileName: String?
}

struct IconostasisWidgetInfo: Codable, Equatable {
    var saints: [IconostasisWidgetSaint]

    static let empty = IconostasisWidgetInfo(saints: [])
    static let sample = IconostasisWidgetInfo(saints: [
        .init(id: "sample-john", name: "Ἅγιος Ἰωάννης", imageFileName: nil),
        .init(id: "sample-mary", name: "Ἡ Θεοτόκος", imageFileName: nil),
        .init(id: "sample-nicholas", name: "Ἅγιος Νικόλαος", imageFileName: nil)
    ])
}

// MARK: - Βιβλικὴ Πορεία / μασκότ

enum ScriptureMascotMood: String, Codable, Hashable {
    case ready
    case thinking
    case celebrating

    var assetName: String {
        switch self {
        case .ready: "ScriptureMascotReady"
        case .thinking: "ScriptureMascotThinking"
        case .celebrating: "ScriptureMascotCelebrating"
        }
    }
}

struct ScriptureJourneyWidgetInfo: Codable, Equatable {
    var lessonTitle: String
    var unitTitle: String
    var completedLessons: Int
    var totalLessons: Int
    var currentStep: Int
    var totalSteps: Int
    var streak: Int
    var mood: ScriptureMascotMood
    var message: String

    var progress: Double {
        guard totalLessons > 0 else { return 0 }
        return min(1, max(0, Double(completedLessons) / Double(totalLessons)))
    }

    static let sample = ScriptureJourneyWidgetInfo(
        lessonTitle: "Ὁ λόγος καὶ τὸ ἔργον",
        unitTitle: "Γένεσις",
        completedLessons: 0,
        totalLessons: 2,
        currentStep: 0,
        totalSteps: 9,
        streak: 0,
        mood: .ready,
        message: "Τὸ πρῶτο μάθημα σὲ περιμένει."
    )
}

struct FastingInfo: Codable, Equatable {
    var title: String
    var detail: String
    var isFastDay: Bool
}

struct FeastInfo: Codable, Equatable {
    var title: String
    var rank: String
}

struct LadderInfo: Codable, Equatable {
    var sectionTitle: String
    var rung: Int
    var progress: Double   // 0.0 έως 1.0
}

struct GerontikonInfo: Codable, Equatable {
    var saying: String
    var abba: String
}

struct SaintQuoteInfo: Codable, Equatable {
    var quote: String
    var saint: String
}

struct SaintInfo: Codable, Equatable {
    var name: String
    var line: String
    /// Όνομα εικόνας στα Assets, ή nil για τυπογραφικό σχέδιο όταν λείπει εικόνα.
    var iconAssetName: String?
}

// MARK: Αποθήκη κοινού στρώματος

/// Pure diff, shared with regression tests. A goal change must never restart
/// the map snapshotter or invalidate every other Home Screen widget.
enum WidgetRefreshPlan {
    static let retiredKeys: Set<String> = ["sundayLiturgy", "saints", "verse", "planner"]

    static func kinds(from old: KlimaxWidgetSnapshot?, to new: KlimaxWidgetSnapshot) -> Set<String> {
        let todayKeys = Set(new.todayCards.keys).union(old?.todayCards.keys.map { $0 } ?? [])
        var result = Set<String>()
        let dayChanged = old.map { !Calendar.current.isDate($0.day, inSameDayAs: new.day) } ?? true
        for key in todayKeys.subtracting(retiredKeys) where dayChanged || old?.todayCards[key] != new.todayCards[key] {
            result.insert("Klimax.Today.\(key)")
        }
        if old?.fastingCalendar != new.fastingCalendar || old?.fastingCards != new.fastingCards {
            result.insert("Klimax.Today.fasting")
        }
        if old?.stories != new.stories { result.insert("Klimax.Today.dailyStories") }
        if old?.upcomingFeasts != new.upcomingFeasts { result.insert("Klimax.Today.feastCalendar") }
        if old?.planDays != new.planDays {
            result.insert("Klimax.Today.streaks")
        }
        if result.contains("Klimax.Today.streaks") {
            result.insert("Klimax.Today.consistency")
        }
        if old?.scriptureJourney != new.scriptureJourney { result.insert("Klimax.ScriptureJourney") }
        if old?.fasting != new.fasting { result.insert("KlimaxWidget.fasting") }
        if old?.feast != new.feast { result.insert("KlimaxWidget.feast") }
        if old?.ladder != new.ladder { result.insert("KlimaxWidget.ladder") }
        if old?.gerontikon != new.gerontikon { result.insert("KlimaxWidget.gerontikon") }
        if old?.saintQuote != new.saintQuote { result.insert("KlimaxWidget.saintQuote") }
        if old?.saint != new.saint { result.insert("KlimaxWidget.saintIcon") }
        return result
    }
}

/// The system advances this clock between playback events without waking the app.
struct WidgetAudioState: Codable, Equatable {
    let id: String
    let elapsed: Double
    let duration: Double
    let rate: Double
    let playingSince: Date?
    let isCurrent: Bool
    let sleepEnabled: Bool
    let nextTitle: String?
    var reachedEnd: Bool? = nil // Older widget snapshots only stored elapsed time.

    var interval: ClosedRange<Date>? {
        guard let playingSince, duration > 0, rate > 0 else { return nil }
        let start = playingSince.addingTimeInterval(-elapsed / rate)
        return start...start.addingTimeInterval(duration / rate)
    }
}

/// A deliberate calendar preview belongs to one local day. The same token
/// travels with the tap so a cached widget cannot open yesterday's page.
struct FastingWidgetSelection: Codable {
    let day: Int
    let offset: Int

    static var calendar: Calendar { Calendar(identifier: .gregorian) }

    init(date: Date, on now: Date, calendar: Calendar = Self.calendar) {
        let start = calendar.startOfDay(for: now)
        day = Int(start.timeIntervalSince1970)
        offset = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
    }

    init?(day: Int?, offset: Int?) {
        guard let day, let offset else { return nil }
        self.day = day
        self.offset = offset
    }

    func date(on now: Date, calendar: Calendar = Self.calendar) -> Date? {
        let start = calendar.startOfDay(for: now)
        guard day == Int(start.timeIntervalSince1970), (-62...62).contains(offset),
              let target = calendar.date(byAdding: .day, value: offset, to: start),
              Self.canBrowse(target, on: now, calendar: calendar) else { return nil }
        return calendar.startOfDay(for: target)
    }

    static func canBrowse(_ date: Date, on now: Date, calendar: Calendar = Self.calendar) -> Bool {
        guard let month = calendar.dateInterval(of: .month, for: now)?.start,
              let first = calendar.date(byAdding: .month, value: -1, to: month),
              let end = calendar.date(byAdding: .month, value: 2, to: month) else { return false }
        return first <= date && date < end
    }

    func link(from base: URL) -> URL {
        // An ordinary tap always means today at the moment the app opens.
        offset == 0 ? base : base.appendingPathComponent(String(day)).appendingPathComponent(String(offset))
    }

    static func timeline(from now: Date, calendar: Calendar = Self.calendar) -> [Date] {
        let start = calendar.startOfDay(for: now)
        return [now] + (1...7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: start).map { calendar.startOfDay(for: $0) }
        }
    }
}

enum WidgetSharedStore {

    static let appGroupID = "group.com.petroskallinicou.Klimax"
    private static let snapshotKey = "klimax.widget.snapshot"
    private static let languageKey = "klimax.widget.interfaceLanguage"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    // Keep language separate from the snapshot. A widget intent can update
    // progress concurrently without restoring an older language selection.
    static var interfaceLocale: Locale {
        let preference = defaults?.string(forKey: languageKey).flatMap(AppLanguage.init(rawValue:))
        return (preference ?? .greek).locale
    }

    static func setInterfaceLanguage(_ rawValue: String) {
        guard let defaults, AppLanguage(rawValue: rawValue) != nil,
              defaults.string(forKey: languageKey) != rawValue else { return }
        defaults.set(rawValue, forKey: languageKey)
        for key in ["didaches", "dailyStories", "saintSayings", "continueReading",
                    "fasting", "feastCalendar", "streaks", "consistency"] {
            WidgetCenter.shared.reloadTimelines(ofKind: "Klimax.Today.\(key)")
        }
    }

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    /// Καλείται από την κύρια εφαρμογή όταν αλλάζει η ημέρα ή το περιεχόμενο.
    static func save(_ snapshot: KlimaxWidgetSnapshot) {
        guard let defaults else {
            #if DEBUG
            print("[WidgetStore] το App Group δεν είναι διαθέσιμο. Τσέκαρε το capability και στα δύο targets.")
            #endif
            return
        }
        let previous = storedSnapshot()
        let changedKinds = WidgetRefreshPlan.kinds(from: previous, to: snapshot)
        guard !changedKinds.isEmpty || previous?.iconostasis != snapshot.iconostasis else { return }
        do {
            let data = try JSONEncoder().encode(snapshot)
            defaults.set(data, forKey: snapshotKey)
            for kind in changedKinds { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
            #if DEBUG
            print("[WidgetStore] αποθηκεύτηκε στιγμιότυπο, ανανέωση widgets")
            #endif
        } catch {
            #if DEBUG
            print("[WidgetStore] σφάλμα αποθήκευσης: \(error)")
            #endif
        }
    }

    /// Καλείται από το widget (TimelineProvider). Πάντα επιστρέφει κάτι εμφανίσιμο.
    static func load() -> KlimaxWidgetSnapshot {
        let snapshot = storedSnapshot() ?? .sample
        #if WIDGET_EXTENSION
        if let defaults { return PlanWidgetInbox(defaults: defaults).projectingChanges(in: snapshot) }
        #endif
        return snapshot
    }


    /// Ἐνημερώνει μόνο τὶς κάρτες «Σήμερα», κρατώντας ἄθικτα τὰ παλιὰ widgets
    /// καὶ τὸ Εἰκονοστάσι. Χρήσιμο καθὼς τὰ stores φορτώνουν ἀσύγχρονα.
    static func updateTodayCards(_ cards: [String: PhoneWidgetCard], stories: [PhoneWidgetCard] = [], upcomingFeasts: [PhoneWidgetCard] = [], planDays: [PhoneWidgetCard] = []) {
        let stored = storedSnapshot()
        var snapshot = stored ?? .sample
        // Σὲ νέα ἐγκατάσταση τὸ sample χρησιμεύει μόνο γιὰ τὶς Today κάρτες·
        // δὲν πρέπει νὰ μοιάζει σὰν ὁ χρήστης νὰ ἔχει ἤδη φτιάξει εἰκονοστάσι.
        if stored == nil { snapshot.iconostasis = .empty }
        snapshot.day = Date()
        snapshot.todayCards.merge(cards) { _, new in new }
        for key in WidgetRefreshPlan.retiredKeys { snapshot.todayCards.removeValue(forKey: key) }
        // Older installations stored a fixed window. The extension now
        // calculates the dates it displays directly from the bundled rules.
        snapshot.fastingCards = []
        snapshot.fastingCalendar = nil
        if !upcomingFeasts.isEmpty { snapshot.upcomingFeasts = upcomingFeasts }
        if !planDays.isEmpty { snapshot.planDays = planDays }
        snapshot.stories = stories
        save(snapshot)
    }

    static func updateReading(_ card: PhoneWidgetCard) {
        let stored = storedSnapshot()
        guard stored?.todayCards["continueReading"] != card else { return }
        var snapshot = stored ?? .sample
        if stored == nil { snapshot.iconostasis = .empty }
        snapshot.todayCards["continueReading"] = card
        save(snapshot)
    }

    static func updatePlan(_ planDays: [PhoneWidgetCard]) {
        guard let first = planDays.first else { return }
        let stored = storedSnapshot()
        guard stored?.planDays != planDays || stored?.todayCards["streaks"] != first else { return }
        var snapshot = stored ?? .sample
        if stored == nil { snapshot.iconostasis = .empty }
        snapshot.planDays = planDays
        snapshot.todayCards["streaks"] = first
        save(snapshot)
    }

    static func planPage(for key: String, on date: Date) -> Int {
        guard let saved = defaults?.object(forKey: "klimax.widget.plan.\(key).date") as? Date,
              Calendar.current.isDate(date, inSameDayAs: saved) else { return 0 }
        return defaults?.integer(forKey: "klimax.widget.plan.\(key).page") ?? 0
    }

    static func selectPlanPage(_ page: Int, for key: String, on date: Date) {
        guard Calendar.current.isDateInToday(date) else { return }
        defaults?.set(date, forKey: "klimax.widget.plan.\(key).date")
        defaults?.set(page, forKey: "klimax.widget.plan.\(key).page")
    }

    static func updateIconostasis(_ iconostasis: IconostasisWidgetInfo) {
        var snapshot = load()
        snapshot.iconostasis = iconostasis
        save(snapshot)
    }

    static func updateScriptureJourney(_ journey: ScriptureJourneyWidgetInfo) {
        var snapshot = load()
        snapshot.scriptureJourney = journey
        save(snapshot)
    }

    // Ignore the old undated offset/date keys. A selection on the month
    // grid must not pin the week strip, small widget or Lock Screen.
    private static func fastingKey(monthly: Bool) -> String {
        monthly ? "klimax.widget.fasting.month" : "klimax.widget.fasting.week"
    }

    static func fastingSelection(monthly: Bool) -> FastingWidgetSelection? {
        guard let data = defaults?.data(forKey: fastingKey(monthly: monthly)) else { return nil }
        return try? JSONDecoder().decode(FastingWidgetSelection.self, from: data)
    }

    static func selectFastingDate(_ date: Date, monthly: Bool) {
        let selection = FastingWidgetSelection(date: date, on: Date())
        let key = fastingKey(monthly: monthly)
        if selection.offset == 0 {
            defaults?.removeObject(forKey: key)
        } else if let data = try? JSONEncoder().encode(selection) {
            defaults?.set(data, forKey: key)
        }
    }

    static func commemorationIndex(on day: Date, count: Int, saintsOnly: Bool = false) -> Int {
        let key = saintsOnly ? "klimax.widget.saints" : "klimax.widget.commemoration"
        guard defaults?.object(forKey: key + ".day") as? Date == day else { return 0 }
        let page = defaults?.integer(forKey: key + ".index") ?? 0
        return (0..<count).contains(page) ? page : 0
    }

    static func moveCommemoration(on day: Date, by delta: Int, count: Int, saintsOnly: Bool = false) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Nicosia")!
        guard calendar.isDateInToday(day), count > 1 else { return }
        let key = saintsOnly ? "klimax.widget.saints" : "klimax.widget.commemoration"
        let current = commemorationIndex(on: day, count: count, saintsOnly: saintsOnly)
        defaults?.set(WidgetCommemoration.index(current, by: delta, count: count),
                      forKey: key + ".index")
        defaults?.set(day, forKey: key + ".day")
    }

    static var storyIndex: Int { max(0, defaults?.integer(forKey: "klimax.widget.story.index") ?? 0) }
    static func selectStory(_ selection: Int = -1) {
        let count = load().stories?.count ?? 0
        guard count > 0 else { return }
        let index = (0..<count).contains(selection) ? selection : (storyIndex + 1) % count
        defaults?.set(index, forKey: "klimax.widget.story.index")
    }

    static func sayingIndex(on day: Date, count: Int) -> Int {
        guard defaults?.object(forKey: "klimax.widget.saying.day") as? Date == day else { return 0 }
        let index = defaults?.integer(forKey: "klimax.widget.saying.index") ?? 0
        return (0..<count).contains(index) ? index : 0
    }

    static func nextSaying() {
        guard let card = load().todayCards["saintSayings"], let day = card.date,
              let count = card.sayings?.count, count > 1 else { return }
        let index = sayingIndex(on: day, count: count)
        defaults?.set((index + 1) % count, forKey: "klimax.widget.saying.index")
        defaults?.set(day, forKey: "klimax.widget.saying.day")
    }

    private static func storedSnapshot() -> KlimaxWidgetSnapshot? {
        guard let defaults, let data = defaults.data(forKey: snapshotKey) else { return nil }
        do {
            return try JSONDecoder().decode(KlimaxWidgetSnapshot.self, from: data)
        } catch {
            #if DEBUG
            print("[WidgetStore] σφάλμα ανάγνωσης, χρήση δείγματος: \(error)")
            #endif
            return nil
        }
    }
}

import AppIntents
import UserNotifications

struct AthosAudioWidgetIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Χειρισμός Athos Audio"
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { false }

    enum Action: String { case play, pause, back, forward, speed, sleep, next }
    @Parameter(title: "Ομιλία") var episodeID: String
    @Parameter(title: "Ενέργεια") var action: String

    init() {}
    init(_ action: Action, id: String) {
        self.action = action.rawValue
        self.episodeID = id
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        if let command = Action(rawValue: action) {
            AthosAudioWidgetBridge.perform(command, id: episodeID)
        }
        #endif
        return .result()
    }
}

#if !WIDGET_EXTENSION
extension WidgetSharedStore {
    static func updateAudio(_ card: PhoneWidgetCard, fromIntent: Bool) {
        let stored = storedSnapshot()
        guard stored?.todayCards["didaches"] != card else { return }
        var snapshot = stored ?? .sample
        if stored == nil { snapshot.iconostasis = .empty }
        snapshot.todayCards["didaches"] = card
        if fromIntent {
            // WidgetKit requests a fresh timeline automatically when perform returns.
            if let data = try? JSONEncoder().encode(snapshot) {
                defaults?.set(data, forKey: snapshotKey)
            }
        } else {
            save(snapshot)
        }
    }
}
#endif

// MARK: - Interactive daily plan

extension PhoneWidgetCard {
    fileprivate var goalsOnly: PhoneWidgetCard {
        guard items.contains(where: { !$0.isPlanGoal }) else { return self }
        var card = self
        card.items.removeAll { !$0.isPlanGoal }
        return card
    }

    // A goal can be hidden from the list while it remains due in Profile.
    // Only snapshots from older builds need to infer the tally from the rows.
    var dailyGoalTally: DailyGoalTally { dailyGoals ?? visibleTally(weekly: false) }
    var weeklyGoalTally: DailyGoalTally { weeklyGoals ?? visibleTally(weekly: true) }

    private func visibleTally(weekly: Bool) -> DailyGoalTally {
        let rows = items.filter { $0.isPlanGoal && ($0.isWeekly == true) == weekly }
        return DailyGoalTally(completed: rows.filter { $0.progress == 1 }.count, scheduled: rows.count)
    }

    // Test a deadline only when carrying the count into the following day.
    // Sunday is still open until local midnight, even on a rest day.
    fileprivate var missedDeadline: Bool {
        let daily = dailyGoalTally
        if daily.completed < daily.scheduled { return true }
        guard let date, Calendar.current.component(.weekday, from: date) == 1 else { return false }
        let weekly = weeklyGoalTally
        return weekly.completed < weekly.scheduled
    }

    mutating func updateGoalTally() {
        let daily = dailyGoalTally
        title = daily.isComplete ? "Ολοκλήρωσες τους στόχους της ημέρας" : "Συνέχισε την πορεία"
        secondaryDetail = daily.isComplete ? "Η σημερινή μέρα μετράει στη συνέπειά σου." : nil
        let tally = daily.scheduled == 0 ? weeklyGoalTally : daily
        let total = tally.scheduled
        let completed = tally.completed
        let period = daily.scheduled == 0 ? "Στόχοι εβδομάδας" : "Στόχοι ημέρας"
        progress = total == 0 ? 0 : Double(completed) / Double(total)
        goalCountLabel = total == 0 ? nil : "\(period) · \(completed)/\(total)"
        detail = total == 0 ? "Δεν έχεις προγραμματισμένους στόχους για σήμερα." : "\(period) · \(completed) από \(total)"
    }
}

struct PlanWidgetChange: Codable {
    let id: String
    let date: Date
    let progress: Int
    let target: Int
    let next: Int

    func matches(_ row: PhoneWidgetItem) -> Bool {
        row.isPlanGoal && row.planID == id && row.canCheckIn == true && row.planProgress == progress &&
            row.planTarget == target && row.planNextProgress == next && next != progress
    }

    /// Only used if the system runs the intent in the extension. Keep the
    /// visible checkbox responsive until the app can apply the exact change.
    func project(onto cards: inout [PhoneWidgetCard]) -> Bool {
        guard let today = cards.firstIndex(where: { $0.date == date }),
              let index = cards[today].items.firstIndex(where: matches) else { return false }
        let row = cards[today].items[index]
        let wasComplete = cards[today].dailyGoalTally.isComplete
        update(&cards[today], at: index)
        let dailyChanged = cards[today].dailyGoalTally.isComplete != wasComplete
        let weeklyChanged = row.isWeekly == true && completionDelta != 0
        // The next midnight entry must carry the same weekly quota, even if
        // the app hasn't resumed. The planner always uses a Monday start.
        if row.isWeekly == true {
            var calendar = Calendar.current
            calendar.firstWeekday = 2
            if let week = calendar.dateInterval(of: .weekOfYear, for: date) {
                for i in cards.indices {
                    guard let day = cards[i].date, day > date, day < week.end else { continue }
                    if let index = cards[i].items.firstIndex(where: { $0.planID == id }) {
                        if matches(cards[i].items[index]) { update(&cards[i], at: index) }
                    } else if weeklyChanged {
                        // Hidden on this day in Today, but still due in Profile.
                        cards[i].weeklyGoals?.completed += completionDelta
                        cards[i].updateGoalTally()
                    }
                }
            }
        }
        if dailyChanged || weeklyChanged {
            updateStreak(in: &cards, today: today, dailyChanged: dailyChanged)
        }
        return true
    }

    private func updateStreak(in cards: inout [PhoneWidgetCard], today: Int, dailyChanged: Bool) {
        var count = Int(cards[today].value ?? "") ?? 0
        if dailyChanged {
            let complete = cards[today].dailyGoalTally.isComplete
            count = max(0, count + (complete ? 1 : -1))
            cards[today].value = String(count)
            for i in cards.indices {
                cards[i].weekActivity = cards[i].weekActivity?.map { day in
                    day.date == date ? WidgetWeekDay(label: day.label, active: complete, date: date) : day
                }
            }
        }
        for i in cards.indices where i > today {
            if cards[i - 1].missedDeadline { count = 0 }
            if cards[i].dailyGoalTally.isComplete { count += 1 }
            cards[i].value = String(count)
        }
    }

    private var completionDelta: Int { (next == target ? 1 : 0) - (progress == target ? 1 : 0) }

    private func update(_ card: inout PhoneWidgetCard, at i: Int) {
        var row = card.items[i]
        if row.isWeekly == true { card.weeklyGoals?.completed += completionDelta }
        else { card.dailyGoals?.completed += completionDelta }
        let minutes = row.detail.hasSuffix("′")
        row.planProgress = next
        row.progress = Double(next) / Double(target)
        row.detail = "\(next)/\(target)" + (minutes ? "′" : "")
        row.planNextProgress = next == target || minutes ? progress : next + 1
        card.items[i] = row
        card.updateGoalTally()
    }
}

// Use a stable goal UUID and local civil date. Titles never enter identifiers.
enum GoalReminderID {
    static let prefix = "klimax.notification.goal."

    private static var gregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    static func dayKey(_ date: Date) -> String {
        let day = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
    }

    static func forDay(_ date: Date) -> String {
        prefix + dayKey(date)
    }

    static func forGoal(_ goalID: UUID, on date: Date) -> String {
        prefix + goalID.uuidString + "." + dayKey(date)
    }

    static func goalID(from identifier: String) -> UUID? {
        guard identifier.hasPrefix(prefix) else { return nil }
        let parts = identifier.dropFirst(prefix.count).split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, let id = UUID(uuidString: String(parts[0])), parts[1].count == 10 else { return nil }
        let date = parts[1].split(separator: "-", omittingEmptySubsequences: false)
        guard date.count == 3, let year = Int(date[0]), let month = Int(date[1]), let day = Int(date[2]),
              let civil = gregorian.date(from: DateComponents(year: year, month: month, day: day)),
              dayKey(civil) == parts[1] else { return nil }
        return id
    }

    // A completed weekly quota stays complete through Sunday, even when
    // the widget's rolling seven-day snapshot ends earlier in that week.
    static func finishedDays(after change: PlanWidgetChange, in days: [PhoneWidgetCard]) -> [String] {
        guard change.id.hasPrefix("goal:"), let id = UUID(uuidString: String(change.id.dropFirst("goal:".count))),
              change.next == change.target, change.progress < change.target,
              let card = days.first(where: { $0.date == change.date }),
              let row = card.items.first(where: { $0.planID == change.id }),
              row.isPlanGoal, row.planTarget == change.target, row.progress == 1 else { return [] }
        var identifiers = [forGoal(id, on: change.date)]
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        if row.isWeekly == true, let week = calendar.dateInterval(of: .weekOfYear, for: change.date) {
            for offset in 1...6 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: change.date), day < week.end else { break }
                identifiers.append(forGoal(id, on: day))
            }
        }
        return identifiers
    }
}

// The extension never replaces the app's snapshot. A tap gets its own key so
// acknowledging an earlier tap cannot erase one arriving from another process.
struct PlanWidgetInbox {
    let defaults: UserDefaults
    private static let legacy = "klimax.widget.plan.pending.v1"
    private static let prefix = "klimax.widget.plan.pending.v2."

    func enqueue(_ change: PlanWidgetChange, at now: Date = Date()) -> Bool {
        guard let data = try? JSONEncoder().encode([change]) else { return false }
        let timestamp = Int64(now.timeIntervalSince1970 * 1_000_000)
        defaults.set(data, forKey: Self.prefix + "\(timestamp).\(UUID().uuidString)")
        return true
    }

    // The previous extension already projected its v1 array onto the snapshot.
    // Replay it in the app only, ahead of any newer taps.
    private func visit(consume: Bool, _ handle: (PlanWidgetChange) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let values = defaults.dictionaryRepresentation()
        let keys = values.keys.filter { $0.hasPrefix(Self.prefix) || (consume && $0 == Self.legacy) }
        for key in keys.sorted() {
            guard let data = values[key] as? Data,
                  let changes = try? JSONDecoder().decode([PlanWidgetChange].self, from: data) else { continue }
            for change in changes where calendar.startOfDay(for: change.date) <= now { handle(change) }
            if consume, defaults.data(forKey: key) == data { defaults.removeObject(forKey: key) }
        }
    }

    func consume(_ apply: (PlanWidgetChange) -> Void) {
        visit(consume: true, apply)
    }

    func projectingChanges(in snapshot: KlimaxWidgetSnapshot) -> KlimaxWidgetSnapshot {
        guard var days = snapshot.planDays, !days.isEmpty else { return snapshot }
        visit(consume: false) { _ = $0.project(onto: &days) }
        var result = snapshot
        result.planDays = days
        result.todayCards["streaks"] = days.first
        return result
    }
}

extension WidgetSharedStore {
    static func cancelFinishedGoalReminders(after change: PlanWidgetChange, in days: [PhoneWidgetCard]) {
        let ids = GoalReminderID.finishedDays(after: change, in: days)
        guard !ids.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    #if WIDGET_EXTENSION
    static func queuePlanChange(_ change: PlanWidgetChange) {
        guard let defaults, var days = load().planDays, change.project(onto: &days),
              PlanWidgetInbox(defaults: defaults).enqueue(change) else { return }
        cancelFinishedGoalReminders(after: change, in: days)
        WidgetCenter.shared.reloadTimelines(ofKind: "Klimax.Today.streaks")
        WidgetCenter.shared.reloadTimelines(ofKind: "Klimax.Today.consistency")
    }
    #else
    static func consumePlanChanges(_ apply: (PlanWidgetChange) -> Void) {
        guard let defaults else { return }
        PlanWidgetInbox(defaults: defaults).consume(apply)
    }
    #endif
}

struct PlanCheckInIntent: AppIntent {
    static let title: LocalizedStringResource = "Ενημέρωση στόχου"
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { false }
    // Start in the app's background process. No foreground transition is
    // requested, including on a cold launch.
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "Στόχος") var planID: String
    @Parameter(title: "Ημέρα") var date: Date
    @Parameter(title: "Πρόοδος") var progress: Int
    @Parameter(title: "Πλήθος") var target: Int
    @Parameter(title: "Νέα πρόοδος") var next: Int

    init() {}
    init(item: PhoneWidgetItem, date: Date) {
        planID = item.planID ?? ""
        self.date = date
        progress = item.planProgress ?? 0
        target = item.planTarget ?? 0
        next = item.planNextProgress ?? 0
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard planID.hasPrefix("goal:"), Calendar.current.isDateInToday(date), target > 0,
              (0...target).contains(progress), (0...target).contains(next), next != progress
        else { return .result() }
        let change = PlanWidgetChange(id: planID, date: date, progress: progress, target: target, next: next)
        #if WIDGET_EXTENSION
        WidgetSharedStore.queuePlanChange(change)
        #else
        TodayPlanWidget.reconcile(change)
        #endif
        return .result()
    }
}

#if !WIDGET_EXTENSION
@available(iOS, introduced: 16.4, obsoleted: 26.0)
extension PlanCheckInIntent: ForegroundContinuableIntent {}
#endif
