import SwiftUI

/// The live Today pages own the controls. This value only selects the next
/// spotlight and tells the tour when navigation or an explicit save occurred.
struct TodayGuidance {
    var pickDate: (() -> Void)?
    var openGoals: ((Bool) -> Void)?
    var savedID: UUID?
    var onSave: ((StreakGoal) -> Void)?
}

extension EnvironmentValues {
    @Entry var todayGuidance: TodayGuidance? = nil
}

struct GuideToday: View {
    let directToGoals: Bool
    let openGoals: (Bool) -> Void
    @State private var picked = false

    var body: some View {
        NavigationStack {
            TodayView()
                .environment(\.todayGuidance, TodayGuidance(pickDate: picked || directToGoals ? nil : { picked = true },
                                                            openGoals: { _ in openGoals(picked) }))
        }
        .guideBack(enabled: picked) { picked = false }
    }
}

struct GuideGoal: View {
    let didComplete: () -> Void
    // Replaying the tour or reopening an interrupted welcome must never
    // prompt a second creation while the first goal is still active.
    @AppStorage("welcome.goal.id.v1") private var savedKey = ""
    @ObservedObject private var streaks = StreakStore.shared

    var body: some View {
        let saved = streaks.goals.first { $0.id.uuidString == savedKey }
        NavigationStack {
            TodayView(showPlanner: true)
                .environment(\.todayGuidance, TodayGuidance(savedID: saved?.id, onSave: { created in
                    savedKey = created.id.uuidString
                }))
        }
        .overlay(alignment: .bottom) {
            if saved != nil {
                GuideContinue(message: "Ο στόχος σου αποθηκεύτηκε.", action: didComplete)
                    .accessibilityIdentifier("guide.goal.next")
            }
        }
    }
}
