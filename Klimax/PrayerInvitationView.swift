import SwiftUI
import UIKit

private struct PrayerInvitation: Identifiable {
    let id = UUID()
    let kind: PrayerInvitationKind
    let presentedAt: Date
    var imageName: String { kind.imageName(at: presentedAt) }
    let prayer: Prayer
    let categories: [PrayerCategory]
    let isPreview: Bool
}

/// Retain the former 94% sheet's resting top edge, but draw only one card.
/// Widening preserves the photo card's proportions and extends its bottom.
struct PrayerInvitationCardLayout {
    let frame: CGRect

    init(viewport: CGSize, safeAreaTop: CGFloat, safeAreaBottom: CGFloat, isLiquidGlass: Bool) {
        let sheetInset: CGFloat = isLiquidGlass ? 8 : 0
        let sheetWidth = min(viewport.width, 640)
        let width = sheetWidth - sheetInset * 2
        let sheetScale = width / sheetWidth
        let formerContentHeight = (viewport.height - safeAreaTop - safeAreaBottom) * 0.94
        let top = viewport.height - sheetInset - (formerContentHeight + safeAreaBottom) * sheetScale
        let formerCardWidth = min(sheetWidth - 24, 600) * sheetScale
        let formerCardHeight = max(240, formerContentHeight - 60) * sheetScale
        let height = min(formerCardHeight * width / formerCardWidth, viewport.height - top - 24)
        frame = CGRect(x: (viewport.width - width) / 2, y: top, width: width, height: height)
    }
}

/// App entry only, not tab switches, Control Centre, or returning from a sheet.
/// Snoozes are in-app reminders: while active, or on the next eligible opening.
struct PrayerEntryPresentation: ViewModifier {
    var isBlocked: Bool
    var widgetVisitID: UUID? = nil
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var invitation: PrayerInvitation?
    @State private var entryPending = true
    @State private var wake = 0
    private let schedule = PrayerInvitationSchedule()

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: $invitation, onDismiss: {
                StreakCelebrationCenter.shared.didDismiss(.prayer)
                wake += 1
            }) { item in
                // A transparent modal has no native glass sheet behind our card.
                // Read safe areas before extending the canvas; otherwise the
                // top inset is lost and the card jumps upwards.
                GeometryReader { geometry in
                    let viewport = CGSize(width: geometry.size.width, height: geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom)
                    let layout = PrayerInvitationCardLayout(viewport: viewport, safeAreaTop: geometry.safeAreaInsets.top, safeAreaBottom: geometry.safeAreaInsets.bottom, isLiquidGlass: usesLiquidGlass)
                    ZStack(alignment: .top) {
                        Color.black.opacity(0.22)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: close)
                            .accessibilityHidden(true)

                        PrayerInvitationView(invitation: item, close: close) { date in
                            schedule.snooze(item.kind, until: date, at: Date())
                            close()
                        }
                        .frame(width: layout.frame.width, height: layout.frame.height)
                        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(.white.opacity(0.2), lineWidth: 0.5))
                        .shadow(color: .black.opacity(0.24), radius: 22, y: 12)
                        .padding(.top, layout.frame.minY)
                    }
                    .frame(width: viewport.width, height: viewport.height)
                    .offset(y: -geometry.safeAreaInsets.top)
                }
                .presentationBackground(.clear)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { entryPending = true }
            }
            .onChange(of: widgetVisitID, initial: true) { _, id in
                guard id != nil else { return }
                // The explicit destination takes priority over a launch prompt.
                entryPending = false
                invitation = nil
            }
            .task(id: "\(scenePhase)-\(wake)-\(widgetVisitID?.uuidString ?? "")") {
                guard scenePhase == .active, invitation == nil else { return }
                if entryPending {
                    entryPending = false
                    await presentIfEligible(allowFirst: true)
                }
                guard invitation == nil else { return }
                if let reminder = schedule.nextReminder(at: Date()) {
                    do {
                        try await Task.sleep(for: .seconds(max(0.5, reminder.timeIntervalSinceNow)))
                        try Task.checkCancellation()
                        await presentIfEligible(allowFirst: false)
                    } catch { /* Leaving the app cancels the wait; the date stays saved. */ }
                }
            }
    }

    private var usesLiquidGlass: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.25)) { invitation = nil }
    }

    @MainActor private func presentIfEligible(allowFirst: Bool) async {
        // Let app entry/navigation settle. Never put an invitation over another
        // reader, permission prompt, video player, or editor.
        for _ in 0..<20 {
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            guard scenePhase == .active, !Task.isCancelled else { return }
            #if DEBUG
            let previewKind = ProcessInfo.processInfo.arguments
                .first(where: { $0.hasPrefix("--prayer-invitation=") })
                .flatMap { PrayerInvitationKind(rawValue: String($0.dropFirst("--prayer-invitation=".count))) }
            #else
            let previewKind: PrayerInvitationKind? = nil
            #endif
            let now = Date()
            guard let kind = previewKind ?? schedule.pending(at: now, allowFirstPresentation: allowFirst) else { return }
            guard !isBlocked, let root = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })?
                .windows.first(where: \.isKeyWindow)?.rootViewController,
                root.presentedViewController == nil else { continue }
            guard let data = try? PrayerStore.loadBundled(),
                  let prayer = data.categories.flatMap(\.prayers).first(where: { $0.id == kind.prayerID }),
                  prayer.isReadable else { return }
            StreakCelebrationCenter.shared.deferUntilDismissal(of: .prayer)
            if previewKind == nil { schedule.markPresented(kind, at: now) }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.46, dampingFraction: 0.9)) {
                invitation = PrayerInvitation(kind: kind, presentedAt: now, prayer: prayer, categories: data.categories, isPreview: previewKind != nil)
            }
            return
        }
    }
}

private struct PrayerInvitationView: View {
    @Environment(\.locale) private var locale
    @AppStorage("scriptureFontSize") private var fontSize: Double = 21
    @ScaledMetric(relativeTo: .headline) private var headingSize: CGFloat = 17
    @ScaledMetric(relativeTo: .subheadline) private var detailSize: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var linkSize: CGFloat = 17
    private var typography: LiturgicalTypography { LiturgicalTypography(bodySize: fontSize) }

    let invitation: PrayerInvitation
    let close: () -> Void
    let snooze: (Date) -> Void
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var isReading = false
    @State private var atEnd = false
    @State private var completed = false
    @State private var checkmarkSettled = false
    @State private var collectedPhoto = false
    @State private var linkedPrayer: PrayerRoute?
    @State private var showCustomReminder = false
    @State private var reminderTime = Date().addingTimeInterval(45 * 60)
    @Namespace private var completionMotion

    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.18) : .smooth(duration: 0.42) }
    private var readerColor: Color { colorScheme == .dark ? Color(red: 0.07, green: 0.085, blue: 0.10) : Color(red: 0.98, green: 0.975, blue: 0.955) }
    private var ink: Color { colorScheme == .dark ? .white.opacity(0.94) : Color(red: 0.15, green: 0.14, blue: 0.12) }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Image(invitation.imageName)
                    .resizable().scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
                    .overlay {
                        LinearGradient(stops: [.init(color: .black.opacity(0.14), location: 0), .init(color: .clear, location: 0.35), .init(color: .black.opacity(0.12), location: 0.5), .init(color: .black.opacity(0.85), location: 1)], startPoint: .top, endPoint: .bottom)
                            .opacity(isReading ? 0 : 1)
                    }
                    .overlay {
                        // One stationary material, not a blur on every paragraph
                        // or a per-frame animated blur radius.
                        Rectangle().fill(.regularMaterial)
                            .overlay(readerColor.opacity(reduceTransparency ? 1 : 0.76))
                            .opacity(isReading ? 1 : 0)
                    }

                if isReading {
                    reader
                        .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .trailing).combined(with: .opacity)))
                } else {
                    cover
                        .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
            .clipped()
        }
        .overlay(alignment: .topTrailing) {
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 16, weight: .semibold))
                    .frame(width: 44, height: 44)
                    // Semantic ink lets Liquid Glass adapt to the actual
                    // backdrop instead of forcing white over bright photos.
                    .foregroundStyle(.primary)
                    .glassCircleFallback(shape: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Κλείσιμο")
            .accessibilityIdentifier("prayer.invitation.close")
            .padding(18)
        }
        .overlay(alignment: .top) {
            if collectedPhoto {
                Label("Στη συλλογή σου", systemImage: "photo.stack")
                    .font(.subheadline.weight(.semibold)).padding(12)
                    .background(.regularMaterial, in: Capsule()).padding(.top, 18)
                    .allowsHitTesting(false)
            }
        }
        .sensoryFeedback(.success, trigger: completed)
        .onChange(of: scenePhase) { _, phase in
            // Don't revive a stale cover, or interrupt a prayer already underway.
            guard phase == .active, !isReading, !invitation.isPreview else { return }
            let now = Date()
            if !Calendar.current.isDate(invitation.presentedAt, inSameDayAs: now)
                || PrayerInvitationKind.current(at: now) != invitation.kind {
                close()
            }
        }
        .task(id: checkmarkSettled) {
            guard checkmarkSettled else { return }
            let hasStreak = StreakCelebrationCenter.shared.hasPendingCelebration
            // Leave the collection notice readable. A streak on its own
            // needs no extra pause between the checkmark and dismissal.
            if collectedPhoto || !hasStreak {
                let hold = hasStreak ? 320 : (collectedPhoto ? 1050 : 450)
                do { try await Task.sleep(for: .milliseconds(hold)) } catch { return }
            }
            guard !Task.isCancelled else { return }
            close()
        }
        .sheet(isPresented: Binding(get: { linkedPrayer != nil }, set: { if !$0 { linkedPrayer = nil } })) {
            if let route = linkedPrayer {
            NavigationStack {
                PrayerReadingView(route: route, categories: invitation.categories)
                    .navigationDestination(for: PrayerRoute.self) { PrayerReadingView(route: $0, categories: invitation.categories) }
                    .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Τέλος") { linkedPrayer = nil } } }
            }
            }
        }
        .sheet(isPresented: $showCustomReminder) {
            NavigationStack {
                VStack(spacing: 18) {
                    if let times = invitation.kind.reminderTimes(after: Date()) {
                        DatePicker("Ώρα υπενθύμισης", selection: $reminderTime, in: times, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.compact)
                        .padding(20)
                        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 18))
                        Text(locale.orthodox(invitation.kind == .morning
                             ? "Η υπενθύμιση θα εμφανιστεί μέσα στην εφαρμογή μέχρι το μεσημέρι."
                             : "Η υπενθύμιση θα εμφανιστεί μέσα στην εφαρμογή μέχρι τα μεσάνυχτα."))
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        Text("Η ώρα για υπενθύμιση έχει περάσει.")
                    }
                    Spacer(minLength: 0)
                }
                .padding(24)
                .navigationTitle("Υπενθύμιση")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Άκυρο") { showCustomReminder = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Ορισμός") { showCustomReminder = false; snooze(reminderTime) }
                            .disabled(invitation.kind.reminderTimes(after: Date())?.contains(reminderTime) != true)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }

    private var cover: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 72)
            Text(locale.orthodox(invitation.kind == .morning ? "ΣΤΟ ΞΕΚΙΝΗΜΑ ΤΗΣ ΜΕΡΑΣ" : "ΣΤΟ ΚΛΕΙΣΙΜΟ ΤΗΣ ΜΕΡΑΣ"))
                .font(.system(size: 11, weight: .semibold)).tracking(2)
                .foregroundStyle(.white.opacity(0.8))
                .padding(.bottom, 16)
            Text(locale.orthodox(invitation.kind.coverTitle))
                .font(.custom("GFSDidot", size: 48, relativeTo: .largeTitle))
                .lineSpacing(1)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(locale.orthodox(invitation.kind.subtitle))
                .font(.system(.body, design: .serif))
                .foregroundStyle(.white.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
            HStack(alignment: .center) {
                if let times = invitation.kind.reminderTimes(after: Date()) {
                    reminderMenu(times: times)
                }
                Spacer(minLength: 12)
                Button {
                    withAnimation(motion) { isReading = true }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .glassCircleFallback(shape: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Έναρξη προσευχής")
                .accessibilityIdentifier("prayer.invitation.start")
            }
            .padding(.top, 30)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 30)
    }

    private func reminderMenu(times: ClosedRange<Date>) -> some View {
        Menu {
            ForEach([15, 30, 60], id: \.self) { minutes in
                if Date().addingTimeInterval(Double(minutes) * 60) < times.upperBound.addingTimeInterval(60) {
                    Button("Σε \(minutes) λεπτά") { snooze(Date().addingTimeInterval(Double(minutes) * 60)) }
                }
            }
            Button("Άλλο…") {
                reminderTime = min(times.upperBound, times.lowerBound.addingTimeInterval(44 * 60))
                showCustomReminder = true
            }
            Text("Υπενθύμιση μέσα στην εφαρμογή, όσο είναι ανοιχτή ή στην επόμενη είσοδο.")
        } label: {
            Label("Αργότερα", systemImage: "clock")
                .font(.system(.subheadline, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 17).frame(minHeight: 46)
                .glassCircleFallback(shape: Capsule())
        }
        .accessibilityLabel("Υπενθύμισέ μου αργότερα")
        .accessibilityIdentifier("prayer.invitation.remind")
    }

    private var reader: some View {
        let edition = locale.isOrthodoxEnglish ? EnglishServiceBook.reading(invitation.prayer.id) : nil
        let prayer = edition?.applying(to: invitation.prayer) ?? invitation.prayer
        return VStack(spacing: 0) {
            HStack {
                Button {
                    withAnimation(motion) { isReading = false; atEnd = false }
                } label: {
                    Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(ink).frame(width: 44, height: 44)
                        .glassCircleFallback(shape: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Πίσω στην εικόνα")
                Spacer()
                HStack(spacing: 0) {
                    ReaderFontSizeButton(fontSize: $fontSize, direction: .smaller, standalone: true)
                    ReaderFontSizeButton(fontSize: $fontSize, direction: .larger, standalone: true)
                }
                .buttonStyle(.plain)
                .glassCircleFallback(shape: Capsule(), interactive: false)
                Spacer()
                // Match the close button in the card's top-trailing overlay.
                Color.clear.frame(width: 44, height: 44).allowsHitTesting(false)
            }
            .padding(18)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    Text(locale.orthodox(invitation.kind.title))
                        .font(.custom("GFSDidot", size: 32, relativeTo: .title))
                        .foregroundStyle(ink)
                        .padding(.bottom, 8)
                        .accessibilityAddTraits(.isHeader)
                    if locale.isOrthodoxEnglish && edition == nil {
                        Text(verbatim: "Greek text").font(.caption).foregroundStyle(ink.opacity(0.7))
                    } else if let note = edition?.editionNote {
                        Text(verbatim: note).font(.caption).foregroundStyle(ink.opacity(0.7))
                    }
                    ForEach(Array(prayer.body.enumerated()), id: \.offset) { index, paragraph in
                        paragraphView(paragraph)
                        if let document = DeisisCatalog.document,
                           let insertion = DeisisPlacementEngine.insertion(anchors: prayer.anchors, document: document, bodyCount: prayer.body.count),
                           insertion.index == index + 1 {
                            DeisisSection(document: document, placement: insertion.placement,
                                          typography: typography, namesOnly: edition != nil)
                        }
                    }
                    if let edition {
                        Text(verbatim: edition.source).font(.caption).foregroundStyle(ink.opacity(0.7))
                    }
                    // Keep this space stable so docking never changes content
                    // height, triggers a scroll loop, or covers the final line.
                    Color.clear.frame(height: 72)
                        .overlay {
                            if atEnd {
                                completionButton
                                    .matchedGeometryEffect(id: "complete", in: completionMotion)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .id("prayer-end")
                }
                .padding(.horizontal, 28)
                .padding(.top, 10).padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentSize.height > 0 && geometry.visibleRect.maxY >= geometry.contentSize.height - 24
            } action: { _, reachedEnd in
                withAnimation(motion) { atEnd = reachedEnd }
            }
            .overlay(alignment: .bottomTrailing) {
                if !atEnd {
                    completionButton
                        .matchedGeometryEffect(id: "complete", in: completionMotion)
                        .padding(.trailing, 22).padding(.bottom, 18)
                }
            }
        }
    }

    private var completionButton: some View {
        Button {
            guard !completed else { return }
            if !invitation.isPreview {
                collectedPhoto = PersonalCollectionStore.shared.collectInvitation(imageNamed: invitation.imageName)
                PrayerPracticeMemory.markPrayed(prayerID: invitation.prayer.id)
                let categoryID = invitation.categories.first { category in category.prayers.contains { $0.id == invitation.prayer.id } }?.id ?? ""
                StreakStore.shared.recordPrayer(itemID: invitation.prayer.id, categoryID: categoryID, occurrenceID: "invitation:\(invitation.id)")
            }
            withAnimation(motion, completionCriteria: .removed) {
                completed = true
            } completion: {
                checkmarkSettled = true
            }
        } label: {
            Image(systemName: completed ? "checkmark.circle.fill" : "checkmark")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(completed ? Color.green : ink)
                .frame(width: 62, height: 62)
                .glassCircleFallback(shape: Circle())
        }
        .buttonStyle(.plain)
        .disabled(completed)
        .accessibilityLabel(locale.orthodox(completed ? "Η προσευχή ολοκληρώθηκε" : "Ολοκλήρωση προσευχής"))
        .accessibilityIdentifier(atEnd ? "prayer.invitation.complete.end" : "prayer.invitation.complete.floating")
    }

    @ViewBuilder private func paragraphView(_ text: String) -> some View {
        if text.hasPrefix("@link:") {
            let parts = text.dropFirst(6).split(separator: "|", maxSplits: 1)
            if let targetID = parts.first,
               let category = invitation.categories.first(where: { $0.prayers.contains(where: { $0.id == targetID }) }),
               let target = category.prayers.first(where: { $0.id == targetID }) {
                Button { linkedPrayer = PrayerRoute(category: category, prayer: target) } label: {
                    HStack {
                        Text(locale.orthodox(parts.count > 1 ? String(parts[1]) : target.titleGreek).interfaceGreek)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.system(size: typography.size(linkSize))).foregroundStyle(ink)
                    .padding(16).background(ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        } else if text.hasPrefix("@s:"), let divider = text.firstIndex(of: "|") {
            VStack(alignment: .leading, spacing: 6) {
                ServiceSpeakerLabel(speaker: String(text[..<divider].dropFirst(3)), voice: nil, typography: typography)
                paragraphText(String(text[text.index(after: divider)...]))
            }
        } else if text.hasPrefix("@h:") || text.hasPrefix("@m:") || text.hasPrefix("@r:") {
            Text(String(text.dropFirst(3)))
                .font(.system(size: typography.size(text.hasPrefix("@h:") ? headingSize : detailSize),
                              weight: text.hasPrefix("@h:") ? .semibold : .regular, design: .serif))
                .foregroundStyle(ink.opacity(0.74))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, text.hasPrefix("@h:") ? 12 : 0)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            paragraphText(text)
        }
    }

    private func paragraphText(_ text: String) -> some View {
        typography.text(text, invitationInk: ink)
            .font(.custom("GentiumBookPlus-Regular", size: fontSize, relativeTo: .body))
            .lineSpacing(7)
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}
