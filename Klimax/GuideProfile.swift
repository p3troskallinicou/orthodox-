import SwiftUI

/// The profile uses its normal layout. Only the destinations belong to the tour.
struct ProfileTour {
    let target: GuideTopic?
    var select: (GuideTopic) -> Void = { _ in }
    var openCollection: () -> Void = {}
    var shelf: [SaintCollectionItem] = []
    var previewing: Bool { !shelf.isEmpty }
}

struct GuideProfile: View {
    let path: GuidePath
    let hasNote: Bool
    let select: (GuideTopic) -> Void
    let openCollection: () -> Void

    private var target: GuideTopic? { path.suggested(in: .profile) }

    private var prompt: String {
        switch target {
        case .notes: hasNote ? "Πάτησε «Σημειώσεις» για να βρεις τον λόγο που κράτησες." : "Άνοιξε τις «Σημειώσεις» για να βρεις ένα παράδειγμα."
        case .reminders: "Πάτησε «Ειδοποιήσεις» για να δοκιμάσεις μια υπενθύμιση."
        case .iconostasis: "Κάθε πλήρες κουίζ Αγίου ξεκλειδώνει μια εικόνα. Πάτησε «Δημιουργία» για να δοκιμάσεις το εικονοστάσι."
        default: "Διάλεξε τι θέλεις να δοκιμάσεις ξανά."
        }
    }

    var body: some View {
        ScrollViewReader { reader in
            ProfileView(tour: ProfileTour(target: target, select: select, openCollection: openCollection))
                .guideCue(prompt)
                .onChange(of: target, initial: true) { _, step in
                    if let step { reader.scrollTo(step, anchor: .center) }
                }
        }
    }
}

/// A note saved during the tour is read from the same notebook. If the reader
/// skipped that exercise, the example exists only while viewing these screens.
struct NotebookTour {
    let note: NotebookNote
    let open: () -> Void
    var category: NotebookCategory { note.category ?? .saintSayings }
}

struct GuideNote: View {
    @Binding var note: NotebookNote?
    let didComplete: () -> Void
    private enum Step { case home, category, detail }
    @State private var step = Step.home
    @State private var example: NotebookNote = {
        var sample = NotebookNote.blank(category: .saintSayings)
        sample.title = "Παράδειγμα σημείωσης"
        if let catalog = SaintSayingsCatalog.bundled, let saying = catalog.sayings.first {
            sample.anchors = [.saintSaying(saying, catalog: catalog)]
        }
        return sample
    }()

    var body: some View {
        let page = note ?? example
        NavigationStack {
            Group {
                switch step {
                case .home:
                    NotebookHomeView(tour: NotebookTour(note: page) { step = .category })
                        .guideCue("Πάτησε την κατηγορία «\((page.category ?? .saintSayings).title)».")
                case .category:
                    NotebookCategoryPages(category: page.category ?? .saintSayings,
                                          tour: NotebookTour(note: page) { step = .detail })
                        .guideCue(note == nil ? "Άνοιξε το παράδειγμα σημείωσης." : "Πάτησε τη σημείωση που αποθήκευσες.")
                case .detail:
                    NotebookRichNoteDetail(noteID: page.id, tourNote: page)
                        .allowsHitTesting(false)
                        .safeAreaInset(edge: .bottom) {
                            GuideContinue(action: didComplete)
                                .accessibilityIdentifier("guide.notes.next")
                                .padding(18)
                        }
                }
            }
        }
        .guideBack(enabled: step != .home) { step = step == .detail ? .category : .home }
    }
}

struct ReminderTour {
    @Binding var time: Date?
}

/// Exercise the real controls without requesting permission or scheduling anything.
struct GuideReminder: View {
    let didComplete: () -> Void
    @State private var time: Date?

    var body: some View {
        NavigationStack {
            NotificationSettingsView(tour: ReminderTour(time: $time))
                .safeAreaInset(edge: .bottom) {
                    if time != nil {
                        GuideContinue(action: didComplete)
                            .accessibilityIdentifier("guide.reminders.next")
                            .padding(18)
                    }
                }
                .guideCue(time == nil
                          ? "Άνοιξε τον διακόπτη «Γιορτές». Στη δοκιμή δεν θα σταλεί ειδοποίηση."
                          : "Αν θέλεις, πάτησε την ώρα για να την αλλάξεις. Μετά πάτησε το κουμπί στο κάτω μέρος.")
        }
        .guideBack(enabled: time != nil) { time = nil }
    }
}
