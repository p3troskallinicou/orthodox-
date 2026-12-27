import SwiftUI

/// Opens the normal readers. Only those readers can move a bookmark or record a reading.
struct PlannerReadingShortcut: View {
    let source: GoalSource
    let completedIDs: Set<String>
    let style: PlannerShortcutStyle
    let openChapter: (ChapterRoute) -> Void
    let openStories: ([PatericStory]) -> Void
    let library: () -> Void

    @Environment(ScriptureStore.self) private var scripture
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var stories = ShortStoriesStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            switch source {
            case .scripture:
                if let route = scripture.continueReading(skipping: completedIDs),
                   let book = scripture.book(id: route.bookID),
                   let cover = ScripturePrint(book) {
                    let starting = scripture.lastMarkedChapter == nil && completedIDs.isEmpty
                    readingButton(
                        prompt: starting ? "Διάβασε" : "Συνέχισε από εδώ",
                        title: locale.bibleBookName(book),
                        detail: "\(locale.orthodox("Κεφάλαιο")) \(route.chapterNumber)",
                        action: { openChapter(route) }
                    ) {
                        BookPrintArtwork(book: cover)
                            .frame(width: 48, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                }
                libraryButton("Όλα τα βιβλία", symbol: "books.vertical")
            case .stories:
                let choices = stories.plannerStories(skipping: completedIDs)
                if let first = choices.first {
                    readingButton(
                        prompt: "Διάβασε την ιστορία",
                        title: first.theme?.interfaceGreek ?? locale.orthodox("Από το Γεροντικό"),
                        detail: first.father?.interfaceGreek,
                        action: { openStories(choices) }
                    ) {
                        Image(systemName: "quote.opening")
                            .font(.title2).foregroundStyle(LogosReadingPalette.stories)
                            .frame(width: 48, height: 64)
                            .modifier(LogosObjectSurface(kind: .manuscript))
                    }
                }
                libraryButton("Όλες οι ιστορίες", symbol: "square.stack")
            default:
                EmptyView()
            }
        }
        .buttonStyle(.plain)
    }

    private func readingButton<Cover: View>(
        prompt: LocalizedStringKey, title: String, detail: String?,
        action: @escaping () -> Void, @ViewBuilder cover: () -> Cover
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize {
                    cover().accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(prompt).font(.caption.weight(.semibold)).foregroundStyle(style.tint)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
                    if let detail, !detail.isEmpty {
                        Text(detail).font(.caption).foregroundStyle(Paper.inkSoft)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold)).foregroundStyle(style.tint)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("today.planner.activity.\(source.rawValue)")
    }

    private func libraryButton(_ title: LocalizedStringKey, symbol: String) -> some View {
        Button(action: library) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold)).foregroundStyle(style.tint)
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityIdentifier("today.planner.library.\(source.rawValue)")
    }
}

private extension ShortStoriesStore {
    func plannerStories(skipping completed: Set<String>) -> [PatericStory] {
        let remaining = daily(count: 3).filter { !completed.contains($0.id) }
        if !remaining.isEmpty { return remaining }
        // Larger goals can continue beyond the three stories featured on Today.
        return Array(stories.lazy.filter { !completed.contains($0.id) }.prefix(3))
    }
}
