import SwiftUI

/// The regular queue starts playback if it is empty. Demonstrate its command
/// with the same menu, without interrupting an existing listening session.
@Observable final class GuidedAudio {
    var queued = false
}

extension EnvironmentValues {
    @Entry var guidedAudio: GuidedAudio?
}

struct GuideAthos: View {
    let didComplete: () -> Void
    @State private var mode = AthosMediaMode.television
    @State private var tour = GuidedAudio()

    var body: some View {
        NavigationStack {
            AthosTVView(mediaMode: $mode)
                .environment(\.guidedAudio, tour)
        }
        .guideBack(enabled: mode == .audio) {
            tour.queued = false
            mode = .television
        }
        .overlay(alignment: .bottom) {
            if tour.queued {
                GuideContinue(message: "Έτσι βάζεις μια ομιλία στην ουρά. Στη δοκιμή δεν ξεκινά ο ήχος.", action: didComplete)
            }
        }
    }
}
