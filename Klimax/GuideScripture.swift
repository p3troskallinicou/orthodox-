import SwiftUI

enum ScriptureGuideStep: Int {
    case testament, gospel, chapter, verse, summary, interpretation, read, done

    var cue: String {
        switch self {
        case .testament: "Για να βρεις τα Ευαγγέλια, επίλεξε «Καινή Διαθήκη»."
        case .gospel: "Άνοιξε το «Κατά Ιωάννην»."
        case .chapter: "Διάλεξε το πρώτο κεφάλαιο."
        case .verse: "Πάτησε τον πρώτο στίχο για να δεις τις επιλογές του."
        case .summary: "Πάτησε «Σύνοψη & ερμηνεία» για να δεις το νόημα στα νέα ελληνικά."
        case .interpretation: "Κάτω από τη σύνοψη πάτησε «Ερμηνεία»."
        case .read: "Διάβασε το σχόλιο του αγίου Ιωάννη του Χρυσοστόμου. Πάτησε ξανά «Ερμηνεία» για να το κλείσεις."
        case .done: ""
        }
    }
}

extension EnvironmentValues {
    @Entry var scriptureGuide: Binding<ScriptureGuideStep>?
}

/// The same library, contents, reader and study pages as Λόγος.
/// The practice route is local and the reader skips all tracking.
struct GuideScripture: View {
    let didComplete: () -> Void
    @Environment(ScriptureStore.self) private var store
    @State private var step: ScriptureGuideStep = .testament
    @State private var prepared = false
    private let route = ChapterRoute(bookID: "john", chapterNumber: 1)

    var body: some View {
        Group {
            if !prepared || (store.bible == nil && store.loadError == nil) {
                ProgressView("Άνοιγμα Αγίας Γραφής")
            } else if let book = store.book(id: route.bookID),
                      let chapter = store.chapter(route),
                      ScriptureStudy.lookup(bookID: book.id, chapter: chapter) != nil {
                NavigationStack {
                    switch step {
                    case .testament, .gospel:
                        LogosSectionDestination(section: .scripture)
                    case .chapter:
                        BookChaptersView(book: book)
                    case .verse, .summary, .interpretation, .read, .done:
                        ChapterReadingView(route: route)
                    }
                }
                .environment(\.scriptureGuide, $step)
                .guideCue(step == .done ? nil : step.cue)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if step == .done { next }
                }
                .guideBack(enabled: step != .testament) {
                    if let previous = ScriptureGuideStep(rawValue: step.rawValue - 1) { step = previous }
                }
            } else {
                VStack {
                    ContentUnavailableView("Το απόσπασμα δεν είναι διαθέσιμο", systemImage: "book.closed")
                    next
                }.padding(20)
            }
        }
        .task {
            await ScriptureStudy.prepareForReading()
            prepared = true
        }
    }

    private var next: some View {
        GuideContinue(action: didComplete)
            .accessibilityIdentifier("guide.scripture.continue")
            .padding(.horizontal, 20)
    }
}
