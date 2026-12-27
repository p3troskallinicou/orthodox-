//
//  ChapterReadingView.swift
//  Klimax
//
//  The original Greek is the sole source for reading, searching and sharing.
//

import SwiftUI
import UIKit

private struct ScriptureScrollMetrics: Equatable {
    var offsetY: CGFloat
    var contentHeight: CGFloat
    var containerHeight: CGFloat
}

// The first scroller on a chapter with commentary is the horizontal pager.
// Point the system tab bar at the visible page's vertical scroll view instead.
@available(iOS 26.0, *)
struct ChapterScrollSource: UIViewRepresentable {
    let active: Bool

    func makeUIView(context: Context) -> Marker {
        let marker = Marker()
        marker.isUserInteractionEnabled = false
        return marker
    }

    func updateUIView(_ view: Marker, context: Context) {
        guard view.active != active else { return }
        view.active = active
        view.updateSource()
    }

    static func dismantleUIView(_ view: Marker, coordinator: ()) {
        view.active = false
        view.disconnect()
    }

    final class Marker: UIView {
        var active = false
        private weak var owner: UIViewController?
        private weak var source: UIScrollView?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            updateSource()
        }

        func updateSource() {
            guard active, window != nil else { disconnect(); return }
            // Wait for both new pages to be installed. Otherwise the second
            // scroll view can replace the selection when changing chapters.
            DispatchQueue.main.async { [weak self] in self?.connect() }
        }

        private func connect() {
            guard active, window != nil else { return }
            var responder = next
            var vertical: UIScrollView?
            while let current = responder {
                if vertical == nil { vertical = current as? UIScrollView }
                if let controller = current as? UIViewController, let vertical {
                    controller.setContentScrollView(vertical, for: .bottom)
                    owner = controller
                    source = vertical
                    return
                }
                responder = current.next
            }
        }

        func disconnect() {
            if let owner, let source, owner.contentScrollView(for: .bottom) === source {
                owner.setContentScrollView(nil, for: .bottom)
            }
            owner = nil
            source = nil
        }
    }
}

private func chapterSearchKey(_ text: String) -> String {
    let folded = text
        .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el"))
        .lowercased()
        .replacingOccurrences(of: "ς", with: "σ")

    var out = ""
    var lastWasSpace = false
    for ch in folded {
        if ch.isLetter || ch.isNumber {
            out.append(ch)
            lastWasSpace = false
        } else if !lastWasSpace {
            out.append(" ")
            lastWasSpace = true
        }
    }
    return out.trimmingCharacters(in: .whitespacesAndNewlines)
}

// The reader owns its position even when the controls move into the tab bar.
@Observable final class ScriptureChapterNavigation {
    var route: ChapterRoute
    var showChapters = false

    init(_ route: ChapterRoute) { self.route = route }
}

extension EnvironmentValues {
    @Entry var chapterDock: Binding<ScriptureChapterNavigation?>? = nil
    @Entry var chapterDockAvailable = false
}

struct ScriptureChapterBar: View {
    @Environment(\.locale) private var locale
    let navigation: ScriptureChapterNavigation
    @Environment(ScriptureStore.self) private var store

    var body: some View {
        let route = navigation.route
        let number = route.chapterNumber
        let count = store.book(id: route.bookID)?.chapters.count ?? 0
        HStack(spacing: 0) {
            arrow("chevron.left", label: "Προηγούμενο κεφάλαιο", enabled: number > 1) {
                navigation.route.chapterNumber -= 1
            }
            Button {
                navigation.showChapters = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "square.grid.2x2").font(.system(size: 13))
                    Text("Κεφάλαιο \(number)")
                        .font(.system(size: 15, design: .serif))
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Κεφάλαιο \(number)")
            .accessibilityHint("Επιλογή κεφαλαίου")
            arrow("chevron.right", label: "Επόμενο κεφάλαιο", enabled: number < count) {
                navigation.route.chapterNumber += 1
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 8).frame(height: 50)
    }

    private func arrow(_ icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .accessibilityLabel(locale.orthodox(label))
        .opacity(enabled ? 1 : 0.24)
        .disabled(!enabled)
    }
}

struct ChapterReadButton: View {
    let marked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Το διάβασα", systemImage: marked ? "checkmark.circle.fill" : "circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(marked ? Color.white : Gild.accentForeground)
                .padding(.horizontal, 22)
                .frame(minHeight: 46)
                .background(marked ? Gild.gold : Gild.accentForeground.opacity(0.09), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("scripture.markRead")
        .accessibilityAddTraits(marked ? .isSelected : [])
        .accessibilityHint("Η Συνέχεια θα ανοίγει στο επόμενο κεφάλαιο.")
        .sensoryFeedback(.success, trigger: marked) { !$0 && $1 }
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
    }
}

struct ChapterReadingView: View {
    @Environment(\.locale) private var locale
    @Environment(\.scriptureGuide) private var guide
    @State private var navigation: ScriptureChapterNavigation
    @State private var pendingVerse: Int?
    @State private var shortcutVerse: Int?
    private var route: ChapterRoute { navigation.route }
    init(route: ChapterRoute, initialVerse: Int? = nil, showsStudyShortcut: Bool = false) {
        _navigation = State(initialValue: ScriptureChapterNavigation(route))
        _pendingVerse = State(initialValue: initialVerse)
        _shortcutVerse = State(initialValue: showsStudyShortcut ? initialVerse : nil)
    }

    @Environment(ScriptureStore.self) private var store
    @Environment(\.chapterDock) private var chapterDock
    @Environment(\.chapterDockAvailable) private var chapterDockAvailable

    @AppStorage("scriptureFontSize") private var fontSize: Double = 21
    @State private var selectedVerse: Int? = nil
    @State private var isSearchExpanded = false
    @State private var query = ""
    @State private var searchResults: [Int] = []
    @State private var currentSearchIndex: Int?
    @State private var activeSearchVerse: Int?
    @State private var noteDraft: NotebookSourceNoteDraft?
    private enum Page: Hashable { case text, study }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: Page? = .text
    @State private var studyTarget: Int?
    @State private var returnVerse: Int?
    @FocusState private var searchFieldFocused: Bool

    // Honest reading completion: reached the end after a short dwell, or dwelt on
    // a chapter short enough not to need scrolling.
    @Environment(\.scenePhase) private var scenePhase
    @State private var activeReadingSeconds = 0
    @State private var readReachedBottom = false
    @State private var readContentFits = false
    @State private var readCounted = false
    @State private var collectedPrint = false

    private var book: Book?       { store.book(id: route.bookID) }
    private var chapter: Chapter? { store.chapter(route) }
    private var study: ScriptureStudy? {
        chapter.flatMap { ScriptureStudy.lookup(bookID: route.bookID, chapter: $0) }
    }

    private func show(_ destination: Page) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.32)) {
            page = destination
        }
    }

    // Both vertical scroll views stay mounted so a swipe back preserves the verse,
    // the study position and any explanations the reader has opened.
    @ViewBuilder private var readerPages: some View {
        if let study {
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    originalText
                        .containerRelativeFrame(.horizontal)
                        .id(Page.text)
                    ScriptureStudyView(study: study, fontSize: fontSize, target: $studyTarget, completion: completionButton,
                                       isVisiblePage: page == .study) { number in
                        selectedVerse = nil
                        returnVerse = number
                        show(.text)
                    }
                    .id(study.id)
                    .containerRelativeFrame(.horizontal)
                    .id(Page.study)
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden, axes: .horizontal)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .onChange(of: page) { _, value in
                if value == .study && isSearchExpanded { collapseSearch() }
            }
        } else {
            originalText
        }
    }

    private var originalText: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let book, let chapter {
                        versalHeader(book: book, chapter: chapter)
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(chapter.verses) { verse in
                                verseBlock(verse, book: book, chapter: chapter)
                            }
                        }
                        completionButton
                    } else {
                        Text("Αυτό το κεφάλαιο δεν είναι ακόμη διαθέσιμο.")
                            .font(.system(size: 16, design: .serif))
                            .foregroundStyle(Paper.inkMute).padding(.top, 60)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 4)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    if #available(iOS 26.0, *), study != nil {
                        ChapterScrollSource(active: page != .study)
                    }
                }
            }
            // Give each new chapter its own vertical scroller, just as the study
            // page does. Paging sideways still preserves both reading positions.
            .id(route)
            .onChange(of: guide?.wrappedValue, initial: true) { _, step in
                if step == .verse || step == .summary {
                    selectedVerse = step == .summary ? 1 : nil
                    proxy.scrollTo("verse-1", anchor: .center)
                }
            }
            .onChange(of: chapter?.number, initial: true) { _, number in
                guard number != nil, let pendingVerse else { return }
                self.pendingVerse = nil
                activeSearchVerse = pendingVerse
            }
            .onChange(of: returnVerse) { _, number in
                guard let number else { return }
                proxy.scrollTo("verse-\(number)", anchor: .top)
                returnVerse = nil
            }
            .onChange(of: activeSearchVerse) { _, verse in
                guard let verse else { return }
                let focusShortcut = verse == shortcutVerse && !isSearchExpanded && study != nil
                withAnimation(.easeInOut(duration: 0.22)) {
                    if focusShortcut {
                        // Anchor the button itself so a long verse cannot push it behind the toolbar.
                        proxy.scrollTo("study-\(verse)", anchor: UnitPoint(x: 0.5, y: 0.22))
                    } else {
                        proxy.scrollTo("verse-\(verse)", anchor: .center)
                    }
                }
            }
            .onScrollGeometryChange(for: ScriptureScrollMetrics.self) { geo in
                ScriptureScrollMetrics(
                    offsetY: geo.contentOffset.y,
                    contentHeight: geo.contentSize.height,
                    containerHeight: geo.containerSize.height
                )
            } action: { _, m in
                let distanceToBottom = m.contentHeight - (m.offsetY + m.containerHeight)
                readReachedBottom = distanceToBottom <= max(60, m.containerHeight * 0.10)
                readContentFits = m.contentHeight <= m.containerHeight + 1
            }
        }
    }

    var body: some View {
        @Bindable var navigation = navigation
        readerPages
        .onChange(of: guide?.wrappedValue, initial: true) { _, step in
            if let step {
                page = step == .verse || step == .summary ? .text : .study
            }
        }
        .onChange(of: route) { _, _ in
            shortcutVerse = nil
            studyTarget = nil
            returnVerse = nil
            selectedVerse = nil
            collapseSearch()
            recordPosition()
        }
        .onChange(of: study?.id) { _, id in
            if id == nil { page = .text }
        }
        .background(Paper.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(page == .study)
        .toolbar {
            if page == .study {
                ToolbarItem(placement: .topBarLeading) {
                    Button { show(.text) } label: {
                        Image(systemName: "chevron.left").font(.body.bold())
                    }
                    .accessibilityLabel("Πίσω στο κείμενο")
                    .accessibilityIdentifier("scripture.study.back")
                }
            }
            ToolbarItem(placement: .principal) {
                if let book {
                    Text(locale.bibleBookName(book))
                        .font(.system(size: 16, weight: .regular, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        // Numbered books carry their distinguishing Α΄, Β΄, etc. at the end.
                        .truncationMode(book.id.first?.isNumber == true ? .middle : .tail)
                        .foregroundStyle(Paper.ink)
                }
            }
            ReaderToolbar(fontSize: guide == nil ? $fontSize : .constant(fontSize),
                          searchLabel: "Εύρεση στο κεφάλαιο",
                          search: isSearchExpanded || page == .study ? nil : expandSearch)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if isSearchExpanded {
                inlineSearchBar
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.84), value: isSearchExpanded)
        .safeAreaInset(edge: .bottom) {
            if !chapterDockAvailable || chapterDock == nil {
                ScriptureChapterBar(navigation: navigation)
                    .allowsHitTesting(guide == nil).accessibilityHidden(guide != nil)
                    .klimaxLiquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous), interactive: false)
                    .padding(.horizontal, 16).padding(.bottom, 6)
            }
        }
        .sheet(isPresented: $navigation.showChapters) { chapterJumpSheet }
        .sheet(item: $noteDraft) { draft in
            NotebookSourceNoteSheet(draft: draft)
                .presentationDetents([.medium, .large])
        }
        .onAppear {
            guard guide == nil else { return }
            chapterDock?.wrappedValue = navigation
            recordPosition()
        }
        .onDisappear {
            // A second widget link can install a new reader before this one disappears.
            if chapterDock?.wrappedValue === navigation { chapterDock?.wrappedValue = nil }
        }
        .task(id: route) {
            guard guide == nil else { return }
            activeReadingSeconds = 0
            collectedPrint = false
            readCounted = false
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled || readCounted { break }
                guard scenePhase == .active, noteDraft == nil, page == .text,
                      !navigation.showChapters, !isSearchExpanded,
                      let chapter, !chapter.verses.isEmpty else { continue }
                activeReadingSeconds += 1
                let elapsed = activeReadingSeconds
                let byScroll = readReachedBottom && elapsed >= 10
                let byDwell = readContentFits && elapsed >= 15
                if byScroll || byDwell {
                    creditReading()
                    break
                }
            }
        }
        .overlay(alignment: .top) {
            if collectedPrint {
                Label("Το εξώφυλλο προστέθηκε στη συλλογή σου", systemImage: "book.closed")
                    .font(.subheadline.weight(.semibold)).padding(12)
                    .background(.regularMaterial, in: Capsule()).padding(8)
                    .allowsHitTesting(false)
                    .task {
                        try? await Task.sleep(for: .seconds(3))
                        if !Task.isCancelled { collectedPrint = false }
                    }
            }
        }
    }

    // Both reading pages share one bookmark. Moving it doesn't navigate away
    // from the text or award a second goal credit after automatic tracking.
    private var completionButton: ChapterReadButton {
        ChapterReadButton(marked: store.lastMarkedChapter == route) {
            guard guide == nil else { return }
            store.markRead(route)
            creditReading()
        }
    }

    private func creditReading() {
        guard guide == nil, !readCounted else { return }
        readCounted = true
        StreakStore.shared.record(.scripture, itemID: "\(route.bookID):\(route.chapterNumber)")
        if let book, let print = ScripturePrint(book) {
            collectedPrint = PersonalCollectionStore.shared.collectFinishedBooks(
                [print], readings: StreakStore.shared.completedScriptureChapters)
        }
    }

    // MARK: - Versal header

    private func versalHeader(book: Book, chapter: Chapter) -> some View {
        VStack(spacing: 6) {
            #if GREEK_ONLY
            Text("ΚΕΦΑΛΑΙΟ")
                .font(.system(size: 11, weight: .semibold)).tracking(3)
                .foregroundStyle(Paper.inkMute)
            #else
            Text(AppLanguage.english.locale.bibleBookName(book).uppercased())
                .font(.system(size: 11, weight: .semibold)).tracking(3)
                .foregroundStyle(Paper.inkMute)
            #endif
            Text("\(chapter.number)")
                .font(.system(size: 70, weight: .regular, design: .serif))
                .foregroundStyle(Paper.gold)
                .lineLimit(1)
            if study != nil {
                studyButton()
            } else {
                Capsule().fill(Paper.hairline).frame(width: 110, height: 1).padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 18).padding(.bottom, 18)
    }

    private func studyButton(passage: ScriptureStudy.Passage? = nil) -> some View {
        let target = guide?.wrappedValue == .summary && passage?.start == 1
        return Button {
            if let guide {
                if target { guide.wrappedValue = .interpretation }
                return
            }
            studyTarget = passage?.start ?? 0
            show(.study)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "book.pages")
                Text(locale.orthodox("Σύνοψη & ερμηνεία") + (passage.map { " · \($0.rangeLabel)" } ?? ""))
                Image(systemName: "chevron.right").font(.caption.bold())
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(LogosReadingPalette.scripture)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .frame(minHeight: 44)
            .background(LogosReadingPalette.scripture.opacity(0.065), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Μπορείς επίσης να σύρεις προς τα αριστερά")
        .accessibilityIdentifier(target ? "guide.scripture.summary" : passage == nil ? "scripture.study" : "scripture.study.selected")
        .guideFocus(target, radius: 22)
    }

    // MARK: - Verse

    @ViewBuilder private func verseBlock(_ verse: Verse, book: Book, chapter: Chapter) -> some View {
        let selected = selectedVerse == verse.number
        let searchSelected = activeSearchVerse == verse.number
        let showShortcut = verse.number == shortcutVerse && !isSearchExpanded
        let passage = (selected || showShortcut) ? study?.passages.first {
            ($0.start...$0.end).contains(verse.number)
        } : nil
        VStack(alignment: .leading, spacing: 5) {
            if showShortcut, let passage {
                studyButton(passage: passage).frame(maxWidth: .infinity).padding(.bottom, 6)
                    .id("study-\(verse.number)")
            }
            if let guide {
                let target = guide.wrappedValue == .verse && verse.number == 1
                Button { guide.wrappedValue = .summary } label: { verseLine(verse) }
                    .buttonStyle(.plain)
                    .allowsHitTesting(target).accessibilityHidden(!target)
                    .accessibilityIdentifier("guide.scripture.verse.\(verse.number)")
                    .guideFocus(target, radius: 10)
            } else {
                verseLine(verse)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedVerse = selected ? nil : verse.number
                        }
                    }
            }
            if selected {
                verseActions(verse, book: book, chapter: chapter)
                    .allowsHitTesting(guide == nil).accessibilityHidden(guide != nil)
                if !showShortcut, let passage {
                    studyButton(passage: passage)
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                }
            }
        }
        .padding(.vertical, 4).padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? Paper.gold.opacity(0.09) : (searchSelected ? Paper.gold.opacity(0.16) : .clear))
        )
        .id("verse-\(verse.number)")
    }

    private func verseLine(_ verse: Verse) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(String(verse.number))
                .font(.system(size: 12, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.gold)
                .frame(minWidth: 18, alignment: .trailing)
                .baselineOffset(2)
            Text(verse.ancient)
                .font(.system(size: fontSize, design: .serif))
                .foregroundStyle(Paper.ink)
                .lineSpacing(7)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func verseActions(_ verse: Verse, book: Book, chapter: Chapter) -> some View {
        let ref = "\(locale.isOrthodoxEnglish ? locale.bibleBookName(book) : book.titleGreek) \(chapter.number):\(verse.number)"
        let share = "«\(verse.ancient)»\n— \(ref)"
        return HStack(spacing: 7) {
            Button {
                UIPasteboard.general.string = share
                withAnimation { selectedVerse = nil }
            } label: { actionLabel("Αντιγραφή", "doc.on.doc") }

            ShareLink(item: share) { actionLabel("Κοινοποίηση", "square.and.arrow.up") }

            Button {
                noteDraft = makeVerseNoteDraft(verse, book: book, chapter: chapter)
                withAnimation { selectedVerse = nil }
            } label: { actionLabel("Σημείωση", "note.text.badge.plus") }
        }
        .padding(.top, 4)
        .padding(.leading, 22)
        .transition(.opacity)
    }

    private func makeVerseNoteDraft(_ verse: Verse, book: Book, chapter: Chapter) -> NotebookSourceNoteDraft {
        let reference = "\(book.titleGreek) \(chapter.number):\(verse.number)"
        return NotebookSourceNoteDraft(
            title: reference,
            category: .scripture,
            anchor: NotebookAnchor(
                kind: .scripture,
                title: reference,
                excerpt: verse.ancient,
                routeValue: "\(book.id):\(chapter.number)",
                startTime: nil
            )
        )
    }

    private func actionLabel(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold))
            Text(locale.orthodox(title))
                .font(.system(size: 11.5, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.62)
        }
        .foregroundStyle(Paper.gold)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .klimaxLiquidGlass(in: Capsule())
    }

    // MARK: - Find in chapter

    private var inlineSearchBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Paper.inkMute)

            TextField("Λέξη ή φράση", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(Paper.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($searchFieldFocused)
                .onChange(of: query) { _, _ in updateSearch() }

            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(matchCounter)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(searchResults.isEmpty ? Paper.inkMute : Paper.inkSoft)
                    .fixedSize()

                Button { moveMatch(by: -1) } label: {
                    Image(systemName: "chevron.up")
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .disabled(searchResults.isEmpty)

                Button { moveMatch(by: 1) } label: {
                    Image(systemName: "chevron.down")
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .disabled(searchResults.isEmpty)
            }

            Button { collapseSearch() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 26, height: 26)
                    .contentShape(Circle())
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Paper.inkSoft)
        .padding(.horizontal, 13)
        .frame(height: 44)
        .background(Paper.card, in: Capsule())
        .overlay(Capsule().stroke(Paper.hairline, lineWidth: 1))
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private var matchCounter: String {
        guard !searchResults.isEmpty, let currentSearchIndex else { return "0 / 0" }
        return "\(currentSearchIndex + 1) / \(searchResults.count)"
    }

    private func expandSearch() {
        withAnimation { isSearchExpanded = true }
        DispatchQueue.main.async { searchFieldFocused = true }
    }

    private func collapseSearch() {
        searchFieldFocused = false
        query = ""
        searchResults = []
        currentSearchIndex = nil
        activeSearchVerse = nil
        withAnimation { isSearchExpanded = false }
    }

    private func updateSearch() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let chapter, !trimmed.isEmpty else {
            searchResults = []
            currentSearchIndex = nil
            activeSearchVerse = nil
            return
        }

        let needle = chapterSearchKey(trimmed)
        searchResults = chapter.verses.compactMap { verse in
            chapterSearchKey(verse.ancient).contains(needle) ? verse.number : nil
        }
        currentSearchIndex = searchResults.isEmpty ? nil : 0
        activeSearchVerse = searchResults.first
    }

    private func moveMatch(by step: Int) {
        guard !searchResults.isEmpty else { return }
        let current = currentSearchIndex ?? 0
        let next = (current + step + searchResults.count) % searchResults.count
        currentSearchIndex = next
        activeSearchVerse = searchResults[next]
    }

    // MARK: - Chapter jump sheet

    private var chapterJumpSheet: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 6)
        return VStack(spacing: 0) {
            Capsule().fill(Paper.ink.opacity(0.18)).frame(width: 38, height: 5).padding(.top, 10).padding(.bottom, 14)
            Text(book.map { locale.bibleBookName($0) } ?? "")
                .font(.system(size: 21, weight: .regular, design: .serif))
                .foregroundStyle(Paper.ink)
            Text("ΜΕΤΑΒΑΣΗ ΣΕ ΚΕΦΑΛΑΙΟ")
                .font(.system(size: 10.5, weight: .semibold)).tracking(2)
                .foregroundStyle(Paper.inkMute).padding(.top, 2).padding(.bottom, 16)
            ScrollView {
                LazyVGrid(columns: cols, spacing: 10) {
                    ForEach(book?.chapters ?? []) { c in
                        let isCur = c.number == route.chapterNumber
                        let isRead = c.number < route.chapterNumber
                        Button {
                            navigation.route.chapterNumber = c.number
                            navigation.showChapters = false
                        } label: {
                            Text("\(c.number)")
                                .font(.system(size: 16, weight: .regular, design: .serif))
                                .foregroundStyle(isCur ? .white : (isRead ? Paper.gold : Paper.ink))
                                .minimumScaleFactor(0.6).lineLimit(1)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .aspectRatio(1, contentMode: .fit)
                                .background {
                                    if isCur {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Paper.gold)
                                    } else if isRead {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Paper.gold.opacity(0.11))
                                    }
                                }
                                .klimaxLiquidGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous), selected: isCur)
                        }
                        .buttonStyle(CalmCardStyle())
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .background(Paper.bg)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
    }

    // MARK: - Helpers

    private func recordPosition() {
        guard guide == nil else { return }
        ReadingState.record(bookID: route.bookID, chapter: route.chapterNumber)
    }
}
