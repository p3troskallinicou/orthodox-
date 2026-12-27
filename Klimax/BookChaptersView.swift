//
//  BookChaptersView.swift
//  Klimax
//
//  A book opens to a proper "book screen", not a wall of identical numbers:
//  a header that places the book, a one-tap Continue, and the chapters as a
//  table of contents — each row carries the chapter's opening words, so every
//  chapter has an identity. A Grid view stays one tap away for fast jumps in
//  long books (Psalms). Read chapters are tinted; the current one is marked.
//
//  Navigation contract is unchanged: each chapter pushes a `ChapterRoute`.
//

import SwiftUI

private enum ChapterState { case unread, read, current }

private func scriptureChapterSearchKey(_ text: String) -> String {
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

struct BookChaptersView: View {
    @Environment(\.locale) private var locale
    @Environment(\.scriptureGuide) private var guide
    @Namespace private var chapterZoom
    let book: Book
    @Environment(ScriptureStore.self) private var store

    @ObservedObject private var readings = StreakStore.shared
    @AppStorage("scriptureChapterViewMode")      private var viewMode = "list"   // "list" | "grid"
    @State private var query = ""

    @Environment(\.dynamicTypeSize) private var typeSize
    private var gridCols: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 11), count: typeSize.isAccessibilitySize ? 3 : 6)
    }

    private var nextChapter: Int? {
        guard store.lastMarkedChapter != nil, let next = store.continueReading(),
              next.bookID == book.id else { return nil }
        return next.chapterNumber
    }
    private var firstChapter: Int { book.chapters.first?.number ?? 1 }
    private var visibleChapters: [Chapter] {
        let needle = scriptureChapterSearchKey(query)
        guard !needle.isEmpty else { return book.chapters }
        return book.chapters.filter { chapter in
            if "\(chapter.number)".contains(needle) { return true }
            let chapterText = chapter.verses.map(\.ancient).joined(separator: " ")
            return scriptureChapterSearchKey(chapterText).contains(needle)
        }
    }

    @ViewBuilder var body: some View {
        if guide != nil {
            ScrollViewReader { reader in
                contents.task {
                    await Task.yield()
                    reader.scrollTo(1, anchor: .center)
                }
            }
        } else {
            contents
        }
    }

    private var contents: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Group {
                    continueCard
                    searchField
                    modePicker
                }
                .allowsHitTesting(guide == nil)
                .accessibilityHidden(guide != nil)
                if visibleChapters.isEmpty {
                    emptySearchState
                } else if guide == nil && viewMode == "grid" {
                    chapterGrid
                } else {
                    chapterList
                }
                Spacer(minLength: 28)
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
        }
        .background(AppAtmosphere().ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(locale.orthodox(sectionTitle)).font(.system(size: 10, weight: .semibold)).tracking(2)
                Spacer(minLength: 8)
                LogosOrthodoxCross().stroke(LogosObjectKind.foil, style: StrokeStyle(lineWidth: 1.5, lineCap: .round)).frame(width: 27, height: 38).accessibilityHidden(true)
            }.foregroundStyle(LogosObjectKind.foil)
            Text(locale.bibleBookName(book))
                .font(.system(size: 32, weight: .semibold, design: .serif))
                .foregroundStyle(LogosObjectKind.scripture.ink).fixedSize(horizontal: false, vertical: true)
            Text(locale.isOrthodoxEnglish ? "\(testament?.titleEnglish ?? "") · \(book.chapters.count) \(book.chapters.count == 1 ? "chapter" : "chapters")" : "\(testamentGreek.interfaceGreek) · \(book.chapters.count) κεφάλαια")
                .font(.subheadline).foregroundStyle(LogosObjectKind.scripture.secondaryInk)
        }
        .padding(.vertical, 24).padding(.leading, 30).padding(.trailing, 23).frame(maxWidth: .infinity, alignment: .leading)
        .modifier(LogosObjectSurface(kind: .scripture))
        .padding(.top, 12)
    }

    // MARK: Continue / Read primary action

    private var continueCard: some View {
        let resuming = guide == nil && nextChapter != nil
        let target = resuming ? (nextChapter ?? firstChapter) : firstChapter
        return NavigationLink { ChapterReadingView(route: ChapterRoute(bookID: book.id, chapterNumber: target)) } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(locale.orthodox(resuming ? "ΣΥΝΕΧΕΙΑ" : "ΑΝΑΓΝΩΣΗ"))
                        .font(.system(size: 10, weight: .semibold)).tracking(2.5)
                        .foregroundStyle(Paper.gold)
                    Text(resuming ? "\(locale.orthodox("Κεφάλαιο")) \(target)" : locale.orthodox("Από την αρχή"))
                        .font(.system(size: 21, weight: .regular, design: .serif))
                        .foregroundStyle(Paper.ink)
                }
                Spacer()
                ZStack {
                    Circle().fill(Paper.gold)
                    Image(systemName: "play.fill").font(.system(size: 14)).foregroundStyle(.white)
                }
                .frame(width: 40, height: 40)
                .shadow(color: Paper.gold.opacity(0.4), radius: 8, y: 3)
            }
            .padding(15)
            .modifier(YouCardSurface(cornerRadius: 22))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(Paper.gold)
                    .frame(width: 4).padding(.vertical, 12)
            }
        }
        .buttonStyle(CalmCardStyle())
        .padding(.top, 16)
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.8))
            TextField("Εύρεση στο βιβλίο…", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(Paper.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Paper.inkMute.opacity(0.5))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 12).padding(.horizontal, 14)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
        .padding(.top, 14)
    }

    private var emptySearchState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26))
                .foregroundStyle(Paper.gold.opacity(0.75))
            Text("Δεν βρέθηκε κεφάλαιο")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Paper.ink)
            Text("Δοκίμασε άλλη λέξη ή φράση.")
                .font(.footnote)
                .foregroundStyle(Paper.inkMute)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 34)
    }

    // MARK: List / Grid switch

    private var modePicker: some View {
        HStack(spacing: 5) {
            modeButton("Λίστα", "list")
            modeButton("Πλέγμα", "grid")
        }
        .padding(4)
        .background(Paper.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.top, 18).padding(.bottom, 6)
    }

    private func modeButton(_ title: String, _ value: String) -> some View {
        let selected = (guide == nil ? viewMode : "list") == value
        return Button { withAnimation(.easeInOut(duration: 0.18)) { viewMode = value } } label: {
            Text(locale.orthodox(title))
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(selected ? Paper.ink : Paper.inkMute)
                .frame(maxWidth: .infinity).padding(.vertical, 8)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Paper.card)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    // MARK: Table of contents (list)

    private var chapterList: some View {
        LazyVStack(spacing: 10) {
            ForEach(visibleChapters) { chapter in
                let row = TOCRow(number: chapter.number, incipit: chapter.verses.first?.ancient ?? "",
                                 state: guide == nil ? state(chapter.number) : .unread)
                if let guide {
                    let target = guide.wrappedValue == .chapter && chapter.number == 1
                    Button { guide.wrappedValue = .verse } label: { row }
                        .buttonStyle(CalmCardStyle())
                        .allowsHitTesting(target).accessibilityHidden(!target)
                        .accessibilityIdentifier("guide.scripture.chapter.\(chapter.number)")
                        .guideFocus(target, radius: 20)
                        .id(chapter.number)
                } else {
                    NavigationLink { ChapterReadingView(route: ChapterRoute(bookID: book.id, chapterNumber: chapter.number)) } label: { row }
                        .buttonStyle(CalmCardStyle())
                }
            }
        }
    }

    // MARK: Grid

    private var chapterGrid: some View {
        LazyVGrid(columns: gridCols, spacing: 11) {
            ForEach(visibleChapters) { chapter in
                NavigationLink {
                    ChapterReadingView(route: ChapterRoute(bookID: book.id, chapterNumber: chapter.number))
                        .cardZoom(from: chapter.number, in: chapterZoom)
                } label: {
                    GridCell(number: chapter.number, state: state(chapter.number))
                }
                .buttonStyle(CalmCardStyle())
                .cardZoomSource(chapter.number, in: chapterZoom)
            }
        }
        .padding(.top, 2)
    }

    // MARK: Helpers

    private func state(_ n: Int) -> ChapterState {
        if n == nextChapter { return .current }
        if readings.completedScriptureChapters[book.id]?.contains(n) == true { return .read }
        return .unread
    }

    private var testament: Testament? {
        store.testaments.first { $0.books.contains { $0.id == book.id } }
    }
    private var testamentGreek: String { testament?.titleGreek ?? "" }

    private var sectionTitle: String {
        let t = testament?.id ?? "ot"
        if t == "ot" {
            switch book.order {
            case 1...5:   return "ΠΕΝΤΑΤΕΥΧΟΣ"
            case 6...23:  return "ΙΣΤΟΡΙΚΑ"
            case 24...31: return "ΠΟΙΗΤΙΚΑ & ΣΟΦΙΑΣ"
            default:      return "ΠΡΟΦΗΤΕΣ"
            }
        } else {
            switch book.order {
            case 1...4:   return "ΕΥΑΓΓΕΛΙΑ"
            case 5:       return "ΠΡΑΞΕΙΣ"
            case 6...26:  return "ΕΠΙΣΤΟΛΕΣ"
            default:      return "ΑΠΟΚΑΛΥΨΙΣ"
            }
        }
    }
}

// MARK: - Table-of-contents row

private struct TOCRow: View {
    let number: Int
    let incipit: String
    let state: ChapterState

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(String(format: "%02d", number))
                .font(.system(size: 21, weight: .medium, design: .serif))
                .foregroundStyle(markFg)
                .frame(width: 44, height: 50)
                .background(markBg, in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Κεφάλαιο \(number)").font(.caption.weight(.semibold))
                    Spacer(minLength: 4)
                    if state == .current { Text("Συνεχίζεις εδώ").font(.caption2) }
                }.foregroundStyle(state == .current ? Gild.accentForeground : Paper.inkMute)
                Text(incipit)
                    .font(.system(size: 16, design: .serif)).lineSpacing(3)
                    .foregroundStyle(state == .read ? Paper.inkSoft : Paper.ink)
                    .lineLimit(2).multilineTextAlignment(.leading)
            }
        }
        .padding(15)
        .modifier(LogosReadingSurface(tint: state == .current ? LogosReadingPalette.scripture : .clear, cornerRadius: 20))
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }

    private var markFg: Color {
        switch state { case .current: return .white; case .read: return Paper.gold; case .unread: return Paper.ink }
    }
    private var markBg: Color {
        switch state { case .current: return Paper.gold; case .read: return Paper.gold.opacity(0.14); case .unread: return Paper.card }
    }
}

// MARK: - Grid cell

private struct GridCell: View {
    let number: Int
    let state: ChapterState

    var body: some View {
        Text("\(number)")
            .font(.system(size: 17, weight: .regular, design: .serif))
            .foregroundStyle(fg)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background {
                if state == .current {
                    RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Paper.gold)
                } else if state == .read {
                    RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Paper.gold.opacity(0.11))
                }
            }
            .background(Paper.card, in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(Paper.hairline, lineWidth: 0.7))
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private var fg: Color {
        switch state { case .current: return .white; case .read: return Paper.gold; case .unread: return Paper.ink }
    }
}
