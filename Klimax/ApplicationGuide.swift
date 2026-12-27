import SwiftUI

/// Tour navigation is independent of the app’s pending deep links.
enum GuideTopic: String, CaseIterable, Identifiable {
    case calendar, goal, athos, scripture, saints, sayings, story, prayer, notes, reminders, iconostasis
    var id: String { rawValue }

    var tab: KlimaxTab {
        switch self {
        case .calendar, .goal: .today
        case .athos: .athosTV
        case .scripture, .saints, .sayings, .story: .logos
        case .prayer: .prayer
        case .notes, .reminders, .iconostasis: .profile
        }
    }

    var title: String {
        switch self {
        case .calendar: "Νηστειοδρόμιο"
        case .goal: "Δημιουργία στόχου"
        case .athos: "Βίντεο και ομιλίες"
        case .scripture: "Σύνοψη και ερμηνεία"
        case .saints: "Βίοι, κουίζ και κάρτες"
        case .sayings: "Λόγοι Αγίων"
        case .story: "Γεροντικόν"
        case .prayer: "Προσευχή και κομποσχοίνι"
        case .notes: "Σημειώσεις"
        case .reminders: "Ειδοποιήσεις"
        case .iconostasis: "Εικονοστάσι"
        }
    }

    var symbol: String {
        switch self {
        case .calendar: "calendar"
        case .goal: "checkmark.circle"
        case .athos: "waveform"
        case .scripture: "book.closed"
        case .saints: "rectangle.stack"
        case .sayings: "quote.opening"
        case .story: "text.book.closed"
        case .prayer: "flame"
        case .notes: "book.pages"
        case .reminders: "bell"
        case .iconostasis: "building.columns"
        }
    }
}

struct GuidePath {
    enum Stop: Hashable {
        case exercise(GuideTopic), library, profile, album, finish

        var tab: KlimaxTab? {
            switch self {
            case .exercise(let topic): topic.tab
            case .library: .logos
            case .profile, .album: .profile
            case .finish: nil
            }
        }
    }

    private(set) var current = Stop.exercise(.calendar)
    private(set) var completed: Set<GuideTopic> = []
    private var skipped: Set<GuideTopic> = []
    private(set) var preferred: GuideTopic?
    private(set) var history: [Stop] = []

    func suggested(in tab: KlimaxTab) -> GuideTopic? {
        if let preferred, preferred.tab == tab { return preferred }
        return GuideTopic.allCases.first { $0.tab == tab && !completed.contains($0) && !skipped.contains($0) }
    }

    mutating func visit(_ stop: Stop) {
        guard stop != current else { return }
        history.append(current)
        current = stop
    }

    mutating func back() {
        if let previous = history.popLast() { current = previous }
    }

    mutating func open(_ tab: KlimaxTab) {
        switch tab {
        case .today: visit(.exercise(.calendar))
        case .athosTV: visit(.exercise(.athos))
        case .logos: visit(.library)
        case .prayer: visit(.exercise(.prayer))
        case .profile: visit(.profile)
        }
    }

    // A replay always starts at the entrance to the chosen feature.
    mutating func start(_ topic: GuideTopic) {
        preferred = topic
        open(topic.tab)
    }

    mutating func record(_ topic: GuideTopic, credit: Bool) {
        if preferred == topic { preferred = nil }
        if credit {
            completed.insert(topic)
            skipped.remove(topic)
        } else if !completed.contains(topic) {
            skipped.insert(topic)
        }
    }

    mutating func advance(completing topic: GuideTopic, credit: Bool = true) {
        record(topic, credit: credit)
        // Let the reader explore the library or profile in any order.
        if (topic.tab == .logos || topic.tab == .profile), suggested(in: topic.tab) != nil {
            open(topic.tab)
            return
        }
        let remaining = GuideTopic.allCases.drop { $0 != topic }.dropFirst()
        if let next = remaining.first(where: { !completed.contains($0) && !skipped.contains($0) }) {
            if next == .goal { visit(.exercise(.goal)) }
            else { open(next.tab) }
        } else {
            visit(.finish)
        }
    }

    var next: Stop {
        guard case let .exercise(topic) = current else { return current }
        var copy = self
        copy.advance(completing: topic)
        return copy.current
    }
}

struct ApplicationGuide: View {
    var backToSetup: (() -> Void)? = nil
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var path = GuidePath()
    @State private var showingTopics = false
    @State private var note: NotebookNote?
    @State private var requestedTab: KlimaxTab?
    @State private var jump: GuideTopic?
    @State private var tabMessage: String?
    @AccessibilityFocusState private var headerFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 50).accessibilityHidden(true)
            VStack(spacing: 0) {
                stage
                    .environment(\.guideNavigation, path)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .id(path.current)
                    .transition(.opacity)
                    .onPreferenceChange(GuideTabRequest.self) { requestedTab = $0 }
                    .onPreferenceChange(GuideTabMessage.self) { tabMessage = $0 }
                    .transformPreference(GuideFocusKey.self) {
                        if jump != nil || requestedTab != nil { $0 = .init() }
                    }
                    .allowsHitTesting(jump == nil && requestedTab == nil)
                    .accessibilityHidden(jump != nil)
                if let tab = path.current.tab ?? jump?.tab {
                    tabBar(selected: tab)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                }
            }
            .guideCanvas()
        }
        .overlayPreferenceValue(GuideLocalBack.self, alignment: .top) { localBack in
            header(localBack)
        }
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Paper.ink)
        .background(YouAtmosphere().ignoresSafeArea())
        .tint(Gild.accentForeground)
        .sheet(isPresented: $showingTopics) { topics }
        .onChange(of: path.current) { headerFocused = true }
    }

    @ViewBuilder private var stage: some View {
        switch path.current {
        case .exercise(let topic):
            switch topic {
            case .calendar:
                GuideToday(directToGoals: path.preferred == .goal) { tried in
                    navigate {
                        $0.record(.calendar, credit: tried)
                        $0.visit(.exercise(.goal))
                    }
                }
            case .goal: GuideGoal { advance() }
            case .athos: GuideAthos { advance() }
            case .scripture: GuideScripture { advance() }
            case .saints: GuideSaint { advance() }
            case .sayings: GuideSayings(note: $note) { advance() }
            case .story: GuideStory { advance() }
            case .prayer: GuidePrayer { advance() }
            case .notes: GuideNote(note: $note) { advance() }
            case .reminders: GuideReminder { advance() }
            case .iconostasis: GuideIconostasis { advance() }
            }
        case .library:
            GuideLibrary(path: path, select: choose)
        case .profile:
            GuideProfile(path: path, hasNote: note != nil, select: choose) {
                navigate { $0.visit(.album) }
            }
        case .album:
            GuideSaint(fromCollection: true) { navigate { $0.visit(.profile) } }
        case .finish: completion
        }
    }

    private func navigate(_ change: (inout GuidePath) -> Void) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { change(&path) }
    }

    private func back() {
        if jump != nil { jump = nil; return }
        if !path.history.isEmpty { navigate { $0.back() } }
        else if let backToSetup { backToSetup() }
        else { finish() }
    }

    private func choose(_ topic: GuideTopic) { navigate { $0.visit(.exercise(topic)) } }

    private func advance(credit: Bool = true) {
        guard case let .exercise(topic) = path.current else { return }
        navigate { $0.advance(completing: topic, credit: credit) }
    }

    private func header(_ localBack: (() -> Void)?) -> some View {
        HStack(spacing: 6) {
            Button(action: jump == nil ? (localBack ?? back) : back) {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityAction(.escape, jump == nil ? (localBack ?? back) : back)
            .accessibilityLabel("Πίσω")
            .accessibilityIdentifier("guide.back")
            .opacity(jump == nil && localBack == nil && path.history.isEmpty && backToSetup == nil ? 0 : 1)
            .disabled(jump == nil && localBack == nil && path.history.isEmpty && backToSetup == nil)
            Spacer(minLength: 0)
            Button { showingTopics = true } label: {
                HStack(spacing: 9) {
                    Image(systemName: "list.bullet")
                    Text("Ξενάγηση").lineLimit(1).minimumScaleFactor(0.7)
                    Text("\(path.completed.count)/\(GuideTopic.allCases.count)")
                        .foregroundStyle(Gild.accentForeground).monospacedDigit()
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Paper.ink.opacity(0.055), in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Ενότητες ξενάγησης")
            .accessibilityValue("\(path.completed.count) από \(GuideTopic.allCases.count) ολοκληρώθηκαν")
            .accessibilityIdentifier("guide.topics")
            .accessibilityFocused($headerFocused)
            Spacer(minLength: 0)
            Button(action: finish) {
                Image(systemName: "xmark").frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Κλείσιμο ξενάγησης")
            .accessibilityIdentifier("guide.close")
        }
        .font(.body.weight(.medium))
        .buttonStyle(.plain)
        .padding(.horizontal, 10).padding(.vertical, 3)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func tabBar(selected: KlimaxTab) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(KlimaxTab.allCases.enumerated()), id: \.element) { index, tab in
                let target = (jump?.tab ?? requestedTab) == tab
                Button {
                    if let jump, tab == jump.tab {
                        self.jump = nil
                        navigate { $0.start(jump) }
                    } else if tab == requestedTab, tab == path.next.tab { advance() }
                } label: {
                    VStack(spacing: 4) {
                        tab.icon.resizable().scaledToFit().frame(width: 26, height: 21)
                        Text(LocalizedStringKey(tab.title)).font(.caption2.weight(.semibold))
                            .lineLimit(1).minimumScaleFactor(0.65)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(selected == tab ? Gild.accentForeground : Paper.ink)
                    .background(selected == tab ? Paper.ink.opacity(0.065) : .clear, in: Capsule())
                    .contentShape(Rectangle())
                }
                .allowsHitTesting(target)
                .accessibilityHidden(!target)
                .guideFocus(target, radius: 25)
                .guideCue(target ? tabPrompt(tab) : nil)
                .accessibilityLabel(LocalizedStringKey(tab.title))
                .accessibilityAddTraits(selected == tab ? .isSelected : [])
                .accessibilityIdentifier("guide.tab.\(index)")
            }
        }
        .buttonStyle(.plain).padding(5)
        .glassCircleFallback(shape: Capsule())
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func tabPrompt(_ tab: KlimaxTab) -> String {
        let title: String = switch tab {
        case .today: "Σήμερα"
        case .athosTV: "Άθως TV"
        case .logos: "Λόγος"
        case .prayer: "Προσευχή"
        case .profile: "Προφίλ"
        }
        let prefix = jump == nil ? tabMessage : nil
        return [prefix, "Πάτησε «\(title)» στην κάτω μπάρα."].compactMap { $0 }.joined(separator: " ")
    }

    private var topics: some View {
        NavigationStack {
            List {
                ForEach(KlimaxTab.allCases, id: \.self) { tab in
                    Section(LocalizedStringKey(tab.title)) {
                        ForEach(GuideTopic.allCases.filter { $0.tab == tab }) { topic in
                            Button {
                                showingTopics = false
                                jump = topic
                            } label: {
                                HStack {
                                    Label(topic.title, systemImage: topic.symbol)
                                    Spacer()
                                    if path.completed.contains(topic) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(LogosReadingPalette.saints)
                                            .accessibilityLabel("Ολοκληρώθηκε")
                                    }
                                }
                                .foregroundStyle(Paper.ink)
                            }
                            .accessibilityIdentifier("guide.jump.\(topic.id)")
                        }
                    }
                }
            }
            .navigationTitle("Ενότητες ξενάγησης")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Κλείσιμο") { showingTopics = false }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if case .exercise = path.current {
                    Button("Παράλειψη αυτής της ενότητας") {
                        showingTopics = false
                        jump = nil
                        advance(credit: false)
                    }
                    .accessibilityIdentifier("guide.skip")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 54)
                    .background(.regularMaterial)
                }
            }
        }
    }

    private var completion: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image("OrthodoxWordmark").resizable().renderingMode(.template).scaledToFit()
                    .frame(maxWidth: 154).accessibilityLabel("Orthodox Plus")
                WelcomeLandscape()
                Text("Καλή αρχή!")
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                Text("Για να ξαναδείς οποιοδήποτε βήμα, πάτησε το ερωτηματικό στο «Προφίλ» και διάλεξε ενότητα.")
                    .multilineTextAlignment(.center).foregroundStyle(Paper.inkSoft)
                GuideButton(title: backToSetup == nil ? "Επιστροφή στο προφίλ" : "Μπες στο Orthodox+", action: finish)
                    .accessibilityIdentifier("guide.finish")
                if path.completed.count < GuideTopic.allCases.count {
                    Button("Δες τις υπόλοιπες ενότητες") { showingTopics = true }
                        .frame(minHeight: 44)
                }
            }.padding(26)
        }
    }
}

/// A consistent short cue next to the controls the reader is trying.
struct GuideHint: View {
    let title: String
    let detail: String
    init(_ title: String, _ detail: String) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "hand.tap.fill").font(.body.weight(.medium))
                .foregroundStyle(Gild.accentForeground)
                .frame(width: 34, height: 34)
                .background(Gild.accentForeground.opacity(0.08), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).lineSpacing(2).foregroundStyle(Paper.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Paper.ink)
        .padding(12)
        .modifier(LogosReadingSurface(tint: Gild.accentForeground, cornerRadius: 19))
        .accessibilityElement(children: .combine)
    }
}

extension View {
    func guideTarget(_ topic: GuideTopic, path: GuidePath) -> some View {
        let suggested = path.suggested(in: topic.tab) == topic
        let done = path.completed.contains(topic)
        return self
        .allowsHitTesting(suggested)
        .accessibilityHidden(!suggested)
        .guideFocus(suggested, radius: 23)
        .accessibilityValue(Text(done ? "Ολοκληρώθηκε" : ""))
        .accessibilityIdentifier("guide.open.\(topic.id)")
    }
}

// Local navigation (book → chapter → verse, etc.) takes priority over
// leaving the current activity. Nothing is retained after the child goes away.
private struct GuideLocalBack: PreferenceKey {
    static var defaultValue: (() -> Void)? { nil }
    static func reduce(value: inout (() -> Void)?, nextValue: () -> (() -> Void)?) {
        value = nextValue() ?? value
    }
}

extension View {
    func guideBack(enabled: Bool, action: @escaping () -> Void) -> some View {
        preference(key: GuideLocalBack.self, value: enabled ? action : nil)
    }
}

private struct GuideTabRequest: PreferenceKey {
    static var defaultValue: KlimaxTab? { nil }
    static func reduce(value: inout KlimaxTab?, nextValue: () -> KlimaxTab?) {
        value = nextValue() ?? value
    }
}

private struct GuideTabMessage: PreferenceKey {
    static var defaultValue: String? { nil }
    static func reduce(value: inout String?, nextValue: () -> String?) {
        value = nextValue() ?? value
    }
}

private extension EnvironmentValues {
    @Entry var guideNavigation = GuidePath()
}

/// For a change of section, the action is the actual tab at the bottom.
/// For a local return, label the destination instead of a generic "next".
struct GuideContinue: View {
    var enabled = true
    var message: String? = nil
    let action: () -> Void
    @Environment(\.guideNavigation) private var path

    var body: some View {
        if enabled {
            if let tab = path.next.tab, tab != path.current.tab {
                Color.clear.frame(height: 1)
                    .preference(key: GuideTabRequest.self, value: tab)
                    .preference(key: GuideTabMessage.self, value: message)
                    .accessibilityHidden(true)
            } else {
                GuideButton(title: title, action: action)
                    .guideFocus(true, radius: 26)
                    .guideCue(message)
            }
        }
    }

    private var title: LocalizedStringKey {
        switch path.next {
        case .library: "Επιστροφή στον Λόγο"
        case .profile, .album: "Επιστροφή στο Προφίλ"
        case .finish: "Τέλος ξενάγησης"
        case .exercise: "Συνέχεια"
        }
    }
}

// Each screen marks the actual controls. Anchors follow their layout as
// content scrolls or reflows. The mask only consumes touches outside them.
private struct GuideFocus {
    let bounds: Anchor<CGRect>
    let radius: CGFloat
}

private struct GuideFocusKey: PreferenceKey {
    struct Value {
        var targets: [GuideFocus] = []
        var cue: String?
    }
    static var defaultValue: Value { .init() }
    static func reduce(value: inout Value, nextValue: () -> Value) {
        let next = nextValue()
        value.targets.append(contentsOf: next.targets)
        if let cue = next.cue { value.cue = cue }
    }
}

extension View {
    func guideFocus(_ active: Bool, radius: CGFloat = 18) -> some View {
        anchorPreference(key: GuideFocusKey.self, value: .bounds) {
            .init(targets: active ? [GuideFocus(bounds: $0, radius: radius)] : [])
        }
    }

    func guideCue(_ text: String?) -> some View {
        transformPreference(GuideFocusKey.self) { value in
            if let text { value.cue = text }
        }
    }

    @ViewBuilder func guideCanvas(enabled: Bool = true) -> some View {
        if enabled {
            overlayPreferenceValue(GuideFocusKey.self) { value in
                if !value.targets.isEmpty {
                    GeometryReader { proxy in
                        let bounds = CGRect(origin: .zero, size: proxy.size)
                        let spots = value.targets.compactMap { target -> GuideShade.Spot? in
                            let rect = proxy[target.bounds].insetBy(dx: -3, dy: -3).intersection(bounds)
                            guard rect.width > 2, rect.height > 2 else { return nil }
                            return .init(rect: rect, radius: target.radius)
                        }
                        if !spots.isEmpty {
                            let mask = GuideShade(spots: spots, bottomInset: proxy.safeAreaInsets.bottom)
                            mask.fill(.black.opacity(0.50), style: FillStyle(eoFill: true))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                            // With several cutouts SwiftUI can treat the second
                            // opening as solid. Block only the surrounding strips.
                            let blocked = mask.blockedAreas(in: bounds)
                            ForEach(blocked.indices, id: \.self) { i in
                                let area = blocked[i]
                                Color.clear
                                    .frame(width: area.width, height: area.height)
                                    .contentShape(Rectangle())
                                    .onTapGesture {}
                                    .position(x: area.midX, y: area.midY)
                                    .accessibilityHidden(true)
                            }
                            ForEach(spots.indices, id: \.self) { i in
                                let spot = spots[i]
                                RoundedRectangle(cornerRadius: spot.radius, style: .continuous)
                                    .strokeBorder(.white.opacity(0.94), lineWidth: 2)
                                    .shadow(color: Color.black.opacity(0.22), radius: 4)
                                    .frame(width: spot.rect.width, height: spot.rect.height)
                                    .position(x: spot.rect.midX, y: spot.rect.midY)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                            if let text = value.cue {
                                GuidePrompt(text: text, spots: spots, bounds: bounds)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                }
            }
            .transformPreference(GuideFocusKey.self) { $0 = .init() }
        } else {
            self
        }
    }
}

private struct GuideShade: Shape {
    struct Spot {
        var rect: CGRect
        var radius: CGFloat
    }
    let spots: [Spot]
    let bottomInset: CGFloat

    func blockedAreas(in bounds: CGRect) -> [CGRect] {
        spots.reduce([bounds]) { remaining, hole in
            remaining.flatMap { area -> [CGRect] in
                let cut = area.intersection(hole.rect)
                guard !cut.isNull else { return [area] }
                return [
                    CGRect(x: area.minX, y: area.minY, width: area.width, height: cut.minY - area.minY),
                    CGRect(x: area.minX, y: cut.maxY, width: area.width, height: area.maxY - cut.maxY),
                    CGRect(x: area.minX, y: cut.minY, width: cut.minX - area.minX, height: cut.height),
                    CGRect(x: cut.maxX, y: cut.minY, width: area.maxX - cut.maxX, height: cut.height)
                ].filter { !$0.isEmpty }
            }
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + bottomInset))
        for spot in spots {
            path.addRoundedRect(in: spot.rect, cornerSize: CGSize(width: spot.radius, height: spot.radius),
                                style: .continuous)
        }
        return path
    }
}

private struct GuidePrompt: View {
    let text: String
    let spots: [GuideShade.Spot]
    let bounds: CGRect
    @AccessibilityFocusState private var announced: Bool

    private var gap: ClosedRange<CGFloat> {
        // Find free space even if Back is at the top and the primary action
        // is near the bottom of the screen.
        let ordered = spots.map(\.rect).sorted { $0.minY < $1.minY }
        var top = bounds.minY
        var gaps = [ClosedRange<CGFloat>]()
        for rect in ordered {
            if rect.minY > top { gaps.append(top...rect.minY) }
            top = max(top, rect.maxY)
        }
        if top < bounds.maxY { gaps.append(top...bounds.maxY) }
        return gaps.max { $0.upperBound - $0.lowerBound < $1.upperBound - $1.lowerBound } ?? 0...0
    }

    var body: some View {
        let gap = self.gap
        let above = gap.upperBound < bounds.maxY
        let available = gap.upperBound - gap.lowerBound - 24
        if available > 45 {
            HStack(alignment: .center, spacing: 11) {
                Image(systemName: "hand.tap.fill").font(.title3)
                    .foregroundStyle(Gild.accentForeground)
                    .accessibilityHidden(true)
                Text(text)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Paper.ink)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(2)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 16).padding(.vertical, 13)
            .background(Paper.card, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            .shadow(color: .black.opacity(0.13), radius: 10, y: 3)
            .frame(maxWidth: min(375, max(1, bounds.width - 30)), maxHeight: available,
                   alignment: above ? .bottom : .top)
            .position(x: bounds.midX, y: above ? gap.upperBound - 16 - available / 2 : gap.lowerBound + 16 + available / 2)
            .accessibilityElement(children: .combine)
            .accessibilityFocused($announced)
            .onChange(of: text, initial: true) { announced = true }
        }
    }
}
