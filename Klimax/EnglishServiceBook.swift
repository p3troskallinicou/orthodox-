import Foundation

/// Separate, offline English editions. Only the calendar's Scripture references
/// and the user's progress identifiers are shared with the Greek reader.
struct EnglishServiceBook: Decodable {
    let schemaVersion: Int
    let prayers: [String: Reading]
    // Independent prayers have their own activity IDs. They must never
    // replace a longer office or complete an unrelated Greek prayer goal.
    let additionalPrayers: [String: Reading]
    let liturgies: [String: Liturgy]
    let readings: [String: String]
    let readingSeries: [String: [String]]
    let oldTestament: [String: String]
    let lentenDates: [String: LentenDay]
    let lentenPropers: [String: LentenProper]
    let presanctifiedSelections: Liturgy
    let basilAppointments: [BasilAppointment]
    let basilPrayers: Liturgy
    let officePrayers: [String: OfficePrayers]
    let sharedOfficeSections: [Liturgy.Section]

    static let bundled: Self? = {
        guard let url = Bundle.main.url(forResource: "services.en", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let book = try? JSONDecoder().decode(Self.self, from: data),
              book.schemaVersion == 2 else { return nil }
        return book
    }()

    struct Reading: Decodable {
        let title: String?
        // A shorter selection has its own completion history.
        let selectionID: String?
        let editionNote: String?
        let source: String
        let sourceURL: String?
        let license: String?
        let licenseURL: String?
        var body: [String]
        let paschalOpening: [String]?
        let paschalOpeningIndex: Int?
        let anchors: [String: Int]?
    }

    struct Liturgy: Decodable {
        let source: String
        let sections: [Section]

        struct Section: Decodable {
            let id: String
            let title: String
            // Read the psalm from the bundled Psalter. The blocks after it
            // carry only the repetitions and responses for this service.
            let psalm: PsalmReference?
            let blocks: [Block]
        }

        struct PsalmReference: Decodable {
            let kathisma: Int
            let number: Int
            let lineCount: Int
        }

        struct Block: Decodable {
            let id: String
            let kind: LiturgyBlockKind
            let speaker: String?
            let text: String
            let voice: LiturgyVoice?
            let rubricKind: LiturgyRubricKind?
        }
    }

    static func reading(_ id: String, on date: Date = Date()) -> Reading? {
        guard var text = bundled?.prayers[id] ?? bundled?.additionalPrayers[id],
              !text.body.isEmpty else { return nil }
        // A private rule. Do not change the openings of public offices or
        // the cached edition when switching between days.
        if let opening = text.paschalOpening {
            let index = text.paschalOpeningIndex ?? 0
            guard text.body.indices.contains(index) else { return nil }
            switch LiturgicalDate.paschalOffset(on: date) {
            case 0...38: text.body.replaceSubrange(index...index, with: opening)
            case 39...48: text.body.remove(at: index)
            default: break
            }
        }
        return text
    }

    static func liturgy(_ kind: BaseLiturgyKind) -> Liturgy? {
        bundled?.liturgies[kind.rawValue]
    }

    // A named library entry has no chosen day. Display the upcoming service
    // date on the row. A link from the calendar never calls this function.
    private static let schedules = (try? LiturgicalYearSchedule.loadAvailable()) ?? []

    // Some feast days are linked as offices. Only route the Liturgy itself
    // through this reader, and only if both readings can be displayed in full.
    static func hasLiturgy(on date: Date, ofKind kind: BaseLiturgyKind? = nil) -> Bool {
        guard let book = bundled, let repository = try? LiturgicalRepository.load(),
              let service = LiturgicalDate.featuredLiturgy(on: date, schedules: schedules, repository: repository),
              kind == nil || kind == service.kind, book.liturgies[service.kind.rawValue] != nil,
              let package = try? ServiceAssembler.assemble(date, repository: repository,
                  scheduledEntry: LiturgicalDate.entry(on: date, schedules: schedules))
        else { return false }
        return book.lections(for: package) != nil
    }

    static func libraryDate(for kind: BaseLiturgyKind, from start: Date) -> Date? {
        guard liturgy(kind) != nil else { return nil }
        let calendar = LiturgicalDate.calendar
        for offset in 0...21 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start),
                  hasLiturgy(on: day, ofKind: kind)
            else { continue }
            return day
        }
        return nil
    }

    struct Passage {
        let book: String
        let ref: String

        var key: String { book.lowercased() + "|" + ref }
        static func fromKey(_ key: String) -> Self? {
            let parts = key.split(separator: "|")
            guard parts.count == 2 else { return nil }
            return Self(book: String(parts[0]), ref: String(parts[1]))
        }
        var label: String {
            let words = book.prefix(while: \.isNumber)
            let name = book.dropFirst(words.count).capitalized
            return (words.isEmpty ? "" : String(words) + " ") + name + " " +
                ref.replacingOccurrences(of: "-", with: "–")
        }
    }

    static func gospels(for service: SundayServicePackage.DivineLiturgyService) -> [Passage] {
        ([service.gospel] + service.additionalGospels).map { Passage(book: $0.book.rawValue, ref: $0.ref) }
    }

    /// Keep a composite lection together. A missing fragment must never look
    /// like a shorter, complete reading.
    func passage(_ references: [Passage]) -> String? {
        guard !references.isEmpty, references.allSatisfy({ !$0.ref.isEmpty }) else { return nil }
        let heading = references.map(\.label).joined(separator: " · ")
        let texts = references.compactMap { readings[$0.key] ?? oldTestament[$0.key] }
        guard texts.count == references.count, texts.allSatisfy({ !$0.isEmpty }) else { return nil }
        return "[\(heading)]\n\n" + texts.joined(separator: "\n\n")
    }

    // These are the appointed readings, independent of the full office.
    // A series cannot complete a service or replace the day's Liturgy.
    enum ScriptureOffice: String, CaseIterable {
        case passion, unction, baptism, funeral, matins
        case holyMonday, holyTuesday, holyWednesday, holyThursday
        case royalHours, descent, lamentations, smallParaklesis, greatParaklesis
        case nativityHours, theophanyHours, waters

        init?(prayerID: String) {
            switch prayerID {
            case "orthodox-prayer-book-megali-pempti": self = .passion
            case "goarch-unction", "orthodox-prayer-book-megali-tetarti-euxelaio": self = .unction
            case "goarch-baptism": self = .baptism
            case "goarch-funeral": self = .funeral
            case "goarch-matins-ordinary": self = .matins
            case "orthodox-prayer-book-kuriaki-ton-vaion-esperas": self = .holyMonday
            case "orthodox-prayer-book-megali-deutera": self = .holyTuesday
            case "orthodox-prayer-book-megali-triti": self = .holyWednesday
            case "orthodox-prayer-book-megali-tetarti": self = .holyThursday
            case "orthodox-prayer-book-megali-paraskevi-ores": self = .royalHours
            case "orthodox-prayer-book-megali-paraskevi-apokathilosis": self = .descent
            case "orthodox-prayer-book-megali-paraskevi-epitafios": self = .lamentations
            case "orthodox-prayer-book-paraklesis-theotoko-mikri": self = .smallParaklesis
            case "orthodox-prayer-book-paraklesis-theotoko-megali": self = .greatParaklesis
            case "feast-nativity-hours": self = .nativityHours
            case "feast-lights-hours": self = .theophanyHours
            case "feast-lights-eve-water", "feast-lights-water": self = .waters
            default: return nil
            }
        }

        // Only a full reader's order may use the original prayer's completion action.
        var directTitle: String? {
            switch self {
            case .descent: "Vespers"
            case .baptism: "Baptism and Chrismation"
            case .unction: "Holy Unction"
            case .funeral: "Funeral Service"
            case .royalHours: "Royal Hours and Typika"
            case .waters: "Great Blessing of Waters"
            default: nil
            }
        }

        var title: String {
            switch self {
            case .passion: "The Twelve Passion Gospels and hymns"
            case .unction: "Holy Unction"
            case .baptism: "Baptism and Chrismation"
            case .funeral: "Funeral Service for a Layperson"
            case .matins: "Matins Gospel"
            case .holyMonday: "Holy Monday · Hymns and Gospel"
            case .holyTuesday: "Holy Tuesday · Hymns and Gospel"
            case .holyWednesday: "Holy Wednesday · Hymns and Gospel"
            case .holyThursday: "Holy Thursday · Hymns and readings"
            case .royalHours: "Holy Friday · Royal Hours and Typika"
            case .descent: "Descent from the Cross · Vespers"
            case .lamentations: "Holy Saturday Matins · Lamentations and readings"
            case .smallParaklesis: "Small Paraklesis · Gospel"
            case .greatParaklesis: "Great Paraklesis · Gospel"
            case .nativityHours: "Royal Hours of the Nativity · Readings"
            case .theophanyHours: "Royal Hours of Theophany · Readings"
            case .waters: "Great Blessing of Waters"
            }
        }

        enum Lesson: String {
            case prophecy = "lesson", epistle = "apostle", gospel
        }

        var order: [(title: String, lesson: Lesson)] {
            switch self {
            case .passion: return (1...12).map { ("\($0) · Gospel", .gospel) }
            case .unction:
                return (1...7).flatMap { [("\($0) · Epistle", Lesson.epistle), ("\($0) · Gospel", Lesson.gospel)] }
            case .matins: return (1...11).map { ("Eothinon \($0)", .gospel) }
            case .baptism, .funeral: return [("Epistle", .epistle), ("Gospel", .gospel)]
            case .waters:
                return [("First Prophecy", .prophecy), ("Second Prophecy", .prophecy),
                        ("Third Prophecy", .prophecy), ("Epistle", .epistle), ("Gospel", .gospel)]
            case .holyMonday, .holyTuesday, .holyWednesday, .smallParaklesis, .greatParaklesis:
                return [("Gospel", .gospel)]
            case .holyThursday: return [("Gospel", .gospel), ("Prophecy", .prophecy)]
            case .royalHours, .nativityHours, .theophanyHours:
                return ["First", "Third", "Sixth", "Ninth"].flatMap { hour in
                    [("\(hour) Hour · Prophecy", Lesson.prophecy), ("\(hour) Hour · Epistle", Lesson.epistle),
                     ("\(hour) Hour · Gospel", Lesson.gospel)]
                }
            case .descent:
                return [("Exodus", .prophecy), ("Job", .prophecy), ("Isaiah", .prophecy),
                        ("Epistle", .epistle), ("Gospel", .gospel)]
            case .lamentations:
                return [("Ezekiel", .prophecy), ("Epistle", .epistle), ("Gospel", .gospel)]
            }
        }
        var count: Int { order.count }
    }

    // The order names existing Scripture sections and the prayers placed
    // around them. The verse text is stored only once in the service book.
    struct OfficePrayers: Decodable {
        let source: String
        let note: String
        let order: [String]
        let sections: [Liturgy.Section]
        // Holy Week Matins is served the previous evening. These keys
        // identify the day commemorated, not the date of the evening service.
        let matinsCommemorations: [String: [String]]?
    }

    struct Companion {
        let office: ScriptureOffice
        let sections: [AssembledServiceSection]
        let references: [String: String]
        var prayerSource: String? = nil
        var note: String? = nil

        var readings: [AssembledServiceSection] {
            sections.filter { references[$0.id] != nil }
        }

        var scriptureSource: String {
            office.order.contains { $0.lesson == .prophecy }
                ? "Septuagint (LXX2012) · World English Bible" : "World English Bible"
        }

        var linkTitle: String {
            if sections.count == 1, let id = sections.first?.id, let ref = references[id] {
                return office.title + " · " + ref
            }
            return office.title
        }
    }

    static let companions: [ScriptureOffice: Companion] = {
        guard let book = bundled else { return [:] }
        return Dictionary(uniqueKeysWithValues: ScriptureOffice.allCases.compactMap { office in
            book.companion(for: office).map { (office, $0) }
        })
    }()

    static func companion(prayerID: String, eothinon: Int?, on date: Date? = nil) -> Companion? {
        guard let office = ScriptureOffice(prayerID: prayerID), let series = companions[office] else { return nil }
        if let date, let book = bundled, let days = book.officePrayers[office.rawValue]?.matinsCommemorations,
           let nextDay = LiturgicalDate.calendar.date(byAdding: .day, value: 1, to: date),
           let names = days[LiturgicalDate.key(nextDay)], !names.isEmpty {
            // Keep the names in a direction, separate from the spoken Triodion text.
            // A reader opened outside the verified dates retains the ordinary rubric.
            var format = Date.FormatStyle().day().month(.wide).year().locale(Locale(identifier: "en_GB"))
            format.timeZone = LiturgicalDate.calendar.timeZone
            let label = nextDay.formatted(format)
            let text = "Stand for the Synaxarion.\n\n\(label) · Menaion\n" + names.joined(separator: "\n")
            return book.companion(for: office, synaxarion: text) ?? series
        }
        if office == .waters {
            // This edition uses the same quiet prayer on both days. Only
            // the Eve may conclude at separately celebrated Great Vespers.
            let eve = prayerID == "feast-lights-eve-water"
            return Companion(office: office, sections: series.sections.filter { eve || $0.id != "en-waters-vespers" },
                             references: series.references, prayerSource: series.prayerSource,
                             note: eve ? "Eve of Theophany · 5 January. Slavonic tradition. After the hymn of return, follow the ending for the Liturgy or for separate Great Vespers. N. stands for the bishop’s name." : series.note)
        }
        if prayerID == "orthodox-prayer-book-megali-tetarti-euxelaio" {
            // The Holy Wednesday order proceeds directly from the seventh
            // prayer to forgiveness. The general Euchologion includes both.
            return Companion(office: office, sections: series.sections.filter { $0.id != "anointing" },
                             references: series.references, prayerSource: series.prayerSource,
                             note: "Holy Wednesday. The prayer of forgiveness follows the seventh prayer. The anointing takes place according to parish practice.")
        }
        guard office == .matins else { return series }
        // Only use the Gospel appointed in this day's office. A feast may
        // interrupt the weekly cycle, so never guess from the weekday.
        guard let number = eothinon, (1...series.sections.count).contains(number) else { return nil }
        let section = series.sections[number - 1]
        return Companion(office: office, sections: [section], references: series.references)
    }

    func companion(for office: ScriptureOffice, synaxarion: String? = nil) -> Companion? {
        let order = office.order
        guard let keys = readingSeries[office.rawValue], keys.count == order.count else { return nil }
        var sections: [AssembledServiceSection] = []
        var references: [String: String] = [:]
        let edition = officePrayers[office.rawValue]
        // A readings-only fallback must never inherit a full service's completion button.
        guard office.directTitle == nil || edition != nil else { return nil }
        for (index, reading) in keys.enumerated() {
            let (title, lesson) = order[index]
            let id = "en-\(office.rawValue)-\(index)"
            let deacon = office == .funeral || office == .descent
                || (office == .passion && index == 11)
            let speaker = edition == nil ? nil : (lesson == .gospel ? (deacon ? "Deacon" : "Priest") : "Reader")
            guard let item = readingSection(id: id, title: title, lesson: lesson,
                                            keys: reading.components(separatedBy: "+"), speaker: speaker) else { return nil }
            references[id] = item.passages.map(\.label).joined(separator: " · ")
            sections.append(item.section)
        }
        if let edition {
            // Each office places the shared texts in its own order. Passion
            // Matins, for instance, reads Psalm 50 after the seventh Gospel.
            let shared = sharedOfficeSections.filter { edition.order.contains($0.id) }
            let replacements = synaxarion.map { ["en-\(office.rawValue)-synaxarion-1": $0] } ?? [:]
            guard let prayers = assemble(edition.sections + shared, verses: replacements),
                  prayers.allSatisfy({ !$0.blocks.isEmpty }),
                  edition.order.filter({ references[$0] != nil }) == sections.map(\.id) else { return nil }
            let all = sections + prayers
            let ids = Set(all.map(\.id))
            guard ids.count == all.count, edition.order.count == all.count, Set(edition.order) == ids else { return nil }
            let indexed = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
            return Companion(office: office, sections: edition.order.compactMap { indexed[$0] },
                             references: references, prayerSource: edition.source, note: edition.note)
        }
        return Companion(office: office, sections: sections, references: references)
    }

    // Keep a composite reading under one heading, with the reference at
    // each change of book. Never display a partially resolved Gospel.
    private func readingSection(id: String, title: String, lesson: ScriptureOffice.Lesson,
                                keys: [String], speaker: String? = nil)
        -> (section: AssembledServiceSection, passages: [Passage])? {
        guard !keys.isEmpty else { return nil }
        var blocks: [AssembledServiceBlock] = []
        var passages: [Passage] = []
        for key in keys {
            guard let ref = Passage.fromKey(key),
                  (oldTestament[key] != nil) == (lesson == .prophecy),
                  (GospelBook(rawValue: ref.book.capitalized) != nil) == (lesson == .gospel),
                  let text = passage([ref]) else { return nil }
            passages.append(ref)
            blocks.append(.init(id: "\(id)-\(blocks.count)-\(lesson.rawValue)",
                speaker: blocks.isEmpty ? speaker : nil, kind: .spoken, textEl: text, voice: nil, rubricKind: nil))
        }
        return (.init(id: id, titleEl: title, role: nil, blocks: blocks,
                      textEl: blocks.map(\.textEl).joined(separator: "\n\n")), passages)
    }

    // This is a separate selection for the faithful. It cannot satisfy
    // hasLiturgy or replace a complete dated office in either language.
    struct LentenDay: Decodable {
        let first: String
        let second: String
        let apostle: String?
        let gospel: String?
    }

    // Both years use the same pairs of readings and chants. Key by the
    // first lesson and check the rest before applying a day's variants.
    struct LentenProper: Decodable {
        let secondReading: String
        let apostle: String?
        let first: Liturgy.Section
        let second: Liturgy.Section
        let epistle: Liturgy.Section?
        let communionHymn: String?
        let dismissal: String?
    }

    struct BasilAppointment: Decodable {
        let dates: [String]
        let occasion: String
        let apostle: String
        let gospels: [String]
        let sectionIDs: [String]
    }

    struct Selection: Identifiable {
        enum Kind: CaseIterable {
            case basil, presanctified

            var title: String {
                switch self {
                case .basil: "Divine Liturgy of St. Basil the Great"
                case .presanctified: "Liturgy of the Presanctified Gifts"
                }
            }

            var libraryTitle: String {
                switch self {
                case .basil: "Divine Liturgy of St. Basil the Great"
                case .presanctified: "Presanctified Gifts · Readings and prayers"
                }
            }
        }
        let kind: Kind
        let occasion: String?
        let source: String
        let date: Date
        let passages: [Passage]
        let sections: [AssembledServiceSection]
        var id: String { LiturgicalDate.key(date) }
        var references: String { passages.map(\.label).joined(separator: " · ") }
    }

    static let selections: [Selection] = {
        guard let book = bundled else { return [] }
        let keys = Array(book.lentenDates.keys) + book.basilAppointments.flatMap(\.dates)
        guard Set(keys).count == keys.count else { return [] }
        return keys.sorted().compactMap { key in
            let parts = key.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3,
                  let date = LiturgicalDate.calendar.date(from: DateComponents(
                    year: parts[0], month: parts[1], day: parts[2], hour: 12)),
                  LiturgicalDate.key(date) == key else { return nil }
            return book.selection(on: date, entry: LiturgicalDate.entry(on: date, schedules: schedules))
        }
    }()

    static func selection(from date: Date, kind: Selection.Kind) -> Selection? {
        let key = LiturgicalDate.key(date)
        let choices = selections.filter { $0.kind == kind }
        return choices.first { $0.id >= key } ?? choices.last
    }

    static func selection(on date: Date) -> Selection? {
        let key = LiturgicalDate.key(date)
        return selections.first { $0.id == key }
    }

    // The calendar may include this rite in the preceding service instead
    // of listing it separately. It always has its own five readings.
    static func blessingOfWaters(on date: Date) -> Companion? {
        switch LiturgicalDate.key(date).suffix(5) {
        case "01-05": companion(prayerID: "feast-lights-eve-water", eothinon: nil)
        case "01-06": companion(prayerID: "feast-lights-water", eothinon: nil)
        default: nil
        }
    }

    func selection(on date: Date, entry: LiturgicalYearEntry?) -> Selection? {
        let key = LiturgicalDate.key(date)
        if let feast = basilAppointments.first(where: { $0.dates.contains(key) }) {
            if let entry {
                guard entry.date == key, entry.divineLiturgy, entry.liturgyKind == .basil else { return nil }
                // Some Sundays take their readings from the annual Kanonion.
                if let apostle = entry.apostle, Passage(book: apostle.book, ref: apostle.ref).key != feast.apostle { return nil }
                let gospels = ([entry.gospel].compactMap { $0 } + (entry.additionalGospels ?? []))
                    .map { Passage(book: $0.book.rawValue, ref: $0.ref).key }
                guard gospels.isEmpty || gospels == feast.gospels else { return nil }
            }
            guard let epistle = readingSection(id: "en-basil-epistle", title: "Epistle", lesson: .epistle,
                                               keys: [feast.apostle], speaker: "Reader"),
                  let gospel = readingSection(id: "en-basil-gospel", title: "Gospel", lesson: .gospel,
                                              keys: feast.gospels, speaker: "Deacon"),
                  let evangelist = gospel.passages.first?.book.capitalized else { return nil }
            // The four vesperal feasts and the Sunday tones have distinct orders.
            // Stop on missing sections instead of showing an abbreviated service.
            let selected = Set(feast.sectionIDs)
            let parts = basilPrayers.sections.filter { selected.contains($0.id) }
            guard selected.count == feast.sectionIDs.count, parts.count == selected.count,
                  Set(parts.map(\.id)) == selected,
                  let prayers = assemble(parts, verses: [:], epistleLabel: epistle.passages.first?.label,
                                         evangelist: evangelist) else { return nil }
            var byID = Dictionary(uniqueKeysWithValues: prayers.map { ($0.id, $0) })
            guard feast.sectionIDs.filter({ $0 == epistle.section.id || $0 == gospel.section.id })
                    == [epistle.section.id, gospel.section.id] else { return nil }
            byID[epistle.section.id] = epistle.section
            byID[gospel.section.id] = gospel.section
            let ordered = feast.sectionIDs.compactMap { byID[$0] }
            guard ordered.count == feast.sectionIDs.count,
                  ordered.allSatisfy({ !$0.blocks.isEmpty && $0.blocks.allSatisfy { !$0.textEl.isEmpty } }) else { return nil }
            return Selection(kind: .basil, occasion: feast.occasion, source: basilPrayers.source, date: date,
                             passages: epistle.passages + gospel.passages, sections: ordered)
        }
        guard let day = lentenDates[key], let proper = lentenPropers[day.first],
              proper.secondReading == day.second, proper.apostle == day.apostle,
              (proper.epistle == nil) == (day.apostle == nil),
              (proper.communionHymn == nil) == (day.apostle == nil),
              day.gospel == nil || day.gospel?.hasPrefix("matthew|") == true,
              let first = Passage.fromKey(day.first), let second = Passage.fromKey(day.second),
              let lessonOne = passage([first]), let lessonTwo = passage([second]) else { return nil }
        let offset = LiturgicalDate.paschalOffset(on: date)
        switch offset {
        case -48 ... -9:
            guard first.book == "genesis", second.book == "proverbs",
                  (day.apostle == nil) == (day.gospel == nil) else { return nil }
        case -6 ... -4:
            guard first.book == "exodus", second.book == "job",
                  day.apostle == nil, day.gospel != nil else { return nil }
        default: return nil
        }
        if let entry {
            guard entry.date == key, entry.divineLiturgy, entry.liturgyKind == .presanctified,
                  entry.apostle.map({ Passage(book: $0.book, ref: $0.ref).key }) == day.apostle,
                  entry.gospel.map({ Passage(book: $0.book.rawValue, ref: $0.ref).key }) == day.gospel,
                  entry.additionalGospels?.isEmpty != false else { return nil }
        }
        var passages = [first, second]
        var verses = ["english-first-lesson": lessonOne, "english-second-lesson": lessonTwo]
        for (id, key) in [("english-apostle", day.apostle), ("english-gospel", day.gospel)] {
            guard let key else { continue }
            guard let ref = Passage.fromKey(key), let text = passage([ref]) else { return nil }
            verses[id] = text
            passages.append(ref)
        }
        var parts: [Liturgy.Section] = []
        for section in presanctifiedSelections.sections {
            switch section.id {
            case "light":
                parts += [proper.first, section, proper.second]
            case "gospel":
                if let epistle = proper.epistle { parts.append(epistle) }
                if day.gospel != nil { parts.append(section) }
            case "illumination":
                // Wednesday of the fourth week through Holy Wednesday.
                if offset >= -25 { parts.append(section) }
            default:
                parts.append(section)
            }
        }
        verses["presanctified-en-communion-14"] = proper.communionHymn
        verses["presanctified-en-dismissal-10"] = proper.dismissal
        guard let sections = assemble(parts, verses: verses),
              sections.flatMap(\.blocks).filter({ LiturgicalNotation.isReading(id: $0.id, text: $0.textEl) }).count == passages.count
        else { return nil }
        var credit = presanctifiedSelections.source
        if day.second == "proverbs|12:23-13:9" {
            credit += " Proverbs 13:6 from the Alexandrine appendix to Brenton’s Septuagint (1851)."
        }
        if passages.count > 2 { credit += " New Testament readings from the World English Bible." }
        let occasion = [-6: "Holy Monday", -5: "Holy Tuesday", -4: "Holy Wednesday"][offset]
        return Selection(kind: .presanctified, occasion: occasion, source: credit,
                         date: date, passages: passages, sections: sections)
    }

    private func lections(for package: SundayServicePackage) -> (epistle: Passage, gospels: [Passage])? {
        let service = package.services.divineLiturgy
        // Without a dated appointment, Pascha takes precedence over a
        // coincident fixed commemoration in the generic Epistle calendar.
        let epistle = package.sunday.id == "pascha" && !service.hasDatedApostle
            ? package.sunday.divineLiturgyApostle : service.apostle
        guard let epistle else { return nil }
        let apostle = Passage(book: epistle.book, ref: epistle.ref)
        let gospels = Self.gospels(for: service)
        guard ([apostle] + gospels).allSatisfy({ readings[$0.key]?.isEmpty == false }) else { return nil }
        return (apostle, gospels)
    }

    func sections(for package: SundayServicePackage) -> [AssembledServiceSection]? {
        guard let edition = liturgies[package.baseLiturgy.rawValue], let lessons = lections(for: package),
              let epistle = passage([lessons.epistle]), let gospel = passage(lessons.gospels) else { return nil }
        return assemble(edition.sections, verses: ["english-apostle": epistle, "english-gospel": gospel],
                        epistleLabel: lessons.epistle.label, evangelist: package.services.divineLiturgy.gospel.book.rawValue)
    }

    private func psalmLines(_ ref: Liturgy.PsalmReference) -> [String]? {
        guard let body = prayers["orthodox-prayer-book-psaltirion-\(ref.kathisma)"]?.body,
              let heading = body.firstIndex(of: "@h:Psalm \(ref.number)") else { return nil }
        let lines = body.dropFirst(heading + 1).prefix { !$0.hasPrefix("@h:") }
            .filter { !$0.hasPrefix("@r:") }
        guard !lines.isEmpty, lines.count == ref.lineCount,
              lines.allSatisfy({ !$0.isEmpty && !$0.hasPrefix("@") }) else { return nil }
        return lines
    }

    private func assemble(_ parts: [Liturgy.Section], verses: [String: String], epistleLabel: String? = nil,
                          evangelist: String? = nil) -> [AssembledServiceSection]? {
        var sections: [AssembledServiceSection] = []
        for section in parts {
            var blocks: [AssembledServiceBlock] = []
            if let ref = section.psalm {
                guard let lines = psalmLines(ref) else { return nil }
                for (index, line) in lines.enumerated() {
                    blocks.append(.init(id: "\(section.id)-verse-\(index + 1)", speaker: index == 0 ? "Reader" : nil,
                                        kind: .spoken, textEl: line, voice: nil, rubricKind: nil))
                }
            }
            for block in section.blocks {
                let text: String
                if block.kind == .placeholder {
                    guard let resolved = verses[block.id] else { return nil }
                    text = resolved
                } else if ["chrysostom-en-lessons-24", "chrysostom-en-lessons-26", "chrysostom-en-lessons-35",
                           "basil-en-lessons-24", "basil-en-lessons-26", "basil-en-lessons-35"].contains(block.id) {
                    guard let evangelist else { return nil }
                    text = block.text.replacingOccurrences(of: "[name]", with: evangelist)
                } else if block.id == "chrysostom-en-lessons-10" || block.id == "basil-en-lessons-10" {
                    // This rubric lists sample Epistle titles. Show the actual appointment.
                    guard let epistleLabel else { return nil }
                    text = epistleLabel
                } else {
                    text = verses[block.id] ?? block.text
                }
                blocks.append(.init(id: block.id, speaker: block.speaker,
                    kind: block.kind == .placeholder ? .spoken : block.kind,
                    textEl: text, voice: block.voice, rubricKind: block.rubricKind))
            }
            sections.append(.init(id: section.id, titleEl: section.title, role: nil, blocks: blocks,
                                  textEl: blocks.map(\.textEl).joined(separator: "\n\n")))
        }
        return sections
    }
}
