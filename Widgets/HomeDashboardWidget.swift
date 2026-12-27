import AppIntents
import SwiftUI
import WidgetKit
import UIKit

// Home Screen equivalents of TodayView's cards. WidgetKit owns the outer
// dimensions and margins; app-only navigation, scrolling and live Map views
// are represented by links, bounded text and AppIntent buttons here.
enum HomeWidgetStyle {
    static let burgundy = Color(red: 63 / 255, green: 1 / 255, blue: 18 / 255)
    static let foil = Color(red: 0.86, green: 0.73, blue: 0.47)
    static func story(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.82, green: 0.68, blue: 0.47) : Color(red: 0.53, green: 0.34, blue: 0.18)
    }
    static let feastGold = Color(red: 0.84, green: 0.57, blue: 0.21)
    static func ink(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.953, green: 0.925, blue: 0.855) : Color(red: 0.157, green: 0.129, blue: 0.090)
    }
    static func accent(_ scheme: ColorScheme) -> Color { scheme == .dark ? ink(scheme) : burgundy }
    static func fill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 166 / 255, green: 56 / 255, blue: 64 / 255) : burgundy
    }
    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.106, green: 0.122, blue: 0.157) : Color(red: 1, green: 0.996, blue: 0.985)
    }
}

struct HomeDashboardBackground: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var dimmed
    let kind: PhoneWidgetKind
    let card: PhoneWidgetCard
    let artwork: UIImage?
    var completedGoal = false

    // The Home Screen adds a light sheen above dark widgets. Give the shared
    // artwork an opaque, coloured base so the fade survives that compositing.
    private func wash(_ tint: Color, light: Double, dark: Double) -> LinearGradient {
        let paper = HomeWidgetStyle.surface(scheme)
        let base = scheme == .dark ? paper.mix(with: .black, by: 0.50) : paper
        let strength = scheme == .dark ? dark : light
        return LinearGradient(stops: [
            .init(color: base.mix(with: tint, by: strength), location: 0),
            .init(color: base.mix(with: tint, by: strength * 0.58), location: 0.35),
            .init(color: base.mix(with: tint, by: strength * 0.14), location: 0.70),
            .init(color: base, location: 1)
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        HomeWidgetStyle.surface(scheme)
            .overlay {
                if kind == .continueReading {
                    (scheme == .dark ? Color(red: 0.22, green: 0.045, blue: 0.075) : Color(red: 0.29, green: 0.065, blue: 0.105))
                        .overlay {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(HomeWidgetStyle.foil.opacity(0.54), lineWidth: 0.8)
                                .padding(7)
                        }
                } else if kind == .fasting {
                    let tint = PhoneWidgetTheme.fasting(themeKey: card.themeKey, ornament: card.symbol).accent
                    DashboardFastingWash(tint: tint)
                        .background(wash(tint, light: 0.12, dark: 0.38))
                } else if kind == .dailyStories {
                    wash(HomeWidgetStyle.story(scheme), light: 0.12, dark: 0.17)
                } else if kind == .sundayLiturgy {
                    wash(Color(red: 0.25, green: 0.40, blue: 0.33), light: 0.12, dark: 0.38)
                } else if kind == .feastCalendar {
                    let gold = HomeWidgetStyle.feastGold
                    LinearGradient(colors: [gold.opacity(0.22), gold.opacity(0.06), .clear],
                                   startPoint: .topTrailing, endPoint: .bottom)
                } else if kind == .saints {
                    wash(HomeWidgetStyle.feastGold, light: 0.13, dark: 0.20)
                } else if kind == .saintSayings {
                    DashboardSayingBackground(image: artwork, large: family == .systemLarge)
                } else if kind == .streaks {
                    wash(HomeWidgetStyle.fill(scheme), light: 0.07, dark: 0.24)
                        .overlay {
                            wash(DashboardGoalRing.green, light: 0.30, dark: 0.62)
                                .opacity(completedGoal ? 1 : 0)
                                .animation(reduceMotion || dimmed ? nil :
                                    .easeOut(duration: 0.25).delay(completedGoal ? DashboardGoalRing.sweepDuration : 0),
                                    value: completedGoal)
                        }
                } else if let image = artwork {
                    GeometryReader { proxy in
                        Image(uiImage: image).resizable().interpolation(.high)
                            .frame(width: proxy.size.width + 48, height: proxy.size.height + 48)
                            .blur(radius: 22).saturation(0.64)
                            .opacity(scheme == .dark ? 0.21 : 0.18)
                            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    }.clipped()
                } else {
                    wash(kind.theme.accent, light: 0.10, dark: 0.20)
                }
            }
            .overlay(ContainerRelativeShape().inset(by: 0.5).stroke(HomeWidgetStyle.ink(scheme).opacity(0.08), lineWidth: 0.75))
    }
}

struct HomeSelectFastingDateIntent: AppIntent {
    static var title: LocalizedStringResource = "Επιλογή ημέρας νηστείας"
    static var openAppWhenRun = false
    @Parameter(title: "Ημερομηνία") var date: Date
    @Parameter(title: "Μηνιαία προβολή", default: false) var monthly: Bool
    init() { date = Date() }
    init(date: Date, monthly: Bool) { self.date = date; self.monthly = monthly }
    func perform() async throws -> some IntentResult {
        WidgetSharedStore.selectFastingDate(date, monthly: monthly)
        // The button's AppIntent completion triggers WidgetKit's reload.
        return .result()
    }
}

struct HomeNextStoryIntent: AppIntent {
    static var title: LocalizedStringResource = "Επιλογή ιστορίας"
    static var openAppWhenRun = false
    @Parameter(title: "Ιστορία") var selection: Int
    init() { selection = -1 }
    init(selection: Int) { self.selection = selection }
    func perform() async throws -> some IntentResult {
        WidgetSharedStore.selectStory(selection)
        return .result()
    }
}

struct HomeNextSayingIntent: AppIntent {
    static var title: LocalizedStringResource = "Επόμενος λόγος"
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult {
        WidgetSharedStore.nextSaying()
        return .result()
    }
}

struct HomeMoveCommemorationIntent: AppIntent {
    static var title: LocalizedStringResource = "Περιήγηση στις μνήμες της ημέρας"
    static var openAppWhenRun = false

    @Parameter(title: "Ημερομηνία") var date: Date
    @Parameter(title: "Μετακίνηση") var delta: Int
    @Parameter(title: "Πλήθος") var count: Int
    @Parameter(title: "Μόνο άγιοι") var saintsOnly: Bool

    init() { date = Date(); delta = 0; count = 0; saintsOnly = false }
    init(date: Date, delta: Int, count: Int, saintsOnly: Bool) {
        self.date = date
        self.saintsOnly = saintsOnly
        self.delta = delta
        self.count = count
    }

    func perform() async throws -> some IntentResult {
        WidgetSharedStore.moveCommemoration(on: date, by: delta, count: count, saintsOnly: saintsOnly)
        return .result()
    }
}

struct HomePlanPageIntent: AppIntent {
    static let title: LocalizedStringResource = "Αλλαγή στόχου"
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { false }
    @Parameter(title: "Λίστα") var key: String
    @Parameter(title: "Ημέρα") var day: Date
    @Parameter(title: "Σελίδα") var page: Int

    init() {}
    init(key: String, day: Date, page: Int) {
        self.key = key
        self.day = day
        self.page = page
    }

    func perform() async throws -> some IntentResult {
        WidgetSharedStore.selectPlanPage(page, for: key, on: day)
        return .result()
    }
}

struct HomeDashboardWidget: View {
    @Environment(\.locale) private var locale
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let entry: PhoneWidgetEntry
    private var small: Bool { family == .systemSmall }
    private var large: Bool { family == .systemLarge }
    private var card: PhoneWidgetCard { entry.card }
    private var ink: Color { HomeWidgetStyle.ink(scheme) }
    private var softInk: Color { scheme == .dark ? ink.opacity(0.78) : Color(red: 0.376, green: 0.333, blue: 0.255) }
    private var accent: Color {
        if entry.kind == .didaches { return scheme == .dark ? Color(red: 0.365, green: 0.650, blue: 0.920) : Color(red: 0.180, green: 0.455, blue: 0.720) }
        if entry.kind == .saintSayings { return scheme == .dark ? Color(red: 0.64, green: 0.77, blue: 0.68) : Color(red: 0.25, green: 0.40, blue: 0.33) }
        if entry.kind == .dailyStories { return HomeWidgetStyle.story(scheme) }
        return entry.kind == .fasting
            ? PhoneWidgetTheme.fasting(themeKey: card.themeKey, ornament: card.symbol).accent
            : HomeWidgetStyle.accent(scheme)
    }
    private var calendar: Calendar { entry.kind == .fasting ? FastingWidgetSelection.calendar : .current }

    var body: some View {
        GeometryReader { proxy in
            // The smallest phones offer only 109pt after the system insets.
            let tight = small ? proxy.size.width < 122 : proxy.size.width < 285
            content(tight: tight)
                .padding(tight ? -4 : 0)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func content(tight: Bool) -> some View {
        Group {
            switch entry.kind {
            case .fasting: fasting
            case .dailyStories: story
            case .saintSayings: saintSaying
            case .streaks: goals
            case .continueReading: reading
            case .verse: verse
            case .sundayLiturgy: liturgy(tight: tight)
            case .didaches: audio
            case .nearby: nearby
            case .feastCalendar: feast(tight: tight)
            case .saints: saints(tight: tight)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(ink)
    }

    private func title(_ text: String, size: CGFloat, lines: Int) -> some View {
        Text(text).font(.system(size: size, weight: .semibold, design: .serif))
            .lineLimit(lines).minimumScaleFactor(0.85).frame(maxWidth: .infinity, alignment: .leading)
    }
    private func detail(_ text: String, lines: Int = 2, size: CGFloat = 12) -> some View {
        Text(text).font(.system(size: size)).foregroundStyle(ink.opacity(0.72)).lineLimit(lines)
    }
    private var progress: some View {
        GeometryReader { proxy in
            Capsule().fill(ink.opacity(0.08)).overlay(alignment: .leading) {
                Capsule().fill(accent).frame(width: proxy.size.width * min(1, max(0, card.progress ?? 0)))
            }
        }.frame(height: 4)
    }

    private var fasting: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < (large ? 290 : 125)
            VStack(alignment: .leading, spacing: large ? (compact ? 4 : 10) : 0) {
                fastingHeader(compact: compact)
                if large {
                    monthGrid
                } else if !small {
                    Spacer(minLength: 2)
                    weekRail(height: compact ? 36 : 43)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func fastingHeader(compact: Bool) -> some View {
        let artWidth: CGFloat = small ? 34 : large ? 66 : 54
        return VStack(alignment: .leading, spacing: compact ? 2 : small || large ? 5 : 3) {
            Text(fastingCaption)
                .font(.system(size: 11, weight: .bold))
                .tracking(calendar.isDate(selectedDate, inSameDayAs: entry.date) ? 1.1 : 0.2)
                .foregroundStyle(accent.mix(with: ink, by: scheme == .dark ? 0.78 : 0.62)).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.trailing, small ? artWidth + 3 : 0)
                .frame(height: small ? 22 : 17)
                .id(selectedDate).transition(.opacity).invalidatableContent()
            Text(card.title)
                .font(.system(size: large ? 24 : small ? 18 : compact ? 19 : 21, weight: .semibold, design: .serif))
                .lineLimit(small ? 2 : 1).minimumScaleFactor(0.8)
                .id(card.themeKey).transition(.opacity).invalidatableContent()
            Text(card.detail)
                .font(.system(size: small || compact ? 11 : large ? 13 : 12)).foregroundStyle(softInk)
                .lineLimit(small ? 4 : 2, reservesSpace: !small).minimumScaleFactor(0.85)
                .id(card.themeKey).transition(.opacity).invalidatableContent()
        }
        .padding(.trailing, small ? 0 : artWidth + 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            DashboardFastingFood(symbol: card.symbol, tint: accent, width: artWidth)
                .offset(y: small ? -4 : 0)
                .id(card.themeKey).transition(.opacity)
        }
    }

    private var fastingCaption: String {
        if calendar.isDate(selectedDate, inSameDayAs: entry.date) { return locale.orthodox("ΝΗΣΤΕΙΑ") }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "EEE d"
        return formatter.string(from: selectedDate)
    }

    private var selectedDate: Date { card.date ?? entry.date }
    private var monthDays: [Date] {
        guard let first = calendar.dateInterval(of: .month, for: selectedDate)?.start,
              let range = calendar.range(of: .day, in: .month, for: first) else { return [] }
        return range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: first) }
    }
    private func weekRail(height: CGFloat) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<7, id: \.self) { offset in
                let date = calendar.date(byAdding: .day, value: offset, to: entry.date) ?? entry.date
                dayButton(date, height: height, weekday: true)
            }
        }
    }
    private var monthGrid: some View {
        let days = monthDays
        let weekdays = locale.isOrthodoxEnglish ? ["M", "T", "W", "T", "F", "S", "S"] : ["Δ", "Τ", "Τ", "Π", "Π", "Σ", "Κ"]
        return VStack(spacing: 5) {
            HStack {
                monthButton(-1)
                Spacer(minLength: 0)
                Text(selectedDate.formatted(.dateTime.month(.wide).year().locale(locale)))
                    .font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 0)
                monthButton(1)
            }.foregroundStyle(HomeWidgetStyle.accent(scheme))
            HStack(spacing: 4) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, label in
                    Text(label).font(.system(size: 9, weight: .semibold)).frame(maxWidth: .infinity)
                }
            }.foregroundStyle(ink.opacity(0.72))
            if let first = days.first {
                let leading = (calendar.component(.weekday, from: first) + 5) % 7
                let cells = ((leading + days.count + 6) / 7) * 7
                GeometryReader { geometry in
                    let gap: CGFloat = cells == 42 ? 2 : 4
                    let height = max(14, (geometry.size.height - CGFloat(cells / 7 - 1) * gap) / CGFloat(cells / 7))
                    VStack(spacing: gap) {
                        ForEach(0..<(cells / 7), id: \.self) { row in
                            HStack(spacing: 4) {
                                ForEach(0..<7, id: \.self) { column in
                                    let index = row * 7 + column - leading
                                    if days.indices.contains(index) { dayButton(days[index], height: height) }
                                    else { Color.clear.frame(maxWidth: .infinity).frame(height: height) }
                                }
                            }
                        }
                    }
                }
            } else {
                detail(locale.orthodox("Άνοιξε την εφαρμογή για ενημέρωση του ημερολογίου."), lines: 3)
                Spacer(minLength: 0)
            }
        }
    }
    private func monthButton(_ delta: Int) -> some View {
        let start = calendar.dateInterval(of: .month, for: selectedDate)?.start ?? selectedDate
        let next = calendar.date(byAdding: .month, value: delta, to: start) ?? start
        let available = FastingWidgetSelection.canBrowse(next, on: entry.date, calendar: calendar)
        return Button(intent: HomeSelectFastingDateIntent(date: next, monthly: true)) {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right").frame(width: 30, height: 26)
        }.buttonStyle(.plain).disabled(!available)
            .accessibilityLabel(locale.orthodox(delta < 0 ? "Προηγούμενος μήνας" : "Επόμενος μήνας"))
    }
    private func dayButton(_ date: Date, height: CGFloat, weekday: Bool = false) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: selectedDate)
        let level = FastingCalendar.shared.level(onLocalDate: date, calendar: calendar)
        return Button(intent: HomeSelectFastingDateIntent(date: date, monthly: !weekday)) {
            DashboardFastingDay(date: date, selected: selected, weekday: weekday, height: height, tint: level.widgetTint)
                .foregroundStyle(ink, ink.opacity(0.72))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(date.formatted(.dateTime.day().month().year().locale(locale))), \(locale.orthodox(level.widgetTitle))")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func nextArrow(height: CGFloat) -> some View {
        Image(systemName: "arrow.right").font(.caption.weight(.semibold))
            .foregroundStyle(.white).frame(width: 32, height: height)
            .background(HomeWidgetStyle.fill(scheme), in: Capsule())
    }

    private var story: some View {
        let count = entry.snapshot.stories?.count ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Γεροντικό", systemImage: "text.quote").font(.caption2.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text("\(count == 0 ? 0 : entry.storyIndex + 1)/\(count)")
                    .font(.caption2.monospacedDigit()).invalidatableContent()
                if large { Image(systemName: "arrow.up.right").frame(width: 28, height: 28) }
            }.foregroundStyle(accent)
            title(card.title, size: large ? 24 : small ? 15 : 17, lines: small || large ? 3 : 1)
                .invalidatableContent().layoutPriority(1)
            if small, let father = card.value {
                Text(father).font(.caption2).foregroundStyle(softInk).lineLimit(2)
            }
            if !small {
                Text(card.detail).font(.system(size: large ? 17 : 13, design: .serif))
                    .foregroundStyle(softInk).lineSpacing(large ? 5 : 2).lineLimit(large ? 7 : 2)
            }
            if large {
                if let reference = card.secondaryDetail { detail(reference, size: 12) }
                if let reflection = card.reflection, !reflection.isEmpty {
                    Divider()
                    Text("ΓΙΑ ΣΚΕΨΗ").font(.system(size: 9, weight: .bold)).tracking(1).foregroundStyle(accent)
                    Text(reflection).font(.system(size: 13, design: .serif)).foregroundStyle(softInk).lineLimit(3)
                }
            }
            Spacer(minLength: 0)
            if count > 1 {
                HStack(spacing: 4) {
                    ForEach(0..<count, id: \.self) { index in
                        Button(intent: HomeNextStoryIntent(selection: index)) {
                            Capsule().fill(index == entry.storyIndex ? accent : ink.opacity(0.15))
                                .frame(width: index == entry.storyIndex ? 16 : 5, height: 5)
                                .frame(width: 24, height: 30).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel("Ιστορία \(index + 1) από \(count)")
                            .accessibilityAddTraits(index == entry.storyIndex ? .isSelected : [])
                    }
                    Spacer(minLength: 0)
                    Button(intent: HomeNextStoryIntent()) { nextArrow(height: 25) }
                        .buttonStyle(.plain).accessibilityLabel("Επόμενη ιστορία")
                }.layoutPriority(1)
            }
        }
    }

    private func goalCountLabel(compact: Bool) -> String {
        guard let label = card.goalCountLabel else { return locale.orthodox("Στόχοι") }
        return label.replacingOccurrences(of: "Στόχοι ημέρας", with: locale.orthodox(compact ? "Σήμερα" : "Στόχοι ημέρας"))
            .replacingOccurrences(of: "Στόχοι εβδομάδας", with: locale.orthodox(compact ? "Εβδομάδα" : "Στόχοι εβδομάδας"))
    }

    private var streak: some View {
        let count = Int(card.value ?? "") ?? 0
        let goalLabel = goalCountLabel(compact: false)
        let flame = Image(systemName: "flame.fill")
            .font(.system(size: small ? 25 : 22, weight: .medium))
            .foregroundStyle(LinearGradient(
                colors: [.orange, scheme == .dark ? Color(red: 190 / 255, green: 68 / 255, blue: 69 / 255) : Color(red: 0.39, green: 0.055, blue: 0.15)],
                startPoint: .top, endPoint: .bottom
            ))
            .opacity(card.dailyGoalTally.isComplete ? 1 : 0.4)
            .accessibilityHidden(true)
        let number = Text(count.formatted(.number.locale(locale)))
            .font(.system(size: small ? 42 : 34, weight: .semibold, design: .serif))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
        let caption = Text(locale.orthodox(count == 1 ? "μέρα συνέπειας" : "μέρες συνέπειας"))
            .font(.system(size: small ? 13 : 15, weight: .medium, design: .serif))
            .foregroundStyle(ink.opacity(0.72)).lineLimit(1).minimumScaleFactor(0.78)

        return VStack(spacing: small ? 2 : 5) {
            HStack(spacing: small ? 3 : 5) {
                Image(systemName: card.progress == 1 ? "checkmark.seal.fill" : "checkmark.circle")
                    .accessibilityHidden(true)
                ViewThatFits(in: .horizontal) {
                    Text(goalLabel)
                    Text(goalCountLabel(compact: true))
                        .minimumScaleFactor(0.8)
                }
                .lineLimit(1).accessibilityLabel(goalLabel)
            }
            .font(.system(size: 11, weight: .semibold)).foregroundStyle(accent)
            .padding(.horizontal, small ? 6 : 10).padding(.vertical, 5)
            .background(accent.opacity(0.07), in: Capsule())

            if small {
                Spacer(minLength: 0)
                flame
                number
                caption
                Spacer(minLength: 0)
            } else {
                HStack(spacing: 8) {
                    flame
                    number
                    caption
                }
                if let days = card.weekActivity, !days.isEmpty {
                    streakWeek(days)
                } else {
                    progress
                    detail(locale.isOrthodoxEnglish && card.goalCountLabel != nil ? goalLabel : card.detail)
                }
                if large {
                    let page = WidgetPlanPage(total: card.items.count, capacity: 3, selected: entry.selectedPlanPage)
                    Divider()
                    if card.items.isEmpty {
                        Text(card.date == nil ? card.detail : locale.orthodox("Δεν έχεις στόχους για σήμερα."))
                            .font(.subheadline).foregroundStyle(ink.opacity(0.72))
                        Spacer(minLength: 0)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(page.range, id: \.self) { index in
                                planRow(card.items[index])
                            }
                        }.frame(maxHeight: .infinity)
                    }
                    HStack(spacing: 10) {
                        Label("Όλοι οι στόχοι", systemImage: "arrow.up.right")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(HomeWidgetStyle.fill(scheme), in: Capsule())
                        if page.count > 1 { planNext(page) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func streakWeek(_ days: [WidgetWeekDay]) -> some View {
        HStack(spacing: 4) {
            ForEach(days.indices, id: \.self) { index in
                let day = days[index]
                let isToday = day.date.map { calendar.isDate($0, inSameDayAs: entry.date) } ?? false
                VStack(spacing: 4) {
                    Text(day.date?.formatted(.dateTime.weekday(.narrow).locale(locale)) ?? day.label).font(.system(size: 10, weight: .medium))
                    ZStack {
                        Circle().fill(day.active ? HomeWidgetStyle.fill(scheme) : ink.opacity(0.045))
                        if day.active {
                            Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                        } else if let date = day.date {
                            Text(date.formatted(.dateTime.day().locale(locale))).font(.caption2)
                        }
                    }
                    .frame(width: 26, height: 26)
                    .overlay(Circle().strokeBorder(isToday ? accent : .clear, lineWidth: 1))
                }
                .foregroundStyle(ink.opacity(0.72)).frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.date?.formatted(.dateTime.weekday(.wide).locale(locale)) ?? day.label)
                .accessibilityValue(locale.orthodox(day.active ? "Ολοκληρώθηκε" : "Χωρίς ολοκλήρωση"))
            }
        }
    }

    @ViewBuilder private var goals: some View {
        let page = entry.goalPage
        if small, card.date == nil, card.value == nil {
            goalPrompt("Άνοιξε το Σήμερα για ενημέρωση.")
        } else if small, entry.showIndividualGoal, let item = page.item, let date = card.date {
            DashboardGoalFace(item: item, accent: accent) { ring in
                // Give each control a distinct rectangular tap area.
                HStack(spacing: 0) {
                    if page.count > 1 { goalArrow(page, direction: -1) }
                    Spacer(minLength: 0)
                    if item.canCheckIn == true {
                        Button(intent: PlanCheckInIntent(item: item, date: date)) {
                            ring
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(locale.orthodox(item.goalFraction == 1 ? "Αναίρεση" : "Καταγραφή") + ", " + item.title)
                        .accessibilityValue(item.goalCount)
                    } else {
                        ring.accessibilityElement(children: .ignore)
                            .accessibilityLabel(item.title).accessibilityValue(item.goalCount)
                    }
                    Spacer(minLength: 0)
                    if page.count > 1 { goalArrow(page, direction: 1) }
                }
                .padding(.horizontal, -6)
            }
            .id(item.planID)
        } else if small, entry.showIndividualGoal {
            goalPrompt("Δεν έχεις στόχους για σήμερα.")
        } else {
            streak
        }
    }

    private func goalPrompt(_ message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "target").font(.title).foregroundStyle(accent)
            Text(locale.orthodox(message)).font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func goalArrow(_ page: GoalWidgetPage, direction: Int) -> some View {
        Button(intent: HomePlanPageIntent(key: entry.planPageKey, day: entry.date, page: page.moving(direction))) {
            DashboardGoalArrow(direction: direction).foregroundStyle(accent)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locale.orthodox(direction < 0 ? "Προηγούμενος στόχος" : "Επόμενος στόχος"))
        .accessibilityValue("\(page.index + 1) από \(page.count)")
    }

    private func planNext(_ page: WidgetPlanPage) -> some View {
        Button(intent: HomePlanPageIntent(key: entry.planPageKey, day: entry.date,
                                          page: (page.index + 1) % page.count)) {
            HStack(spacing: 4) {
                if page.count <= 5 {
                    HStack(spacing: 3) {
                        ForEach(0..<page.count, id: \.self) { index in
                            Circle().fill(accent.opacity(index == page.index ? 1 : 0.23))
                                .frame(width: 4, height: 4)
                        }
                    }.padding(.leading, 5).invalidatableContent()
                }
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(accent)
            .padding(.horizontal, 6)
            .frame(minWidth: 30, minHeight: 27)
            .background(accent.opacity(0.08), in: Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Επόμενη σελίδα")
        .accessibilityValue("Σελίδα \(page.index + 1) από \(page.count)")
    }

    private func planRow(_ item: PhoneWidgetItem) -> some View {
        let done = item.progress == 1
        let multiple = (item.planTarget ?? 1) > 1
        let weekly = item.isWeekly == true
        return HStack(spacing: 6) {
            if item.canCheckIn == true, let date = card.date {
                Button(intent: PlanCheckInIntent(item: item, date: date)) {
                    planMark(item)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(locale.orthodox(done ? "Αναίρεση" : multiple ? "Καταγραφή" : "Ολοκλήρωση") + ", " + item.title)
                .accessibilityValue(item.detail)
            } else {
                planMark(item).accessibilityHidden(true)
            }
            Text(item.title).font(.system(size: 14, weight: .medium))
                .foregroundStyle(done ? softInk : ink)
                .lineLimit(1).minimumScaleFactor(0.82)
            Spacer(minLength: 0)
            if weekly {
                Image(systemName: "calendar").font(.caption).foregroundStyle(softInk)
                    .accessibilityLabel("Εβδομαδιαίο")
            }
            if multiple {
                Text(item.detail).font(.system(size: 12, weight: .medium)).monospacedDigit()
                    .lineLimit(1).foregroundStyle(softInk).invalidatableContent()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func planMark(_ item: PhoneWidgetItem) -> some View {
        let done = item.progress == 1
        let side: CGFloat = 22
        return ZStack {
            Circle().strokeBorder(ink.opacity(0.25), lineWidth: 1.6)
            if done {
                Circle().fill(HomeWidgetStyle.fill(scheme))
                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
            } else {
                Circle().trim(from: 0, to: CGFloat(item.progress ?? 0))
                    .stroke(accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if (item.planTarget ?? 1) > 1 && (item.planNextProgress ?? 0) < (item.planTarget ?? 1) {
                    Image(systemName: "plus").font(.system(size: 10, weight: .bold)).foregroundStyle(accent)
                }
            }
        }
        .frame(width: side, height: side)
        .invalidatableContent()
        .frame(width: 40).frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .padding(.leading, -8)
    }

    private var reading: some View {
        let text = Color(red: 0.96, green: 0.90, blue: 0.75)
        return VStack(alignment: small ? .center : .leading, spacing: small ? 5 : large ? 10 : 7) {
            HStack(spacing: 7) {
                LogosOrthodoxCross().stroke(HomeWidgetStyle.foil, style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                    .frame(width: 16, height: 20)
                Text(locale.orthodox(small ? "Συνέχεια" : "Συνέχεια ανάγνωσης"))
                    .font(.caption2.weight(.bold)).foregroundStyle(text.opacity(0.86))
                    .lineLimit(1).minimumScaleFactor(0.82)
            }
            if small { Spacer(minLength: 0) }
            Text(card.bookTitle ?? card.title)
                .font(.system(size: small ? 18 : 23, weight: .semibold, design: .serif))
                .lineLimit(2).minimumScaleFactor(0.84).multilineTextAlignment(small ? .center : .leading)
                .layoutPriority(1)
            if let chapter = card.chapterNumber {
                Text("Κεφάλαιο \(chapter)").font(.caption.weight(.medium)).foregroundStyle(text.opacity(0.86))
            }
            if small { Spacer(minLength: 0) } else {
                Rectangle().fill(HomeWidgetStyle.foil.opacity(0.35)).frame(height: 1)
                Text(large ? card.expandedText ?? card.detail : card.detail)
                    .font(.system(size: large ? 16 : 14, design: .serif))
                    .lineSpacing(large ? 3 : 0).lineLimit(large ? 10 : 2)
            }
        }
        .padding(.horizontal, small ? 0 : 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: small ? .center : .leading)
        .foregroundStyle(text)
    }

    private var verse: some View {
        VStack(alignment: .leading, spacing: small ? 6 : 9) {
            Label("Χωρίο ημέρας", systemImage: "quote.opening")
                .font(.caption2.weight(.semibold)).foregroundStyle(accent)
                .lineLimit(1).minimumScaleFactor(0.82)
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(accent.opacity(0.07), in: Capsule())
            Text(card.title).font(.system(size: small ? 16 : large ? 23 : 19, design: .serif))
                .lineSpacing(large ? 5 : 2).lineLimit(large ? 7 : small ? 4 : 3)
            Spacer(minLength: 0)
            Text(card.detail).font(.caption2.weight(.semibold)).foregroundStyle(accent)
                .lineLimit(2).minimumScaleFactor(0.85).layoutPriority(1)
        }
    }

    private func liturgy(tight: Bool) -> some View {
        let service = card.liturgies?.first
        let today = service.map { calendar.isDate($0.date, inSameDayAs: entry.date) } ?? false
        let dateLabel = service.map { liturgyDate($0.date) } ?? "Θεία Λειτουργία"
        return VStack(alignment: .leading, spacing: small ? 5 : 9) {
            HStack(spacing: 9) {
                if !small { DashboardLiturgyMark() }
                VStack(alignment: .leading, spacing: 4) {
                    Label(small ? (today ? "Σήμερα" : dateLabel) : service?.title ?? "Θεία Λειτουργία",
                          systemImage: small ? "cross" : "calendar")
                        .font(.caption.weight(.semibold)).foregroundStyle(accent)
                        .lineLimit(2).minimumScaleFactor(0.78)
                    if !small, service != nil {
                        Text(today ? "Σήμερα · \(dateLabel)" : dateLabel)
                            .font(.subheadline.weight(.semibold)).foregroundStyle(softInk)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.caption2.weight(.semibold)).foregroundStyle(accent)
            }
            if small { Spacer(minLength: 0) }
            title(card.title, size: large ? (tight ? 19 : 23) : 17, lines: 3).layoutPriority(1)
            if small {
                if service?.title != card.title {
                    Text(service?.title ?? card.detail).font(.caption2.weight(.medium))
                        .lineLimit(2).minimumScaleFactor(0.8).foregroundStyle(softInk)
                }
            } else {
                if large || service?.gospel == nil {
                    Text(card.detail).font(.subheadline).foregroundStyle(softInk).lineLimit(2)
                }
                if let gospel = service?.gospel, !gospel.isEmpty {
                    Text("Ευαγγέλιο · \(gospel)").font(.subheadline).lineLimit(2)
                }
                if large, let services = card.liturgies, services.count > 1 {
                    Spacer(minLength: 0)
                    Text("Επόμενες λειτουργίες").font(.subheadline.weight(.semibold)).foregroundStyle(accent)
                    ForEach(services.dropFirst().prefix(tight ? 2 : 3)) { next in
                        Link(destination: next.link) {
                            HStack(spacing: 9) {
                                Text(liturgyDate(next.date, short: true))
                                    .font(.caption2.weight(.semibold)).foregroundStyle(accent)
                                    .frame(width: 58, height: 26)
                                    .background(accent.opacity(0.075), in: Capsule())
                                Text(next.occasion).font(.subheadline.weight(.medium))
                                    .foregroundStyle(ink).multilineTextAlignment(.leading).lineLimit(2)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(softInk)
                            }.frame(minHeight: 32)
                        }
                    }
                }
            }
        }
    }

    private func liturgyDate(_ date: Date, short: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = short ? "d MMM" : small ? "EEE d MMM" : "EEEE d MMMM"
        return formatter.string(from: date).capitalized
    }

    private func thumbnail(side: CGFloat, fallback: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(accent.opacity(0.12))
            if let image = entry.artwork { Image(uiImage: image).resizable().scaledToFill() }
            else { Image(systemName: fallback).foregroundStyle(accent) }
        }.frame(width: side, height: side).clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var audio: some View {
        VStack(alignment: .leading, spacing: large ? 10 : 3) {
            if let state = card.audio {
                if large {
                    HStack {
                        Label("Athos Audio", systemImage: "waveform")
                        Spacer()
                        Link("Όλες οι ομιλίες", destination: entry.kind.deepLink)
                            .font(.caption.weight(.semibold)).padding(8)
                            .background(ink.opacity(0.06), in: Capsule())
                    }.font(.subheadline.weight(.semibold)).foregroundStyle(HomeWidgetStyle.accent(scheme))
                }
                if small {
                    HStack {
                        thumbnail(side: 44, fallback: "waveform")
                        Spacer()
                        audioPlay(state)
                    }
                    audioTitle(showDetail: true)
                        .frame(maxHeight: .infinity, alignment: .topLeading)
                } else {
                    HStack(spacing: large ? 14 : 10) {
                        thumbnail(side: large ? 90 : 48, fallback: "waveform")
                        if large {
                            audioTitle(showDetail: true)
                        } else {
                            ViewThatFits(in: .vertical) {
                                audioTitle(showDetail: true)
                                audioTitle(showDetail: false)
                            }
                        }
                    }
                    .frame(maxHeight: large ? nil : .infinity, alignment: .topLeading)
                }
                if large { Spacer(minLength: 0) }
                audioTimeline(state)
                if !small { audioControls(state) }
                if large {
                    Divider()
                    if let next = state.nextTitle {
                        Button(intent: AthosAudioWidgetIntent(.next, id: state.id)) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Επόμενη ομιλία").font(.caption).foregroundStyle(.secondary)
                                    Text(next).font(.subheadline.weight(.semibold)).lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "forward.end.fill")
                            }.frame(minHeight: 40).contentShape(Rectangle())
                        }
                    } else {
                        Label(card.secondaryDetail ?? card.detail, systemImage: "square.stack")
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary).lineLimit(2)
                            .frame(minHeight: 40)
                    }
                }
            } else {
                Label("Athos Audio", systemImage: "waveform").font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                Text(card.title).font(.headline).lineLimit(2)
                Label("Όλες οι ομιλίες", systemImage: "arrow.up.right")
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
        }.buttonStyle(.plain)
    }

    private func audioTitle(showDetail: Bool) -> some View {
        VStack(alignment: .leading, spacing: large ? 5 : 2) {
            if !small {
                Text(card.eyebrow).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(HomeWidgetStyle.accent(scheme)).lineLimit(1)
            }
            Text(card.title).font(.system(size: small ? 13 : large ? 19 : 14, weight: .semibold))
                .lineLimit(large ? 3 : 2).minimumScaleFactor(0.84)
            if showDetail {
                Text(small ? card.eyebrow : card.detail)
                    .font(.system(size: large ? 13 : 11)).lineLimit(large ? 2 : 1)
                    .minimumScaleFactor(0.82).foregroundStyle(.secondary)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func audioPlay(_ state: WidgetAudioState) -> some View {
        let playing = state.playingSince != nil
        let replay = !playing && state.reachedEnd == true
        let diameter: CGFloat = large ? 52 : 38
        return Button(intent: AthosAudioWidgetIntent(playing ? .pause : .play, id: state.id)) {
            Image(systemName: playing ? "pause.fill" : replay ? "arrow.counterclockwise" : "play.fill")
                .font(.system(size: large ? 22 : 16, weight: .semibold))
                .foregroundStyle(.white).frame(width: diameter, height: diameter)
                .background(HomeWidgetStyle.fill(scheme), in: Circle())
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }.accessibilityLabel(locale.orthodox(playing ? "Παύση" : replay ? "Αναπαραγωγή από την αρχή" : "Αναπαραγωγή"))
    }

    private func audioControls(_ state: WidgetAudioState) -> some View {
        HStack(spacing: 4) {
            if large {
                Button(intent: AthosAudioWidgetIntent(.speed, id: state.id)) {
                    Text(String(format: "%g×", state.rate)).font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }.disabled(!state.isCurrent).accessibilityLabel("Ταχύτητα αναπαραγωγής")
            }
            Button(intent: AthosAudioWidgetIntent(.back, id: state.id)) {
                Image(systemName: "gobackward.15").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }.disabled(!state.isCurrent || (state.elapsed <= 0 && state.playingSince == nil))
                .accessibilityLabel("Πίσω 15 δευτερόλεπτα")
            audioPlay(state)
            Button(intent: AthosAudioWidgetIntent(.forward, id: state.id)) {
                Image(systemName: "goforward.30").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }.disabled(!state.isCurrent || (state.duration > 0 && state.elapsed >= state.duration))
                .accessibilityLabel("Μπροστά 30 δευτερόλεπτα")
            if large {
                Button(intent: AthosAudioWidgetIntent(.sleep, id: state.id)) {
                    Image(systemName: state.sleepEnabled ? "moon.zzz.fill" : "moon.zzz").font(.title3)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }.disabled(!state.isCurrent)
                    .accessibilityLabel(locale.orthodox(state.sleepEnabled ? "Ακύρωση χρονοδιακόπτη" : "Παύση στο τέλος της ομιλίας"))
            }
        }.font(.system(size: large ? 24 : 20, weight: .medium))
            .frame(maxWidth: large ? .infinity : 210).frame(maxWidth: .infinity)
    }

    private func audioTimeline(_ state: WidgetAudioState) -> some View {
        VStack(spacing: 3) {
            Group {
                if let interval = state.interval {
                    ProgressView(timerInterval: interval, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                } else {
                    ProgressView(value: card.progress ?? 0)
                }
            }
            .progressViewStyle(.linear).tint(HomeWidgetStyle.accent(scheme)).labelsHidden()
            .frame(height: large ? 6 : 4).accessibilityHidden(true)
            HStack(spacing: 0) {
                if let interval = state.interval {
                    if state.rate == 1 {
                        Text(timerInterval: interval, countsDown: false)
                    } else {
                        // At other speeds the timer shows actual listening time left.
                        Text(String(format: "%g×", state.rate))
                        Spacer(minLength: 2)
                    }
                    Text("−")
                    Text(timerInterval: interval, countsDown: true)
                        .frame(width: interval.upperBound.timeIntervalSince(interval.lowerBound) >= 3600 ? 54 : 36)
                } else if let start = state.playingSince {
                    Text(start.addingTimeInterval(-state.elapsed / state.rate), style: .timer)
                } else {
                    Text(audioTime(state.elapsed))
                    Spacer(minLength: 2)
                    if state.duration > 0 {
                        Text("−\(audioTime(state.duration.rounded(.down) - state.elapsed.rounded(.down)))")
                    }
                }
            }.font(.system(size: large ? 12 : 10, weight: .medium, design: .rounded))
                .monospacedDigit().lineLimit(1).foregroundStyle(.secondary)
        }
    }

    private func audioTime(_ seconds: Double) -> String {
        let t = max(0, Int(seconds))
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
                         : String(format: "%d:%02d", t / 60, t % 60)
    }

    private func saints(tight: Bool) -> some View {
        let item = card.items.isEmpty ? nil : card.items[entry.commemorationIndex]
        return VStack(alignment: .leading, spacing: small ? 3 : 9) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 4) {
                        Image(systemName: "seal.fill")
                        Text(small ? "Άγιοι" : "Άγιοι της ημέρας")
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        if !small, let value = card.value {
                            Text(value).font(.system(size: 18, weight: .bold, design: .rounded))
                        }
                    }.font(.caption.weight(.semibold)).foregroundStyle(accent)
                    if !small {
                        title(item?.title ?? card.title, size: large ? 21 : 17, lines: 3)
                        if let rank = item?.detail, !rank.isEmpty { detail(rank) }
                    }
                }
                feastIcon(tight: tight)
            }
            if small {
                Text(item?.title ?? card.title)
                    .font(.system(size: tight ? 14 : 16, weight: .semibold, design: .serif))
                    .lineLimit(4).minimumScaleFactor(0.68)
                    .frame(maxHeight: .infinity, alignment: .leading).invalidatableContent()
            } else if large, let excerpt = item?.excerpt {
                Divider()
                Text(excerpt).font(.system(size: 16, design: .serif)).lineSpacing(3)
                    .lineLimit(6).foregroundStyle(softInk)
            }
            if !small { Spacer(minLength: 0) }
            if card.items.count > 1, let day = card.date {
                feastPager(day: day, count: card.items.count)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var saintSaying: some View {
        let count = card.sayings?.count ?? 0
        return VStack(alignment: .leading, spacing: 4) {
            DashboardSayingContent(image: entry.artwork, quote: card.title, saint: card.detail,
                                   category: card.secondaryDetail, small: small, large: large)
                .invalidatableContent()
            if count > 1 {
                HStack {
                    Text("\(entry.sayingIndex + 1) / \(count)").font(.caption2.monospacedDigit())
                        .foregroundStyle(large ? Color.white : softInk).invalidatableContent()
                    Spacer()
                    Button(intent: HomeNextSayingIntent()) {
                        Image(systemName: "arrow.right").font(.caption.weight(.semibold))
                            .foregroundStyle(large ? Color.black : Color.white)
                            .frame(width: large ? 30 : 32, height: large ? 30 : 24)
                            .background(large ? Color.white : HomeWidgetStyle.fill(scheme), in: Capsule())
                    }.buttonStyle(.plain).accessibilityLabel("Επόμενος λόγος")
                }.layoutPriority(1)
            }
        }
    }

    private var nearby: some View {
        VStack {
            Spacer()
            HStack {
                Image(systemName: "map")
                VStack(alignment: .leading) {
                    Text("Κοντά σου").font(.system(size: small ? 18 : 23, weight: .semibold, design: .serif))
                    if !small { Text("Χάρτης ναών").font(.caption) }
                }
                Spacer(); Image(systemName: "arrow.up.right").font(.caption)
            }
        }.foregroundStyle(entry.mapImage == nil ? ink : .white)
    }

    private func feast(tight: Bool) -> some View {
        let current = locale.orthodox(entry.commemoration?.title ?? card.title)
        let count = card.commemorations?.count ?? 0
        return VStack(alignment: .leading, spacing: small ? 2 : tight ? 3 : 8) {
            if small {
                HStack(spacing: 4) {
                    feastDate(tight: tight)
                    Spacer(minLength: 0)
                    feastIcon(tight: tight)
                }
                Text(current)
                    .font(.system(size: tight ? 14 : 16, weight: .semibold, design: .serif))
                    .lineLimit(4).minimumScaleFactor(0.68)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .invalidatableContent()
                if count > 1, let day = card.date {
                    feastPager(day: day, count: count)
                } else if count == 0 {
                    Text(card.detail).font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accent).lineLimit(1)
                }
            } else {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: large ? 7 : 4) {
                        HStack(spacing: 4) {
                            feastDate(tight: tight)
                            Spacer(minLength: 0)
                            if count > 1, let day = card.date {
                                feastPager(day: day, count: count)
                            }
                        }
                        Text(current)
                            .font(.system(size: large ? (tight ? 19 : 22) : (tight ? 16 : 18),
                                          weight: .semibold, design: .serif))
                            .lineLimit(large ? 4 : 3).minimumScaleFactor(0.70)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .invalidatableContent()
                        if large, count == 0, let other = card.secondaryDetail, !other.isEmpty {
                            detail(other, lines: 3)
                        }
                    }
                    feastIcon(tight: tight)
                }
                if !card.items.isEmpty {
                    Spacer(minLength: 0)
                    if large {
                        Text("Τις επόμενες ημέρες")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(accent)
                    }
                    ForEach(card.items.prefix(large ? 3 : 1)) { item in
                        let url = item.date.map { entry.kind.deepLink.appendingPathComponent(String(Int($0.timeIntervalSince1970))) }
                        Link(destination: url ?? entry.kind.deepLink) {
                            feastRow(item, tight: tight)
                        }
                    }
                }
            }
        }
    }

    private func feastRow(_ item: PhoneWidgetItem, tight: Bool) -> some View {
        HStack(spacing: 9) {
            if !item.detail.isEmpty {
                Text(upcomingDateLabel(item)).font(.system(size: 11, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(accent)
                    .frame(width: 58, height: 26)
                    .background(accent.opacity(0.075), in: Capsule())
            }
            Text(locale.orthodox(item.title)).font(.system(size: large ? 14 : 12, weight: .medium))
                .foregroundStyle(ink).multilineTextAlignment(.leading).lineLimit(2).minimumScaleFactor(0.86)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption2.bold()).foregroundStyle(softInk)
        }
        .frame(maxWidth: .infinity, maxHeight: large ? (tight ? 37 : 44) : 30, alignment: .leading)
    }

    private func feastPager(day: Date, count: Int) -> some View {
        HStack(spacing: 1) {
            feastArrow(-1, day: day, count: count)
            Text("\(entry.commemorationIndex + 1) / \(count)")
                .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(minWidth: 28, maxWidth: small ? .infinity : nil)
                .contentTransition(.numericText()).invalidatableContent()
                .accessibilityLabel("Μνήμη \(entry.commemorationIndex + 1) από \(count)")
            feastArrow(1, day: day, count: count)
        }
        .foregroundStyle(accent)
        .layoutPriority(1)
    }

    private func feastArrow(_ delta: Int, day: Date, count: Int) -> some View {
        Button(intent: HomeMoveCommemorationIntent(date: day, delta: delta, count: count, saintsOnly: entry.kind == .saints)) {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .frame(width: 25, height: 25)
                .background(accent.opacity(0.08), in: Circle())
                .frame(width: 32, height: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locale.orthodox(delta < 0 ? "Προηγούμενη μνήμη" : "Επόμενη μνήμη"))
    }

    private func upcomingDateLabel(_ item: PhoneWidgetItem) -> String {
        guard locale.isOrthodoxEnglish, item.detail != "Αύριο", let date = item.date else {
            return locale.orthodox(item.detail)
        }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = TimeZone(identifier: "Europe/Nicosia")
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }

    private func feastDate(tight: Bool) -> some View {
        // The exported day follows the church calendar even outside Cyprus.
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = TimeZone(identifier: "Europe/Nicosia")
        func label(_ format: String) -> String {
            formatter.dateFormat = format
            return formatter.string(from: selectedDate).capitalized
        }
        func dayAndMonth(abbreviated: Bool) -> some View {
            VStack(alignment: .leading, spacing: 1) {
                Text(label(abbreviated ? "EEE" : "EEEE"))
                    .font(.system(size: small ? 11 : 13, weight: .semibold))
                Text(label(abbreviated ? "MMM" : "MMMM"))
                    .font(.system(size: small ? 11 : 13))
                    .foregroundStyle(ink.opacity(0.72))
            }
        }
        return HStack(spacing: small ? 4 : 6) {
            Text(card.value ?? label("d"))
                .font(.system(size: tight ? 29 : small ? 32 : 38, weight: .bold, design: .serif))
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(accent)
            ViewThatFits(in: .horizontal) {
                if !small { dayAndMonth(abbreviated: false).fixedSize(horizontal: true, vertical: false) }
                dayAndMonth(abbreviated: true)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Εορτολόγιο, \(label("EEEE d MMMM"))")
    }

    private func feastIcon(tight: Bool) -> some View {
        let gold = HomeWidgetStyle.feastGold
        let width: CGFloat = small ? (tight ? 25 : 32) : large ? (tight ? 60 : 78) : (tight ? 44 : 54)
        let arch = UnevenRoundedRectangle(topLeadingRadius: width / 2, bottomLeadingRadius: 5,
                                          bottomTrailingRadius: 5, topTrailingRadius: width / 2,
                                          style: .circular)
        return arch.fill(gold.opacity(0.24))
            .frame(width: width, height: width * 1.30)
            .overlay {
                if let image = entry.artwork {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    LogosOrthodoxCross()
                        .stroke(accent, style: StrokeStyle(lineWidth: small ? 2 : 3, lineCap: .round))
                        .frame(width: width * 0.48, height: width * 0.64)
                }
            }
            .clipShape(arch)
            .overlay(arch.strokeBorder(gold, lineWidth: 1))
            .padding(3)
            .overlay(arch.strokeBorder(gold.opacity(0.55), lineWidth: 0.8))
            .invalidatableContent()
            .accessibilityHidden(true)
    }
}
