//
//  LiturgicalServices.swift
//  Klimax
//
//  Greek Orthodox Sunday resolver and service assembler. The engine contains
//  calendar logic only; service text lives exclusively in bundled JSON files.
//

import Foundation

enum GospelBook: String, Decodable, Hashable { case Matthew, Mark, Luke, John }

struct GospelRef: Decodable, Hashable {
    let book: GospelBook
    let ref: String
    let displayEl: String
    let textEl: String?
    let textSource: String?

    enum CodingKeys: String, CodingKey {
        case book, ref
        case displayEl = "display_el"
        case textEl = "text_el"
        case textSource = "text_source"
    }
}

/// Ἀποστολικὸ ἀνάγνωσμα. Τὸ `book` εἶναι τὸ id τοῦ βιβλίου ὅπως στὸ scripture.json
/// (π.χ. "romans", "2timothy") — ἔτσι δὲν χρειάζεται σκληρὴ ἀντιστοίχιση ἐδῶ.
struct ApostleRef: Decodable, Hashable {
    let book: String
    let ref: String
    let displayEl: String
    let textEl: String?
    let textSource: String?

    enum CodingKeys: String, CodingKey {
        case book, ref
        case displayEl = "display_el"
        case textEl = "text_el"
        case textSource = "text_source"
    }
}

/// Date-specific precedence for the Apostolos only. This deliberately lives
/// outside fixed feast Gospel overrides, so a saint's Apostolos can replace
/// the ordinary Sunday Epistle without changing that Sunday's Gospel.
struct ApostleDateOverride: Decodable, Identifiable, Hashable {
    let id: String
    let dateNewCalendar: String
    let apostle: ApostleRef

    enum CodingKeys: String, CodingKey {
        case id, apostle
        case dateNewCalendar = "date_new_calendar"
    }
}

/// Ἐτήσιες ἀναγνώσεις. Τὸ «ἐλεγμένο» ἀφορᾷ μόνο τὶς ἀναφορὲς
/// Εὐαγγελίου/Ἀποστόλου, ΟΧΙ τὴν πλήρη ἀκολουθία.
/// Availability and editorial verification are separate: bundled annual
/// readings remain readable while their source review is tracked internally.
struct YearlySundayEntry: Decodable, Hashable {
    let date: String
    let echos: Int?
    let eothinon: Int?
    let apostle: ApostleRef
    let gospel: GospelRef
    let additionalGospels: [GospelRef]?
    let liturgicalOccasion: String?
    let readingsVerificationStatus: String?
    let readingsSourceOrganisation: String?
    let readingsSourceURL: String?
    let readingsSourceIssue: Int?
    let readingsReviewDate: String?
    let readingsSourceEdition: String?
    let readingsSourcePage: String?
    let readingsFirstReviewer: String?
    let readingsSecondReviewer: String?

    var hasAvailableReadings: Bool {
        Self.validISODate(date) && !gospel.ref.isEmpty && !apostle.ref.isEmpty &&
            !apostle.book.isEmpty && !gospel.displayEl.isEmpty && !apostle.displayEl.isEmpty
    }

    var hasCheckedGreekSundayReadings: Bool {
        guard readingsSourceOrganisation == "Αποστολική Διακονία της Εκκλησίας της Ελλάδος",
              let reviewDate = readingsReviewDate, Self.validISODate(reviewDate),
              Self.validISODate(date), !gospel.ref.isEmpty, !apostle.ref.isEmpty,
              !apostle.book.isEmpty, !gospel.displayEl.isEmpty, !apostle.displayEl.isEmpty
        else { return false }
        switch readingsVerificationStatus {
        case "checked_primary_sunday_sheet":
            guard let rawURL = readingsSourceURL, let url = URL(string: rawURL),
                  url.scheme == "https", url.host == "apostoliki-diakonia.gr",
                  url.pathExtension.lowercased() == "pdf" else { return false }
            return (readingsSourceIssue ?? 0) > 0
        case "checked_primary_diptycha":
            return (readingsSourceEdition?.contains("Δίπτυχα") ?? false) &&
                (readingsSourceEdition?.contains(String(date.prefix(4))) ?? false) &&
                !(readingsSourcePage?.isEmpty ?? true) &&
                !(readingsFirstReviewer?.isEmpty ?? true) &&
                !(readingsSecondReviewer?.isEmpty ?? true) &&
                readingsFirstReviewer != readingsSecondReviewer
        default:
            return false
        }
    }

    private static func validISODate(_ value: String) -> Bool {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        guard let parsed = formatter.date(from: value) else { return false }
        return formatter.string(from: parsed) == value
    }

    enum CodingKeys: String, CodingKey {
        case date, echos, eothinon, apostle, gospel
        case additionalGospels = "additional_gospels"
        case liturgicalOccasion = "liturgical_occasion"
        case readingsVerificationStatus = "readings_verification_status"
        case readingsSourceOrganisation = "readings_source_organisation"
        case readingsSourceURL = "readings_source_url"
        case readingsSourceIssue = "readings_source_issue"
        case readingsReviewDate = "readings_review_date"
        case readingsSourceEdition = "readings_source_edition"
        case readingsSourcePage = "readings_source_page"
        case readingsFirstReviewer = "readings_first_reviewer"
        case readingsSecondReviewer = "readings_second_reviewer"
    }
}

enum BaseLiturgyKind: String, Decodable, Hashable { case chrysostom, basil, presanctified }

enum BaseLiturgySectionRole: String, Decodable, Hashable {
    case preparation, opening, greatLitany = "great_litany", antiphons
    case littleEntrance = "little_entrance", trisagion, readings
    case apostleSlot = "apostle_slot", gospelSlot = "gospel_slot"
    case cherubicHymn = "cherubic_hymn", greatEntrance = "great_entrance"
    case creed, anaphora, epiclesis, commemorations
    case lordsPrayer = "lords_prayer", communion, thanksgiving, dismissal, other
}

enum LiturgyBlockKind: String, Decodable, Hashable {
    case spoken, rubric, placeholder
}

/// Πῶς ἐκφέρεται ἀπὸ τὸν Ἱερέα: μυστικῶς (σιγανὴ εὐχὴ) ἢ ἐκφώνως (δυνατά).
enum LiturgyVoice: String, Codable, Hashable {
    case silent, aloud

    var caption: String {
        switch self {
        case .silent: return "Χαμηλόφωνα"
        case .aloud: return "Εκφώνως"
        }
    }

    // Responses and rubrics may intervene between the prayer and its conclusion.
    // An unmarked priest's line ends the run without inventing a direction.
    static func changes<Block: PriestVoiceBlock>(in sections: [[Block]]) -> [String: Self] {
        var cues: [String: Self] = [:]
        var quiet = false
        for blocks in sections {
            var firstPrayer = true
            for block in blocks where block.kind == .spoken {
                // A deacon's quiet request has its own direction and does
                // not change the priest's voice for the following response.
                if block.speaker == "Deacon", let voice = block.voice {
                    cues[block.id] = voice
                    continue
                }
                guard block.speaker == "Ἱερεύς" || block.speaker == "Priest" else { continue }
                let next = block.voice == .silent
                if let voice = block.voice, next != quiet || (firstPrayer && next) {
                    cues[block.id] = voice
                }
                firstPrayer = false
                quiet = next
            }
        }
        return cues
    }
}

protocol PriestVoiceBlock {
    var id: String { get }
    var kind: LiturgyBlockKind { get }
    var speaker: String? { get }
    var voice: LiturgyVoice? { get }
}

/// Διάκριση rubric: χρυσὸς τίτλος ἢ λειτουργικὴ ὁδηγία.
enum LiturgyRubricKind: String, Decodable, Hashable {
    case heading, instruction
}

struct BaseLiturgyBlock: Decodable, Identifiable, Hashable, PriestVoiceBlock {
    let id: String
    let speaker: String?
    let kind: LiturgyBlockKind
    let textEl: String
    let voice: LiturgyVoice?
    let rubricKind: LiturgyRubricKind?
    enum CodingKeys: String, CodingKey {
        case id, speaker, kind, voice, rubricKind
        case textEl = "text_el"
    }
}

struct BaseLiturgySection: Decodable, Identifiable, Hashable {
    let id: String
    let titleEl: String
    let role: BaseLiturgySectionRole?
    let textEl: String
    let blocks: [BaseLiturgyBlock]
    enum CodingKeys: String, CodingKey {
        case id, role, blocks
        case titleEl = "title_el", textEl = "text_el"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        titleEl = try c.decode(String.self, forKey: .titleEl)
        role = try c.decodeIfPresent(BaseLiturgySectionRole.self, forKey: .role)
        blocks = try c.decodeIfPresent([BaseLiturgyBlock].self, forKey: .blocks) ?? []
        textEl = try c.decodeIfPresent(String.self, forKey: .textEl)
            ?? blocks.map(\.textEl).joined(separator: "\n\n")
    }
}

struct LiturgyPlaceholders: Decodable, Hashable {
    let apostle: String
    let gospel: String
    let troparia: String
    let kontakia: String
    let commemorations: String
    let koinonikon: String
    let prokeimenon: String
    let hierarch: String
    let deceased: String

    enum CodingKeys: String, CodingKey {
        case apostle, gospel, troparia, kontakia, commemorations, koinonikon, prokeimenon
        case hierarch, deceased
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        apostle = try c.decode(String.self, forKey: .apostle)
        gospel = try c.decode(String.self, forKey: .gospel)
        troparia = try c.decode(String.self, forKey: .troparia)
        kontakia = try c.decode(String.self, forKey: .kontakia)
        commemorations = try c.decode(String.self, forKey: .commemorations)
        koinonikon = try c.decodeIfPresent(String.self, forKey: .koinonikon) ?? "{{KOINONIKON}}"
        prokeimenon = try c.decodeIfPresent(String.self, forKey: .prokeimenon) ?? "{{PROKEIMENON}}"
        hierarch = try c.decodeIfPresent(String.self, forKey: .hierarch) ?? "{{HIERARCH}}"
        deceased = try c.decodeIfPresent(String.self, forKey: .deceased) ?? "{{DECEASED}}"
    }
}

struct BaseLiturgy: Decodable, Hashable {
    let id: BaseLiturgyKind
    let titleEl: String
    let language: String
    let sourceStatus: String
    let sections: [BaseLiturgySection]
    let placeholders: LiturgyPlaceholders
    enum CodingKeys: String, CodingKey {
        case id, language, sections, placeholders
        case titleEl = "title_el"
        case sourceStatus = "source_status"
    }
}

enum SundayCycle: String, Decodable, Hashable {
    case triodion, greatLent = "great_lent", holyWeek = "holy_week"
    case paschaPentecostarion = "pascha_pentecostarion"
    case pentecostMatthew = "pentecost_matthew", pentecostLuke = "pentecost_luke"
    case fixedOverride = "fixed_override"
}

enum OrthrosGospelPolicy: String, Decodable, Hashable {
    case eothinonCycle = "eothinon_cycle", feastSpecific = "feast_specific"
    case none, requiresYearlyCalendar = "requires_yearly_calendar"
}

/// Ἀναστάσιμος ἦχος τῆς Ὀκτωήχου (1–8). Ὑπολογίζεται ἀπὸ τὴν ἡμερομηνία,
/// δὲν ἀποθηκεύεται — γιατὶ στὸ Τριῴδιο/Σαρακοστὴ ἐξαρτᾶται ἀπὸ τὴ χρονιά.
enum Echos: Int, Hashable, CaseIterable {
    case first = 1, second, third, fourth
    case plagalFirst, plagalSecond, grave, plagalFourth

    init?(number: Int) { self.init(rawValue: number) }
    var number: Int { rawValue }

    /// Ἐμφάνιση στὸν χρήστη (πολυτονικό, ὅπως στὰ λειτουργικὰ βιβλία).
    var displayEl: String {
        switch self {
        case .first:        return "Ἦχος α΄"
        case .second:       return "Ἦχος β΄"
        case .third:        return "Ἦχος γ΄"
        case .fourth:       return "Ἦχος δ΄"
        case .plagalFirst:  return "Ἦχος πλ. α΄"
        case .plagalSecond: return "Ἦχος πλ. β΄"
        case .grave:        return "Ἦχος βαρύς"
        case .plagalFourth: return "Ἦχος πλ. δ΄"
        }
    }

    /// Σταθερὸ κλειδὶ γιὰ δεδομένα (προκείμενα/ἀπολυτίκια κατ᾿ ἦχον).
    var key: String {
        switch self {
        case .grave: return "grave"
        default:     return String(rawValue)
        }
    }
}

struct SundayServiceDefinition: Decodable, Identifiable, Hashable {
    let id: String
    let titleEl: String
    let titleEn: String?
    let cycle: SundayCycle
    let relativeToPaschaDays: Int?
    let pentecostWeek: Int?
    let divineLiturgyGospel: GospelRef
    let divineLiturgyApostle: ApostleRef?
    let orthrosGospelPolicy: OrthrosGospelPolicy
    let defaultLiturgy: BaseLiturgyKind
    let needsYearlyCalendarVerification: Bool

    enum CodingKeys: String, CodingKey {
        case id, cycle
        case titleEl = "title_el", titleEn = "title_en"
        case relativeToPaschaDays = "relative_to_pascha_days"
        case pentecostWeek = "pentecost_week"
        case divineLiturgyGospel = "divine_liturgy_gospel"
        case divineLiturgyApostle = "divine_liturgy_apostle"
        case orthrosGospelPolicy = "orthros_gospel_policy"
        case defaultLiturgy = "default_liturgy"
        case needsYearlyCalendarVerification = "needs_yearly_calendar_verification"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        titleEl = try c.decode(String.self, forKey: .titleEl)
        titleEn = try c.decodeIfPresent(String.self, forKey: .titleEn)
        cycle = try c.decode(SundayCycle.self, forKey: .cycle)
        relativeToPaschaDays = try c.decodeIfPresent(Int.self, forKey: .relativeToPaschaDays)
        pentecostWeek = try c.decodeIfPresent(Int.self, forKey: .pentecostWeek)
        divineLiturgyGospel = try c.decode(GospelRef.self, forKey: .divineLiturgyGospel)
        divineLiturgyApostle = try c.decodeIfPresent(ApostleRef.self, forKey: .divineLiturgyApostle)
        orthrosGospelPolicy = try c.decodeIfPresent(OrthrosGospelPolicy.self, forKey: .orthrosGospelPolicy) ?? .eothinonCycle
        defaultLiturgy = try c.decode(BaseLiturgyKind.self, forKey: .defaultLiturgy)
        needsYearlyCalendarVerification = try c.decodeIfPresent(Bool.self, forKey: .needsYearlyCalendarVerification) ?? false
    }

    init(id: String, titleEl: String, cycle: SundayCycle, gospel: GospelRef,
         orthrosPolicy: OrthrosGospelPolicy, defaultLiturgy: BaseLiturgyKind,
         requiresVerification: Bool = false) {
        self.id = id; self.titleEl = titleEl; titleEn = nil; self.cycle = cycle
        relativeToPaschaDays = nil; pentecostWeek = nil
        divineLiturgyGospel = gospel; orthrosGospelPolicy = orthrosPolicy
        divineLiturgyApostle = nil
        self.defaultLiturgy = defaultLiturgy
        needsYearlyCalendarVerification = requiresVerification
    }

    init(base: SundayServiceDefinition, gospel: GospelRef, apostle: ApostleRef, occasion: String? = nil) {
        id = base.id; titleEl = occasion?.isEmpty == false ? occasion! : base.titleEl; titleEn = base.titleEn; cycle = base.cycle
        relativeToPaschaDays = base.relativeToPaschaDays
        pentecostWeek = base.pentecostWeek
        divineLiturgyGospel = gospel
        divineLiturgyApostle = apostle
        orthrosGospelPolicy = base.orthrosGospelPolicy
        defaultLiturgy = base.defaultLiturgy
        needsYearlyCalendarVerification = base.needsYearlyCalendarVerification
    }
}

struct EothinonDefinition: Decodable, Hashable {
    let eothinon: Int
    let titleEl: String
    let gospel: GospelRef
    enum CodingKeys: String, CodingKey { case eothinon, gospel; case titleEl = "title_el" }
}

struct FixedFeastOverride: Decodable, Identifiable, Hashable {
    let id: String
    let dateNewCalendar: String?
    let rule: String?
    let titleEl: String
    let defaultLiturgy: BaseLiturgyKind
    let gospel: GospelRef
    enum CodingKeys: String, CodingKey {
        case id, rule, gospel
        case dateNewCalendar = "date_new_calendar", titleEl = "title_el"
        case defaultLiturgy = "default_liturgy"
    }
}

enum ScheduledServiceKind { case vespers, orthros, divineLiturgy }

struct LiturgicalYearSchedule: Decodable {
    let schemaVersion: Int
    let year: Int
    let jurisdiction: String
    let status: String
    let note: String
    let entries: [LiturgicalYearEntry]

    enum CodingKeys: String, CodingKey {
        case year, jurisdiction, status, note, entries
        case schemaVersion = "schema_version"
    }

    static func load(year: Int) throws -> LiturgicalYearSchedule {
        let resource = "typikon-services-\(year)"
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json") else {
            throw NSError(domain: "Klimax.Typikon", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Δὲν ἔχει ἐνσωματωθεῖ ἀκόμη ἐγκεκριμένη Τυπικὴ Διάταξη γιὰ τὸ \(year)."
            ])
        }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }

    static func loadAvailable() throws -> [LiturgicalYearSchedule] {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        let schedules = try urls
            .filter { $0.deletingPathExtension().lastPathComponent.hasPrefix("typikon-services-") }
            .map { try JSONDecoder().decode(Self.self, from: Data(contentsOf: $0)) }
            .sorted { $0.year < $1.year }
        guard !schedules.isEmpty else {
            throw NSError(domain: "Klimax.Typikon", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Δὲν βρέθηκε ἐνσωματωμένη ἐτήσια Τυπικὴ Διάταξη."
            ])
        }
        return schedules
    }

    func entries(for kind: ScheduledServiceKind) -> [LiturgicalYearEntry] {
        entries.filter { $0.includes(kind) }
    }
}

struct LiturgicalYearEntry: Decodable, Identifiable, Hashable {
    let date: String
    let title: String
    let vespers: Bool
    let orthros: Bool
    let divineLiturgy: Bool
    let liturgyKind: BaseLiturgyKind?
    let officeBasis: String
    // Dated Typikon readings, independently of the calendar's service label.
    // Optional so existing annual schedules remain compatible.
    let apostle: ApostleRef?
    let gospel: GospelRef?
    let additionalGospels: [GospelRef]?
    // Only the explicitly sourced parts of a dated service override its base.
    let blockTextOverrides: [String: String]?

    var id: String { date }

    enum CodingKeys: String, CodingKey {
        case date, title, vespers, orthros, apostle, gospel
        case additionalGospels = "additional_gospels"
        case blockTextOverrides = "block_text_overrides"
        case divineLiturgy = "divine_liturgy"
        case liturgyKind = "liturgy_kind"
        case officeBasis = "office_basis"
    }

    func includes(_ kind: ScheduledServiceKind) -> Bool {
        switch kind {
        case .vespers: return vespers
        case .orthros: return orthros
        case .divineLiturgy: return divineLiturgy
        }
    }
}

struct AssembledServiceSection: Identifiable, Hashable {
    let id: String
    let titleEl: String
    let role: BaseLiturgySectionRole?
    let blocks: [AssembledServiceBlock]
    let textEl: String
}

struct AssembledServiceBlock: Identifiable, Hashable, PriestVoiceBlock {
    let id: String
    let speaker: String?
    let kind: LiturgyBlockKind
    let textEl: String
    let voice: LiturgyVoice?
    let rubricKind: LiturgyRubricKind?
}

enum ServiceAssemblyStatus: String, Hashable { case placeholder, assembled }

struct SundayServicePackage: Hashable {
    struct SimpleService: Hashable {
        let included: Bool, textEl: String?, status: ServiceAssemblyStatus
    }
    struct OrthrosService: Hashable {
        let included: Bool, gospel: GospelRef?, textEl: String?, status: ServiceAssemblyStatus
    }
    struct DivineLiturgyService: Hashable {
        let included: Bool
        let baseLiturgy: BaseLiturgyKind
        let titleEl: String
        let gospel: GospelRef
        // Carry the selected references through assembly so a different edition
        // can use the same calendar without parsing the Greek paragraphs.
        let additionalGospels: [GospelRef]
        let apostle: ApostleRef?
        let hasDatedApostle: Bool
        let echos: Echos?
        let eothinon: Int?
        let sections: [AssembledServiceSection]
        let textEl: String
        let status: ServiceAssemblyStatus
    }
    struct Services: Hashable {
        let vespers: SimpleService
        let orthros: OrthrosService
        let divineLiturgy: DivineLiturgyService
    }
    let date: String
    let sunday: SundayServiceDefinition
    let baseLiturgy: BaseLiturgyKind
    let services: Services
    let warnings: [String]
}

struct ServiceSearchResult: Identifiable, Hashable {
    let id: String
    let sectionId: String
    let sectionTitleEl: String?
    let blockId: String
    let speaker: String?
    let matchText: String
    let snippet: String
    let startOffset: Int
    let endOffset: Int
}

struct LiturgicalConfiguration: Hashable {
    enum Jurisdiction: String, Hashable { case constantinopolitan }
    enum CivilCalendar: String, Hashable { case newCalendar }
    var jurisdiction: Jurisdiction = .constantinopolitan
    var civilCalendar: CivilCalendar = .newCalendar
    var timeZone: TimeZone = .current
    var eothinonAnchor: Int = 1
}

/// Κοινωνικὰ Κυριακῶν (ὑμνολογικὸ κείμενο, ὄχι περικοπὴ Γραφῆς).
struct KoinonikonEntry: Decodable, Hashable {
    let textEl: String
    let refEl: String?
    enum CodingKeys: String, CodingKey {
        case textEl = "text_el"
        case refEl = "ref_el"
    }
}

struct KoinonikaData: Decodable, Hashable {
    let defaultEntry: KoinonikonEntry
    let overrides: [String: KoinonikonEntry]
    enum CodingKeys: String, CodingKey {
        case defaultEntry = "default"
        case overrides
    }
    /// Κοινωνικὸν γιὰ συγκεκριμένη Κυριακή: εἰδικὸ ἂν ὑπάρχει, ἀλλιῶς τὸ σταθερό.
    func entry(for sundayID: String) -> KoinonikonEntry {
        overrides[sundayID] ?? defaultEntry
    }
}

/// Κοντάκια Κυριακῶν (ὑμνολογικὸ κείμενο). Σταθερὸ «Προστασία τῶν Χριστιανῶν»
/// γιὰ τὶς κοινὲς Κυριακές· εἰδικὰ γιὰ Τριῴδιο/Πεντηκοστάριο/ἑορτές.
struct KontakionEntry: Decodable, Hashable {
    let textEl: String
    let echoEl: String?
    enum CodingKeys: String, CodingKey {
        case textEl = "text_el"
        case echoEl = "echo_el"
    }
}

struct KontakiaData: Decodable, Hashable {
    let defaultEntry: KontakionEntry?
    let overrides: [String: KontakionEntry]
    enum CodingKeys: String, CodingKey {
        case defaultEntry = "default"
        case overrides
    }
    func entry(for sundayID: String) -> KontakionEntry? {
        overrides[sundayID] ?? defaultEntry
    }
}

/// Προκείμενον Λειτουργίας. Ἀναστάσιμον κατ' ἦχον (by_echos) ἢ εἰδικὸ ἑορτῆς
/// (overrides κατὰ sunday-id). Ἔχει κύριο στίχο + (προαιρετικὰ) τὸν στίχο του.
struct ProkeimenonEntry: Decodable, Hashable {
    let textEl: String
    let stichosEl: String?
    let echoEl: String?
    enum CodingKeys: String, CodingKey {
        case textEl = "text_el"
        case stichosEl = "stichos_el"
        case echoEl = "echo_el"
    }
}

struct ProkeimenaData: Decodable, Hashable {
    let byEchos: [String: ProkeimenonEntry]
    let overrides: [String: ProkeimenonEntry]
    enum CodingKeys: String, CodingKey {
        case byEchos = "by_echos"
        case overrides
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        byEchos = try c.decodeIfPresent([String: ProkeimenonEntry].self, forKey: .byEchos) ?? [:]
        overrides = try c.decodeIfPresent([String: ProkeimenonEntry].self, forKey: .overrides) ?? [:]
    }
    /// Εἰδικὸ ἑορτῆς ἔχει προτεραιότητα· ἀλλιῶς ἀναστάσιμο κατ' ἦχον· ἀλλιῶς nil.
    func entry(echosKey: String?, sundayID: String) -> ProkeimenonEntry? {
        if let override = overrides[sundayID] { return override }
        guard let key = echosKey else { return nil }
        return byEchos[key]
    }
}

/// Ἀπολυτίκιον (τροπάριον Μικρᾶς Εἰσόδου). Ἀναστάσιμον κατ' ἦχον (by_echos),
/// εἰδικὸ ἑορτῆς ποὺ ἀντικαθιστᾶ (overrides), ἢ πρόσθετο ποὺ προστίθεται στὸ
/// ἀναστάσιμο (additions — π.χ. τῆς ἡμέρας στὶς Κυριακὲς τῆς Σαρακοστῆς).
/// `label`: ἐτικέτα κεφαλίδας (π.χ. «Ἀπολυτίκιον τοῦ Ἁγίου»)· ἀλλιῶς «Ἀπολυτίκιον».
/// `preformatted == true`: τὸ text_el ἔχει ἤδη τὶς ἐτικέτες του (π.χ. δύο
/// ἀπολυτίκια Βαΐων σὲ διαφορετικοὺς ἤχους) — δὲν προστίθεται αὐτόματη κεφαλίδα.
struct ApolytikionEntry: Decodable, Hashable {
    let textEl: String
    let echoEl: String?
    let label: String?
    let preformatted: Bool?
    enum CodingKeys: String, CodingKey {
        case textEl = "text_el"
        case echoEl = "echo_el"
        case label
        case preformatted
    }
}

struct ApolytikiaData: Decodable, Hashable {
    let byEchos: [String: ApolytikionEntry]
    let overrides: [String: ApolytikionEntry]
    let additions: [String: ApolytikionEntry]
    enum CodingKeys: String, CodingKey {
        case byEchos = "by_echos"
        case overrides
        case additions
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        byEchos = try c.decodeIfPresent([String: ApolytikionEntry].self, forKey: .byEchos) ?? [:]
        overrides = try c.decodeIfPresent([String: ApolytikionEntry].self, forKey: .overrides) ?? [:]
        additions = try c.decodeIfPresent([String: ApolytikionEntry].self, forKey: .additions) ?? [:]
    }
    /// Βάση: εἰδικὸ ἑορτῆς (ἀντικαθιστᾶ) ἢ ἀναστάσιμο κατ' ἦχον· ἀλλιῶς nil.
    func entry(echosKey: String?, sundayID: String) -> ApolytikionEntry? {
        if let override = overrides[sundayID] { return override }
        guard let key = echosKey else { return nil }
        return byEchos[key]
    }
    /// Πρόσθετο ἀπολυτίκιο τῆς ἡμέρας (προστίθεται μετὰ τὴ βάση), ἢ nil.
    func addition(sundayID: String) -> ApolytikionEntry? {
        additions[sundayID]
    }
}

struct FeastOfficeBook: Decodable {
    // Library order follows the day of celebration, beginning on Palm Sunday
    // evening. Keep the IDs of the original texts for notes and reading history.
    static let holyWeekOrder = [
        "orthodox-prayer-book-kuriaki-ton-vaion-esperas",
        "feast-hours-0", "feast-presanctified-0", "feast-compline-0",
        "orthodox-prayer-book-megali-deutera",
        "feast-hours-1", "feast-presanctified-1", "feast-compline-1",
        "orthodox-prayer-book-megali-triti",
        "feast-hours-2", "feast-presanctified-2",
        "orthodox-prayer-book-megali-tetarti-euxelaio", "feast-compline-2",
        "orthodox-prayer-book-megali-tetarti",
        "feast-hours-3", "feast-holy-thursday", "orthodox-prayer-book-megali-pempti",
        "orthodox-prayer-book-megali-paraskevi-ores",
        "orthodox-prayer-book-megali-paraskevi-apokathilosis",
        "orthodox-prayer-book-megali-paraskevi-epitafios",
        "feast-holy-saturday", "feast-before-pascha"
    ]

    struct Text: Decodable {
        let sources: [String]
        let libraryTitle: String?
        let body: [Int]
        let priestVoices: [Int: LiturgyVoice]?
    }
    let strings: [String]
    let offices: [String: Text]

    func lines(for office: Text) -> [String] {
        guard !office.body.isEmpty, office.body.allSatisfy(strings.indices.contains) else { return [] }
        return office.body.map { strings[$0] }
    }
}

struct LiturgicalRepository {
    let feasts: FeastOfficeBook
    let sundays: [SundayServiceDefinition]
    let eothina: [EothinonDefinition]
    let overrides: [FixedFeastOverride]
    let apostleDateOverrides: [ApostleDateOverride]
    let yearlySundays: [YearlySundayEntry]
    let koinonika: KoinonikaData?
    let kontakia: KontakiaData?
    let prokeimena: ProkeimenaData?
    let apolytikia: ApolytikiaData?

    // Bundle resources are immutable during a launch. Static initialization is
    // thread-safe, unlike a mutable optional accessed by multiple readers.
    private static let bundledRepository: Result<LiturgicalRepository, Error> = Result { try loadUncached() }
    static let bundledFeasts = Result { try decode("feast-offices", as: FeastOfficeBook.self) }

    static func load() throws -> LiturgicalRepository { try bundledRepository.get() }

    private static func loadUncached() throws -> LiturgicalRepository {
        let repository = LiturgicalRepository(
            feasts: try bundledFeasts.get(),
            sundays: try decode("sunday-gospels", as: [SundayServiceDefinition].self),
            eothina: try decode("eothina-gospels", as: [EothinonDefinition].self),
            overrides: try decode("fixed-feast-overrides", as: [FixedFeastOverride].self),
            apostleDateOverrides: try decode("apostle-date-overrides", as: [ApostleDateOverride].self),
            yearlySundays: try loadYearlySundays(),
            koinonika: try? decode("koinonika", as: KoinonikaData.self),
            kontakia: try? decode("kontakia", as: KontakiaData.self),
            prokeimena: try? decode("prokeimena", as: ProkeimenaData.self),
            apolytikia: try? decode("apolytikia", as: ApolytikiaData.self)
        )
        #if DEBUG
        LiturgicalValidation.validate(repository)
        #endif
        return repository
    }

    /// Ὁ κατάλογος ἐτῶν ἀνακαλύπτεται ἀπὸ τὸ bundle· δὲν ἀντιγράφεται
    /// τὸ 2026 στὸ 2027. Ἀκόμη καὶ ἂν προστεθεῖ ἀρχείο, χρειάζεται πηγὴ
    /// καὶ σήμανση ἐλέγχου ἀνὰ συγκεκριμένη Κυριακή.
    private static func loadYearlySundays() throws -> [YearlySundayEntry] {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        let sources = urls.filter { url in
            let name = url.deletingPathExtension().lastPathComponent
            guard name.hasPrefix("kanonion-") else { return false }
            let suffix = String(name.dropFirst("kanonion-".count))
            return suffix.count == 4 && Int(suffix) != nil
        }
        guard !sources.isEmpty else {
            throw NSError(domain: "Klimax.Kanonion", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Δὲν ὑπάρχει ἐνσωματωμένος ἐτήσιος πίνακας Κυριακῶν."
            ])
        }
        let groups = try sources.map { try JSONDecoder().decode([YearlySundayEntry].self, from: Data(contentsOf: $0)) }
        let combined = groups.flatMap { $0 }
        guard Set(combined.map(\.date)).count == combined.count else {
            throw NSError(domain: "Klimax.Kanonion", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Διπλὲς Κυριακὲς στὰ ἐτήσια ἀρχεῖα· ἀπαιτεῖται ἔλεγχος."
            ])
        }
        return combined
    }

    // The liturgical reader must not inherit an unreviewed live Scripture CMS update.
    private static let cachedLiturgicalBible: Result<Bible, Error> = Result { try decode("scripture", as: Bible.self) }
    static func bundledBible() throws -> Bible { try cachedLiturgicalBible.get() }

    private static let baseTexts: [BaseLiturgyKind: Result<BaseLiturgy, Error>] =
        Dictionary(uniqueKeysWithValues: [BaseLiturgyKind.chrysostom, .basil, .presanctified].map { kind in
            (kind, Result { try decode("\(kind.rawValue).el", as: BaseLiturgy.self) })
        })

    func baseLiturgy(_ kind: BaseLiturgyKind) throws -> BaseLiturgy {
        try Self.baseTexts[kind]!.get()
    }

    private static func decode<T: Decodable>(_ resource: String, as type: T.Type) throws -> T {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json") else {
            throw NSError(domain: "Klimax.Liturgical", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Missing \(resource).json"])
        }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }
}

enum SundayResolver {
    static func resolve(_ date: Date, repository: LiturgicalRepository,
                        configuration: LiturgicalConfiguration = .init()) -> SundayServiceDefinition? {
        let calendar = configuredCalendar(configuration)
        let civil = civilUTC(date, calendar: calendar)
        let year = Paschalion.cal.component(.year, from: civil)
        // Annual records override the established calendar calculation when
        // present. Their absence must not impose an app-wide year cutoff.
        let annual = yearlyEntry(for: date, repository: repository,
                                 configuration: configuration)

        let base: SundayServiceDefinition?
        if let override = matchingOverride(date: civil, year: year, repository: repository) {
            base = SundayServiceDefinition(id: override.id, titleEl: override.titleEl,
                cycle: .fixedOverride, gospel: override.gospel, orthrosPolicy: .feastSpecific,
                defaultLiturgy: override.defaultLiturgy)
        } else {
            guard calendar.component(.weekday, from: date) == 1 else { return nil }
            let pascha = Paschalion.pascha(year: year)
            let offset = Paschalion.cal.dateComponents([.day], from: pascha, to: civil).day ?? Int.min
            if let definition = repository.sundays.first(where: { $0.relativeToPaschaDays == offset }) {
                base = definition
            } else {
                let paschaYear = civil >= pascha ? year : year - 1
                let previousPascha = Paschalion.pascha(year: paschaYear)
                let postOffset = Paschalion.cal.dateComponents([.day], from: previousPascha, to: civil).day ?? -1
                if postOffset >= 56, postOffset.isMultiple(of: 7) {
                    let week = postOffset / 7 - 7
                    base = repository.sundays.first(where: { $0.pentecostWeek == week })
                } else {
                    base = nil
                }
            }
        }
        guard let annual, annual.hasAvailableReadings else {
            // Late-Pascha years can leave Sundays beyond the stored cycle.
            // Keep the ordinary service readable without inventing a Gospel.
            return base ?? SundayServiceDefinition(
                id: "ordinary-sunday", titleEl: "Κυριακή", cycle: .fixedOverride,
                gospel: GospelRef(book: .Luke, ref: "", displayEl: "Ευαγγέλιο ημέρας",
                                 textEl: nil, textSource: nil),
                orthrosPolicy: .requiresYearlyCalendar, defaultLiturgy: .chrysostom,
                requiresVerification: true
            )
        }
        // The annual source remains usable when the generic cycle has no row
        // (e.g. the final January Sunday before the Triodion). Never replace its
        // readings with an unrelated generic week or the Cyprus schedule.
        let template = base ?? SundayServiceDefinition(
            id: "annual-\(annual.date)", titleEl: "Κυριακή", cycle: .fixedOverride,
            gospel: annual.gospel, orthrosPolicy: .requiresYearlyCalendar,
            defaultLiturgy: .chrysostom, requiresVerification: true
        )
        return SundayServiceDefinition(base: template, gospel: annual.gospel, apostle: annual.apostle, occasion: annual.liturgicalOccasion)
    }

    static func liturgySelector(_ sunday: SundayServiceDefinition, date: Date) -> BaseLiturgyKind {
        if sunday.id == "st_basil_jan_1" { return .basil }
        if ["nativity_christ", "theophany"].contains(sunday.id),
           LiturgicalDate.calendar.component(.weekday, from: date) <= 2 { return .basil }
        if sunday.cycle == .greatLent { return .basil }
        return sunday.defaultLiturgy == .presanctified ? .chrysostom : sunday.defaultLiturgy
    }

    /// The Apostolos follows its own fixed-date precedence. A date override is
    /// checked in the configured local timezone; otherwise the ordinary Sunday
    /// cycle reading is used. Gospel resolution is intentionally untouched.
    static func apostle(for date: Date, sunday: SundayServiceDefinition,
                         repository: LiturgicalRepository,
                         configuration: LiturgicalConfiguration = .init()) -> ApostleRef? {
        let calendar = configuredCalendar(configuration)
        let key = String(
            format: "%02d-%02d",
            calendar.component(.month, from: date),
            calendar.component(.day, from: date)
        )
        return yearlyEntry(for: date, repository: repository, configuration: configuration)?.apostle
            ?? repository.apostleDateOverrides.first(where: { $0.dateNewCalendar == key })?.apostle
            ?? sunday.divineLiturgyApostle
    }

    /// Ἀναστάσιμος ἦχος τῆς Ὀκτωήχου γιὰ τὴ συγκεκριμένη Κυριακή.
    /// nil ὅταν κυριαρχεῖ ἡ ἑορτὴ καὶ δὲν ψάλλεται ἀναστάσιμον κατ᾿ ἦχον
    /// (Πάσχα, Θωμᾶ/Ἀντίπασχα, Πεντηκοστή, Βαΐων) — ἐκεῖ τὰ τροπάρια καὶ
    /// τὸ προκείμενον εἶναι ἴδια τῆς ἑορτῆς, ὄχι κατ᾿ ἦχον.
    static func echos(for date: Date, sunday: SundayServiceDefinition,
                      repository: LiturgicalRepository? = nil,
                      configuration: LiturgicalConfiguration = .init()) -> Echos? {
        switch sunday.id {
        case "pascha", "thomas_sunday", "pentecost", "palm_sunday": return nil
        default: break
        }
        if let repository,
           let annual = yearlyEntry(for: date, repository: repository, configuration: configuration) {
            return annual.echos.flatMap(Echos.init(number:))
        }
        let calendar = configuredCalendar(configuration)
        let civil = civilUTC(date, calendar: calendar)
        let year = Paschalion.cal.component(.year, from: civil)
        let thisPascha = Paschalion.pascha(year: year)
        let anchorPascha = civil >= thisPascha ? thisPascha : Paschalion.pascha(year: year - 1)
        let days = Paschalion.cal.dateComponents([.day], from: anchorPascha, to: civil).day ?? 0
        let weeks = days / 7
        // Ἄγκυρα: ἑβδ. 8 ἀπὸ Πάσχα = Ἁγ. Πάντων = πλ. δ΄ (8)· ἑβδ. 9 = Β΄ Ματθ. = α΄ (1)·
        // ὁ κύκλος συνεχίζεται ἀδιάκοπα ὣς τὰ Βαΐα τῆς ἑπόμενης χρονιᾶς.
        let index = (((weeks - 9) % 8) + 8) % 8      // 0…7 (floored mod)
        return Echos(number: index + 1)              // 1…8
    }

    /// Ἀριθμὸς ἑωθινοῦ εὐαγγελίου (1–11) γιὰ Κυριακὲς μὲ κύκλο ἑωθινῶν· nil ἀλλιῶς.
    static func eothinonNumber(for date: Date, sunday: SundayServiceDefinition,
                               repository: LiturgicalRepository? = nil,
                               configuration: LiturgicalConfiguration = .init()) -> Int? {
        if let repository,
           let annual = yearlyEntry(for: date, repository: repository, configuration: configuration) {
            return annual.eothinon
        }
        guard sunday.orthrosGospelPolicy == .eothinonCycle else { return nil }
        let calendar = configuredCalendar(configuration)
        let civil = civilUTC(date, calendar: calendar)
        let year = Paschalion.cal.component(.year, from: civil)
        let thisPascha = Paschalion.pascha(year: year)
        let anchorPascha = civil >= thisPascha ? thisPascha : Paschalion.pascha(year: year - 1)
        let days = Paschalion.cal.dateComponents([.day], from: anchorPascha, to: civil).day ?? 0
        let weeks = max(0, days / 7)
        return ((configuration.eothinonAnchor - 1 + weeks) % 11) + 1
    }

    static func orthrosGospel(for date: Date, sunday: SundayServiceDefinition,
                              repository: LiturgicalRepository,
                              configuration: LiturgicalConfiguration = .init()) -> GospelRef? {
        guard !repository.eothina.isEmpty,
              let number = eothinonNumber(for: date, sunday: sunday, repository: repository,
                                           configuration: configuration)
        else { return nil }
        return repository.eothina.first(where: { $0.eothinon == number })?.gospel
    }

    private static func configuredCalendar(_ configuration: LiturgicalConfiguration) -> Calendar {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = configuration.timeZone
        return calendar
    }

    static func yearlyEntry(for date: Date, repository: LiturgicalRepository,
                            configuration: LiturgicalConfiguration = .init()) -> YearlySundayEntry? {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = configuration.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        let key = formatter.string(from: date)
        return repository.yearlySundays.first(where: { $0.date == key })
    }

    private static func civilUTC(_ date: Date, calendar: Calendar) -> Date {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return Paschalion.cal.date(from: c)!
    }

    private static func matchingOverride(date: Date, year: Int,
                                         repository: LiturgicalRepository) -> FixedFeastOverride? {
        let key = String(format: "%02d-%02d", Paschalion.cal.component(.month, from: date),
                         Paschalion.cal.component(.day, from: date))
        if let exact = repository.overrides.first(where: { $0.dateNewCalendar == key }) { return exact }
        return repository.overrides.first { item in
            guard let rule = item.rule else { return false }
            return [year - 1, year, year + 1].contains { anchorYear in
                guard let target = dateForRule(rule, year: anchorYear) else { return false }
                return Paschalion.cal.isDate(target, inSameDayAs: date)
            }
        }
    }

    private static func dateForRule(_ rule: String, year: Int) -> Date? {
        switch rule {
        case "sunday_before_nativity": return adjacentSunday(year: year, month: 12, day: 25, direction: -1)
        case "two_sundays_before_nativity":
            return Paschalion.cal.date(byAdding: .day, value: -7,
                to: adjacentSunday(year: year, month: 12, day: 25, direction: -1)!)
        case "sunday_after_nativity": return adjacentSunday(year: year, month: 12, day: 25, direction: 1)
        case "sunday_before_theophany": return adjacentSunday(year: year, month: 1, day: 6, direction: -1)
        case "sunday_after_theophany": return adjacentSunday(year: year, month: 1, day: 6, direction: 1)
        default: return nil
        }
    }

    private static func adjacentSunday(year: Int, month: Int, day: Int, direction: Int) -> Date? {
        guard let feast = Paschalion.cal.date(from: DateComponents(year: year, month: month, day: day)) else { return nil }
        for distance in 1...7 {
            let candidate = Paschalion.cal.date(byAdding: .day, value: direction * distance, to: feast)!
            if Paschalion.cal.component(.weekday, from: candidate) == 1 { return candidate }
        }
        return nil
    }
}

private enum BaseLiturgyBlockFallback {
    static func make(_ section: BaseLiturgySection) -> BaseLiturgyBlock {
        BaseLiturgyBlock(id: "\(section.id)-text", speaker: nil, kind: .spoken,
                         textEl: section.textEl, voice: nil, rubricKind: nil)
    }
}

enum ScripturePassageResolver {
    /// Γενικὴ ἀνάλυση περικοπῆς: δέχεται id βιβλίου (ὅπως στὸ scripture.json) + ref.
    static func text(forBookID bookID: String, ref: String, in bible: Bible) -> String? {
        let candidates = bookIDCandidates(bookID)
        guard let book = bible.testaments.flatMap(\.books)
                .first(where: { candidates.contains($0.id.lowercased()) }),
              let requests = parse(ref), !requests.isEmpty else { return nil }

        var output: [String] = []
        for request in requests {
            guard let chapter = book.chapters.first(where: { $0.number == request.chapter }) else { return nil }
            let verses = chapter.verses.filter { request.verses.contains($0.number) }
            let expectedCount = request.verses.upperBound == Int.max
                ? verses.count
                : request.verses.upperBound - request.verses.lowerBound + 1
            guard !verses.isEmpty, verses.count == expectedCount else { return nil }
            if requests.map(\.chapter).uniqued.count > 1 {
                output.append("\(book.titleGreek) \(request.chapter)")
            }
            output.append(contentsOf: verses.map { "\($0.number)  \($0.ancient)" })
        }
        return output.joined(separator: "\n")
    }

    /// Ἀνοχὴ στὸν τρόπο γραφῆς id ἀριθμημένων βιβλίων (π.χ. 1corinthians /
    /// firstcorinthians / icorinthians / 1_corinthians).
    private static func bookIDCandidates(_ id: String) -> Set<String> {
        let low = id.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        var out: Set<String> = [low]
        // Apostolic lectionaries may use long names, while scripture.json uses
        // compact canonical IDs. Keep short IDs and conventional aliases.
        let canonical: [String: String] = [
            "1corinthians": "1cor", "2corinthians": "2cor",
            "1timothy": "1tim", "2timothy": "2tim",
            "1thessalonians": "1thess", "2thessalonians": "2thess",
            "1chronicles": "1chron", "2chronicles": "2chron",
            "1maccabees": "1macc", "2maccabees": "2macc",
            "3maccabees": "3macc", "4maccabees": "4macc"
        ]
        let compact = low.replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
        let prefixes: [(String, [String])] = [
            ("1", ["first", "i", "a"]), ("2", ["second", "ii", "b"]),
            ("3", ["third", "iii", "c"])
        ]
        out.insert(compact)
        for (digit, words) in prefixes where compact.hasPrefix(digit) {
            let rest = String(compact.dropFirst())
            out.insert(digit + "_" + rest)
            for word in words {
                out.insert(word + rest)
                out.insert(word + "_" + rest)
            }
        }
        if let resolved = canonical[compact] { out.insert(resolved) }
        return out
    }

    static func text(for gospel: GospelRef, in bible: Bible) -> String? {
        let bookID: String
        switch gospel.book {
        case .Matthew: bookID = "matthew"
        case .Mark: bookID = "mark"
        case .Luke: bookID = "luke"
        case .John: bookID = "john"
        }
        // The ecclesiastical text begins v.39 at Τί ζητεῖτε, inside
        // the bundled Bible's v.38. Both lections end at the same v.52.
        if gospel.book == .John && ["1:35-52", "1:44-52"].contains(gospel.ref) {
            let longForm = gospel.ref == "1:35-52"
            let first = longForm ? 35 : 44
            guard let actual = text(forBookID: "john", ref: longForm ? "1:35-51" : "1:43-51",
                                    in: bible) else { return nil }
            var verses = actual.components(separatedBy: "\n").map { String($0.dropFirst(4)) }
            if longForm {
                guard let split = verses[3].range(of: " Τί ζητεῖτε") else { return nil }
                let reply = String(verses[3][split.upperBound...])
                    .replacingOccurrences(of: "ὃ λέγεται ερμηνευομενον Διδάσκαλε,)", with: "(ὃ λέγεται ἑρμηνευόμενον Διδάσκαλε)")
                verses[3] = String(verses[3][..<split.lowerBound]) + "·"
                verses.insert("Τί ζητεῖτε" + reply, at: 4)
            }
            return verses.enumerated().map { "\(first + $0.offset)  \($0.element)" }.joined(separator: "\n")
        }
        return text(forBookID: bookID, ref: gospel.ref, in: bible)
    }

    static func text(for apostle: ApostleRef, in bible: Bible) -> String? {
        text(forBookID: apostle.book, ref: apostle.ref, in: bible)
    }

    private struct Request {
        let chapter: Int
        let verses: ClosedRange<Int>
    }

    private static func parse(_ raw: String) -> [Request]? {
        var requests: [Request] = []
        var currentChapter: Int?
        for group in raw.split(separator: ";") {
            for tokenValue in group.split(separator: ",") {
                let token = String(tokenValue).trimmingCharacters(in: .whitespaces)
                let sides = token.split(separator: "-", maxSplits: 1).map(String.init)
                let startParts = sides[0].split(separator: ":", maxSplits: 1).map(String.init)
                let startVerse: Int
                if startParts.count == 2 {
                    guard let chapter = Int(startParts[0]), let verse = Int(startParts[1]) else { return nil }
                    currentChapter = chapter; startVerse = verse
                } else {
                    guard currentChapter != nil, let verse = Int(startParts[0]) else { return nil }
                    startVerse = verse
                }
                guard let startChapter = currentChapter else { return nil }
                if sides.count == 1 {
                    requests.append(.init(chapter: startChapter, verses: startVerse...startVerse))
                    continue
                }
                let endParts = sides[1].split(separator: ":", maxSplits: 1).map(String.init)
                if endParts.count == 1 {
                    guard let endVerse = Int(endParts[0]), endVerse >= startVerse else { return nil }
                    requests.append(.init(chapter: startChapter, verses: startVerse...endVerse))
                } else {
                    guard let endChapter = Int(endParts[0]), let endVerse = Int(endParts[1]),
                          endChapter >= startChapter else { return nil }
                    for chapterNumber in startChapter...endChapter {
                        if chapterNumber == startChapter {
                            // A cross-chapter request needs the chapter's actual final verse;
                            // use a wide range and trim it against available data below.
                            requests.append(.init(chapter: chapterNumber, verses: startVerse...Int.max))
                        } else if chapterNumber == endChapter {
                            requests.append(.init(chapter: chapterNumber, verses: 1...endVerse))
                        } else {
                            requests.append(.init(chapter: chapterNumber, verses: 1...Int.max))
                        }
                    }
                    currentChapter = endChapter
                }
            }
        }
        return requests
    }
}

private extension Array where Element: Hashable {
    var uniqued: [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

enum ServiceAssembler {
    // A composite lection is one reading. Never silently omit an unresolved
    // fragment and present the remaining verses as the complete reading.
    static func gospelText(for references: [GospelRef], bible: Bible?) -> String? {
        guard !references.isEmpty else { return nil }
        var passages: [String] = []
        for reference in references {
            let resolved = bible.flatMap { ScripturePassageResolver.text(for: reference, in: $0) }
                ?? reference.textEl
            guard let text = resolved?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { return nil }
            passages.append(text)
        }
        return passages.joined(separator: "\n\n")
    }

    static func assemble(_ date: Date, repository: LiturgicalRepository,
                         configuration: LiturgicalConfiguration = .init(),
                         bible: Bible? = nil,
                         scheduledEntry requestedEntry: LiturgicalYearEntry? = nil) throws -> SundayServicePackage? {
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.timeZone = configuration.timeZone
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let dateKey = dateFormatter.string(from: date)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = configuration.timeZone
        let scheduledEntry = requestedEntry?.date == dateKey ? requestedEntry :
            (try? LiturgicalYearSchedule.load(year: calendar.component(.year, from: date)))?
                .entries.first { $0.date == dateKey }
        if scheduledEntry?.divineLiturgy == false { return nil }
        let annualSunday = SundayResolver.yearlyEntry(
            for: date, repository: repository, configuration: configuration)
        let resolved = SundayResolver.resolve(date, repository: repository, configuration: configuration)
        let scheduledDefinition: SundayServiceDefinition? = scheduledEntry.flatMap { entry in
            guard entry.divineLiturgy, let kind = entry.liturgyKind else { return nil }
            let readingNotice = GospelRef(
                book: .Matthew,
                ref: "",
                displayEl: "Τὰ ἀναγνώσματα τῆς ἐτήσιας Τυπικῆς Διατάξεως",
                textEl: nil,
                textSource: nil
            )
            return SundayServiceDefinition(
                id: "typikon-\(entry.date)", titleEl: entry.title, cycle: .fixedOverride,
                gospel: readingNotice, orthrosPolicy: .requiresYearlyCalendar,
                defaultLiturgy: kind, requiresVerification: true
            )
        }
        guard let sunday = resolved ?? scheduledDefinition else { return nil }
        let kind = scheduledEntry?.liturgyKind ?? SundayResolver.liturgySelector(sunday, date: date)
        let base = try repository.baseLiturgy(kind)
        // Annual Sunday precedence remains authoritative on Sundays. On
        // weekdays use the dated Typikon, including coinciding feast readings.
        let gospel = annualSunday?.gospel ?? scheduledEntry?.gospel ?? sunday.divineLiturgyGospel
        let additionalGospels = annualSunday.map { $0.additionalGospels ?? [] }
            ?? scheduledEntry?.additionalGospels ?? []
        let gospelRefs = [gospel] + additionalGospels
        let internalGospel = gospelText(for: gospelRefs, bible: bible)
        let gospelHeading = "Εὐαγγέλιον: \(gospelRefs.map(\.displayEl).joined(separator: "; "))"
        let gospelBlock = internalGospel.map { "\(gospelHeading)\n\n\($0)" } ?? gospelHeading

        // The annual date selects the Epistle reference; the bundled Bible
        // supplies its text. Missing text retains the reference, not a token.
        let resolvedApostle = kind == .presanctified ? scheduledEntry?.apostle :
            annualSunday?.apostle ?? scheduledEntry?.apostle ?? SundayResolver.apostle(
            for: date, sunday: sunday, repository: repository, configuration: configuration
        )
        let internalApostle: String? = resolvedApostle.flatMap { ref in
            (bible.flatMap { ScripturePassageResolver.text(for: ref, in: $0) }) ?? ref.textEl
        }
        let apostleBlock: String? = resolvedApostle.map { ref in
            internalApostle.map { "Ἀπόστολος: \(ref.displayEl)\n\n\($0)" }
                ?? "Ἀπόστολος: \(ref.displayEl)"
        }

        // Κοινωνικόν: ὑμνολογικὸ κείμενο ἀπὸ τὰ δεδομένα (εἰδικὸ ἂν ὑπάρχει,
        // ἀλλιῶς τὸ σταθερὸ Κυριακῆς). Ἂν λείπει τὸ ἀρχεῖο, μένει κουτάκι.
        let koinonikonText: String? = repository.koinonika?.entry(for: sunday.id).textEl

        // Κοντάκιον: σταθερὸ «Προστασία» γιὰ κοινὲς Κυριακές, εἰδικὸ γιὰ ἑορτές.
        let kontakionText: String? = repository.kontakia?.entry(for: sunday.id)?.textEl

        // Ἀναστάσιμος ἦχος + ἀριθμὸς ἑωθινοῦ (ὑπολογισμένα ἀπὸ τὴν ἡμερομηνία).
        let echos = SundayResolver.echos(for: date, sunday: sunday, repository: repository,
                                         configuration: configuration)
        let eothinon = SundayResolver.eothinonNumber(for: date, sunday: sunday,
                                                      repository: repository,
                                                      configuration: configuration)

        // Προκείμενον: ἀναστάσιμο κατ' ἦχον (ἢ εἰδικὸ ἑορτῆς). Ὁ τίτλος παίρνει
        // τὸν ἦχο ἀπὸ τὰ δεδομένα, ἀλλιῶς τὸν ὑπολογισμένο ἦχο τῆς Κυριακῆς.
        let prokeimenonText: String? = repository.prokeimena.flatMap { data -> String? in
            guard let entry = data.entry(echosKey: echos?.key, sundayID: sunday.id) else { return nil }
            let tone = entry.echoEl ?? echos?.displayEl
            let head = tone.map { "Προκείμενον. \($0)" } ?? "Προκείμενον"
            let body = entry.stichosEl.map { "\(entry.textEl)\nΣτίχ. \($0)" } ?? entry.textEl
            return "\(head)\n\(body)"
        }

        // Ἀπολυτίκιον (τροπάριον εἰσόδου): βάση (εἰδικὸ ἑορτῆς ἢ ἀναστάσιμο κατ'
        // ἦχον) + προαιρετικὸ πρόσθετο τῆς ἡμέρας (π.χ. Κυριακὲς Σαρακοστῆς).
        let troparionText: String? = repository.apolytikia.flatMap { data -> String? in
            func format(_ e: ApolytikionEntry) -> String {
                if e.preformatted == true { return e.textEl }
                let tone = e.echoEl ?? echos?.displayEl
                let name = e.label ?? "Ἀπολυτίκιον"
                let head = tone.map { "\(name). \($0)" } ?? name
                return "\(head)\n\(e.textEl)"
            }
            var parts: [String] = []
            if let base = data.entry(echosKey: echos?.key, sundayID: sunday.id) {
                parts.append(format(base))
            }
            if let addition = data.addition(sundayID: sunday.id) {
                parts.append(format(addition))
            }
            return parts.isEmpty ? nil : parts.joined(separator: "\n")
        }

        let sections = base.sections.map { section in
            let sourceBlocks = section.blocks.isEmpty
                ? [BaseLiturgyBlockFallback.make(section)]
                : section.blocks
            let blocks = sourceBlocks.filter { block in
                // These lections occur only on the appointed feasts and Holy
                // Week days, never as a generic Sunday fallback.
                if block.id == "presanctified-dated-apostle" { return scheduledEntry?.apostle != nil }
                if block.id == "presanctified-dated-gospel" { return scheduledEntry?.gospel != nil }
                return true
            }.map { block -> AssembledServiceBlock in
                // Τὸ Εὐαγγέλιο (καὶ ὁ Ἀπόστολος, ἂν ὑπάρχει) ἀντικαθίστανται
                // inline. Τὰ ὑπόλοιπα placeholders (Προκείμενον, Τροπάρια,
                // Κοντάκια, …) μένουν ὡς {{TOKEN}} καὶ τὰ δείχνει
                // τὸ view ὡς κουτάκια «πρὸς συμπλήρωση».
                let datedText = scheduledEntry?.blockTextOverrides?[block.id] ?? block.textEl
                var text = datedText.replacingOccurrences(
                    of: base.placeholders.gospel, with: gospelBlock)
                if let apostleBlock {
                    text = text.replacingOccurrences(of: base.placeholders.apostle, with: apostleBlock)
                } else {
                    text = text.replacingOccurrences(of: base.placeholders.apostle, with: "Απόστολος ημέρας")
                }
                if let koinonikonText {
                    text = text.replacingOccurrences(of: base.placeholders.koinonikon, with: koinonikonText)
                }
                if let kontakionText {
                    text = text.replacingOccurrences(of: base.placeholders.kontakia, with: kontakionText)
                }
                if let prokeimenonText {
                    text = text.replacingOccurrences(of: base.placeholders.prokeimenon, with: prokeimenonText)
                }
                if let troparionText {
                    text = text.replacingOccurrences(of: base.placeholders.troparia, with: troparionText)
                }
                // Τοπικὰ/προσωπικὰ ὀνόματα δὲν μποροῦν νὰ συμπληρωθοῦν
                // αὐτόματα. Δείχνονται ὡς καθαρὲς λειτουργικὲς ἐνδείξεις,
                // ποτὲ ὡς τεχνικὰ {{TOKENS}} μέσα στὸ ἀναγνώσιμο κείμενο.
                text = text.replacingOccurrences(
                    of: base.placeholders.hierarch, with: "(δεῖνος)"
                )
                text = text.replacingOccurrences(
                    of: base.placeholders.commemorations, with: "(δεῖνος)"
                )
                text = text.replacingOccurrences(
                    of: base.placeholders.deceased,
                    with: "(μνημονεύει ἐνταῦθα ὅσα ὀνόματα θέλει κεκοιμημένων)"
                )
                return AssembledServiceBlock(
                    id: block.id, speaker: block.speaker, kind: block.kind,
                    textEl: text, voice: block.voice, rubricKind: block.rubricKind
                )
            }
            return AssembledServiceSection(
                id: section.id, titleEl: section.titleEl, role: section.role, blocks: blocks,
                textEl: blocks.map(\.textEl).joined(separator: "\n\n")
            )
        }
        let combined = sections.map(\.textEl).filter { !$0.isEmpty }.joined(separator: "\n\n")
        var warnings: [String] = []
        if annualSunday?.hasCheckedGreekSundayReadings == true {
            warnings.append("Οἱ παραπομπὲς τῆς Κυριακῆς ἔχουν ἐλεγθεῖ μὲ καταγεγραμμένη πηγὴ τῆς Ἀποστολικῆς Διακονίας. Ἡ πλήρης Λειτουργία, τὰ ἡμερήσια τροπάρια, οἱ ρουμπρίκες καὶ τὸ Τυπικὸ χρειάζονται χωριστὴ ἐπιμέλεια.")
        } else {
            warnings.append("Εκκρεμεί εσωτερικός έλεγχος της ετήσιας πηγής των αναγνωσμάτων.")
        }
        if base.sourceStatus == "placeholder_only" {
            warnings.append("Τὸ βασικὸ κείμενο τῆς ἀκολουθίας δὲν ἔχει προστεθεῖ ἀκόμη.")
        } else if base.sourceStatus == "transcription_requires_liturgical_review" {
            warnings.append("ΠΡΟΣΟΧΗ: Ἡ ψηφιακὴ μεταγραφὴ δὲν ἔχει πιστοποιηθεῖ ἀπὸ τὴν Ἐκκλησία τῆς Ἑλλάδος. Ἐλέγξτε τὴν τάξη καὶ τὶς ἐκφωνήσεις σὲ Ἱερατικὸ / Τριῴδιο.")
        }
        if kind == .presanctified {
            warnings.append("Τὰ Προκείμενα καὶ τὰ παλαιοδιαθηκικὰ ἀναγνώσματα διαφέρουν ἀνὰ ἡμέρα καὶ δὲν ἔχουν συμπληρωθεῖ στὴ βασικὴ αὐτὴ ἀκολουθία.")
        }
        let missingGospel = (kind != .presanctified || scheduledEntry?.gospel != nil) && internalGospel == nil
        let missingApostle = (kind != .presanctified || scheduledEntry?.apostle != nil) && internalApostle == nil
        if missingGospel || missingApostle {
            warnings.append("Ἕνα ἢ περισσότερα ἀναγνώσματα δὲν ἀνακτήθηκαν πλήρως ἀπὸ τὸ ἐνσωματωμένο βιβλικὸ κείμενο.")
        }
        // Calendar-derived readings retain pending editorial status; assembly
        // never promotes them to annually verified readings.
        // Ἀναστάσιμος ἦχος + ἀριθμὸς ἑωθινοῦ: ὑπολογίστηκαν παραπάνω.
        #if DEBUG
        let echosLog = echos?.displayEl ?? "— (ἑορτή)"
        let eothLog = eothinon.map { " · ἑωθινὸν \($0)" } ?? ""
        print("🎼 [Klimax·Ἦχος] \(sunday.id): \(echosLog)\(eothLog)")
        #endif
        let formatter = DateFormatter(); formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = configuration.timeZone; formatter.dateFormat = "yyyy-MM-dd"
        return SundayServicePackage(
            date: formatter.string(from: date), sunday: sunday, baseLiturgy: kind,
            services: .init(
                vespers: .init(included: true, textEl: nil, status: .placeholder),
                orthros: .init(included: true,
                    gospel: SundayResolver.orthrosGospel(for: date, sunday: sunday,
                        repository: repository, configuration: configuration),
                    textEl: nil, status: .placeholder),
                divineLiturgy: .init(included: true, baseLiturgy: kind, titleEl: base.titleEl,
                    gospel: gospel, additionalGospels: additionalGospels, apostle: resolvedApostle,
                    hasDatedApostle: annualSunday?.apostle != nil || scheduledEntry?.apostle != nil,
                    echos: echos, eothinon: eothinon,
                    sections: sections, textEl: combined, status: .assembled)),
            warnings: warnings)
    }
}

enum ServiceSearch {
    static func search(_ service: SundayServicePackage.DivineLiturgyService,
                       query rawQuery: String) -> [ServiceSearchResult] {
        search(service.sections, query: rawQuery)
    }

    static func search(_ sections: [AssembledServiceSection],
                       query rawQuery: String) -> [ServiceSearchResult] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        var results: [ServiceSearchResult] = []
        for section in sections {
            for block in section.blocks {
                var searchStart = block.textEl.startIndex
                var ordinal = 0
                while searchStart < block.textEl.endIndex,
                      let range = block.textEl.range(of: query,
                        options: [.caseInsensitive, .diacriticInsensitive],
                        range: searchStart..<block.textEl.endIndex) {
                    let start = block.textEl.distance(from: block.textEl.startIndex, to: range.lowerBound)
                    let end = block.textEl.distance(from: block.textEl.startIndex, to: range.upperBound)
                    let snippetStart = block.textEl.index(range.lowerBound, offsetBy: -min(32, start))
                    let remaining = block.textEl.distance(from: range.upperBound, to: block.textEl.endIndex)
                    let snippetEnd = block.textEl.index(range.upperBound, offsetBy: min(48, remaining))
                    let snippet = block.textEl[snippetStart..<snippetEnd].replacingOccurrences(of: "\n", with: " ")
                    results.append(.init(
                        id: "\(section.id)-\(block.id)-\(start)-\(ordinal)",
                        sectionId: section.id, sectionTitleEl: section.titleEl,
                        blockId: block.id, speaker: block.speaker,
                        matchText: String(block.textEl[range]), snippet: String(snippet),
                        startOffset: start, endOffset: end
                    ))
                    ordinal += 1
                    searchStart = range.upperBound
                }
            }
        }
        return results
    }
}

enum LiturgicalFeatureWindow {
    static func shouldShowSundayLiturgy(at date: Date, calendar: Calendar = .current) -> Bool {
        guard calendar.component(.weekday, from: date) == 1 else { return false }
        let hour = calendar.component(.hour, from: date)
        return hour >= 5 && hour < 10
    }
}

#if DEBUG
private enum LiturgicalValidation {
    static func validate(_ repository: LiturgicalRepository) {
        let cases: [(String, String, BaseLiturgyKind, String)] = [
            ("2026-02-01", "publican_pharisee", .chrysostom, "18:10-14"),
            ("2026-03-01", "sunday_of_orthodoxy", .basil, "1:44-52"),
            ("2026-03-08", "gregory_palamas", .basil, "2:1-12"),
            ("2026-03-15", "veneration_of_cross", .basil, "8:34-9:1"),
            ("2026-03-22", "john_climacus", .basil, "9:17-31"),
            ("2026-03-29", "mary_of_egypt", .basil, "10:32-45"),
            ("2026-04-05", "palm_sunday", .chrysostom, "12:1-18"),
            ("2026-04-12", "pascha", .chrysostom, "1:1-17"),
            ("2026-05-31", "pentecost", .chrysostom, "7:37-52;8:12"),
            ("2026-06-07", "all_saints", .chrysostom, "10:32-33,37-38;19:27-30"),
            ("2026-06-28", "matthew_04", .chrysostom, "8:5-13")
        ]
        let configuration = LiturgicalConfiguration(timeZone: TimeZone(identifier: "UTC")!)
        for (rawDate, expectedID, expectedLiturgy, expectedRef) in cases {
            let date = parse(rawDate)
            let resolved = SundayResolver.resolve(date, repository: repository, configuration: configuration)
            assert(resolved?.id == expectedID, "Wrong Sunday for \(rawDate): \(resolved?.id ?? "nil")")
            assert(resolved.map { SundayResolver.liturgySelector($0, date: date) } == expectedLiturgy)
            assert(resolved?.divineLiturgyGospel.ref == expectedRef)
        }

        // 2026-07-05: the feast of St Athanasius the Athonite supplies the
        // Apostolos (Gal. 5:22–6:2), while the Fifth Sunday of Matthew Gospel
        // remains Matt. 8:28–9:1. The instant below is still July 4 in UTC but
        // already July 5 in Nicosia, guarding against timezone regressions.
        let nicosia = LiturgicalConfiguration(timeZone: TimeZone(identifier: "Asia/Nicosia")!)
        if let today = try? ServiceAssembler.assemble(
            parse("2026-07-04T22:30"), repository: repository, configuration: nicosia
        ) {
            assert(today.sunday.id == "matthew_05")
            assert(today.services.divineLiturgy.gospel.ref == "8:28-9:1")
            assert(today.services.divineLiturgy.echos == .fourth)
            assert(today.services.divineLiturgy.eothinon == 5)
            assert(today.services.divineLiturgy.textEl.contains("Γαλ. 5:22–6:2"))
            assert(!today.services.divineLiturgy.textEl.contains("Ρωμ. 10:1–10"))
        } else {
            assertionFailure("Failed to assemble the Nicosia service for 2026-07-05")
        }
        assert(repository.sundays.filter { $0.cycle == .pentecostLuke }
            .allSatisfy(\.needsYearlyCalendarVerification))
        let sundays2026 = repository.yearlySundays.filter { $0.date.hasPrefix("2026-") }
        assert(sundays2026.count == 52)
        assert(Set(repository.yearlySundays.map(\.date)).count == repository.yearlySundays.count)

        if let package = try? ServiceAssembler.assemble(parse("2026-02-01"), repository: repository,
                                                        configuration: configuration) {
            assert(package.services.divineLiturgy.textEl.contains("Λουκ. 18:10–14"))
            assert(!package.services.divineLiturgy.textEl.contains("{{GOSPEL}}"))
            // {{APOSTLE}} is data-driven: filled when the Sunday carries a
            // "divine_liturgy_apostle" reading, otherwise kept as a chip.
            let service = package.services.divineLiturgy
            assert(!ServiceSearch.search(service, query: "ευαγγελιον").isEmpty)
            assert(!ServiceSearch.search(service, query: "18:10").isEmpty)
            assert(ServiceSearch.search(service, query: "   ").isEmpty)
        }

        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: "UTC")!
        assert(LiturgicalFeatureWindow.shouldShowSundayLiturgy(at: parse("2026-02-01T05:00"), calendar: calendar))
        assert(LiturgicalFeatureWindow.shouldShowSundayLiturgy(at: parse("2026-02-01T09:59"), calendar: calendar))
        assert(!LiturgicalFeatureWindow.shouldShowSundayLiturgy(at: parse("2026-02-01T10:00"), calendar: calendar))
        assert(!LiturgicalFeatureWindow.shouldShowSundayLiturgy(at: parse("2026-02-01T04:59"), calendar: calendar))
        assert(!LiturgicalFeatureWindow.shouldShowSundayLiturgy(at: parse("2026-02-02T07:00"), calendar: calendar))
    }

    private static func parse(_ value: String) -> Date {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = value.contains("T") ? "yyyy-MM-dd'T'HH:mm" : "yyyy-MM-dd"
        return formatter.date(from: value)!
    }
}
#endif

/// Civil dates shared by the services calendar and readers. Never snap a
/// weekday selection to Sunday or infer a parish's celebration timetable.
enum LiturgicalDate {
    static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.locale = Locale(identifier: "el_GR")
        value.firstWeekday = 2
        return value
    }

    static func key(_ date: Date, calendar: Calendar = Self.calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    static func entry(on date: Date, schedules: [LiturgicalYearSchedule]) -> LiturgicalYearEntry? {
        let dayKey = key(date)
        return schedules.lazy.flatMap(\.entries).first { $0.date == dayKey }
    }

    static func week(containing date: Date, calendar: Calendar = Self.calendar) -> [Date] {
        let day = calendar.startOfDay(for: date)
        let offset = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
        guard let start = calendar.date(byAdding: .day, value: -offset, to: day) else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    struct FeaturedLiturgy {
        let title: String
        let kind: BaseLiturgyKind
    }

    /// A calendar event needs an actual dated entry or resolved feast/Sunday.
    /// An absent schedule entry is not evidence of either a service or a ban.
    static func featuredLiturgy(on date: Date, schedules: [LiturgicalYearSchedule],
                                repository: LiturgicalRepository) -> FeaturedLiturgy? {
        let scheduled = entry(on: date, schedules: schedules)
        if scheduled?.divineLiturgy == false { return nil }
        let resolved = SundayResolver.resolve(date, repository: repository)
        if let scheduled, scheduled.divineLiturgy, let kind = scheduled.liturgyKind {
            let title = scheduled.title == "Κυριακή" ? (resolved?.titleEl ?? scheduled.title) : scheduled.title
            return FeaturedLiturgy(title: title, kind: kind)
        }
        guard let resolved else { return nil }
        return FeaturedLiturgy(title: resolved.titleEl,
                               kind: SundayResolver.liturgySelector(resolved, date: date))
    }

    static func paschalOffset(on date: Date, calendar: Calendar = Self.calendar) -> Int {
        let year = calendar.component(.year, from: date)
        let parts = Paschalion.cal.dateComponents([.year, .month, .day], from: Paschalion.pascha(year: year))
        guard let pascha = calendar.date(from: parts) else { return Int.max }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: pascha),
                                       to: calendar.startOfDay(for: date)).day ?? Int.max
    }

    static func paschalTitle(on date: Date) -> String? {
        switch paschalOffset(on: date) {
        case -8: "Σάββατο του Λαζάρου"
        case -7: "Κυριακή των Βαΐων"
        case -6: "Μεγάλη Δευτέρα"
        case -5: "Μεγάλη Τρίτη"
        case -4: "Μεγάλη Τετάρτη"
        case -3: "Μεγάλη Πέμπτη"
        case -2: "Μεγάλη Παρασκευή"
        case -1: "Μεγάλο Σάββατο"
        case 0: "Κυριακή του Πάσχα"
        default: nil
        }
    }

    struct CalendarEvent: Identifiable {
        enum Destination {
            case liturgy(Date)
            case prayer(String, Date)
            case day(Date)
        }
        let id: String
        let period: String
        let title: String
        let subtitle: String
        let symbol: String
        let destination: Destination
        let isLiturgy: Bool
    }

    /// A dated Liturgy can open the standard reader or a specific festal office.
    /// Follow the calendar so a vigil or a link to tomorrow never triggers today's invitation.
    static func liturgyEvent(on date: Date, schedules: [LiturgicalYearSchedule],
                             repository: LiturgicalRepository) -> CalendarEvent? {
        events(on: date, schedules: schedules, repository: repository).first(where: \.isLiturgy)
    }

    // A civil evening can lead into the next liturgical day. Only exact-date
    // texts are eligible for a dated link. The shared book contains the
    // independent, undated offices (Hours, Compline, etc.).
    static func specialTitle(on date: Date, repository: LiturgicalRepository) -> String? {
        if let title = paschalTitle(on: date) { return title }
        let offset = paschalOffset(on: date)
        let day = key(date)
        let fixed = String(day.suffix(5))
        let book = repository.feasts.offices
        let civil = calendar.component(.weekday, from: date)
        let royalHours = ["12-22","12-23","01-03","01-04"].contains(fixed) && civil == 6
        if royalHours { return fixed.hasPrefix("12") ? "Μεγάλες Ώρες των Χριστουγέννων" : "Μεγάλες Ώρες των Θεοφανείων" }
        if fixed == "12-24" && (civil == 1 || (2...6).contains(civil) || day.hasPrefix("2026-") || book[day+"-matins"] != nil) {
            return "Παραμονή Χριστουγέννων"
        }
        if fixed == "12-25" { return "Χριστούγεννα" }
        if fixed == "01-05" { return "Παραμονή Θεοφανείων" }
        if fixed == "10-28" { return "Αγία Σκέπη της Θεοτόκου" }
        if fixed == "03-25" {
            return offset == -18 ? "Ευαγγελισμός της Θεοτόκου · Μέγας Κανόνας" : "Ευαγγελισμός της Θεοτόκου"
        }
        if let title = movableNames[offset],
           day.hasPrefix("2026-") || book[day+"-liturgy"] != nil ||
           book[day+"-vespers"] != nil || book[day+"-presanctified"] != nil ||
           [-48,-47,-46,-45,-44,-37,-30,-23,-18,-16,-9,1,2,3,4,5,6,38,49].contains(offset) {
            return title
        }
        if let name = paraklesis(on: date), civil != 1 && fixed != "08-06" { return name }
        if book[day+"-liturgy"] != nil, let name = fixedNames[fixed] { return name }
        if let title = vigilNames[fixed], day.hasPrefix("2026-") || book[day+"-vespers"] != nil,
           civil != 1, fixedNames[fixed] == nil {
            return title
        }
        if book[day+"-presanctified"] != nil { return "Λειτουργία των Προηγιασμένων" }

        return nil
    }

    private static let movableNames: [Int: String] = [
        -57:"Ψυχοσάββατο πριν από την Απόκρεω", -50:"Σάββατο της Τυρινής",
        -49:"Κυριακή της Τυρινής", -48:"Καθαρά Δευτέρα", -47:"Τρίτη της Α΄ εβδομάδας των Νηστειών",
        -46:"Τετάρτη της Α΄ εβδομάδας των Νηστειών", -45:"Πέμπτη της Α΄ εβδομάδας των Νηστειών",
        -44:"Α΄ Χαιρετισμοί", -43:"Σάββατο του Αγίου Θεοδώρου", -37:"Β΄ Χαιρετισμοί",
        -30:"Γ΄ Χαιρετισμοί", -23:"Δ΄ Χαιρετισμοί", -18:"Μέγας Κανόνας",
        -17:"Πέμπτη του Μεγάλου Κανόνα", -16:"Ακάθιστος Ύμνος", -15:"Σάββατο του Ακαθίστου",
        -9:"Παραμονή του Σαββάτου του Λαζάρου",
        1:"Δευτέρα της Διακαινησίμου", 2:"Τρίτη της Διακαινησίμου", 3:"Τετάρτη της Διακαινησίμου",
        4:"Πέμπτη της Διακαινησίμου", 5:"Ζωοδόχος Πηγή", 6:"Σάββατο της Διακαινησίμου",
        23:"Παραμονή της Μεσοπεντηκοστής", 24:"Μεσοπεντηκοστή", 37:"Εσπερινός της Απόδοσης του Πάσχα",
        38:"Απόδοση του Πάσχα", 39:"Ανάληψη του Κυρίου", 48:"Ψυχοσάββατο πριν από την Πεντηκοστή",
        49:"Κυριακή της Πεντηκοστής", 50:"Δευτέρα του Αγίου Πνεύματος"
    ]
    private static let fixedNames = [
        "01-01":"Περιτομή του Κυρίου · Μέγας Βασίλειος", "01-06":"Άγια Θεοφάνεια",
        "01-07":"Σύναξη του Τιμίου Προδρόμου", "01-30":"Οι Τρεις Ιεράρχες",
        "02-02":"Υπαπαντή του Κυρίου", "06-24":"Γενέθλιο του Τιμίου Προδρόμου",
        "06-29":"Άγιοι Πέτρος και Παύλος", "06-30":"Σύναξη των Δώδεκα Αποστόλων",
        "12-25":"Χριστούγεννα", "12-26":"Σύναξη της Θεοτόκου"
    ]

    // Δίπτυχα 2026, p. 249. The first Sunday sets the weekly alternation.
    private static func paraklesis(on date: Date) -> String? {
        let parts = calendar.dateComponents([.month, .day, .weekday], from: date)
        guard parts.month == 8, let day = parts.day, (1...13).contains(day),
              day != 5, let weekday = parts.weekday, weekday != 7 else { return nil }
        let great = day < weekday ? day.isMultiple(of: 2) : !weekday.isMultiple(of: 2)
        return great ? "Μεγάλη Παράκληση" : "Μικρή Παράκληση"
    }

    private static let vigilNames = [
        "01-29":"Παραμονή των Τριών Ιεραρχών", "06-29":"Παραμονή της Σύναξης των Δώδεκα Αποστόλων",
        "07-31":"Παραμονή της Προόδου του Τιμίου Σταυρού", "08-28":"Παραμονή της Αποτομής του Προδρόμου",
        "08-30":"Παραμονή της Κατάθεσης της Τιμίας Ζώνης", "10-25":"Παραμονή του Αγίου Δημητρίου",
        "10-27":"Παραμονή της Αγίας Σκέπης", "12-25":"Παραμονή της Σύναξης της Θεοτόκου",
        "02-01":"Παραμονή της Υπαπαντής", "03-24":"Παραμονή του Ευαγγελισμού",
        "06-23":"Παραμονή του Γενεθλίου του Προδρόμου", "06-28":"Παραμονή των Αγίων Πέτρου και Παύλου",
        "08-05":"Παραμονή της Μεταμόρφωσης", "08-14":"Παραμονή της Κοίμησης της Θεοτόκου",
        "09-07":"Παραμονή του Γενεθλίου της Θεοτόκου", "09-13":"Παραμονή της Ύψωσης του Σταυρού",
        "11-20":"Παραμονή των Εισοδίων της Θεοτόκου", "12-31":"Παραμονή της Περιτομής του Κυρίου"
    ]

    static func events(on date: Date, schedules: [LiturgicalYearSchedule],
                       repository: LiturgicalRepository) -> [CalendarEvent] {
        let offset = paschalOffset(on: date)
        let day = key(date)
        let fixed = String(day.suffix(5))
        let weekday = calendar.component(.weekday, from: date)
        let liturgy = featuredLiturgy(on: date, schedules: schedules, repository: repository)
        let occasion = specialTitle(on: date, repository: repository) ?? liturgy?.title ?? ""
        let book = repository.feasts.offices
        let daily = day.hasPrefix("2026-")
        var result: [CalendarEvent] = []
        func edition(_ kind: String) -> String? {
            let id = day + "-" + kind
            if book[id] != nil { return "feast-" + id }
            if fixed == "12-25" {
                if kind == "matins" && !daily { return "feast-nativity-matins" }
                if kind == "liturgy" && (3...7).contains(weekday) { return "feast-nativity-liturgy" }
            }
            if fixed == "12-24" && kind == "vesperal" && !daily && (2...6).contains(weekday) {
                return "feast-nativity-vesperal"
            }
            guard daily else { return nil }
            if kind == "matins" { return "goarch-matins-ordinary" }
            if kind == "vespers" || kind == "vesperal" { return "goarch-vespers-ordinary" }
            return nil
        }
        func office(_ id: String?, _ period: String, _ title: String, _ subtitle: String,
                    _ symbol: String = "book.closed", eventID: String? = nil, isLiturgy: Bool = false) {
            guard let id else { return }
            result.append(.init(id: eventID ?? id, period: period, title: title, subtitle: subtitle,
                                symbol: symbol, destination: .prayer(id, date), isLiturgy: isLiturgy))
        }
        func evening(_ title: String, _ subtitle: String) {
            office(edition("vespers"), "ΕΣΠΕΡΑΣ", title, subtitle, "moon.stars")
        }
        let eve = fixed == "12-24" || fixed == "01-05"
        let lights = fixed == "01-06"
        let christmas = fixed.hasPrefix("12")
        let hoursToday = (eve && (2...6).contains(weekday)) ||
            (weekday == 6 && ["12-22","12-23","01-03","01-04"].contains(fixed))
        if offset == 0 {
            office(edition("matins"), "ΝΥΧΤΑ ΤΗΣ ΑΝΑΣΤΑΣΕΩΣ", "Ανάσταση & Όρθρος του Πάσχα",
                   "Η αναστάσιμη ακολουθία από τη νύχτα του Μεγάλου Σαββάτου.", "sparkles", eventID: "paschal-matins")
        } else if !(-6 ... -1).contains(offset) &&
                    (eve || liturgy.map { $0.kind != .presanctified && entry(on: date, schedules: schedules)?.officeBasis != "sunday" } == true ||
                     [-42,-35,-28,-21,-14,-8,-7,7,14,21,28,35,42,49,56].contains(offset) ||
                     edition("liturgy") != nil || offset == -17 ||
                     (weekday == 1 && (fixed.hasPrefix("12-") || fixed.hasPrefix("01-")))) {
            office(edition("matins"), "ΠΡΩΙ", "Όρθρος", occasion, "sunrise")
        }
        if hoursToday {
            office(christmas ? "feast-nativity-hours" : "feast-lights-hours", "ΠΡΩΙ", "Μεγάλες Ώρες",
                   christmas ? "Των Χριστουγέννων" : "Των Θεοφανείων")
        }
        if (-6 ... -3).contains(offset) {
            office("feast-hours-\(offset + 6)", "ΠΡΩΙ", "Ώρες και Τυπικά", "Α΄, Γ΄, ΣΤ΄ και Θ΄ Ώρα")
        }
        if (0...6).contains(offset) || offset == 38 {
            office("feast-paschal-hours", "ΜΕΤΑ ΤΟΝ ΟΡΘΡΟ", "Ώρες του Πάσχα", "Πασχάλια ακολουθία των Ωρών")
        }
        if offset == -1 || offset == -3 || (eve && hoursToday && edition("vesperal") != nil) {
            let subtitle = offset == -3 ? "Ο Μυστικός Δείπνος" : offset == -1 ? "Μεγάλο Σάββατο" :
                (christmas ? occasion : "Μέγας Αγιασμός")
            let shared = offset == -1 ? "feast-holy-saturday" : (offset == -3 ? "feast-holy-thursday" : nil)
            office(edition("vesperal") ?? shared, "ΠΡΩΙ", "Εσπερινός & Θεία Λειτουργία",
                   "Μεγάλου Βασιλείου · " + subtitle, "sunrise", eventID: "vesperal", isLiturgy: true)
        } else if offset == 0 {
            office("feast-paschal-liturgy", "ΣΤΗ ΣΥΝΕΧΕΙΑ", "Πασχαλινή Θεία Λειτουργία",
                   "Ιωάννου του Χρυσοστόμου", "cross.fill", eventID: "paschal-liturgy", isLiturgy: true)
        } else if (-6 ... -4).contains(offset) || liturgy?.kind == .presanctified || edition("presanctified") != nil {
            let holyWeek = (-6 ... -4).contains(offset)
            let shared = holyWeek ? "feast-presanctified-\(offset + 6)" : nil
            office(edition("presanctified") ?? edition("vespers") ?? shared, holyWeek ? "ΠΡΩΙ" : "ΠΡΟΗΓΙΑΣΜΕΝΑ",
                   "Λειτουργία των Προηγιασμένων", "Εσπερινός και Προηγιασμένα Τίμια Δώρα", "cross.fill", isLiturgy: true)
        } else if offset != -2 && (liturgy != nil || edition("liturgy") != nil) {
            let basil = liturgy?.kind == .basil || [-42, -35, -28, -21, -14].contains(offset) || fixed == "01-01"
            let subtitle = (basil ? "Μεγάλου Βασιλείου" : "Ιωάννου του Χρυσοστόμου") +
                (lights && edition("liturgy") != nil ? " · Μέγας Αγιασμός" : "")
            let destination = edition("liturgy").map { CalendarEvent.Destination.prayer($0, date) } ?? .liturgy(date)
            result.append(.init(id: "liturgy", period: "ΘΕΙΑ ΛΕΙΤΟΥΡΓΙΑ", title: "Θεία Λειτουργία",
                                subtitle: subtitle, symbol: "cross.fill", destination: destination, isLiturgy: true))
        }

        if fixed == "01-01" || fixed == "03-25" || fixed == "10-28" {
            let key = fixed == "01-01" ? "new-year" : fixed == "03-25" ? "march" : "october"
            let title = fixed == "01-01" ? "Δοξολογία της Πρωτοχρονιάς" :
                fixed == "03-25" ? "Δοξολογία της 25ης Μαρτίου" : "Δοξολογία της 28ης Οκτωβρίου"
            office("feast-" + key + "-doxology", "ΜΕΤΑ ΤΗ ΘΕΙΑ ΛΕΙΤΟΥΡΓΙΑ", title,
                   fixed == "10-28" ? "Διάταξη των Διπτύχων" : "Επίσημη δοξολογία")
        }
        if offset == -1 {
            office("feast-before-pascha", "ΠΡΙΝ ΑΠΟ ΤΑ ΜΕΣΑΝΥΧΤΑ", "Παννυχίδα",
                   "Μεσονυκτικό πριν από την Ανάσταση", "moon.stars")
            if let pascha = calendar.date(byAdding: .day, value: 1, to: date) {
                result.append(.init(id: "resurrection-night", period: "ΝΥΧΤΑ · ΠΡΟΣ ΤΟ ΠΑΣΧΑ", title: "Η Ανάσταση",
                                    subtitle: "Συνέχεια στην Κυριακή του Πάσχα", symbol: "sparkles", destination: .day(pascha),
                                    isLiturgy: false))
            }
        }
        if offset == -7 { evening("Εσπερινός", "Κυριακή των Βαΐων") }
        for link in holyWeekOffices(on: date) {
            if offset == -4 && link.prayerID.hasSuffix("-euxelaio") {
                office(link.prayerID, "ΜΕΓΑΛΗ ΤΕΤΑΡΤΗ", link.title, link.detail)
                continue
            }
            if (-6 ... -4).contains(offset) {
                office("feast-compline-\(offset + 6)", "ΕΣΠΕΡΑΣ", offset == -4 ? "Μικρό Απόδειπνο" : "Μέγα Απόδειπνο",
                       occasion, "moon.stars")
            }
            let period = link.prayerID.hasSuffix("-ores") ? "ΠΡΩΙ" :
                link.prayerID.hasSuffix("-apokathilosis") ? "ΜΕΤΑ ΤΙΣ ΩΡΕΣ" : "ΕΣΠΕΡΑΣ"
            office(link.prayerID, period, link.title, link.detail, period == "ΕΣΠΕΡΑΣ" ? "moon.stars" : "book.closed")
        }

        switch offset {
        case -49: evening("Εσπερινός της Συγχωρήσεως", "Είσοδος στη Μεγάλη Τεσσαρακοστή")
        case -48 ... -45:
            office("feast-canon-\(offset+48)", "ΕΣΠΕΡΑΣ", "Μέγα Απόδειπνο", "Με τον Μεγάλο Κανόνα", "moon.stars")
        case -44, -37, -30, -23:
            office("orthodox-prayer-book-xairetismoi-\((offset + 44) / 7 + 1)", "ΕΣΠΕΡΑΣ", occasion, "Χαιρετισμοί της Θεοτόκου", "moon.stars")
        case -18:
            office("feast-great-canon", "ΕΣΠΕΡΑΣ", "Μέγας Κανόνας", "Μικρό Απόδειπνο · Αγίου Ανδρέα Κρήτης", "moon.stars")
        case -16:
            office("feast-akathist", "ΕΣΠΕΡΑΣ", "Ακάθιστος Ύμνος", "Μικρό Απόδειπνο · Όλες οι στάσεις", "moon.stars")
        case -9:
            office("feast-lazarus-compline", "ΕΣΠΕΡΑΣ", "Μικρό Απόδειπνο", "Κανόνας του Λαζάρου", "moon.stars")
        case -8:
            evening("Εσπερινός των Βαΐων", "Παραμονή της εισόδου στα Ιεροσόλυμα")
            office("feast-palms-compline", "ΕΣΠΕΡΑΣ", "Μικρό Απόδειπνο", "Σάββατο του Λαζάρου", "moon.stars")
        case 0:
            office(edition("vespers"), "ΚΥΡΙΑΚΗ ΤΟΥ ΠΑΣΧΑ", "Εσπερινός της Αγάπης",
                   "Το Ευαγγέλιο της Ανάστασης", "sun.max", eventID: "paschal-vespers")
        case 1...5: evening("Πασχαλινός Εσπερινός", occasion)
        case 6: evening("Εσπερινός του Αντίπασχα", "Παραμονή της Κυριακής του Θωμά")
        case 23: evening("Εσπερινός της Μεσοπεντηκοστής", "Παραμονή της εορτής")
        case 37: evening("Εσπερινός της Απόδοσης", "Απόδοση του Πάσχα")
        case 38: evening("Εσπερινός της Ανάληψης", "Παραμονή της εορτής")
        case 48: evening("Εσπερινός της Πεντηκοστής", "Παραμονή της εορτής")
        case 49: office(edition("vespers") ?? "feast-kneeling", "ΜΕΤΑ ΤΗ ΘΕΙΑ ΛΕΙΤΟΥΡΓΙΑ", "Εσπερινός της Γονυκλισίας", "Οι ευχές της Πεντηκοστής")
        default: break
        }
        if (0...5).contains(offset) {
            office("feast-paschal-compline", "ΕΣΠΕΡΑΣ", "Απόδειπνο του Πάσχα", "Διακαινήσιμος εβδομάδα", "moon.stars")
        }
        if fixed == "12-24" && hoursToday {
            office("feast-nativity-vigil", "ΕΣΠΕΡΑΣ", "Μέγα Απόδειπνο και Λιτή", "Αγρυπνία των Χριστουγέννων", "moon.stars")
        } else if (lights && edition("liturgy") == nil) ||
                    (fixed == "01-05" && (!hoursToday || edition("vesperal") == nil)) {
            office(lights ? "feast-lights-water" : "feast-lights-eve-water", "ΑΓΙΑΣΜΟΣ", "Μέγας Αγιασμός",
                   lights ? "Των Θεοφανείων" : "Παραμονή των Θεοφανείων")
        } else if let name = vigilNames[fixed] {
            evening("Εσπερινός", name)
        }
        if let name = paraklesis(on: date) {
            if daily {
                evening("Εσπερινός και " + name, "Δεκαπενταύγουστος")
            } else {
                let suffix = name == "Μεγάλη Παράκληση" ? "megali" : "mikri"
                office("orthodox-prayer-book-paraklesis-theotoko-" + suffix,
                       "ΕΣΠΕΡΑΣ", name, "Προς την Παναγία", "moon.stars")
            }
        }
        if lights { evening("Εσπερινός", "Σύναξη του Τιμίου Προδρόμου") }
        if fixed == "03-25" { evening("Εσπερινός", "Σύναξη του Αρχαγγέλου Γαβριήλ") }
        return result
    }

    struct OfficeLink {
        let prayerID: String
        let title: String
        let detail: String
    }

    // Civil-day links to the existing Holy Week texts. Their bundled titles
    // explicitly name the evening of celebration (rather than the next
    // day's liturgical title). No annual reading data is generated here.
    static func holyWeekOffices(on date: Date, calendar: Calendar = Self.calendar) -> [OfficeLink] {
        let year = calendar.component(.year, from: date)
        let paschaParts = Paschalion.cal.dateComponents([.year, .month, .day], from: Paschalion.pascha(year: year))
        guard let pascha = calendar.date(from: paschaParts) else { return [] }
        let offset = calendar.dateComponents([.day], from: calendar.startOfDay(for: pascha),
                                              to: calendar.startOfDay(for: date)).day
        switch offset {
        case -7: return [.init(prayerID: "orthodox-prayer-book-kuriaki-ton-vaion-esperas", title: "Ακολουθία του Νυμφίου", detail: "Κυριακή των Βαΐων · εσπέρας")]
        case -6: return [.init(prayerID: "orthodox-prayer-book-megali-deutera", title: "Ακολουθία του Νυμφίου", detail: "Μεγάλη Δευτέρα · εσπέρας")]
        case -5: return [.init(prayerID: "orthodox-prayer-book-megali-triti", title: "Ακολουθία του Νυμφίου", detail: "Μεγάλη Τρίτη · εσπέρας")]
        case -4: return [
            .init(prayerID: "orthodox-prayer-book-megali-tetarti-euxelaio", title: "Άγιο Ευχέλαιο", detail: "Μεγάλη Τετάρτη"),
            .init(prayerID: "orthodox-prayer-book-megali-tetarti", title: "Όρθρος Μεγάλης Πέμπτης", detail: "Μεγάλη Τετάρτη · εσπέρας")]
        case -3: return [.init(prayerID: "orthodox-prayer-book-megali-pempti", title: "Ακολουθία των Παθών", detail: "Μεγάλη Πέμπτη · εσπέρας")]
        case -2: return [
            .init(prayerID: "orthodox-prayer-book-megali-paraskevi-ores", title: "Μεγάλες Ώρες", detail: "Α΄, Γ΄, ΣΤ΄ και Θ΄ Ώρα"),
            .init(prayerID: "orthodox-prayer-book-megali-paraskevi-apokathilosis", title: "Αποκαθήλωση", detail: "Εσπερινός του Μεγάλου Σαββάτου"),
            .init(prayerID: "orthodox-prayer-book-megali-paraskevi-epitafios", title: "Επιτάφιος Θρήνος", detail: "Όρθρος Μεγάλου Σαββάτου · Εγκώμια")]
        default: return []
        }
    }
}
