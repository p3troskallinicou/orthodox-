import SwiftUI
import UIKit

struct FastingCalendarView: View {
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var monthAnchor: Date
    @State private var selected: Date
    private let levels: [FastingLevel] = [.xerophagy, .oilWine, .fish, .noMeat, .free]

    // Keep the grid, date picker and “Today” in the device's time zone.
    // Only the rule lookup converts the selected local day to UTC.
    private let calendar = Calendar(identifier: .gregorian)

    init(date: Date = Date()) {
        _monthAnchor = State(initialValue: CalendarMonthLayout.start(of: date, calendar: calendar))
        _selected = State(initialValue: calendar.startOfDay(for: date))
    }

    var body: some View {
        let selectedLevel = FastingCalendar.shared.level(onLocalDate: selected, calendar: calendar)
        ScrollView {
            VStack(spacing: 24) {
                LiturgicalMonthCalendar(month: $monthAnchor, selected: $selected, calendar: calendar) { date in
                    let level = FastingCalendar.shared.level(onLocalDate: date, calendar: calendar)
                    return [CalendarDayIndicator(color: level.widgetTint, label: level.cardTitle)]
                }
                CalendarDayAgenda(date: selected, calendar: calendar) {
                    CalendarAgendaRow(tint: selectedLevel.widgetTint) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(locale.orthodox(selectedLevel.cardTitle))
                                    .font(.system(.title3, design: .serif, weight: .semibold))
                                    .foregroundStyle(Paper.ink)
                                Text(locale.orthodox(selectedLevel.cardGuidance))
                                    .font(.subheadline)
                                    .foregroundStyle(Paper.inkSoft)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .contentTransition(.opacity)
                            DashboardFastingFood(symbol: selectedLevel.cardIcon, tint: selectedLevel.widgetTint, width: 52)
                                .id(selectedLevel)
                                .transition(.opacity)
                        }
                    }
                }
                DisclosureGroup("Χρώματα νηστείας") {
                    VStack(spacing: 12) {
                        ForEach(levels, id: \.self) { level in
                            HStack(spacing: 10) {
                                Capsule().fill(level.widgetTint).frame(width: 14, height: 3)
                                Text(locale.orthodox(level.shortName)).font(.subheadline).foregroundStyle(Paper.inkSoft)
                                Spacer()
                            }
                        }
                    }.padding(.top, 14)
                }
                .font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 32)
            .frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
        .background {
            LinearGradient(stops: [
                .init(color: selectedLevel.widgetTint.opacity(scheme == .dark ? 0.34 : 0.30), location: 0),
                .init(color: selectedLevel.widgetTint.opacity(0.13), location: 0.40),
                .init(color: .clear, location: 0.85)
            ], startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: selected)
        .modifier(CalendarScreenStyle(title: "Νηστειοδρόμιο"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CalendarTodayButton(month: $monthAnchor, selected: $selected, calendar: calendar)
            }
        }
    }
}

// The same month grid and agenda system serves both calendar data sources.
enum CalendarMonthLayout {
    static func start(of date: Date, calendar: Calendar = Paschalion.cal) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }

    static func cells(for date: Date, calendar: Calendar = Paschalion.cal) -> [Date?] {
        let first = start(of: date, calendar: calendar)
        guard let days = calendar.range(of: .day, in: .month, for: first) else { return [] }
        let leading = (calendar.component(.weekday, from: first) + 5) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        cells += days.map { calendar.date(byAdding: .day, value: $0 - 1, to: first) }
        while cells.count % 7 != 0 { cells.append(nil) }
        return cells
    }

    static func selection(in month: Date, preserving date: Date, calendar: Calendar = Paschalion.cal) -> Date {
        let first = start(of: month, calendar: calendar)
        let last = calendar.range(of: .day, in: .month, for: first)?.count ?? 1
        let day = min(calendar.component(.day, from: date), last)
        return calendar.date(byAdding: .day, value: day - 1, to: first) ?? first
    }

    static func label(_ date: Date, format: String, calendar: Calendar = Paschalion.cal, locale: Locale = Locale(identifier: "el_GR")) -> String {
        formatter(format: format, calendar: calendar, locale: locale).string(from: date)
    }

    static func formatter(format: String, calendar: Calendar, locale: Locale = Locale(identifier: "el_GR")) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateFormat = format
        return formatter
    }
}

struct CalendarDayIndicator {
    let color: Color
    let label: String
    var progress: Double? = nil
}

/// A missing indicator means the goal wasn't scheduled. Zero still draws the track.
struct CalendarProgressLine: View {
    let progress: Double
    let color: Color
    var selected = false

    var body: some View {
        let fraction = CGFloat(min(1, max(0, progress)))
        Capsule()
            .fill(selected ? Color.white.opacity(0.38) : Color.gray.opacity(0.48))
            .overlay(alignment: .leading) {
                if fraction > 0 {
                    Rectangle()
                        .fill(selected ? Color(red: 0.65, green: 0.97, blue: 0.77) : color)
                        .frame(width: fraction >= 1 ? 24 : min(22, max(2, 24 * fraction)))
                }
            }
            .frame(width: 24, height: 4)
            .clipShape(Capsule())
            .accessibilityHidden(true)
    }
}

enum PlannerPaper {
    static let background = Paper.bg
    private static let clay = Color(red: 0.52, green: 0.157, blue: 0.138)
    static let accent = Color.adaptive(clay, Color(red: 0.60, green: 0.218, blue: 0.191))
    static let accentText = Color.adaptive(clay, Color(red: 0.98, green: 0.70, blue: 0.60))
}

extension View {
    func plannerSelectionGlass() -> some View {
        padding(.leading, 17).padding(.trailing, 12).padding(.vertical, 12)
            .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 23, style: .continuous), interactive: false)
    }
}

private struct PlannerMonthHeading: View {
    @Environment(\.locale) private var locale
    let month: Date
    let calendar: Calendar
    var browse: (() -> Void)?
    var step: ((Int) -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            if let browse {
                Button(action: browse) {
                    HStack(spacing: 6) {
                        title
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(PlannerPaper.accentText)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Επιλογή μήνα και έτους")
                .accessibilityIdentifier("calendar.browseMonths")
            } else {
                title.accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            if let step {
                arrow("chevron.left", label: "Προηγούμενος μήνας") { step(-1) }
                arrow("chevron.right", label: "Επόμενος μήνας") { step(1) }
            }
        }
        .frame(height: 44)
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(CalendarMonthLayout.label(month, format: "LLLL", calendar: calendar, locale: locale).capitalized)
                .font(.system(size: 32, weight: .medium, design: .serif))
                .foregroundStyle(Paper.ink)
                .minimumScaleFactor(0.52)
            Text(CalendarMonthLayout.label(month, format: "yyyy", calendar: calendar, locale: locale))
                .font(.system(size: 18, design: .serif))
                .foregroundStyle(Paper.inkSoft)
                .fixedSize()
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func arrow(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Paper.ink)
                .frame(width: 36, height: 36)
                .glassCircleFallback(shape: Circle())
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locale.orthodox(label))
    }
}

struct LiturgicalMonthCalendar: View {
    @Binding var month: Date
    @Binding var selected: Date
    var calendar = Paschalion.cal
    let indicators: (Date) -> [CalendarDayIndicator]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var browsing = false

    var body: some View {
        VStack(spacing: 12) {
            PlannerMonthHeading(month: month, calendar: calendar,
                                browse: { browsing = true }, step: changeMonth)
            CalendarMonthGrid(month: month, selected: $selected, calendar: calendar,
                              rowHeight: 51, plannerStyle: true, indicators: indicators)
        }
        .sheet(isPresented: $browsing) {
            CalendarMonthSheet(month: month, calendar: calendar, onSelect: showMonth)
        }
    }

    private func changeMonth(_ delta: Int) {
        let first = CalendarMonthLayout.start(of: month, calendar: calendar)
        guard let next = calendar.date(byAdding: .month, value: delta, to: first) else { return }
        showMonth(next)
    }

    private func showMonth(_ date: Date) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            month = CalendarMonthLayout.start(of: date, calendar: calendar)
            selected = CalendarMonthLayout.selection(in: date, preserving: selected, calendar: calendar)
        }
    }
}

private struct CalendarMonthSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Date
    let calendar: Calendar
    let onSelect: (Date) -> Void

    init(month: Date, calendar: Calendar, onSelect: @escaping (Date) -> Void) {
        _draft = State(initialValue: month)
        self.calendar = calendar
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            CalendarMonthWheels(date: $draft, calendar: calendar)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Paper.bg.ignoresSafeArea())
                .navigationTitle("Μήνας και έτος")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .accessibilityLabel("Ακύρωση")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Επιλογή") {
                            onSelect(draft)
                            dismiss()
                        }
                        .accessibilityIdentifier("calendar.confirm")
                    }
                }
        }
        .tint(PlannerPaper.accentText)
        .presentationDetents([.height(300)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }
}

/// The native two-wheel picker uses the app language and the screen's civil time zone.
private struct CalendarMonthWheels: UIViewRepresentable {
    @Binding var date: Date
    let calendar: Calendar

    func makeUIView(context: Context) -> UIDatePicker {
        let picker = UIDatePicker()
        picker.preferredDatePickerStyle = .wheels
        picker.datePickerMode = .yearAndMonth
        var localizedCalendar = calendar
        localizedCalendar.locale = context.environment.locale
        picker.calendar = localizedCalendar
        picker.locale = context.environment.locale
        picker.timeZone = calendar.timeZone
        picker.date = date
        picker.accessibilityIdentifier = "calendar.monthAndYear"
        picker.addAction(UIAction { [weak picker] _ in
            if let picker { date = picker.date }
        }, for: .valueChanged)
        return picker
    }

    func updateUIView(_ picker: UIDatePicker, context: Context) {
        if picker.locale != context.environment.locale { picker.locale = context.environment.locale }
        if !calendar.isDate(picker.date, equalTo: date, toGranularity: .month) {
            picker.setDate(date, animated: false)
        }
    }
}

private struct CalendarMonthGrid: View {
    @Environment(\.locale) private var locale
    let month: Date
    @Binding var selected: Date
    let calendar: Calendar
    let rowHeight: CGFloat?
    var plannerStyle = false
    let indicators: (Date) -> [CalendarDayIndicator]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var weekdays: [String] { locale.isOrthodoxEnglish ? ["M", "T", "W", "T", "F", "S", "S"] : ["Δ", "Τ", "Τ", "Π", "Π", "Σ", "Κ"] }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(weekdays.indices, id: \.self) { index in
                    Text(weekdays[index])
                        .font(plannerStyle ? .system(size: 12, weight: .medium) : .caption2.weight(.semibold))
                        .foregroundStyle(index > 4 && !plannerStyle ? Paper.inkMute : Paper.inkSoft)
                        .frame(maxWidth: .infinity).accessibilityHidden(true)
                }
            }
            let cells = CalendarMonthLayout.cells(for: month, calendar: calendar)
            let labels = CalendarMonthLayout.formatter(format: "EEEE, d MMMM yyyy", calendar: calendar, locale: locale)
            let weeks = cells.count / 7
            // Keep all scrolling months the same height. This gives the lazy
            // stack an exact offset even when February is only four rows.
            let height = rowHeight ?? (270 / CGFloat(max(1, weeks)) - (plannerStyle ? 0 : 0.5))
            VStack(spacing: 0) {
                ForEach(0..<weeks, id: \.self) { week in
                    if !plannerStyle {
                        Rectangle().fill(Paper.hairline).frame(height: 0.5)
                    }
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { weekday in
                            if let day = cells[week * 7 + weekday] {
                                dayButton(day, weekend: weekday > 4, height: height, label: labels.string(from: day))
                            } else {
                                Color.clear.frame(maxWidth: .infinity).frame(height: height)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
            }
            .frame(height: rowHeight == nil ? 270 : nil)
        }
    }

    private func dayButton(_ date: Date, weekend: Bool, height: CGFloat, label: String) -> some View {
        let chosen = calendar.isDate(date, inSameDayAs: selected)
        let today = calendar.isDate(date, inSameDayAs: Date())
        let marks = indicators(date)
        let number = calendar.component(.day, from: date)
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) { selected = date }
        } label: {
            Group {
                if plannerStyle {
                    plannerDay(number, chosen: chosen, today: today, height: height, marks: marks)
                } else {
                    VStack(spacing: 3) {
                        Text("\(number)")
                            .font(.system(size: 19, weight: chosen || today ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(chosen ? Gild.onGold : today ? Gild.accentForeground : weekend ? Paper.inkMute : Paper.ink)
                            .frame(width: 34, height: 34)
                            .background(chosen ? Paper.gold : .clear, in: Circle())
                        HStack(spacing: 3) {
                            ForEach(Array(marks.prefix(3).enumerated()), id: \.offset) { _, mark in
                                Circle().fill(mark.color).frame(width: 5, height: 5)
                            }
                        }.frame(height: 5)
                    }
                }
            }
            .frame(maxWidth: .infinity).frame(height: height).contentShape(Rectangle())
        }
        .buttonStyle(CalendarDayTapStyle())
        .accessibilityLabel(locale.orthodox(label))
        .accessibilityValue(([today ? locale.orthodox("Σήμερα") : ""] + marks.map { locale.orthodox($0.label) }).filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func plannerDay(_ number: Int, chosen: Bool, today: Bool, height: CGFloat,
                            marks: [CalendarDayIndicator]) -> some View {
        let tile = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return VStack(spacing: 4) {
            Text("\(number)")
                .font(.system(size: 21, weight: chosen || today ? .semibold : .regular, design: .serif))
                .foregroundStyle(chosen ? Gild.onGold : today ? PlannerPaper.accentText : Paper.ink)
            HStack(spacing: 3) {
                ForEach(Array(marks.prefix(3).enumerated()), id: \.offset) { _, mark in
                    if let progress = mark.progress {
                        CalendarProgressLine(progress: progress, color: mark.color, selected: chosen)
                    } else {
                        Capsule().fill(chosen ? Gild.onGold : mark.color)
                            .frame(width: marks.count == 1 ? 14 : 8, height: 3)
                    }
                }
            }
            .frame(height: marks.first?.progress == nil ? 3 : 4)
        }
        .frame(maxWidth: 46)
        .frame(height: min(height - 3, 46))
        .background(chosen ? PlannerPaper.accent : .clear, in: tile)
        .overlay {
            if today && !chosen {
                tile.strokeBorder(PlannerPaper.accentText.opacity(0.55), lineWidth: 1)
            }
        }
        .padding(.horizontal, 2)
    }
}

// A slow drag can leave the same cell under the finger as the grid moves.
// Require a tap instead of accepting a release inside that moving cell.
private struct CalendarDayTapStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onTapGesture { configuration.trigger() }
            .accessibilityAction { configuration.trigger() }
    }
}

/// Keep selection local until the user confirms, especially for readers
/// that reload the whole service when the date changes.
struct ScrollingCalendarSheet: View {
    @Environment(\.locale) private var locale
    let title: String
    let calendar: Calendar
    let plannerStyle: Bool
    let indicators: (Date) -> [CalendarDayIndicator]
    let detail: (Date) -> String?
    let onSelect: (Date) -> Void
    private let compact: PresentationDetent
    @State private var detent: PresentationDetent
    private let origin: Date
    @State private var selected: Date
    @State private var position = ScrollPosition(id: 0, anchor: .top)
    @State private var offsets = -12...12
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(title: String, date: Date, calendar: Calendar = .current,
         plannerStyle: Bool = false,
         indicators: @escaping (Date) -> [CalendarDayIndicator] = { _ in [] },
         detail: @escaping (Date) -> String? = { _ in nil },
         onSelect: @escaping (Date) -> Void) {
        self.title = title
        self.calendar = calendar
        self.plannerStyle = plannerStyle
        // Leave the last row of dates above the two-line planner preview.
        compact = .height(plannerStyle ? 636 : 580)
        _detent = State(initialValue: compact)
        self.indicators = indicators
        self.detail = detail
        self.onSelect = onSelect
        origin = CalendarMonthLayout.start(of: date, calendar: calendar)
        _selected = State(initialValue: calendar.startOfDay(for: date))
    }

    private func monthView(_ month: Date) -> some View {
        VStack(alignment: .leading, spacing: plannerStyle ? 10 : 14) {
            if plannerStyle {
                PlannerMonthHeading(month: month, calendar: calendar,
                                    step: detent == .large ? nil : changeMonth)
            } else {
                Text(CalendarMonthLayout.label(month, format: "LLLL yyyy", calendar: calendar, locale: locale).capitalized)
                    .font(.system(.title2, design: .serif).bold())
                    .foregroundStyle(Paper.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            CalendarMonthGrid(month: month, selected: $selected, calendar: calendar,
                              rowHeight: nil, plannerStyle: plannerStyle, indicators: indicators)
        }
        .padding(.top, plannerStyle ? 6 : 10)
        .padding(.horizontal, 20)
    }

    private var months: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(offsets, id: \.self) { offset in
                    let month = calendar.date(byAdding: .month, value: offset, to: origin) ?? origin
                    monthView(month)
                        .padding(.bottom, 24)
                        .onAppear { extendMonths(near: offset) }
                }
            }
            .scrollTargetLayout()
        }
        .scrollPosition($position, anchor: .top)
        .scrollDisabled(detent != .large)
        .scrollIndicators(.hidden)
        .modifier(CalendarViewport())
        .onAppear { revealSelection() }
    }

    @ViewBuilder private var calendarContent: some View {
        if plannerStyle && detent != .large {
            // A single month has one set of arrows. Offscreen dates should
            // neither peek through nor be reachable by VoiceOver here.
            monthView(selected)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            months.ignoresSafeArea(.container, edges: plannerStyle ? .bottom : [])
        }
    }

    private func extendMonths(near offset: Int) {
        if offset <= offsets.lowerBound + 3 {
            offsets = (offset - 12)...offsets.upperBound
        } else if offset >= offsets.upperBound - 3 {
            offsets = offsets.lowerBound...(offset + 12)
        }
    }

    private func revealSelection() {
        let first = CalendarMonthLayout.start(of: selected, calendar: calendar)
        let offset = calendar.dateComponents([.month], from: origin, to: first).month ?? 0
        extendMonths(near: offset)
        position.scrollTo(id: offset, anchor: .top)
    }

    private func changeMonth(_ delta: Int) {
        let first = CalendarMonthLayout.start(of: selected, calendar: calendar)
        guard let next = calendar.date(byAdding: .month, value: delta, to: first) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
            selected = CalendarMonthLayout.selection(in: next, preserving: selected, calendar: calendar)
            revealSelection()
        }
    }

    var body: some View {
        NavigationStack {
            calendarContent
            // Keep the glass card in the same position in both sheet sizes.
            .overlay(alignment: .bottom) {
                if plannerStyle {
                    footer
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background {
                            if detent == .large {
                                LinearGradient(colors: [.clear, Paper.bg.opacity(0.20), Paper.bg.opacity(0.68)],
                                               startPoint: .top, endPoint: .bottom)
                                    .ignoresSafeArea(edges: .bottom)
                                    .allowsHitTesting(false)
                            }
                        }
                }
            }
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(locale.orthodox(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Ακύρωση")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Σήμερα") {
                        selected = calendar.startOfDay(for: Date())
                        revealSelection()
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !plannerStyle {
                    footer
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background(Paper.bg)
                }
            }
        }
        .tint(plannerStyle ? PlannerPaper.accentText : Gild.accentForeground)
        .presentationDetents([compact, .large], selection: $detent)
        .onChange(of: detent) { _, height in
            if height == compact { revealSelection() }
        }
        .presentationContentInteraction(.resizes)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            if detent != .large {
                Button { detent = .large } label: {
                    Label("Περισσότεροι μήνες", systemImage: "chevron.up")
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }
            }
            if plannerStyle {
                plannerSelection
            } else {
                if let subtitle = detail(selected) {
                    Text(subtitle).font(.subheadline).foregroundStyle(Paper.inkSoft)
                        .multilineTextAlignment(.center).lineLimit(2)
                }
                Button(action: confirm) {
                    Text(locale.orthodox("Επιλογή") + " · " + CalendarMonthLayout.label(selected, format: "d MMM yyyy", calendar: calendar, locale: locale))
                        .font(.headline).foregroundStyle(Gild.onGold)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Paper.gold, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("calendar.confirm")
            }
        }
    }

    private var plannerSelection: some View {
        let date = CalendarMonthLayout.label(selected, format: "d MMMM yyyy", calendar: calendar, locale: locale)
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                CalendarSelectionHeading(date: selected, calendar: calendar)
                if let subtitle = detail(selected) {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Paper.inkSoft)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(action: confirm) {
                Text("Επιλογή")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Gild.onGold)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(PlannerPaper.accent, in: Capsule())
            }
            .fixedSize(horizontal: true, vertical: false)
            .buttonStyle(.plain)
            .accessibilityLabel(locale.orthodox("Επιλογή") + " · " + date)
            .accessibilityIdentifier("calendar.confirm")
        }
        .plannerSelectionGlass()
    }

    private func confirm() {
        onSelect(selected)
        dismiss()
    }
}

// Preload the next month and only resize the clipping bounds during a drag.
// Keeping geometry outside the list avoids rebuilding its cells at each frame.
private struct CalendarViewport: ViewModifier {
    func body(content: Content) -> some View {
        GeometryReader { bounds in
            content
                .frame(height: max(760, bounds.size.height))
                .frame(height: bounds.size.height, alignment: .top)
                .clipped()
        }
    }
}

struct CalendarTodayButton: View {
    @Binding var month: Date
    @Binding var selected: Date
    var calendar = Paschalion.cal
    var body: some View {
        Button("Σήμερα") {
            selected = calendar.startOfDay(for: Date())
            month = CalendarMonthLayout.start(of: selected, calendar: calendar)
        }
        .font(.system(size: 15, weight: .semibold)).tint(Gild.accentForeground)
    }
}

struct CalendarSelectionHeading: View {
    @Environment(\.locale) private var locale
    let date: Date
    let calendar: Calendar

    var body: some View {
        let weekday = CalendarMonthLayout.label(date, format: "EEEE", calendar: calendar, locale: locale)
        let caption = calendar.isDateInToday(date) ? locale.orthodox("Σήμερα") + " · " + weekday : weekday
        VStack(alignment: .leading, spacing: 3) {
            Text(caption.uppercased(with: locale))
                .font(.system(size: 11, weight: .semibold)).tracking(1)
                .foregroundStyle(PlannerPaper.accentText)
                .lineLimit(1).minimumScaleFactor(0.78)
            Text(CalendarMonthLayout.label(date, format: "d MMMM yyyy", calendar: calendar, locale: locale))
                .font(.system(size: 21, weight: .medium, design: .serif))
                .foregroundStyle(Paper.ink)
                .lineLimit(1).minimumScaleFactor(0.65)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct CalendarDayAgenda<Content: View>: View {
    let date: Date
    var calendar = Paschalion.cal
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CalendarSelectionHeading(date: date, calendar: calendar)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 23, style: .continuous), interactive: false)
    }
}

struct CalendarAgendaRow<Content: View>: View {
    let tint: Color
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 13)
            .overlay(alignment: .leading) {
                Capsule().fill(tint).frame(width: 3)
            }
    }
}

struct CalendarScreenStyle: ViewModifier {
    @Environment(\.locale) private var locale
    let title: String
    func body(content: Content) -> some View {
        content
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(locale.orthodox(title)).navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .tint(Gild.accentForeground)
    }
}
