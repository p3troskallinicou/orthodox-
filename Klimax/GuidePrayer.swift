import SwiftUI

enum PrayerGuideStep: Int {
    case library, length, start, knot, pause, done

    var cue: String {
        switch self {
        case .library: "Άνοιξε το «Κομποσχοίνι»."
        case .length: "Η ευχή είναι για σένα. Διάλεξε 100 κόμπους για έναν κύκλο."
        case .start: "Πάτησε «Έναρξη προσευχής». Η δοκιμή δεν θα αποθηκευτεί."
        case .knot: "Πάτησε το κομποσχοίνι ή σύρε το προς τα κάτω για να μετρήσεις έναν κόμπο."
        case .pause: "Πάτησε παύση για να δεις πώς συνεχίζεις αργότερα από τον ίδιο κόμπο."
        case .done: ""
        }
    }
}

extension EnvironmentValues {
    @Entry var prayerGuide: Binding<PrayerGuideStep>?
}

/// Practice with the real controls and a private, memory-only rope.
struct GuidePrayer: View {
    let didComplete: () -> Void
    @State private var step: PrayerGuideStep = .library
    @State private var model = PrayerRopeStore(practice: true)
    @State private var focused = false

    var body: some View {
        NavigationStack {
            if step == .library {
                PrayerLibraryView()
            } else {
                PrayerRopeView(focused: $focused, practiceModel: model)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AppAtmosphere().ignoresSafeArea())
                    .navigationTitle("Κομποσχοίνι")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(focused ? .hidden : .visible, for: .navigationBar)
            }
        }
        .environment(\.prayerGuide, $step)
        .guideCue(step == .done ? nil : step.cue)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if step == .done {
                GuideContinue(message: "Με τη «Συνέχεια» επιστρέφεις στον ίδιο κόμπο.", action: didComplete)
                    .accessibilityIdentifier("guide.prayer.continue")
                    .padding(.horizontal, 20)
            }
        }
        .guideBack(enabled: step != .library) {
            guard let previous = PrayerGuideStep(rawValue: step.rawValue - 1) else { return }
            switch previous {
            case .length: model.draft.length = PrayerRopeDraft().length
            case .start: model.finish(); focused = false
            case .knot: model.restart(using: [])
            case .pause: model.setFocused(true); focused = true
            default: break
            }
            step = previous
        }
    }
}
