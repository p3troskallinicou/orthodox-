import SwiftUI

struct GuideLibrary: View {
    let path: GuidePath
    let select: (GuideTopic) -> Void
    var suggested: GuideTopic { path.suggested(in: .logos) ?? .scripture }

    private var prompt: String {
        switch suggested {
        case .scripture: "Άνοιξε την «Αγία Γραφή» για να δεις πώς μελετάς έναν στίχο."
        case .saints: "Πάτησε «Άγιοι» για να βρεις τον βίο ενός Αγίου και το κουίζ του."
        case .sayings: "Πάτησε «Λόγοι Αγίων» για να κρατήσεις έναν λόγο στο σημειωματάριό σου."
        default: "Άνοιξε το «Γεροντικόν» για να ανακαλύψεις το νόημα μιας ιστορίας."
        }
    }

    var body: some View {
        ScrollViewReader { reader in
            LogosLibraryView(guide: self)
                .guideCue(prompt)
                .onChange(of: suggested, initial: true) { _, step in
                    reader.scrollTo(step, anchor: .center)
                }
        }
    }

    static func topic(for section: LogosSection) -> GuideTopic? {
        switch section {
        case .scripture: .scripture
        case .saints: .saints
        case .sayings: .sayings
        case .gerontikon: .story
        case .ladder: nil
        }
    }
}

struct GuidedSaying {
    @Binding var saved: NotebookNote?
}

struct GuideSayings: View {
    @Binding var note: NotebookNote?
    let didComplete: () -> Void
    var body: some View {
        NavigationStack {
            SaintSayingsView(topInset: 14)
                .navigationTitle("Λόγοι Αγίων")
                .navigationBarTitleDisplayMode(.inline)
                .environment(\.guidedSaying, GuidedSaying(saved: $note))
                .safeAreaInset(edge: .bottom) {
                    if note != nil {
                        GuideContinue(message: "Η σημείωση αποθηκεύτηκε στο «Προφίλ».", action: didComplete)
                            .accessibilityIdentifier("guide.sayings.continue")
                            .padding(18)
                    }
                }
        }
    }
}

extension EnvironmentValues {
    @Entry var guidedSaying: GuidedSaying?
    @Entry var guidedStory: Binding<Bool>?
}

struct GuideStory: View {
    let didComplete: () -> Void
    @State private var explored = false

    var body: some View {
        NavigationStack {
            ShortStoriesSectionView(topInset: 14)
                .navigationTitle("Γεροντικόν")
                .navigationBarTitleDisplayMode(.inline)
                .environment(\.guidedStory, $explored)
        }
        .overlay(alignment: .bottom) {
            if explored {
                GuideContinue(action: didComplete)
                    .accessibilityIdentifier("guide.story.continue")
            }
        }
    }
}
