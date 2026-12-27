import SwiftUI

struct IconostasisTour {
    let choices: [SaintCollectionItem]
    let selection: [String]
    let save: ([SaintCollectionItem]) -> Void
}

/// The actual editor uses sample cards here. Its Save button returns a preview
/// to the profile without changing the reader’s shelf or their widgets.
struct GuideIconostasis: View {
    let didComplete: () -> Void
    @State private var choices: [SaintCollectionItem]?
    @State private var shelf: [SaintCollectionItem] = []
    @State private var preview = false

    var body: some View {
        Group {
            if preview {
                ScrollViewReader { reader in
                    ProfileView(tour: ProfileTour(target: .iconostasis, shelf: shelf))
                        .allowsHitTesting(false)
                        .onAppear { reader.scrollTo(GuideTopic.iconostasis, anchor: .center) }
                }
                .safeAreaInset(edge: .bottom) {
                    GuideContinue(message: "Έτσι θα φαίνεται το εικονοστάσι σου. Οι εικόνες της δοκιμής δεν αποθηκεύτηκαν.", action: didComplete)
                        .accessibilityIdentifier("guide.iconostasis.continue")
                        .padding(18)
                }
                .guideBack(enabled: true) { preview = false }
            } else if let choices {
                if choices.isEmpty {
                    ContentUnavailableView("Οι εικόνες δεν είναι διαθέσιμες", systemImage: "photo")
                    GuideContinue(action: didComplete)
                } else {
                    VirtualIconostasisEditor(tour: IconostasisTour(choices: choices, selection: shelf.map(\.id)) { selected in
                        shelf = selected
                        preview = true
                    })
                }
            } else {
                ProgressView("Φόρτωση εικόνων…")
            }
        }
        .task {
            guard choices == nil else { return }
            let samples = await GuideSaintSamples.load()
            guard !Task.isCancelled else { return }
            let ids: Set<String> = ["petros", "nektarios", "maria-aigyptia"]
            choices = samples.cards.filter { ids.contains($0.id) }
        }
    }
}
