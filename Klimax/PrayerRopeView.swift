import SwiftUI
import UIKit

struct PrayerRopeView: View {
    @Binding var focused: Bool
    var topInset: CGFloat = 16
    @Environment(DiptychaStore.self) private var names
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.prayerGuide) private var guide
    @State private var model: PrayerRopeStore
    @State private var replaceSession = false
    @State private var confirmFinish = false
    @State private var needsReview = false
    @State private var displayCount = 0
    @State private var movement: CGFloat = 0
    @State private var motionID: UUID?
    @FocusState private var enteringName: Bool

    init(focused: Binding<Bool>, topInset: CGFloat = 16, practiceModel: PrayerRopeStore? = nil) {
        _focused = focused
        self.topInset = topInset
        _model = State(initialValue: practiceModel ?? PrayerRopeStore())
    }

    private var curve: Animation? { reduceMotion ? nil : .smooth(duration: 0.32) }

    var body: some View {
        ZStack {
            if let session = model.session, focused {
                sessionView(session)
                    .transition(.opacity.combined(with: .scale(scale: reduceMotion ? 1 : 0.98)))
            } else {
                setup.transition(.opacity)
            }
        }
        .foregroundStyle(Paper.ink)
        .confirmationDialog("Να ξεκινήσεις από την αρχή;", isPresented: $replaceSession, titleVisibility: .visible) {
            Button("Νέα προσευχή", role: .destructive) { start() }
            Button("Ακύρωση", role: .cancel) {}
        } message: {
            Text("Η τρέχουσα μέτρηση θα μηδενιστεί.")
        }
        .confirmationDialog("Να ολοκληρώσεις την προσευχή;", isPresented: $confirmFinish, titleVisibility: .visible) {
            Button("Ολοκλήρωση") { finish() }
            Button("Παύση και αποθήκευση") { pause() }
            Button("Ακύρωση", role: .cancel) {}
        }
        .onAppear {
            displayCount = model.session?.count ?? 0
            _ = model.consumeMilestone()
            reviewSelection()
            focused = !needsReview && model.session?.focused == true
        }
        .onChange(of: names.entries) { _, _ in reviewSelection() }
        .onChange(of: guide?.wrappedValue) { _, step in
            if step == .knot || step == .start { resetMovement() }
        }
        .onChange(of: model.draft) { _, _ in
            if !focused { model.save() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { completeMovement(feedback: false); model.save() }
        }
        .onDisappear {
            completeMovement(feedback: false)
            model.save()
            focused = false
        }
    }

    private var setup: some View {
        let prayer = model.draft.prayer(using: names.entries)
        let canResume = model.session != nil && !needsReview
        let unchanged = canResume && model.session?.draft == model.draft
        return ScrollViewReader { reader in
            setupScroll(prayer: prayer)
                .task(id: guide?.wrappedValue) {
                    guard guide?.wrappedValue == .length else { return }
                    await Task.yield()
                    reader.scrollTo("rope.options", anchor: .bottom)
                }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !enteringName {
                setupActions(canResume: canResume, unchanged: unchanged, ready: prayer != nil)
            }
        }
    }

    private func setupScroll(prayer: String?) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: model.draft.intention == .myself ? 24 : 16) {
                RopePrayerPreview(prayer: prayer, draft: model.draft)
                if needsReview {
                    Label("Τα ονόματα στα Δίπτυχα άλλαξαν. Έλεγξέ τα πριν ξεκινήσεις νέα προσευχή.", systemImage: "person.crop.circle.badge.exclamationmark")
                        .font(.subheadline).foregroundStyle(Paper.inkSoft)
                }
                RopeSetupOptions(draft: model.draft, choose: selectIntention, changeLength: { length in
                    withAnimation(curve) { model.draft.length = length }
                    if length == 100 { guide?.wrappedValue = .start }
                }) { category in
                    RopeNamesPicker(category: category, selection: $model.draft.selectedIDs, typing: $enteringName)
                        .id(category).transition(.opacity)
                }
                .id("rope.options")
                storageWarning
            }
            .padding(.horizontal, 20).padding(.top, topInset).padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    private func setupActions(canResume: Bool, unchanged: Bool, ready: Bool) -> some View {
        VStack(spacing: 8) {
            if canResume, let session = model.session {
                Button {
                    withAnimation(curve) {
                        model.setFocused(true)
                        focused = true
                    }
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "play.fill").font(.system(size: 13))
                        Text("Συνέχεια")
                        Text("\(session.count) / \(session.draft.length)").monospacedDigit().opacity(0.8)
                    }
                }
                .buttonStyle(RopeActionStyle(primary: unchanged))
                .allowsHitTesting(guide == nil)
                .accessibilityIdentifier("rope.resume")
            }
            if !unchanged {
                Button {
                    if let saved = model.session, saved.count > 0 { replaceSession = true }
                    else { start() }
                } label: {
                    Text(LocalizedStringKey(model.session == nil ? "Έναρξη προσευχής" : "Νέα προσευχή"))
                }
                .buttonStyle(RopeActionStyle())
                .disabled(!ready)
                .accessibilityIdentifier("rope.start")
                .allowsHitTesting(guide == nil || guide?.wrappedValue == .start)
                .guideFocus(guide?.wrappedValue == .start, radius: 27)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(Paper.bg)
    }

    private func selectIntention(_ intention: PrayerRopeIntention) {
        enteringName = false
        withAnimation(curve) {
            model.draft.intention = intention
            model.draft.selectedIDs = model.session?.draft.intention == intention ? model.session?.draft.selectedIDs ?? [] : []
        }
    }

    @ViewBuilder private var storageWarning: some View {
        if let issue = model.storageIssue {
            Text(LocalizedStringKey(issue)).font(.footnote).foregroundStyle(Paper.inkSoft)
        }
    }

    private func sessionView(_ session: PrayerRopeSession) -> some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 550
            VStack(spacing: compact ? 6 : 14) {
                HStack(spacing: 12) {
                    Button { pause() } label: {
                        Image(systemName: "pause.fill").frame(width: 44, height: 44)
                            .background(Paper.lockedFill, in: Circle())
                    }
                    .accessibilityLabel("Παύση και επιστροφή").accessibilityIdentifier("rope.pause")
                    .allowsHitTesting(guide == nil || guide?.wrappedValue == .pause)
                    .guideFocus(guide?.wrappedValue == .pause, radius: 22)

                    Text(LocalizedStringKey(session.draft.intention.title))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                    Button {
                        withAnimation(curve) { model.togglePrayer() }
                    } label: {
                        Image(systemName: session.draft.showsPrayer ? "eye" : "eye.slash")
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 44, height: 44)
                            .background(Paper.lockedFill, in: Circle())
                    }
                    .accessibilityLabel(LocalizedStringKey(session.draft.showsPrayer ? "Απόκρυψη ευχής" : "Εμφάνιση ευχής"))
                    .accessibilityIdentifier("rope.visibility")
                    .allowsHitTesting(guide == nil)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Gild.accentForeground)

                if session.draft.showsPrayer {
                    RopePrayerText(prayer: session.prayer, compact: compact)
                        .frame(maxHeight: min(224, geometry.size.height * 0.29))
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }

                PrayerRopeStage(count: displayCount, length: session.draft.length, movement: movement,
                                progress: session.count, advance: advance)
                    .frame(maxHeight: .infinity)
                    .layoutPriority(1)
                    .allowsHitTesting(guide == nil || guide?.wrappedValue == .knot)
                    .guideFocus(guide?.wrappedValue == .knot, radius: 18)

                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text("\(session.count)")
                        .font(.system(size: compact ? 25 : 35, weight: .semibold, design: .serif))
                        .foregroundStyle(Gild.accentForeground)
                        .contentTransition(.numericText(value: Double(session.count)))
                    Text("/ \(session.draft.length)").font(.title3).foregroundStyle(Paper.inkMute)
                }
                .monospacedDigit()
                .animation(curve, value: session.count)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(session.count) από \(session.draft.length) κόμπους")
                .accessibilityIdentifier("rope.count")

                if !compact {
                    Text(LocalizedStringKey(session.isAtCross ? "Συνέχισε για τον επόμενο κύκλο" : "Πάτησε ή σύρε προς τα κάτω"))
                        .font(.footnote).foregroundStyle(Paper.inkSoft)
                        .multilineTextAlignment(.center)
                        .opacity(session.count < 2 || session.isAtCross ? 1 : 0)
                        .animation(curve, value: session.count)
                }
                storageWarning

                Button {
                    if session.count > 0 && !session.isAtCross { confirmFinish = true }
                    else { finish() }
                } label: {
                    Label("Τέλος προσευχής", systemImage: "checkmark")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Gild.accentForeground)
                        .padding(.horizontal, 24).frame(minHeight: 46)
                        .background(Paper.lockedFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("rope.finish")
                .allowsHitTesting(guide == nil)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, compact ? 4 : 12)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    private func start() {
        guard model.start(using: names.entries, focused: true) else { return }
        needsReview = false
        resetMovement()
        withAnimation(curve) { focused = true }
        guide?.wrappedValue = .knot
    }

    private func pause() {
        completeMovement(feedback: false)
        model.setFocused(false)
        withAnimation(curve) { focused = false }
        guide?.wrappedValue = .done
    }

    private func finish() {
        completeMovement(feedback: false)
        withAnimation(curve) {
            focused = false
            model.finish()
        }
        resetMovement()
    }

    private func reviewSelection() {
        needsReview = model.session?.needsReview(using: names.entries) ?? false
        if needsReview && focused { pause() }
    }

    private func advance() {
        guard motionID == nil, focused, scenePhase == .active,
              model.advance(using: names.entries) else { return }
        let token = UUID()
        motionID = token
        let animation: Animation? = reduceMotion ? nil : .timingCurve(0.24, 0.64, 0.22, 1, duration: 0.32)
        withAnimation(animation, completionCriteria: .logicallyComplete) {
            movement = 1
        } completion: {
            guard motionID == token else { return }
            completeMovement(feedback: scenePhase == .active)
            if guide?.wrappedValue == .knot { guide?.wrappedValue = .pause }
        }
    }

    private func completeMovement(feedback: Bool) {
        guard motionID != nil else { return }
        let milestone = model.consumeMilestone()
        resetMovement()
        guard feedback else { return }
        if milestone == .completion { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.7) }
        else if milestone == .midpoint { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.4) }
        else { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.12) }
    }

    private func resetMovement() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            displayCount = model.session?.count ?? 0
            movement = 0
            motionID = nil
        }
    }
}

/// Fit a few extra names without cropping a line. Only long lists scroll.
private struct RopePrayerText: View {
    let prayer: String
    let compact: Bool

    var body: some View {
        ViewThatFits(in: .vertical) {
            text(size: compact ? 21 : 27)
            text(size: compact ? 18 : 23)
            ScrollView {
                text(size: compact ? 18 : 23)
                    .padding(.vertical, 12)
            }
            .scrollIndicatorsFlash(onAppear: true)
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0), .init(color: .black, location: 0.08),
                    .init(color: .black, location: 0.90), .init(color: .clear, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
    }

    private func text(size: CGFloat) -> some View {
        Text(prayer).font(.custom("GFSDidot-Regular", size: size))
            .lineSpacing(4).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)
    }
}

/// Shared by the prayer screen and practice. Session and name storage
/// stay with the caller, outside these selection controls.
private struct RopeSetupOptions<Names: View>: View {
    @Environment(\.prayerGuide) private var guide
    let draft: PrayerRopeDraft
    let choose: (PrayerRopeIntention) -> Void
    let changeLength: (Int) -> Void
    @ViewBuilder let names: (DiptychaCategory) -> Names
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Για ποιον προσεύχομαι")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10),
                                     count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 10) {
                ForEach(PrayerRopeIntention.allCases) { intention in
                    intentionButton(intention)
                }
            }
            .allowsHitTesting(guide == nil).accessibilityHidden(guide != nil)
            if let category = draft.intention.category {
                names(category)
            }
        }
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Κόμποι ανά κύκλο")
            HStack(spacing: 4) {
                ForEach(PrayerRopeDraft.lengths, id: \.self) { length in
                    let selected = length == draft.length
                    Button {
                        changeLength(length)
                    } label: {
                        Text("\(length)")
                            .font(.system(size: 17, weight: selected ? .bold : .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(selected ? Color.white : Paper.ink)
                            .frame(width: 49, height: 49)
                            .background(selected ? Paper.gold : Paper.lockedFill, in: Circle())
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(length) κόμποι")
                    .accessibilityIdentifier("rope.length.\(length)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .allowsHitTesting(guide == nil || (guide?.wrappedValue == .length && length == 100))
                    .guideFocus(guide?.wrappedValue == .length && length == 100, radius: 24)
                }
            }
        }
    }

    private func sectionTitle(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.system(size: 20, weight: .semibold, design: .serif))
            .accessibilityAddTraits(.isHeader)
    }

    private func intentionButton(_ intention: PrayerRopeIntention) -> some View {
        let selected = draft.intention == intention
        let option: (title: LocalizedStringKey, icon: String) = switch intention {
        case .myself: ("Εμένα", "person")
        case .living: ("Αγαπημένους", "person.2")
        case .sick: ("Ασθενείς", "heart")
        case .departed: ("Κεκοιμημένους", "cross")
        }
        return Button {
            guard !selected else { return }
            choose(intention)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: option.icon).font(.system(size: 16, weight: .medium))
                    .frame(width: 21).foregroundStyle(Gild.accentForeground)
                Text(option.title).font(.subheadline.weight(selected ? .semibold : .medium))
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(selected ? Paper.gold.opacity(0.09) : Paper.lockedFill, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selected ? Gild.accentForeground.opacity(0.6) : .clear, lineWidth: 1.2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(LocalizedStringKey(intention.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("rope.intention.\(intention.rawValue)")
    }
}

private struct RopePrayerPreview: View {
    let prayer: String?
    let draft: PrayerRopeDraft
    @Environment(\.colorScheme) private var scheme
    @State private var expanded = false

    var body: some View {
        let personal = draft.intention == .myself
        VStack(alignment: .leading, spacing: personal ? 13 : 7) {
            Text("Η ΕΥΧΗ").font(.system(size: 11, weight: .bold))
                .tracking(1.5).foregroundStyle(Gild.accentForeground)
            if let prayer {
                let canExpand = draft.selectedIDs.count > 1 || prayer.count > 55
                Text(prayer)
                    .font(.custom("GFSDidot-Regular", size: personal ? 23 : 21))
                    .lineSpacing(3).lineLimit(canExpand && !expanded ? 3 : nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                if canExpand {
                    Button(LocalizedStringKey(expanded ? "Λιγότερα" : "Όλη η ευχή")) { expanded.toggle() }
                        .font(.footnote.weight(.semibold)).foregroundStyle(Gild.accentForeground)
                }
            } else {
                Text(LocalizedStringKey(draft.selectedIDs.isEmpty ? "Διάλεξε ή πρόσθεσε ονόματα παρακάτω." : "Έλεγξε τα επιλεγμένα ονόματα στα Δίπτυχα."))
                    .font(.system(size: 18, design: .serif)).foregroundStyle(Paper.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, 22).padding(.trailing, personal ? 90 : 70).padding(.vertical, personal ? 22 : 14)
        .frame(maxWidth: .infinity, minHeight: personal ? 166 : 122, alignment: .leading)
        .background {
            ZStack {
                Paper.card
                PreparedCardArtwork("LogosMaterialLinen") { image in
                    image.resizable().scaledToFill().opacity(scheme == .dark ? 0.07 : 0.32)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .overlay(alignment: .topTrailing) {
            // Reuse the wool and linen from the entry in the Prayer library.
            VStack(spacing: -3) {
                ForEach(0..<6) { index in
                    Image("PrayerRopeKnot").resizable().frame(width: 20, height: 20)
                        .scaleEffect(x: index.isMultiple(of: 2) ? 1 : -1, y: 1)
                }
                Image("PrayerRopeCross").resizable().frame(width: 47, height: 47)
            }
            .background(alignment: .top) { Rectangle().fill(.black).frame(width: 2, height: 111) }
            .brightness(scheme == .dark ? 0.46 : 0)
            .colorMultiply(scheme == .dark ? Gild.parchment : .white)
            .rotationEffect(.degrees(9))
            .scaleEffect(personal ? 1 : 0.77, anchor: .top)
            .offset(x: personal ? -23 : -14, y: -7)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Paper.hairline, lineWidth: 0.8).allowsHitTesting(false))
        .onChange(of: draft.selectedIDs) { expanded = false }
    }
}

/// Use the same field for looking up a person and adding a new name to the Diptycha.
private struct RopeNamesPicker: View {
    let category: DiptychaCategory
    @Binding var selection: [UUID]
    @Environment(DiptychaStore.self) private var names
    @State private var query = ""
    @State private var expanded = false
    var typing: FocusState<Bool>.Binding

    private var search: String { String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)) }

    var body: some View {
        let entries = names.entries(in: category)
        let ids = Set(selection)
        let stale = ids.subtracting(entries.map(\.id))
        let all = !entries.isEmpty && entries.allSatisfy { ids.contains($0.id) }
        let matches = entries.filter { search.isEmpty || $0.name.localizedStandardContains(search) }
        let visible = expanded || !search.isEmpty ? matches : collapsed(matches, selected: ids)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                TextField("Αναζήτηση ή νέο όνομα", text: $query)
                    .focused(typing).autocorrectionDisabled().textInputAutocapitalization(.words)
                    .submitLabel(.done).onSubmit { addName(entries) }
                    .accessibilityIdentifier("rope.newName")
                Button { addName(entries) } label: {
                    Image(systemName: "plus.circle.fill").font(.system(size: 23))
                        .foregroundStyle(search.isEmpty ? Paper.inkMute : Gild.accentForeground)
                        .frame(width: 44, height: 44)
                }.disabled(search.isEmpty)
                    .accessibilityLabel("Προσθήκη και επιλογή ονόματος").accessibilityIdentifier("rope.addName")
            }
            .padding(.leading, 14).background(Paper.card, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Paper.hairline))
            if !stale.isEmpty {
                Button("Αφαίρεση μη διαθέσιμων ονομάτων (\(stale.count))") {
                    selection.removeAll { stale.contains($0) }
                }
                .font(.footnote.weight(.semibold)).frame(minHeight: 40)
            }
            if !matches.isEmpty {
                HStack {
                    Text("Δίπτυχα")
                    if !ids.isEmpty { Text("· \(ids.count)").foregroundStyle(Paper.inkSoft) }
                    Spacer()
                    if entries.count > 1 && search.isEmpty {
                        Button(LocalizedStringKey(all ? "Κανένα" : "Όλα")) {
                            selection = all ? [] : entries.map(\.id)
                            expanded = !all
                        }.frame(minHeight: 32)
                    }
                }.font(.footnote.weight(.semibold)).padding(.top, 4)
            } else {
                Text(LocalizedStringKey(search.isEmpty ? "Τα ονόματα αποθηκεύονται στα Δίπτυχα της συσκευής σου." : "Πάτησε + για να προσθέσεις το όνομα στα Δίπτυχα."))
                    .font(.footnote).foregroundStyle(Paper.inkSoft)
            }
            LazyVStack(spacing: 0) {
                ForEach(visible) { entry in
                    nameRow(entry, selected: ids.contains(entry.id))
                }
            }
            if matches.count > 4 && search.isEmpty {
                let title: LocalizedStringKey = expanded ? "Λιγότερα" : "Όλα τα ονόματα (\(entries.count))"
                Button(title) { expanded.toggle() }
                    .font(.footnote.weight(.semibold)).frame(minHeight: 40)
            }
        }
        .font(.subheadline).buttonStyle(.plain)
        .padding(.horizontal, 12).padding(.bottom, 8).padding(.top, 10)
        .background(Paper.lockedFill, in: RoundedRectangle(cornerRadius: 18))
    }

    private func collapsed(_ entries: [DiptychaEntry], selected: Set<UUID>) -> [DiptychaEntry] {
        // A selected name that still needs a gender must always be reachable.
        let review = entries.dropFirst(4).filter { selected.contains($0.id) && $0.resolvedPrayerGrammar == nil }
        return Array(entries.prefix(4)) + review
    }

    @ViewBuilder private func nameRow(_ entry: DiptychaEntry, selected: Bool) -> some View {
        Button {
            if selected { selection.removeAll { $0 == entry.id } }
            else { selection.append(entry.id) }
            if !search.isEmpty { expanded = true }
            typing.wrappedValue = false
            query = ""
        } label: {
            HStack(spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.body).foregroundStyle(selected ? Gild.accentForeground : Paper.inkMute)
                Text(entry.name)
                Spacer()
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("rope.name.\(entry.id)")
        if selected && entry.resolvedPrayerGrammar == nil {
            Picker("Γένος για \(entry.name)", selection: Binding<PrayerNameGrammar.Gender?>(
                get: { entry.prayerGender },
                set: { gender in
                    guard let gender else { return }
                    let manual = entry.prayerGrammar?.gender == gender ? entry.prayerGrammar : nil
                    names.update(entry, name: entry.name, category: entry.category, note: entry.note,
                                 prayerGrammar: manual, prayerGender: gender)
                }
            )) {
                Text("Γένος").tag(nil as PrayerNameGrammar.Gender?)
                Text("Άνδρας").tag(PrayerNameGrammar.Gender?.some(.masculine))
                Text("Γυναίκα").tag(PrayerNameGrammar.Gender?.some(.feminine))
            }.pickerStyle(.segmented).padding(.bottom, 8)
        }
    }

    private func addName(_ entries: [DiptychaEntry]) {
        guard !search.isEmpty else { typing.wrappedValue = false; return }
        let existing = entries.first { $0.name.compare(search, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
        if let id = existing?.id ?? names.add(name: search, category: category, note: nil) {
            if !selection.contains(id) { selection.append(id) }
            query = ""
            expanded = true
            typing.wrappedValue = false
        }
    }
}

private struct PrayerRopeStage: View {
    let count: Int
    let length: Int
    let movement: CGFloat
    let progress: Int
    let advance: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var knotFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            let height = max(1, geometry.size.height)
            let center = geometry.size.width / 2
            let pitch = min(135, height / 3.45)
            let anchor = height - 0.70 * pitch
            let ring = pitch * 1.13
            // Position the progress ring, touch target and cord from the same anchor.
            ZStack(alignment: .topLeading) {
                RadialGradient(colors: [Gild.parchment.opacity(scheme == .dark ? 0.22 : 0.65), .clear],
                               center: .center, startRadius: 0, endRadius: pitch * 1.2)
                    .frame(width: geometry.size.width, height: pitch * 2.4)
                    .position(x: center, y: anchor)
                Circle().stroke(Gild.accentForeground.opacity(0.14), lineWidth: 1.5)
                    .frame(width: ring, height: ring)
                    .overlay {
                        Circle().trim(from: 0, to: CGFloat(progress) / CGFloat(length))
                            .stroke(Gild.accentForeground, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(reduceMotion || progress == 1 ? nil : .smooth(duration: 0.32), value: progress)
                    }
                    .position(x: center, y: anchor)
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Color(white: scheme == .dark ? 0.26 : 0.09))
                        .frame(width: pitch * 0.046, height: height + 2 * pitch)
                        .position(x: center, y: height / 2)
                    ForEach(-5...1, id: \.self) { position in
                        let index = (count - position + length) % length
                        if index == 0 {
                            Image("PrayerRopeCross").resizable()
                                .frame(width: pitch * 0.93, height: pitch * 0.93)
                                .position(x: center, y: anchor + CGFloat(position) * pitch)
                        } else {
                            Image("PrayerRopeKnot").resizable()
                                .frame(width: pitch * 0.88, height: pitch * 1.16)
                                .scaleEffect(x: index % 3 == 1 ? -1 : 1, y: 1)
                                .rotationEffect(.degrees(index % 3 == 1 ? 2 : index % 3 == 2 ? -2 : 0))
                                .position(x: center, y: anchor + CGFloat(position) * pitch)
                        }
                    }
                }
                .frame(width: geometry.size.width, height: height, alignment: .topLeading)
                .offset(y: movement * pitch)
                .brightness(scheme == .dark ? 0.44 : 0)
                .contrast(scheme == .dark ? 2 : 1)
                .colorMultiply(scheme == .dark ? Gild.parchment : .white)
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0.04), .init(color: .black, location: 0.19),
                        .init(color: .black, location: (anchor + pitch * 0.42) / height),
                        .init(color: .clear, location: (anchor + pitch * 0.55) / height)
                    ], startPoint: .top, endPoint: .bottom)
                }
            }
            .frame(width: geometry.size.width, height: height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                let x = abs(value.translation.width), y = value.translation.height
                if (x < 10 && abs(y) < 10) || (y > 28 && y > x * 1.2) { advance() }
            })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Επόμενος κόμπος")
            .accessibilityValue("\(progress) από \(length)")
            .accessibilityIdentifier("rope.knot")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { advance() }
            .focusable().focused($knotFocused).focusEffectDisabled()
            .onKeyPress(.space) { advance(); return .handled }
            .onKeyPress(.return) { advance(); return .handled }
        }
    }
}

private struct RopeActionStyle: ButtonStyle {
    var primary = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let active = primary && isEnabled
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(active ? Color.white : isEnabled ? Gild.accentForeground : Paper.inkSoft)
            .padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: primary ? 54 : 44)
            .background(active ? Paper.gold : Paper.lockedFill, in: Capsule())
            .opacity(configuration.isPressed && isEnabled ? 0.78 : 1)
    }
}
