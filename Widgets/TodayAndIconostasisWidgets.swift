import AppIntents
import SwiftUI
import UIKit
import WidgetKit
import MapKit

// MARK: - Κοινὸ Timeline

enum PhoneWidgetKind: String {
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

    var displayName: String {
        switch self {
        case .sundayLiturgy: "Θεία Λειτουργία"
        case .didaches: "Athos Audio"
        case .saintSayings: "Λόγοι Αγίων"
        case .dailyStories: "Γεροντικό"
        case .continueReading: "Συνέχεια Γραφής"
        case .verse: "Χωρίο ημέρας"
        case .fasting: "Νηστεία"
        case .feastCalendar: "Εορτολόγιο"
        case .saints: "Άγιοι ημέρας"
        case .streaks: "Στόχοι"
        case .nearby: "Κοντά σου"
        }
    }

    var description: String {
        switch self {
        case .sundayLiturgy: "Η σημερινή ή η επόμενη Θεία Λειτουργία στο λειτουργικό ημερολόγιο."
        case .didaches: "Η ομιλία της ημέρας."
        case .saintSayings: "Λόγοι Αγίων με τις φωτογραφίες της συλλογής."
        case .dailyStories: "Τα σημερινά ρητά του Γεροντικού."
        case .continueReading: "Συνέχισε τη μελέτη της Αγίας Γραφής."
        case .verse: "Ένα χωρίο της Αγίας Γραφής κάθε μέρα."
        case .fasting: "Ο κανόνας νηστείας της ημέρας."
        case .feastCalendar: "Οι εορτές και οι μνήμες της ημέρας."
        case .saints: "Οι Άγιοι που τιμώνται σήμερα."
        case .streaks: "Πάτησε το + για να ενημερώσεις την πρόοδό σου και τα βέλη για να αλλάξεις στόχο."
        case .nearby: "Γρήγορη πρόσβαση στους κοντινούς ναούς."
        }
    }

    var deepLink: URL {
        URL(string: "klimax://widget/\(rawValue)")!
    }

    var theme: PhoneWidgetTheme {
        switch self {
        case .sundayLiturgy:
            .init(accent: Color(red: 0.72, green: 0.50, blue: 0.20), light: Color(red: 0.96, green: 0.90, blue: 0.78), dark: Color(red: 0.25, green: 0.08, blue: 0.07), ornament: "cross.fill")
        case .didaches:
            .init(accent: Color(red: 0.20, green: 0.52, blue: 0.83), light: Color(red: 0.88, green: 0.95, blue: 1.0), dark: Color(red: 0.05, green: 0.14, blue: 0.25), ornament: "waveform")
        case .saintSayings:
            PhoneWidgetKind.dailyStories.theme
        case .dailyStories:
            .init(accent: Color(red: 0.61, green: 0.39, blue: 0.18), light: Color(red: 0.97, green: 0.91, blue: 0.80), dark: Color(red: 0.20, green: 0.13, blue: 0.07), ornament: "quote.opening")
        case .continueReading:
            .init(accent: Color(red: 0.22, green: 0.35, blue: 0.62), light: Color(red: 0.91, green: 0.93, blue: 0.99), dark: Color(red: 0.07, green: 0.10, blue: 0.24), ornament: "bookmark.fill")
        case .verse:
            .init(accent: Color(red: 0.42, green: 0.28, blue: 0.66), light: Color(red: 0.95, green: 0.91, blue: 0.99), dark: Color(red: 0.14, green: 0.08, blue: 0.24), ornament: "text.book.closed.fill")
        case .fasting:
            .init(accent: Color(red: 0.35, green: 0.48, blue: 0.25), light: Color(red: 0.91, green: 0.95, blue: 0.84), dark: Color(red: 0.10, green: 0.18, blue: 0.08), ornament: "leaf.fill")
        case .feastCalendar:
            .init(accent: Color(red: 0.72, green: 0.22, blue: 0.26), light: Color(red: 1.0, green: 0.91, blue: 0.88), dark: Color(red: 0.25, green: 0.06, blue: 0.09), ornament: "calendar")
        case .saints:
            .init(accent: Color(red: 0.64, green: 0.45, blue: 0.16), light: Color(red: 0.98, green: 0.92, blue: 0.75), dark: Color(red: 0.20, green: 0.12, blue: 0.04), ornament: "seal.fill")
        case .streaks:
            .init(accent: Color(red: 0.96, green: 0.39, blue: 0.14), light: Color(red: 1.0, green: 0.92, blue: 0.78), dark: Color(red: 0.26, green: 0.07, blue: 0.03), ornament: "flame.fill")
        case .nearby:
            .init(accent: Color(red: 0.10, green: 0.53, blue: 0.49), light: Color(red: 0.85, green: 0.96, blue: 0.93), dark: Color(red: 0.03, green: 0.19, blue: 0.18), ornament: "map.fill")
        }
    }
}

struct PhoneWidgetTheme {
    let accent: Color
    let light: Color
    let dark: Color
    let ornament: String

    static func fasting(themeKey: String?, ornament: String) -> PhoneWidgetTheme {
        switch themeKey {
        case "no_meat":
            .init(
                accent: Color(red: 0.57, green: 0.61, blue: 0.30),
                light: Color(red: 0.975, green: 0.944, blue: 0.835),
                dark: Color(red: 0.235, green: 0.184, blue: 0.075),
                ornament: ornament
            )
        case "fish":
            .init(
                accent: Color(red: 0.22, green: 0.49, blue: 0.73),
                light: Color(red: 0.966, green: 0.925, blue: 0.805),
                dark: Color(red: 0.224, green: 0.168, blue: 0.061),
                ornament: ornament
            )
        case "oil_wine":
            .init(
                accent: Color(red: 0.70, green: 0.49, blue: 0.23),
                light: Color(red: 0.970, green: 0.895, blue: 0.742),
                dark: Color(red: 0.238, green: 0.137, blue: 0.035),
                ornament: ornament
            )
        case "xerophagy":
            .init(
                accent: Color(red: 0.49, green: 0.32, blue: 0.25),
                light: Color(red: 0.939, green: 0.892, blue: 0.733),
                dark: Color(red: 0.184, green: 0.132, blue: 0.037),
                ornament: ornament
            )
        default:
            .init(
                accent: Color(red: 0.20, green: 0.57, blue: 0.36),
                light: Color(red: 0.910, green: 0.950, blue: 0.840),
                dark: Color(red: 0.100, green: 0.180, blue: 0.080),
                ornament: ornament
            )
        }
    }
}

private func resolvedPhoneWidgetCard(snapshot: KlimaxWidgetSnapshot, kind: PhoneWidgetKind,
                                     on date: Date, family: WidgetFamily) -> PhoneWidgetCard {
    if kind == .dailyStories, let stories = snapshot.stories, !stories.isEmpty {
        return stories[WidgetSharedStore.storyIndex % stories.count]
    }
    if kind == .fasting {
        let calendar = FastingWidgetSelection.calendar
        let selection: FastingWidgetSelection?
        switch family {
        case .systemLarge: selection = WidgetSharedStore.fastingSelection(monthly: true)
        case .systemMedium: selection = WidgetSharedStore.fastingSelection(monthly: false)
        default: selection = nil
        }
        let day = selection?.date(on: date, calendar: calendar) ?? calendar.startOfDay(for: date)
        let level = FastingCalendar.shared.level(onLocalDate: day, calendar: calendar)
        return PhoneWidgetCard(eyebrow: "ΝΗΣΤΕΙΑ", title: level.widgetTitle, detail: level.cardGuidance,
                               symbol: level.cardIcon, value: String(calendar.component(.day, from: day)),
                               themeKey: level.rawValue, date: day)
    }
    return snapshot.todayCards[kind.rawValue]
        ?? PhoneWidgetCard.sampleCards[kind.rawValue]
        ?? .init(eyebrow: "ΚΛΙΜΑΞ", title: kind.displayName, detail: "", symbol: "cross.fill")
}

struct PhoneWidgetEntry: TimelineEntry {
    let date: Date
    let locale: Locale
    let snapshot: KlimaxWidgetSnapshot
    let kind: PhoneWidgetKind
    var mapImage: UIImage? = nil
    let card: PhoneWidgetCard
    let artwork: UIImage?
    let commemorationIndex: Int
    let commemoration: WidgetCommemoration?
    let storyIndex: Int
    let sayingIndex: Int
    let planPageKey: String
    let selectedPlanPage: Int
    var showIndividualGoal = false
    var goalPage: GoalWidgetPage { GoalWidgetPage(items: card.items, selected: selectedPlanPage) }
    var goalIsComplete: Bool { showIndividualGoal && goalPage.item?.goalFraction == 1 }

    init(date: Date, snapshot: KlimaxWidgetSnapshot, kind: PhoneWidgetKind, family: WidgetFamily = .systemMedium) {
        self.date = date
        let locale = WidgetSharedStore.interfaceLocale
        self.locale = locale
        self.snapshot = snapshot
        self.kind = kind
        let datedFeast = kind == .feastCalendar ? snapshot.feastCard(at: date) : nil
        let plan = kind == .streaks
        let key = "\(kind.rawValue).\(family.rawValue)"
        planPageKey = key
        selectedPlanPage = plan ? WidgetSharedStore.planPage(for: key, on: date) : 0
        var card = plan ? snapshot.planCard(at: date) : datedFeast ?? resolvedPhoneWidgetCard(snapshot: snapshot, kind: kind, on: date, family: family)
        if kind == .sundayLiturgy, let services = card.liturgies {
            let remaining = WidgetLiturgy.upcoming(services, from: date)
            if let service = remaining.first {
                card.liturgies = remaining
                card.eyebrow = service.title
                card.title = service.occasion
                card.detail = service.detail
                card.date = service.date
            } else {
                card = PhoneWidgetCard(eyebrow: "ΑΚΟΛΟΥΘΙΕΣ", title: "Θεία Λειτουργία",
                                       detail: "Άνοιγμα ημερολογίου", symbol: "cross.fill")
            }
        }
        if kind == .saintSayings, let day = card.date, let sayings = card.sayings, !sayings.isEmpty {
            let index = WidgetSharedStore.sayingIndex(on: day, count: sayings.count)
            sayingIndex = index
            let selected = sayings[index]
            card.title = selected.title
            card.detail = selected.detail
            card.secondaryDetail = selected.category
            card.backgroundImageFileName = selected.imageFileName
        } else {
            sayingIndex = 0
        }
        if kind == .saints, let day = card.date {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Europe/Nicosia")!
            if !calendar.isDate(date, inSameDayAs: day) {
                card = PhoneWidgetCard(eyebrow: "ΣΥΝΑΞΑΡΙ", title: "Άνοιγμα στο Συναξάρι", detail: "", symbol: "seal.fill")
            }
        }
        // Localize only generated labels in this timeline entry. Never write
        // translated text into the snapshot or look up a user's goal title.
        // The audio card uses legacy English label keys in both languages.
        if locale.isOrthodoxEnglish || kind == .didaches {
            let sample = card == PhoneWidgetCard.sampleCards[kind.rawValue]
            switch kind {
            case .fasting:
                card.eyebrow = locale.orthodox("ΝΗΣΤΕΙΑ")
                card.title = locale.orthodox(card.title)
                card.detail = locale.orthodox(card.detail)
            case .continueReading:
                card.eyebrow = locale.orthodox(card.eyebrow)
                if let book = card.bookTitle, let chapter = card.chapterNumber {
                    let name = locale.orthodox(book)
                    card.bookTitle = name
                    card.title = "\(name) \(chapter)"
                }
            case .streaks:
                card.eyebrow = locale.orthodox(card.eyebrow)
                card.title = locale.orthodox(card.title)
                if card.goalCountLabel == nil { card.detail = locale.orthodox(card.detail) }
            case .dailyStories, .saintSayings, .didaches, .feastCalendar:
                card.eyebrow = locale.orthodox(card.eyebrow)
                if sample || (kind == .feastCalendar && card.title == "Εορτολόγιο") {
                    card.title = locale.orthodox(card.title)
                    card.detail = locale.orthodox(card.detail)
                } else if kind == .feastCalendar, card.commemorations?.isEmpty != false {
                    // Early snapshots exported just a count below the title.
                    if card.detail.hasSuffix(" μνήμες"), let count = Int(card.detail.prefix(while: \.isNumber)) {
                        card.detail = String(format: locale.orthodox("%lld μνήμες"), count)
                    } else {
                        card.detail = locale.orthodox(card.detail)
                    }
                }
            default:
                break
            }
        }
        self.card = card
        // Keep the principal feast on the Lock Screen. The Home Screen can
        // page through today's entries without changing the underlying card.
        let artworkName: String?
        if let day = datedFeast?.date, let items = datedFeast?.commemorations, !items.isEmpty {
            let index = WidgetSharedStore.commemorationIndex(on: day, count: items.count)
            commemorationIndex = index
            commemoration = items[index]
            // A missing portrait belongs to the cross fallback, never another saint.
            artworkName = items[index].backgroundImageFileName
        } else if kind == .saints, let day = card.date, !card.items.isEmpty {
            let index = WidgetSharedStore.commemorationIndex(on: day, count: card.items.count, saintsOnly: true)
            commemorationIndex = index
            commemoration = nil
            artworkName = card.items[index].imageFileName
        } else {
            commemorationIndex = 0
            commemoration = nil
            artworkName = card.backgroundImageFileName
        }
        if let name = artworkName, name == (name as NSString).lastPathComponent,
           let url = WidgetSharedStore.containerURL?.appendingPathComponent(name) {
            artwork = UIImage(contentsOfFile: url.path)
        } else { artwork = nil }
        self.storyIndex = WidgetSharedStore.storyIndex % max(1, snapshot.stories?.count ?? 0)
    }
}

struct PhoneWidgetProvider: TimelineProvider {
    let kind: PhoneWidgetKind

    func placeholder(in context: Context) -> PhoneWidgetEntry {
        PhoneWidgetEntry(date: Date(), snapshot: .sample, kind: kind, family: context.family)
    }

    func getSnapshot(in context: Context, completion: @escaping (PhoneWidgetEntry) -> Void) {
        makeEntry(size: context.displaySize, family: context.family, completion: completion)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PhoneWidgetEntry>) -> Void) {
        let now = Date()
        if kind == .fasting {
            // WidgetKit can defer a refresh. Schedule the actual local midnights
            // in advance, with each entry resolved for its own civil day.
            let snapshot = WidgetSharedStore.load()
            let entries = FastingWidgetSelection.timeline(from: now).map {
                PhoneWidgetEntry(date: $0, snapshot: snapshot, kind: kind, family: context.family)
            }
            completion(Timeline(entries: entries, policy: .atEnd))
            return
        }
        if kind == .sundayLiturgy {
            let snapshot = WidgetSharedStore.load()
            let calendar = Calendar.current
            let dates = (snapshot.todayCards[kind.rawValue]?.liturgies ?? []).flatMap { service -> [Date] in
                let day = calendar.startOfDay(for: service.date)
                return [day, calendar.date(byAdding: .day, value: 1, to: day) ?? day]
            }
            let changes = Set(dates.filter { $0 > now }).sorted()
            let entries = ([now] + changes).map { PhoneWidgetEntry(date: $0, snapshot: snapshot, kind: kind) }
            completion(Timeline(entries: entries, policy: .after(changes.last ?? now.addingTimeInterval(86400))))
            return
        }
        if kind == .feastCalendar {
            let snapshot = WidgetSharedStore.load()
            let dates = (snapshot.upcomingFeasts ?? []).compactMap(\.date).filter { $0 > now }
            let entries = ([now] + dates).map { PhoneWidgetEntry(date: $0, snapshot: snapshot, kind: kind) }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Europe/Nicosia")!
            let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: dates.last ?? now))
            completion(Timeline(entries: entries, policy: .after(next ?? now.addingTimeInterval(3600))))
            return
        }
        let refresh = Calendar.current.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 5),
            matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(60 * 60)
        makeEntry(size: context.displaySize, family: context.family) { entry in
            completion(Timeline(entries: [entry], policy: .after(refresh)))
        }
    }

    private func makeEntry(size: CGSize, family: WidgetFamily, completion: @escaping (PhoneWidgetEntry) -> Void) {
        let entry = PhoneWidgetEntry(date: Date(), snapshot: WidgetSharedStore.load(), kind: kind, family: family)
        guard kind == .nearby else { completion(entry); return }
        // Same initial region as TodayView. No location permission or location
        // inference in the extension; opening the card uses the app's full map.
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 37.9838, longitude: 23.7275),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05))
        options.size = size
        options.scale = 2
        MKMapSnapshotter(options: options).start { snapshot, _ in
            var result = entry
            result.mapImage = snapshot?.image
            completion(result)
        }
    }
}

// MARK: - Today widgets (Home Screen + Lock Screen)

struct PhoneTodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let entry: PhoneWidgetEntry

    private var card: PhoneWidgetCard {
        entry.card
    }

    private var theme: PhoneWidgetTheme {
        entry.kind == .fasting
            ? .fasting(themeKey: card.themeKey, ornament: card.symbol)
            : entry.kind.theme
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Label(inlineText, systemImage: card.symbol)
            case .accessoryCircular:
                circularView
            case .accessoryRectangular:
                rectangularView
            case .systemSmall:
                HomeDashboardWidget(entry: entry)
            case .systemMedium:
                HomeDashboardWidget(entry: entry)
            default:
                HomeDashboardWidget(entry: entry)
            }
        }
        .environment(\.locale, entry.locale)
        .widgetURL(destinationURL)
    }

    // Carry the exact content that was on screen. An app launch can refresh
    // the shared snapshot before the destination appears.
    private var destinationURL: URL {
        let url = entry.kind.deepLink
        switch entry.kind {
        case .sundayLiturgy:
            return entry.card.liturgies?.first?.link ?? url
        case .fasting:
            return FastingWidgetSelection(date: card.date ?? entry.date, on: entry.date).link(from: url)
        case .feastCalendar:
            guard let day = entry.card.date else { return url }
            return url.appendingPathComponent(String(Int(day.timeIntervalSince1970)))
        case .saints:
            let index = entry.commemorationIndex
            guard entry.card.items.indices.contains(index),
                  let id = entry.card.items[index].saintID else { return url }
            return url.appendingPathComponent(id)
        case .didaches:
            guard let id = entry.card.audio?.id else { return url }
            return url.appendingPathComponent(id)
        case .verse:
            guard let book = entry.card.bookID, let chapter = entry.card.chapterNumber else { return url }
            return url.appendingPathComponent(book).appendingPathComponent(String(chapter))
        case .dailyStories:
            return url.appendingPathComponent(String(entry.storyIndex))
        case .saintSayings:
            return url.appendingPathComponent(String(entry.sayingIndex))
        case .continueReading, .streaks, .nearby:
            return url
        }
    }

    private var inlineText: String {
        if let value = card.value, !value.isEmpty { return "\(entry.locale.orthodox(entry.kind.displayName)): \(value)" }
        return card.title
    }

    private var circularView: some View {
        ZStack {
            if let progress = card.progress {
                Gauge(value: min(max(progress, 0), 1)) {
                    Image(systemName: card.symbol)
                } currentValueLabel: {
                    Text(card.value ?? "")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .gaugeStyle(.accessoryCircular)
            } else {
                VStack(spacing: 2) {
                    Image(systemName: card.symbol)
                        .font(.system(size: 17, weight: .semibold))
                    if entry.kind == .feastCalendar {
                        Text(card.value ?? entry.date.formatted(.dateTime.day().locale(entry.locale)))
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                }
            }
        }
        .widgetAccentable()
    }

    private var rectangularView: some View {
        HStack(spacing: 8) {
            Image(systemName: card.symbol)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 24)
                .widgetAccentable()
            VStack(alignment: .leading, spacing: 1) {
                Text(card.eyebrow)
                    .font(.system(size: 9, weight: .bold))
                    .lineLimit(1)
                Text(card.title)
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            if let value = card.value {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }
        }
    }

}

// Gallery metadata is resolved outside the SwiftUI view environment.
private func widgetResource(_ key: String) -> LocalizedStringResource {
    var resource = LocalizedStringResource(stringLiteral: key)
    resource.locale = WidgetSharedStore.interfaceLocale
    return resource
}

private func phoneWidgetConfiguration(_ kind: PhoneWidgetKind) -> some WidgetConfiguration {
    StaticConfiguration(kind: "Klimax.Today.\(kind.rawValue)", provider: PhoneWidgetProvider(kind: kind)) { entry in
        PhoneTodayWidgetView(entry: entry)
            .containerBackground(for: .widget) {
                if kind == .nearby, let image = entry.mapImage {
                    Image(uiImage: image).resizable().scaledToFill()
                        .overlay(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                } else {
                    HomeDashboardBackground(kind: kind, card: entry.card, artwork: entry.artwork)
                }
            }
    }
    .configurationDisplayName(widgetResource(kind.displayName))
    .description(widgetResource(kind.description))
    .supportedFamilies([
        .systemSmall, .systemMedium, .systemLarge,
        .accessoryInline, .accessoryCircular, .accessoryRectangular
    ])
}

struct TodayDidachesWidget: Widget { var body: some WidgetConfiguration { phoneWidgetConfiguration(.didaches) } }
struct TodayStoriesWidget: Widget { var body: some WidgetConfiguration { phoneWidgetConfiguration(.dailyStories) } }
struct TodayContinueReadingWidget: Widget { var body: some WidgetConfiguration { phoneWidgetConfiguration(.continueReading) } }
struct TodayFastingPhoneWidget: Widget { var body: some WidgetConfiguration { phoneWidgetConfiguration(.fasting) } }
struct TodayFeastCalendarWidget: Widget { var body: some WidgetConfiguration { phoneWidgetConfiguration(.feastCalendar) } }
struct TodayNearbyWidget: Widget { var body: some WidgetConfiguration { phoneWidgetConfiguration(.nearby) } }

enum SmallGoalsDisplay: String, AppEnum {
    case goal, streak
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Προβολή"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .goal: "Ένας στόχος τη φορά", .streak: "Μέρες συνέπειας"
    ]
}

struct GoalsWidgetConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Στόχοι"
    @Parameter(title: "Προβολή", default: .goal) var display: SmallGoalsDisplay

    static var parameterSummary: some ParameterSummary {
        When(widgetFamily: .equalTo, .systemSmall) {
            Summary { \.$display }
        } otherwise: {
            Summary()
        }
    }
}

private struct GoalsWidgetProvider: AppIntentTimelineProvider {
    private func entry(_ date: Date, snapshot: KlimaxWidgetSnapshot, family: WidgetFamily,
                       display: SmallGoalsDisplay) -> PhoneWidgetEntry {
        var result = PhoneWidgetEntry(date: date, snapshot: snapshot, kind: .streaks, family: family)
        result.showIndividualGoal = family == .systemSmall && display == .goal
        return result
    }

    func preview(_ family: WidgetFamily, display: SmallGoalsDisplay) -> PhoneWidgetEntry {
        let now = Date()
        let locale = WidgetSharedStore.interfaceLocale
        var sample = KlimaxWidgetSnapshot.sample
        let prayer = PhoneWidgetItem(symbol: "hands.sparkles", title: locale.orthodox("Προσευχή"), detail: "1/2",
                                    progress: 0.5, planID: "goal:preview", planProgress: 1, planTarget: 2,
                                    canCheckIn: true, planNextProgress: 2)
        let reading = PhoneWidgetItem(symbol: "book", title: locale.orthodox("Ανάγνωση"), detail: "1/1",
                                     progress: 1, planID: "goal:reading", planProgress: 1, planTarget: 1)
        var card = PhoneWidgetCard(eyebrow: "ΣΤΟΧΟΙ", title: "", detail: "", symbol: "flame.fill",
                                   value: "4", items: [prayer, reading], date: now)
        card.updateGoalTally()
        sample.planDays = [card]
        return entry(now, snapshot: sample, family: family, display: display)
    }

    func placeholder(in context: Context) -> PhoneWidgetEntry {
        preview(context.family, display: .goal)
    }

    func snapshot(for configuration: GoalsWidgetConfiguration, in context: Context) async -> PhoneWidgetEntry {
        if context.isPreview { return preview(context.family, display: configuration.display) }
        return entry(Date(), snapshot: WidgetSharedStore.load(), family: context.family, display: configuration.display)
    }

    func timeline(for configuration: GoalsWidgetConfiguration, in context: Context) async -> Timeline<PhoneWidgetEntry> {
        timeline(family: context.family, display: configuration.display)
    }

    func timeline(family: WidgetFamily, display: SmallGoalsDisplay) -> Timeline<PhoneWidgetEntry> {
        let now = Date()
        let snapshot = WidgetSharedStore.load()
        let calendar = Calendar.current
        let days = (snapshot.planDays ?? []).compactMap(\.date).filter { $0 > now }.sorted()
        let expiry = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: days.last ?? now))
            ?? now.addingTimeInterval(86400)
        let entries = ([now] + days + [expiry]).map {
            entry($0, snapshot: snapshot, family: family, display: display)
        }
        return Timeline(entries: entries, policy: .after(expiry))
    }
}

struct TodayStreaksWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Klimax.Today.streaks", intent: GoalsWidgetConfiguration.self,
                               provider: GoalsWidgetProvider()) { entry in
            PhoneTodayWidgetView(entry: entry)
                .privacySensitive()
                .containerBackground(for: .widget) {
                    HomeDashboardBackground(kind: .streaks, card: entry.card, artwork: nil,
                                            completedGoal: entry.goalIsComplete)
                }
        }
        .configurationDisplayName(widgetResource(PhoneWidgetKind.streaks.displayName))
        .description(widgetResource(PhoneWidgetKind.streaks.description))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

// A separate gallery choice. Keep the existing configurable kind intact so
// that people who already chose the streak there retain that configuration.
private struct ConsistencyProvider: TimelineProvider {
    private let goals = GoalsWidgetProvider()

    func placeholder(in context: Context) -> PhoneWidgetEntry {
        goals.preview(.systemSmall, display: .streak)
    }

    func getSnapshot(in context: Context, completion: @escaping (PhoneWidgetEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) :
            PhoneWidgetEntry(date: Date(), snapshot: WidgetSharedStore.load(), kind: .streaks, family: .systemSmall))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PhoneWidgetEntry>) -> Void) {
        completion(goals.timeline(family: .systemSmall, display: .streak))
    }
}

struct TodayConsistencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Klimax.Today.consistency", provider: ConsistencyProvider()) { entry in
            PhoneTodayWidgetView(entry: entry)
                .privacySensitive()
                .containerBackground(for: .widget) {
                    HomeDashboardBackground(kind: .streaks, card: entry.card, artwork: nil)
                }
        }
        .configurationDisplayName(widgetResource("Μέρες συνέπειας"))
        .description(widgetResource("Δες πόσες μέρες συνεχίζεις τη σειρά σου και πόσους στόχους ολοκλήρωσες σήμερα."))
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Προσωπικὸ Εἰκονοστάσι

struct IconostasisEntry: TimelineEntry {
    let date: Date
    let snapshot: KlimaxWidgetSnapshot
}

struct IconostasisProvider: TimelineProvider {
    func placeholder(in context: Context) -> IconostasisEntry { .init(date: Date(), snapshot: .sample) }
    func getSnapshot(in context: Context, completion: @escaping (IconostasisEntry) -> Void) {
        completion(.init(date: Date(), snapshot: WidgetSharedStore.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<IconostasisEntry>) -> Void) {
        let now = Date()
        let refresh = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))
            ?? now.addingTimeInterval(60 * 60)
        completion(.init(entries: [.init(date: now, snapshot: WidgetSharedStore.load())], policy: .after(refresh)))
    }
}

struct IconostasisPhoneWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let entry: IconostasisEntry

    private var saints: [IconostasisWidgetSaint] {
        entry.snapshot.iconostasis.saints
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Label("Τὸ εἰκονοστάσι μου · \(saints.count) εἰκόνες", systemImage: "building.columns.fill")
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "building.columns.fill")
                        .font(.system(size: 20, weight: .semibold))
                    Text("\(saints.count)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .offset(y: 17)
                }
                .widgetAccentable()
            case .accessoryRectangular:
                HStack(spacing: 8) {
                    Image(systemName: "building.columns.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .widgetAccentable()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ΤΟ ΕΙΚΟΝΟΣΤΑΣΙ ΜΟΥ")
                            .font(.system(size: 9, weight: .bold))
                        Text(saints.isEmpty
                             ? "Ρύθμισέ το στὴν Κλῖμακα"
                             : saints.prefix(2).map(\.name).joined(separator: " · "))
                            .font(.system(size: 12, weight: .semibold, design: .serif))
                            .lineLimit(2)
                    }
                }
            default:
                homeIconostasis
            }
        }
        .widgetURL(URL(string: "klimax://widget/iconostasis"))
    }

    private var homeIconostasis: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Τὸ εἰκονοστάσι μου", systemImage: "building.columns.fill")
                    .font(KlimaxWidgetFont.serifBold(family == .systemSmall ? 12 : 15))
                    .foregroundStyle(Color.klimaxGold)
                    .widgetAccentable()
                Spacer(minLength: 0)
                Text("\(saints.count)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(ink(scheme).opacity(0.65))
            }

            if saints.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "rectangle.portrait.on.rectangle.portrait.angled")
                        .font(.system(size: family == .systemSmall ? 25 : 32, weight: .light))
                        .foregroundStyle(Color.klimaxGold)
                        .widgetAccentable()
                    Text("Διάλεξε τὶς εἰκόνες σου στὴν Κλῖμακα")
                        .font(KlimaxWidgetFont.serif(family == .systemSmall ? 12 : 15))
                        .foregroundStyle(ink(scheme).opacity(0.72))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { proxy in
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        HStack(alignment: .bottom, spacing: saints.count >= 5 ? 3 : 5) {
                            ForEach(Array(saints.prefix(limit).enumerated()), id: \.element.id) { index, saint in
                                icon(for: saint)
                                    .frame(width: iconWidth(total: proxy.size.width, count: min(saints.count, limit), index: index))
                            }
                        }
                        widgetShelf
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }

            if family == .systemLarge, !saints.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ΟΙ ΕΙΚΟΝΕΣ ΣΟΥ")
                        .font(.system(size: 9, weight: .black))
                        .tracking(1.5)
                        .foregroundStyle(Color.klimaxGold)
                    Text(saints.map(\.name).joined(separator: " · "))
                        .font(KlimaxWidgetFont.serif(13))
                        .foregroundStyle(ink(scheme).opacity(0.72))
                        .lineLimit(2)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var limit: Int { family == .systemSmall ? 3 : 6 }

    private func iconWidth(total: CGFloat, count: Int, index: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        let available = total - CGFloat(max(0, count - 1)) * (count >= 5 ? 3 : 5)
        let middleBoost: CGFloat = (count % 2 == 1 && index == count / 2) ? 1.22 : 1
        let denominator = CGFloat(count) + (count % 2 == 1 ? 0.22 : 0)
        return (available / denominator) * middleBoost
    }

    private func icon(for saint: IconostasisWidgetSaint) -> some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.34, green: 0.18, blue: 0.07), Color(red: 0.75, green: 0.53, blue: 0.20)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let image = sharedImage(named: saint.imageFileName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .padding(2)
            } else {
                Text(String(saint.name.prefix(1)))
                    .font(KlimaxWidgetFont.serifBold(family == .systemSmall ? 19 : 24))
                    .foregroundStyle(Color.klimaxGold)
                    .minimumScaleFactor(0.6)
            }
        }
        .aspectRatio(0.68, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color.klimaxGold.opacity(0.9), lineWidth: 1))
        .clipped()
        .accessibilityLabel(saint.name)
    }

    private func sharedImage(named name: String?) -> UIImage? {
        guard let name, let root = WidgetSharedStore.containerURL else { return nil }
        return UIImage(contentsOfFile: root.appendingPathComponent(name).path)
    }

    private var widgetShelf: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.31, green: 0.15, blue: 0.06), Color(red: 0.67, green: 0.43, blue: 0.16), Color(red: 0.28, green: 0.13, blue: 0.05)],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .overlay(alignment: .top) { Rectangle().fill(Color.klimaxGold.opacity(0.75)).frame(height: 1) }
                .frame(height: family == .systemSmall ? 6 : 8)
            HStack {
                Capsule().fill(Color(red: 0.31, green: 0.15, blue: 0.06)).frame(width: 18, height: 4)
                Spacer()
                Capsule().fill(Color(red: 0.31, green: 0.15, blue: 0.06)).frame(width: 18, height: 4)
            }
            .padding(.horizontal, 12)
        }
    }
}

struct IconostasisWidgetBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        RadialGradient(
            colors: scheme == .dark
                ? [Color(red: 0.29, green: 0.16, blue: 0.06), Color(red: 0.055, green: 0.035, blue: 0.02)]
                : [Color(red: 1.0, green: 0.93, blue: 0.69), Color(red: 0.80, green: 0.61, blue: 0.27)],
            center: .top,
            startRadius: 10,
            endRadius: 310
        )
        .overlay(alignment: .top) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 130, weight: .thin))
                .foregroundStyle(Color.klimaxGold.opacity(0.10))
                .offset(y: -55)
        }
        .overlay {
            ContainerRelativeShape()
                .inset(by: 2)
                .stroke(Color.klimaxGold.opacity(0.48), lineWidth: 1)
        }
    }
}

struct KlimaxIconostasisWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Klimax.Iconostasis", provider: IconostasisProvider()) { entry in
            IconostasisPhoneWidgetView(entry: entry)
                .containerBackground(for: .widget) { IconostasisWidgetBackground() }
        }
        .configurationDisplayName("Τὸ εἰκονοστάσι μου")
        .description("Οἱ προσωπικὲς εἰκόνες σου στὴν Ἀρχικὴ Ὀθόνη ἢ στὴν Ὀθόνη Κλειδώματος.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryInline, .accessoryCircular, .accessoryRectangular
        ])
    }
}

struct TodaySaintSayingsWidget: Widget { var body: some WidgetConfiguration { phoneWidgetConfiguration(.saintSayings) } }
