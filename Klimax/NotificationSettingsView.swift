import SwiftUI
import UIKit
import UserNotifications

struct NotificationSettingsView: View {
    var tour: ReminderTour?
    @ObservedObject private var manager = NotificationManager.shared
    @ObservedObject private var streaks = StreakStore.shared
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectingPrayers = false
    @State private var query = ""

    private var selectedPrayers: [Prayer] {
        NotificationManager.prayers.flatMap(\.prayers).filter {
            $0.isReadable && manager.times["prayer.\($0.id)"] != nil
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if tour == nil { status }
                VStack(alignment: .leading, spacing: 12) {
                    YouSectionHeading(title: "Η ημέρα σου")
                    VStack(spacing: 0) {
                        reminder("feast", locale.orthodox("Γιορτές"), hour: 8, icon: "calendar",
                                 detail: locale.orthodox("Όλες οι γιορτές και οι μνήμες Αγίων της ημέρας. Πάτησε την ειδοποίηση για την πλήρη λίστα."))
                        Divider()
                        reminder("fasting", locale.orthodox("Νηστείες"), hour: 7, icon: "leaf",
                                 detail: locale.orthodox("Ο κανόνας της ημέρας, μόνο όταν υπάρχει νηστεία."))
                    }
                    .padding(.horizontal, 16).modifier(YouCardSurface())
                }
                goalReminders
                VStack(alignment: .leading, spacing: 12) {
                    YouSectionHeading(title: "Προσευχές", subtitle: "Διάλεξε ξεχωριστή ώρα για κάθε προσευχή.")
                    VStack(spacing: 0) {
                        ForEach(selectedPrayers) { prayer in
                            prayerReminder(prayer)
                            Divider()
                        }
                        Button {
                            query = ""
                            selectingPrayers = true
                        } label: {
                            Label("Επιλογή προσευχών", systemImage: "plus.circle")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("notifications.prayers")
                        .allowsHitTesting(tour == nil)
                    }
                    .padding(.horizontal, 16).modifier(YouCardSurface())
                }
                Text("Οι ειδοποιήσεις για γιορτές, στόχους και νηστείες ανανεώνονται όταν ανοίγεις την εφαρμογή. Όλες οι ειδοποιήσεις μπορεί να φαίνονται στην οθόνη κλειδώματος.")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(.horizontal, KSpace.gutter).padding(.top, 18).padding(.bottom, 90)
            .animation(reduceMotion ? nil : .snappy(duration: 0.24), value: manager.times.count)
        }
        .background(Paper.bg.ignoresSafeArea())
        .tint(Gild.accentForeground)
        .navigationTitle("Ειδοποιήσεις")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task(id: scenePhase) {
            if tour == nil && scenePhase == .active { await manager.refreshAuthorizationStatus() }
        }
        .sheet(isPresented: $selectingPrayers) { prayerPicker }
    }

    private var goalReminders: some View {
        let goals = streaks.goals
        return VStack(alignment: .leading, spacing: 12) {
            YouSectionHeading(title: "Στόχοι", subtitle: goals.isEmpty ? nil :
                "Διάλεξε ώρα για κάθε στόχο. Θα λαμβάνεις υπενθύμιση μόνο όταν ο στόχος εκκρεμεί.")
            if goals.isEmpty {
                Label("Για να ορίσεις υπενθύμιση, δημιούργησε πρώτα έναν στόχο στο You → Στόχοι → Νέος.",
                      systemImage: "checkmark.circle")
                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).modifier(YouCardSurface())
            } else {
                VStack(spacing: 0) {
                    ForEach(goals) { goal in
                        if goal.id != goals.first?.id { Divider() }
                        reminder("goal." + goal.id.uuidString, goal.title, hour: 18,
                                 icon: goal.icon, detail: locale.planSchedule(goal.cadence.title,
                                     weekdays: goal.cadence.type == .weekdays ? goal.cadence.weekdays : []))
                    }
                }
                .padding(.horizontal, 16).modifier(YouCardSurface())
                Label("Ο τίτλος του στόχου μπορεί να εμφανιστεί στην οθόνη κλειδώματος.", systemImage: "lock")
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var status: some View {
        if manager.authorizationStatus == .denied {
            VStack(alignment: .leading, spacing: 6) {
                Label("Οι ειδοποιήσεις είναι κλειστές", systemImage: "bell.slash")
                    .font(.headline).foregroundStyle(Paper.ink)
                Text("Για να λαμβάνεις υπενθυμίσεις, επίτρεψε τις ειδοποιήσεις για το Orthodox+ στις Ρυθμίσεις.")
                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                Button("Άνοιγμα ρυθμίσεων") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                .accessibilityIdentifier("notifications.settings")
            }
            .padding(16).modifier(YouCardSurface())
        } else if let error = manager.errorMessage {
            Label(locale.orthodox(error), systemImage: "exclamationmark.circle")
                .font(.subheadline).foregroundStyle(Paper.ink)
                .padding(16).modifier(YouCardSurface())
        }
    }

    private func reminder(_ key: String, _ title: String, hour: Int, icon: String? = nil,
                          detail: String? = nil) -> some View {
        let trial = tour != nil && key == "feast"
        let time = trial ? tour?.time : manager.times[key]
        let value = Binding<Date?>(
            get: { trial ? tour?.time : manager.times[key] },
            set: { date in
                if let tour {
                    if trial { tour.time = date }
                } else {
                    manager.setTime(date, for: key)
                }
            }
        )
        let enabled = Binding<Bool>(
            get: { value.wrappedValue != nil },
            set: { isOn in
                let suggested = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
                value.wrappedValue = isOn ? suggested : nil
            }
        )
        return VStack(spacing: 6) {
            Toggle(isOn: enabled) {
                HStack(spacing: 12) {
                    if let icon, !typeSize.isAccessibilitySize {
                        Image(systemName: icon)
                            .font(.body.weight(.medium)).foregroundStyle(Gild.accentForeground)
                            .frame(width: 36, height: 36)
                            .background(Gild.accentForeground.opacity(0.07), in: Circle())
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.body.weight(.medium)).foregroundStyle(Paper.ink)
                        if let detail {
                            Text(detail).font(.footnote).foregroundStyle(Paper.inkSoft)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Gild.goldBright).frame(minHeight: 44)
            .accessibilityIdentifier(trial ? "guide.reminders.switch" : "notifications.\(key)")
            .disabled(tour == nil && manager.authorizationStatus == .denied && time == nil)
            .guideFocus(trial && time == nil)
            if let time {
                DatePicker(locale.orthodox(key.hasPrefix("prayer.") ? "Κάθε μέρα" : "Ώρα ειδοποίησης"), selection: Binding(
                    get: { value.wrappedValue ?? time },
                    set: { value.wrappedValue = $0 }
                ), displayedComponents: .hourAndMinute)
                .datePickerStyle(.compact)
                .font(.subheadline).foregroundStyle(Paper.inkSoft)
                .accessibilityLabel("Ώρα για \(title)")
                .accessibilityIdentifier(trial ? "guide.reminders.time" : "notifications.\(key).time")
                .padding(.leading, icon == nil || typeSize.isAccessibilitySize ? 0 : 48)
                .disabled(tour == nil && manager.authorizationStatus == .denied)
                .overlay(alignment: .trailing) {
                    if trial {
                        Color.clear.frame(width: 92, height: 44)
                            .guideFocus(true).allowsHitTesting(false)
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .disabled(tour == nil && manager.requestingPermission)
        .allowsHitTesting(tour == nil || trial)
    }

    private func prayerReminder(_ prayer: Prayer) -> some View {
        let hour: Int = switch prayer.id {
        case "euches-trapezis-proino": 8
        case "euches-trapezis-geuma": 13
        case "euches-trapezis-deipnon": 19
        case "mikron-apodeipnon", "orthodox-prayer-book-apodeipno-mega",
             "orthodox-prayer-book-metalipseos-apodeipnon": 21
        case "orthodox-prayer-book-metalipseos-meta": 11
        default: 7
        }
        return reminder("prayer.\(prayer.id)", locale.orthodox(prayer.titleGreek.interfaceGreek), hour: hour)
    }

    private var prayerPicker: some View {
        let words = searchKey(query).split(whereSeparator: \.isWhitespace)
        let groups = NotificationManager.prayers.compactMap { category -> PrayerCategory? in
            let prayers = category.prayers.filter { prayer in
                guard prayer.isReadable else { return false }
                let title = searchKey([category.titleGreek, category.subtitle ?? "", prayer.titleGreek,
                                       locale.orthodox(category.titleGreek.interfaceGreek),
                                       locale.orthodox(prayer.titleGreek.interfaceGreek)].joined(separator: " "))
                return words.allSatisfy { title.contains($0) }
            }
            guard !prayers.isEmpty else { return nil }
            return PrayerCategory(id: category.id, titleGreek: category.titleGreek, titleEnglish: category.titleEnglish,
                                  subtitle: category.subtitle, prayers: prayers)
        }
        return NavigationStack {
            List {
                status.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                ForEach(groups) { group in
                    Section {
                        ForEach(group.prayers) { prayer in
                            prayerReminder(prayer).listRowBackground(Paper.card)
                        }
                    } header: {
                        Text(locale.orthodox(group.titleGreek.interfaceGreek)).textCase(nil)
                    }
                }
                if groups.isEmpty {
                    ContentUnavailableView("Δεν βρέθηκαν προσευχές", systemImage: "magnifyingglass")
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden).background(Paper.bg.ignoresSafeArea())
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Αναζήτηση προσευχής")
            .navigationTitle("Προσευχές")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Τέλος") { selectingPrayers = false }
                }
            }
        }
        .tint(Gild.accentForeground)
    }

    private func searchKey(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el"))
            .replacingOccurrences(of: "ς", with: "σ")
    }
}
