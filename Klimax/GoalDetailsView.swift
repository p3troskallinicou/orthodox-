import SwiftUI

extension View {
    func goalCompletionGlow(isComplete: Bool, cornerRadius: CGFloat) -> some View {
        goalActivityGlow(strength: isComplete ? 0.44 : 0, cornerRadius: cornerRadius)
    }

    func goalActivityGlow(strength: Double, cornerRadius: CGFloat) -> some View {
        modifier(GoalActivityGlow(strength: min(1, max(0, strength)), radius: cornerRadius))
    }
}

private struct GoalActivityGlow: ViewModifier {
    let strength: Double
    let radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let mint = Color(red: 0.22, green: 0.79, blue: 0.46)
        let light = strength == 0 ? 0 : (0.12 + 0.88 * strength)
        content.overlay {
            if strength > 0 {
                shape.fill(LinearGradient(
                    colors: [mint.opacity(scheme == .dark ? 0.20 : 0.16), mint.opacity(0.075), mint.opacity(0.008)],
                    startPoint: .leading, endPoint: .trailing))
                    .overlay {
                        shape.strokeBorder(LinearGradient(
                            colors: [mint.opacity(0.26), mint.opacity(0.06), .clear, .clear],
                            startPoint: .leading, endPoint: .trailing), lineWidth: 1)
                    }
                    .compositingGroup()
                    .shadow(color: mint.opacity(0.25), radius: 9, x: -3, y: 1)
                    .opacity(light)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: strength)
    }
}

/// The planner, week and calendar use the same day-specific controls. Look up
/// the live goal by ID so an edit or a correction immediately updates the sheet.
struct GoalDetailsView: View {
    let goalID: UUID
    let date: Date
    @ObservedObject var store: StreakStore
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing = false
    @State private var confirmingReset = false
    @State private var confirmingStop = false
    @State private var prayers = PrayerStore()
    @State private var contentHeight: CGFloat?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var goal: StreakGoal? { store.allGoals.first { $0.id == goalID } }
    private var future: Bool { StreakStore.isFuture(date) }
    private var day: String {
        date.formatted(.dateTime.day().month(.wide).year().locale(locale))
    }

    private var sheetSizes: Set<PresentationDetent> {
        guard let goal, !typeSize.isAccessibilitySize else { return [.large] }
        // Short entries open at their natural height. The navigation bar
        // and grabber sit outside the measured content, above the scroll view.
        if !goal.isArchived && !goal.selectedPrayerIDs.isEmpty { return [.large] }
        let estimate: CGFloat = goal.isArchived ? (goal.selectedPrayerIDs.isEmpty ? 370 : 630) : 480
        return [.height(contentHeight ?? estimate), .large]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let goal {
                    content(goal.ruleSnapshot(on: date))
                        .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded(.up) } action: { height in
                            if height > 0 { contentHeight = height + 72 }
                        }
                } else {
                    ContentUnavailableView("Ο στόχος δεν είναι πλέον διαθέσιμος", systemImage: "flag")
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(PlannerPaper.background.ignoresSafeArea())
            .navigationTitle(goal?.isArchived == true ? "Ιστορικό στόχου" : "Στόχος")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Image(systemName: "checkmark") }
                        .accessibilityLabel("Τέλος")
                        .accessibilityIdentifier("goal.done")
                }
            }
        }
        .tint(PlannerPaper.accentText)
        .onAppear { StreakCelebrationCenter.shared.deferUntilDismissal(of: .goalDetails) }
        .sheet(isPresented: $editing) {
            if let goal { GoalComposerView(store: store, goal: goal) }
        }
        .presentationDetents(sheetSizes)
        .presentationBackground(PlannerPaper.background)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(34)
    }

    private func content(_ goal: StreakGoal) -> some View {
        let target = store.targetToday(goal)
        let done = !future && store.isDone(goal, on: date)
        let count = future ? 0 : (done ? target : store.progressToday(goal, date: date))
        let weekly = goal.cadence.type == .weekly
        let scheduled = goal.isScheduled(on: date)
        let editable = !goal.isArchived && !future && scheduled
        let selection = goal.selectedPrayerIDs
        let schedule = locale.planSchedule(goal.cadence.title, weekdays: goal.cadence.type == .weekdays ? goal.cadence.weekdays : [])
        // On a single manual check-in, undo already removes the entire entry.
        let singleUndo = editable && goal.source.isManualEntry && target == 1 && store.canUndoCheckIn(goal, on: date)
        let canClear = scheduled && count > 0 && !future && !singleUndo
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 13) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        dateLabel
                        Spacer(minLength: 4)
                        Text(schedule).foregroundStyle(Paper.inkSoft)
                    }.fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 5) {
                        dateLabel
                        Text(schedule).foregroundStyle(Paper.inkSoft)
                    }
                }
                .font(.subheadline.weight(.medium))
                Text(goal.title)
                    .font(.system(.title, design: .serif).weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if !goal.subtitle.isEmpty {
                    Text(goal.subtitle).font(.subheadline).foregroundStyle(Paper.inkSoft)
                }
                Divider()
                if scheduled && future {
                    Label {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Στο πρόγραμμα").font(.headline)
                            Text(goal.source.amountLabel(target, metric: goal.metric, locale: locale))
                                .font(.subheadline)
                            Text("Μπορείς να καταγράψεις πρόοδο μόνο για σήμερα ή για προηγούμενες ημέρες.")
                                .font(.footnote).foregroundStyle(Paper.inkSoft)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "calendar").foregroundStyle(Paper.inkSoft)
                    }
                    .accessibilityIdentifier("goal.scheduled")
                    if !selection.isEmpty {
                        Divider()
                        prayerList(goal, editable: false)
                    }
                } else if scheduled {
                    HStack(spacing: 14) {
                        progressDial(icon: goal.icon, done: done, progress: count, target: target)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(done ? "Ολοκληρώθηκε" : (weekly ? "Πρόοδος εβδομάδας" : "Πρόοδος ημέρας"))
                                .font(.headline)
                                .foregroundStyle(done ? LogosReadingPalette.saints : Paper.ink)
                            Text(goal.source.isManualEntry && target == 1 && done
                                 ? locale.orthodox("1 καταγραφή")
                                 : locale.planProgress(count, of: goal.source.amountLabel(target, metric: goal.metric, locale: locale)))
                                .font(.subheadline).monospacedDigit().contentTransition(.numericText())
                                .foregroundStyle(Paper.inkSoft)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    if !selection.isEmpty {
                        Divider()
                        prayerList(goal, editable: editable)
                    } else if editable {
                        progressActions(goal, done: done)
                    }
                } else {
                    Label("Εκτός προγράμματος για αυτή την ημέρα", systemImage: "calendar.badge.minus")
                        .foregroundStyle(Paper.inkSoft)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 5).padding(.vertical, 6)
            .plannerSelectionGlass()
            if editable && !goal.source.isManualEntry {
                Label(selection.isEmpty
                      ? "Η πρόοδος ενημερώνεται και από την ενότητα «\(locale.orthodox(goal.source.title))»."
                      : "Κάθε προσευχή μετρά μία φορά. Μπορείς να τη σημειώσεις εδώ ή μόλις τη διαβάσεις.",
                      systemImage: "link")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            if canClear || !goal.isArchived {
                VStack(spacing: 6) {
                    if !goal.isArchived {
                        Button { editing = true } label: {
                            actionRow(icon: "pencil", title: locale.orthodox("Επεξεργασία στόχου"),
                                      detail: locale.orthodox("Άλλαξε το πρόγραμμα ή τον τρόπο μέτρησης."),
                                      tint: Paper.ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("goal.edit")
                        Divider().padding(.leading, 50)
                    }
                    if canClear { resetButton(weekly: weekly) }
                    if !goal.isArchived {
                        if canClear { Divider().padding(.leading, 50) }
                        stopButton(goal)
                    }
                }
                .plannerSelectionGlass()
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 20).padding(.vertical, 16)
    }

    private var dateLabel: some View {
        Label(day, systemImage: "calendar")
            .foregroundStyle(PlannerPaper.accentText)
    }

    private func progressDial(icon: String, done: Bool, progress: Int, target: Int) -> some View {
        let tint = done ? LogosReadingPalette.saints : PlannerPaper.accentText
        return ZStack {
            Circle().stroke(tint.opacity(0.13), lineWidth: 5)
            Circle().trim(from: 0, to: min(1, CGFloat(progress) / CGFloat(max(1, target))))
                .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: done ? "checkmark" : icon)
                .font(.title3.weight(.semibold)).foregroundStyle(tint)
        }
        .frame(width: 46, height: 46).padding(4).accessibilityHidden(true)
    }

    @ViewBuilder private func prayerList(_ goal: StreakGoal, editable: Bool) -> some View {
        let completed = future ? Set<String>() : store.completedPrayerIDs(for: goal, on: date)
        let unassigned = future ? 0 : store.unassignedPrayerCount(for: goal, on: date)
        let selected = prayers.categories.flatMap(\.prayers).filter { goal.selectedPrayerIDs.contains($0.id) }
        VStack(alignment: .leading, spacing: 2) {
            if prayers.categories.isEmpty && prayers.loadError == nil {
                ProgressView().frame(maxWidth: .infinity, minHeight: 44)
            } else {
                ForEach(selected) { prayer in
                    let checked = completed.contains(prayer.id)
                    if future {
                        Text(locale.orthodox(prayer.titleGreek).interfaceGreek)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 7)
                    } else {
                        Button {
                            record {
                                store.togglePrayerCheckIn(goalID: goalID, itemID: prayer.id, on: date,
                                                          celebrate: Calendar.current.isDateInToday(date))
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                    .font(.title2).foregroundStyle(checked ? LogosReadingPalette.saints : Paper.inkMute)
                                Text(locale.orthodox(prayer.titleGreek).interfaceGreek)
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!editable)
                        .accessibilityValue(checked ? "Ολοκληρώθηκε" : "Εκκρεμεί")
                        .accessibilityIdentifier("goal.prayer.\(prayer.id)")
                    }
                }
                if selected.count < goal.selectedPrayerIDs.count {
                    Text("Κάποιες προσευχές δεν είναι διαθέσιμες.").font(.footnote).foregroundStyle(Paper.inkSoft)
                }
            }
            if unassigned > 0 {
                Text("Παλιές καταγραφές χωρίς όνομα προσευχής · \(unassigned)")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
                if editable {
                    Button("Αναίρεση παλιάς καταγραφής") { store.undoManualCheckIn(goalID: goalID, on: date) }
                        .frame(minHeight: 44)
                }
            }
        }
        .task { await prayers.load() }
    }

    @ViewBuilder private func progressActions(_ goal: StreakGoal, done: Bool) -> some View {
        if !done {
            Button {
                record { store.toggleCheckIn(goalID: goalID, on: date, celebrate: Calendar.current.isDateInToday(date)) }
            } label: {
                Label(goal.metric == .minutes || store.targetToday(goal) == 1
                      ? "Ολοκλήρωση" : "Προσθήκη · " + goal.source.amountLabel(1, metric: goal.metric, locale: locale),
                      systemImage: goal.metric == .minutes || store.targetToday(goal) == 1 ? "checkmark" : "plus")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(PlannerPaper.accent, in: Capsule())
            }.buttonStyle(.plain)
        }
        if store.canUndoCheckIn(goal, on: date) {
            Button {
                if done { store.toggleCheckIn(goalID: goalID, on: date, celebrate: false) }
                else { store.undoManualCheckIn(goalID: goalID, on: date) }
            } label: {
                Label("Αναίρεση καταγραφής", systemImage: "arrow.uturn.backward")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private func actionRow(icon: String, title: String, detail: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.medium)).foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.09), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(tint)
                Text(detail).font(.footnote).foregroundStyle(Paper.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func stopButton(_ goal: StreakGoal) -> some View {
        Button { confirmingStop = true } label: {
            actionRow(icon: "archivebox", title: locale.orthodox("Διακοπή στόχου"),
                      detail: locale.orthodox("Το ιστορικό σου θα διατηρηθεί."), tint: Paper.ink)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("goal.stop")
        .confirmationDialog("Διακοπή στόχου από σήμερα;", isPresented: $confirmingStop, titleVisibility: .visible) {
            Button("Διακοπή", role: .destructive) {
                store.deleteGoal(goal)
                dismiss()
            }
        } message: {
            Text("Οι καταγραφές σου θα μείνουν στο ημερολόγιο. Μπορείς να τις διορθώσεις και μετά τη διακοπή.")
        }
    }

    private func resetButton(weekly: Bool) -> some View {
        let title = weekly ? "Αφαίρεση προόδου εβδομάδας" : "Αφαίρεση προόδου ημέρας"
        return Button(role: .destructive) { confirmingReset = true } label: {
            actionRow(icon: "arrow.uturn.backward", title: locale.orthodox("Αφαίρεση προόδου"),
                      detail: locale.orthodox(weekly ? "Για ολόκληρη την εβδομάδα." : "Μόνο για αυτή την ημέρα."),
                      tint: PlannerPaper.accentText)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("goal.resetPeriod")
        .confirmationDialog(title, isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Αφαίρεση", role: .destructive) {
                store.clearGoalProgress(goalID: goalID, on: date)
                dismiss()
            }
        } message: {
            Text(weekly
                 ? "Θα αφαιρεθούν οι καταγραφές αυτού του στόχου για όλη την επιλεγμένη εβδομάδα. Η συνέπειά σου θα υπολογιστεί ξανά."
                 : "\(day) · Θα αφαιρεθούν μόνο οι καταγραφές αυτού του στόχου για τη συγκεκριμένη ημέρα. Η συνέπειά σου θα υπολογιστεί ξανά.")
        }
    }

    private func record(_ change: () -> Void) {
        let center = StreakCelebrationCenter.shared
        center.animateProgress(reduceMotion ? nil : .smooth(duration: 0.25), changes: change) {
            if center.pendingGoalID == goalID { dismiss() }
        }
    }
}

extension View {
    func goalDetails(selection: Binding<StreakGoal?>, date: Date, store: StreakStore) -> some View {
        sheet(item: selection, onDismiss: {
            StreakCelebrationCenter.shared.didDismiss(.goalDetails)
        }) { goal in
            GoalDetailsView(goalID: goal.id, date: date, store: store)
        }
    }
}

enum GoalPeriodSummary {
    static func label(_ days: [StreakStore.GoalDay]) -> String {
        let scheduled = days.filter(\.scheduled)
        let count = scheduled.filter(\.completed).count
        if scheduled.isEmpty { return "Χωρίς προγραμματισμένες ημέρες" }
        if scheduled.contains(where: \.weekly) {
            return count == 1 ? "1 ημέρα με καταγραφή" : "\(count) ημέρες με καταγραφή"
        }
        return scheduled.count == 1 ? "\(count) από 1 ημέρα" : "\(count) από \(scheduled.count) ημέρες"
    }
}

/// One goal over time. Only elapsed days contribute to month totals.
struct GoalStatisticsCalendar: View {
    @ObservedObject var store: StreakStore
    let goalID: UUID
    @State private var month: Date
    @State private var selected: Date
    @Environment(\.locale) private var locale

    init(store: StreakStore, goalID: UUID, initial: Date) {
        self.store = store
        self.goalID = goalID
        _month = State(initialValue: CalendarMonthLayout.start(of: initial, calendar: .current))
        _selected = State(initialValue: Calendar.current.startOfDay(for: initial))
    }

    var body: some View {
        if let goal = store.allGoals.first(where: { $0.id == goalID }) {
            let today = Calendar.current.startOfDay(for: Date())
            let days = CalendarMonthLayout.cells(for: month, calendar: .current)
                .compactMap { $0 }.filter { $0 <= today }.map { store.profileDay(for: goal, on: $0) }
            let marks = Dictionary(uniqueKeysWithValues: days.map { ($0.date, $0) })
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    LiturgicalMonthCalendar(month: $month, selected: $selected, calendar: .current) { day in
                        guard let sample = marks[day], let progress = sample.calendarProgress else { return [] }
                        let label = sample.weekly ? "Καταγραφές ημέρας" :
                            (progress == 1 ? "Ολοκληρώθηκε" : progress > 0 ? "Μερική πρόοδος" : "Χωρίς καταγραφή")
                        return [CalendarDayIndicator(color: LogosReadingPalette.saints,
                            label: "\(label), \(sample.amount) από \(sample.target)", progress: progress)]
                    }
                    monthSummary(days: days)
                    CalendarDayAgenda(date: selected, calendar: .current) {
                        if let sample = marks[selected], sample.scheduled, sample.weekly {
                            let rule = goal.ruleSnapshot(on: selected)
                            let amount = rule.source.amountLabel(sample.amount, metric: rule.metric, locale: locale)
                            Text("Αυτή την ημέρα · \(amount)")
                                .font(.subheadline.weight(.medium)).foregroundStyle(Paper.inkSoft)
                        }
                        GoalDayHistory(store: store, date: selected, goalID: goalID)
                    }
                }
                .padding(20)
            }
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle(goal.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    CalendarTodayButton(month: $month, selected: $selected, calendar: .current)
                }
            }
        } else {
            ContentUnavailableView("Ο στόχος δεν είναι πλέον διαθέσιμος", systemImage: "flag")
        }
    }

    private func monthSummary(days: [StreakStore.GoalDay]) -> some View {
        let scheduled = days.filter(\.scheduled)
        let partial = scheduled.filter { $0.amount > 0 && $0.amount < $0.target }.count
        let empty = scheduled.filter { $0.amount == 0 }.count
        let weekly = scheduled.contains(where: \.weekly)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if !scheduled.isEmpty && !weekly {
                    CalendarProgressLine(progress: 1, color: LogosReadingPalette.saints)
                }
                Text(GoalPeriodSummary.label(days))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
                    .accessibilityIdentifier("goal.month.summary")
            }
            if !weekly && partial > 0 {
                HStack(spacing: 8) {
                    CalendarProgressLine(progress: 0.5, color: LogosReadingPalette.saints)
                    Text(partial == 1 ? "1 ημέρα με μερική πρόοδο" : "\(partial) ημέρες με μερική πρόοδο")
                }
            }
            if empty > 0 {
                HStack(spacing: 8) {
                    CalendarProgressLine(progress: 0, color: LogosReadingPalette.saints)
                    Text(empty == 1 ? "1 ημέρα χωρίς καταγραφή" : "\(empty) ημέρες χωρίς καταγραφή")
                }
            }
            if weekly || scheduled.contains(where: { $0.target > 1 }) {
                HStack(spacing: 8) {
                    CalendarProgressLine(progress: 0.5, color: LogosReadingPalette.saints)
                    Text("Το πράσινο μέρος της γραμμής δείχνει την πρόοδο της ημέρας.")
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.subheadline).foregroundStyle(Paper.inkSoft).monospacedDigit()
    }
}

/// Use the rule in force on this day, including stopped goals with history.
/// A partial final day can be corrected but doesn't count as a missed deadline.
struct GoalDayHistory: View {
    @ObservedObject var store: StreakStore
    let date: Date
    var goalID: UUID? = nil
    @Environment(\.locale) private var locale
    @State private var inspecting: StreakGoal?

    var body: some View {
        let statuses = store.goalStatuses(on: date).filter { goalID == nil || $0.goal.id == goalID }
        VStack(alignment: .leading, spacing: 12) {
            if statuses.isEmpty {
                Text(goalID == nil ? "Δεν υπάρχουν στόχοι για αυτή την ημέρα." : "Εκτός προγράμματος για αυτή την ημέρα")
                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                statusGroup("Ημερήσιοι στόχοι", items: statuses.filter { $0.goal.cadence.type != .weekly })
                statusGroup("Εβδομαδιαίοι στόχοι", items: statuses.filter { $0.goal.cadence.type == .weekly })
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .goalDetails(selection: $inspecting, date: date, store: store)
    }

    @ViewBuilder private func statusGroup(_ title: String, items: [(goal: StreakGoal, isDone: Bool)]) -> some View {
        if !items.isEmpty {
            let due = items.filter { $0.goal.isDue(on: date) }
            VStack(alignment: .leading, spacing: 6) {
                if goalID == nil {
                    HStack {
                        Text(locale.orthodox(title))
                        Spacer(minLength: 4)
                        if !due.isEmpty && !StreakStore.isFuture(date) {
                            Text("\(due.filter(\.isDone).count)/\(due.count)").monospacedDigit()
                        }
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Paper.inkSoft)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                ForEach(items, id: \.goal.id) { item in
                    if item.goal.id != items.first?.goal.id { Divider().padding(.leading, 36) }
                    GoalHistoryRow(store: store, goal: item.goal, date: date, done: item.isDone) {
                        inspecting = item.goal
                    }
                }
            }
        }
    }
}

private struct GoalHistoryRow: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let store: StreakStore
    let goal: StreakGoal
    let date: Date
    let done: Bool
    let open: () -> Void
    @State private var prayerDisclosure: Bool?
    private var showingPrayers: Bool { prayerDisclosure ?? (goal.selectedPrayerIDs.count <= 3) }
    @State private var confirmingClear = false

    private var future: Bool { StreakStore.isFuture(date) }
    private var checklist: Bool { !goal.isArchived && goal.selectedPrayerIDs.count > 1 }
    private var weekly: Bool { goal.cadence.type == .weekly }

    var body: some View {
        let target = store.targetToday(goal)
        let progress = future ? 0 : (done ? target : store.progressToday(goal, date: date))
        let amount = goal.source.amountLabel(target, metric: goal.metric, locale: locale)
        let detail = future ? locale.orthodox("Στο πρόγραμμα") + " · " + amount : locale.planProgress(progress, of: amount)
        let canUndo = store.canUndoCheckIn(goal, on: date)
        let needsConfirmation = goal.isArchived || (done && !canUndo && !checklist)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Button(action: open) {
                    HStack(spacing: 12) {
                        Image(systemName: goal.icon)
                            .foregroundStyle(done ? LogosReadingPalette.saints : Paper.inkSoft)
                            .frame(width: 24).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(goal.title).font(.body.weight(.medium)).foregroundStyle(Paper.ink)
                            Text((goal.isArchived ? "Στο αρχείο · " : "") + (weekly ? "Εβδομάδα · " : "") + detail)
                                .font(.subheadline).monospacedDigit()
                                .foregroundStyle(done ? LogosReadingPalette.saints : Paper.inkSoft)
                                .contentTransition(.numericText())
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .multilineTextAlignment(.leading).contentShape(Rectangle())
                }
                .accessibilityHint("Προβολή λεπτομερειών στόχου")
                .accessibilityIdentifier("goal.history.\(goal.id)")
                if !future && (!goal.isArchived || progress > 0) {
                    if !done && canUndo && !checklist {
                        Button {
                            record { store.undoManualCheckIn(goalID: goal.id, on: date) }
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.body.weight(.medium)).foregroundStyle(Paper.inkSoft)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel("Αναίρεση καταγραφής, \(goal.title)")
                        .accessibilityIdentifier("goal.undo.\(goal.id)")
                    }
                    Button {
                        if checklist {
                            withAnimation(reduceMotion ? nil : .smooth(duration: 0.22)) { prayerDisclosure = !showingPrayers }
                        } else if needsConfirmation {
                            confirmingClear = true
                        } else {
                            record {
                                store.toggleCheckIn(goalID: goal.id, on: date, celebrate: Calendar.current.isDateInToday(date))
                            }
                        }
                    } label: {
                        ring(progress: progress, target: target)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel(checkLabel(clear: needsConfirmation))
                    .accessibilityValue(detail)
                    .accessibilityIdentifier("goal.check.\(goal.id)")
                    .confirmationDialog(weekly ? "Αφαίρεση προόδου εβδομάδας" : "Αφαίρεση προόδου ημέρας",
                                        isPresented: $confirmingClear, titleVisibility: .visible) {
                        Button("Αφαίρεση", role: .destructive) {
                            store.clearGoalProgress(goalID: goal.id, on: date)
                        }
                    } message: {
                        let stamp = date.formatted(.dateTime.day().month(.wide).year().locale(locale))
                        Text(weekly ? "\(goal.title) · Θα αφαιρεθούν όλες οι καταγραφές της εβδομάδας που περιλαμβάνει την ημερομηνία \(stamp)."
                                    : "\(goal.title) · Θα αφαιρεθούν μόνο οι καταγραφές για τις \(stamp).")
                    }
                }
            }
            if showingPrayers && checklist && !future {
                GoalPrayerChecks(goal: goal, completed: store.completedPrayerIDs(for: goal, on: date)) { id in
                    record {
                        store.togglePrayerCheckIn(goalID: goal.id, itemID: id, on: date,
                                                  celebrate: Calendar.current.isDateInToday(date))
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .onChange(of: date) { prayerDisclosure = nil; confirmingClear = false }
    }

    private func checkLabel(clear: Bool) -> String {
        let action: String
        if checklist { action = showingPrayers ? "Σύμπτυξη προσευχών" : "Επιλογή προσευχών" }
        else if clear { action = "Αφαίρεση προόδου" }
        else if done { action = "Αναίρεση καταγραφής" }
        else if goal.metric == .minutes { action = "Ολοκλήρωση" }
        else { action = "Καταγραφή προόδου" }
        return "\(locale.orthodox(action)), \(goal.title)"
    }

    private func record(_ change: () -> Void) {
        StreakCelebrationCenter.shared.animateProgress(reduceMotion ? nil : .smooth(duration: 0.22), changes: change)
    }

    private func ring(progress: Int, target: Int) -> some View {
        ZStack {
            if done {
                Circle().fill(LogosReadingPalette.saints)
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(Color.adaptive(.white, Gild.night))
            } else {
                Circle().strokeBorder(Paper.inkSoft.opacity(0.38), lineWidth: 1.7)
                Circle().inset(by: 1.5)
                    .trim(from: 0, to: min(1, CGFloat(progress) / CGFloat(max(1, target))))
                    .stroke(Gild.accentForeground, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if checklist {
                    Image(systemName: showingPrayers ? "chevron.up" : "chevron.down")
                } else if goal.isArchived {
                    Image(systemName: "arrow.uturn.backward")
                } else if target > 1 && goal.metric == .count {
                    Image(systemName: "plus")
                }
            }
        }
        .font(.caption.weight(.bold)).foregroundStyle(Gild.accentForeground)
        .frame(width: 29, height: 29)
    }
}

private struct GoalPrayerChecks: View {
    let goal: StreakGoal
    let completed: Set<String>
    let toggle: (String) -> Void
    @State private var prayers = PrayerStore()

    var body: some View {
        PrayerGoalChecklist(prayers: prayers, goal: goal, completed: completed, toggle: toggle)
            .task { await prayers.load() }
    }
}

/// A prayer name opens its reader on Today. Only its own circle records a check-in.
/// Keep library order stable so checking a prayer never moves the next tap target.
struct PrayerGoalChecklist: View {
    let prayers: PrayerStore
    let goal: StreakGoal
    let completed: Set<String>
    var read: ((String) -> Void)?
    let toggle: (String) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        let ids = goal.selectedPrayerIDs
        let selected = prayers.categories.flatMap(\.prayers).filter { ids.contains($0.id) }
        let limit = read == nil || expanded ? selected.count : 3
        VStack(alignment: .leading, spacing: read == nil ? 0 : 7) {
            if prayers.categories.isEmpty && prayers.loadError == nil {
                ProgressView().frame(maxWidth: .infinity, minHeight: 44)
            } else {
                ForEach(selected.prefix(limit)) { prayer in
                    if read == nil && prayer.id != selected.first?.id { Divider().padding(.trailing, 10) }
                    row(prayer)
                }
                if read != nil && selected.count > 3 {
                    Button {
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { expanded.toggle() }
                    } label: {
                        HStack {
                            Text(expanded ? "Λιγότερες" : "Όλες οι προσευχές (\(selected.count))")
                            Spacer()
                            Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                .frame(width: 44)
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Paper.inkSoft)
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("today.planner.prayer.all")
                }
                if selected.count < ids.count {
                    Text("Κάποιες προσευχές δεν είναι διαθέσιμες.").font(.footnote).foregroundStyle(Paper.inkSoft)
                        .padding(.vertical, 8)
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, read == nil ? 14 : 0).padding(.vertical, read == nil ? 4 : 0)
        .background(Paper.ink.opacity(read == nil ? 0.035 : 0), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func row(_ prayer: Prayer) -> some View {
        let checked = completed.contains(prayer.id)
        let name = locale.orthodox(prayer.titleGreek).interfaceGreek
        let title = Text(name).font(.subheadline.weight(.medium)).foregroundStyle(Paper.ink)
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        let mark = ZStack {
            if checked {
                Circle().fill(Color(red: 0, green: 0.48, blue: 0.27))
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
            } else {
                Circle().strokeBorder(Paper.inkSoft.opacity(0.44), lineWidth: 1.8)
            }
        }
        .frame(width: 25, height: 25)
        .frame(width: 44, height: 44).contentShape(Rectangle())
        return HStack(spacing: 6) {
            if let read {
                let surface = RoundedRectangle(cornerRadius: 16, style: .continuous)
                Button { read(prayer.id) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "book").font(.subheadline)
                            .foregroundStyle(checked ? LogosReadingPalette.saints : Paper.inkSoft)
                        title
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(checked ? LogosReadingPalette.saints : Paper.inkSoft)
                    }
                    .padding(.horizontal, 13).padding(.vertical, 7)
                    .frame(minHeight: 46)
                    .background(checked ? LogosReadingPalette.saints.opacity(0.09) : Paper.ink.opacity(0.045), in: surface)
                    .overlay(surface.strokeBorder(Paper.ink.opacity(0.06), lineWidth: 0.75))
                    .contentShape(surface)
                }
                .accessibilityLabel("Διάβασε, \(name)")
                .accessibilityIdentifier("today.planner.prayer.\(prayer.id)")
            }
            Button { toggle(prayer.id) } label: {
                HStack(spacing: 6) {
                    if read == nil { title }
                    mark
                }
                .frame(minHeight: 46).contentShape(Rectangle())
            }
            .accessibilityLabel(checked ? "Αναίρεση καταγραφής, \(name)" : "Ολοκλήρωση, \(name)")
            .accessibilityValue(checked ? "Ολοκληρώθηκε" : "Εκκρεμεί")
            .accessibilityIdentifier("goal.inline.\(goal.id).\(prayer.id)")
        }
    }
}
