//
//  ScriptureLibraryView.swift
//  Klimax
//
//  The front door to Scripture, redesigned for fast navigation across 79 books:
//  a search field, a "Continue" card and "Recent" row for the 90% case, an
//  Old/New Testament selector, and books grouped under their traditional
//  sections as compact two-column rows — instead of one long scroll of cards.
//
//  Navigation contract is unchanged: tapping a book pushes `Book`
//  (→ BookChaptersView); the Continue card pushes a `ChapterRoute`
//  (→ ChapterReadingView). RootView needs no edits.
//

import SwiftUI

// MARK: - Tiny reading-history store (shared with the reader)
//
// Backed by UserDefaults so it survives launches and, being @AppStorage-keyed,
// refreshes the Library automatically when the reader records a new position.
// This becomes real per-chapter progress (SwiftData/CloudKit) later.
enum ReadingState {
    static let lastBookKey    = "rs.lastBookID"
    static let lastChapterKey = "rs.lastChapter"
    static let recentsKey     = "rs.recentBookIDs"   // comma-separated ids

    static func record(bookID: String, chapter: Int) {
        let d = UserDefaults.standard
        d.set(bookID, forKey: lastBookKey)
        d.set(chapter, forKey: lastChapterKey)
        var ids = (d.string(forKey: recentsKey) ?? "")
            .split(separator: ",").map(String.init)
            .filter { $0 != bookID }
        ids.insert(bookID, at: 0)
        d.set(ids.prefix(8).joined(separator: ","), forKey: recentsKey)
    }
}

struct ScriptureLibraryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.scriptureGuide) private var guide
    @Namespace private var bookZoom
    var topInset: CGFloat = 82
    var showsHeading = true
    @Environment(ScriptureStore.self) private var store

    @AppStorage(ReadingState.lastBookKey)    private var lastBookID = ""
    @AppStorage(ReadingState.recentsKey)     private var recentsCSV = ""

    @State private var testamentID = ""        // resolved on appear
    @State private var query = ""
    @State private var search = ScriptureSearch()

    @Environment(\.dynamicTypeSize) private var typeSize
    private var cols: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    @ViewBuilder var body: some View {
        if let guide {
            ScrollViewReader { reader in
                library
                    .onChange(of: guide.wrappedValue, initial: true) { _, step in
                        testamentID = step == .testament ? "ot" : "nt"
                    }
                    .task(id: testamentID) {
                        await Task.yield()
                        guard !Task.isCancelled else { return }
                        if testamentID == "nt" { reader.scrollTo("john", anchor: .center) }
                        else { reader.scrollTo("testament", anchor: .center) }
                    }
            }
        } else {
            library
        }
    }

    private var library: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                if showsHeading { header.logosBlockRise(0) }
                searchField
                    .allowsHitTesting(guide == nil).accessibilityHidden(guide != nil)
                    .logosBlockRise(1)

                if store.isLoading && store.testaments.isEmpty {
                    ProgressView().tint(Paper.gold)
                        .frame(maxWidth: .infinity).padding(.top, 60)
                } else if !query.isEmpty {
                    searchResults
                        .logosBlockRise(2)
                } else {
                    if guide == nil, let card = continueTarget {
                        continueCard(card.0, card.1)
                            .logosBlockRise(2)
                    }
                    if guide == nil { recentsRow.logosBlockRise(3) }
                    testamentBar.id("testament")
                        .logosBlockRise(4)
                    if testamentID == "ot" {
                        HStack(spacing: 14) {
                            Image(systemName: "book.pages")
                                .font(.title2)
                                .foregroundStyle(Gild.accentForeground)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Σύνοψη και ερμηνεία")
                                    .font(.headline).foregroundStyle(Paper.ink)
                                Text("Έρχεται σύντομα")
                                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Gild.accentForeground.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("scripture.ot.studyNotice")
                    }
                    sections
                }

                Spacer(minLength: 24)
            }
            .padding(.horizontal, 20)
            .padding(.top, topInset)
        }
        .background(Color.clear)
        .onChange(of: store.testaments.count, initial: true) { _, _ in resolveTestament() }
        .task(id: ScriptureSearch.Request(query: query, edition: store.bible?.version)) {
            await search.update(query, in: store.bible)
        }
    }

    // MARK: Header + search

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ΑΓΙΑ ΓΡΑΦΗ")
                .font(.system(size: 12, weight: .semibold)).tracking(4)
                .foregroundStyle(Paper.gold)
            Text("Αγία Γραφή")
                .font(.system(size: 34, weight: .regular, design: .serif))
                .foregroundStyle(Paper.ink)
        }
        .padding(.top, 14)
        .padding(.horizontal, 4)
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.8))
            TextField("Βιβλίο ή φράση…  π.χ. Ψαλμοί, αγάπη", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(Paper.ink)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Paper.inkMute.opacity(0.5))
                }
            }
        }
        .padding(.vertical, 12).padding(.horizontal, 14)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
    }

    // MARK: Continue + recents

    private var continueTarget: (Book, ChapterRoute)? {
        if let r = store.continueReading(), let b = store.book(id: r.bookID) { return (b, r) }
        return nil
    }

    private func continueCard(_ book: Book, _ route: ChapterRoute) -> some View {
        NavigationLink { ChapterReadingView(route: route) } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ΣΥΝΕΧΕΙΑ")
                        .font(.system(size: 10, weight: .semibold)).tracking(2.5)
                        .foregroundStyle(Paper.gold)
                    Text("\(locale.bibleBookName(book)) \(route.chapterNumber)")
                        .font(.system(size: 23, weight: .regular, design: .serif))
                        .foregroundStyle(Paper.ink)
                    #if !GREEK_ONLY
                    Text(locale.isOrthodoxEnglish ? book.titleGreek.interfaceGreek : AppLanguage.english.locale.bibleBookName(book))
                        .font(.system(size: 12)).foregroundStyle(Paper.inkMute)
                    #endif
                    if book.progress > 0 {
                        ProgressBar(fraction: book.progress).frame(height: 4).padding(.top, 6)
                    }
                }
                Spacer()
                ZStack {
                    Circle().fill(Paper.gold)
                    Image(systemName: "play.fill").font(.system(size: 14)).foregroundStyle(.white)
                }
                .frame(width: 40, height: 40)
                .shadow(color: Paper.gold.opacity(0.4), radius: 8, y: 3)
            }
            .padding(16)
            .modifier(YouCardSurface(cornerRadius: 24))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Paper.gold).frame(width: 4)
                    .padding(.vertical, 14)
            }
        }
        .buttonStyle(CalmCardStyle())
    }

    @ViewBuilder private var recentsRow: some View {
        let recents = recentsCSV.split(separator: ",").map(String.init).compactMap { store.book(id: $0) }
        if !recents.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("ΠΡΟΣΦΑΤΑ")
                    .font(.system(size: 10.5, weight: .semibold)).tracking(3)
                    .foregroundStyle(Paper.inkMute).padding(.horizontal, 4)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 9) {
                        ForEach(recents) { book in
                            NavigationLink { BookChaptersView(book: book) } label: {
                                Text(locale.bibleBookName(book))
                                    .font(.system(size: 15, design: .serif))
                                    .foregroundStyle(Paper.ink)
                                    .padding(.vertical, 7).padding(.horizontal, 15)
                                    .background(Paper.card, in: Capsule())
                                    .overlay(Capsule().stroke(Paper.hairline, lineWidth: 1))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
            .padding(.top, 2)
        }
    }

    // MARK: Testament selector + sections

    private var testamentBar: some View {
        ScriptureTestamentBar(testaments: store.testaments, testamentID: testamentID,
                               identifier: guide == nil ? "scripture.testament" : "guide.scripture.testament") { id in
            if let guide {
                if id == "nt" { guide.wrappedValue = .gospel }
            } else {
                withAnimation(.easeInOut(duration: 0.2)) { testamentID = id }
            }
        }
    }

    private struct BookSection: Identifiable { let id: String; let books: [Book] }

    @ViewBuilder private var sections: some View {
        if let testament = store.testaments.first(where: { $0.id == testamentID }) {
            ForEach(groupedSections(testament)) { section in
                VStack(alignment: .leading, spacing: 9) {
                    Text(locale.orthodox(section.id))
                        .font(.system(size: 10.5, weight: .semibold)).tracking(3)
                        .foregroundStyle(Paper.gold)
                        .padding(.horizontal, 4).padding(.top, 16)
                    LazyVGrid(columns: cols, spacing: 9) {
                        ForEach(section.books) { book in
                            bookTile(book)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func bookTile(_ book: Book) -> some View {
        if let guide {
            let target = guide.wrappedValue == .gospel && book.id == "john"
            Button { guide.wrappedValue = .chapter } label: { BookCell(book: book) }
                .buttonStyle(.plain)
                .allowsHitTesting(target)
                .accessibilityHidden(!target)
                .accessibilityIdentifier("guide.scripture.book.\(book.id)")
                .guideFocus(target, radius: 12)
                .id(book.id)
        } else {
            NavigationLink {
                BookChaptersView(book: book).cardZoom(from: book.id, in: bookZoom)
            } label: { BookCell(book: book) }
            .buttonStyle(.plain)
            .cardZoomSource(book.id, in: bookZoom)
        }
    }

    // MARK: Search

    @ViewBuilder private var searchResults: some View {
        let bookResults = search.books
        if bookResults.isEmpty && search.verses.isEmpty && !search.isLoading {
            Text("Κανένα βιβλίο ή χωρίο δεν ταιριάζει με «\(query)».")
                .font(.system(size: 15, design: .serif))
                .foregroundStyle(Paper.inkMute)
                .frame(maxWidth: .infinity, alignment: .center).padding(.top, 50)
        } else {
            VStack(alignment: .leading, spacing: 18) {
                if !bookResults.isEmpty {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("ΒΙΒΛΙΑ")
                            .font(.system(size: 10.5, weight: .semibold)).tracking(3)
                            .foregroundStyle(Paper.gold)
                            .padding(.horizontal, 4)
                        LazyVGrid(columns: cols, spacing: 9) {
                            ForEach(bookResults) { book in
                                bookTile(book)
                            }
                        }
                    }
                }

                if search.isLoading && search.verses.isEmpty {
                    ProgressView()
                        .tint(Paper.gold)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }

                if !search.verses.isEmpty {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("ΣΤΙΧΟΙ")
                            .font(.system(size: 10.5, weight: .semibold)).tracking(3)
                            .foregroundStyle(Paper.gold)
                            .padding(.horizontal, 4)
                        LazyVStack(spacing: 9) {
                            ForEach(search.verses) { hit in
                                NavigationLink { ChapterReadingView(route: hit.route, initialVerse: hit.verse) } label: { VerseHitCell(hit: hit) }
                                    .buttonStyle(CalmCardStyle())
                            }
                        }
                    }
                }
            }
            .padding(.top, 6)
        }
    }

    // MARK: Helpers

    private func resolveTestament() {
        guard guide == nil else { return }
        guard testamentID.isEmpty || !store.testaments.contains(where: { $0.id == testamentID }) else { return }
        if !lastBookID.isEmpty,
           let t = store.testaments.first(where: { $0.books.contains { $0.id == lastBookID } }) {
            testamentID = t.id
        } else {
            testamentID = store.testaments.first?.id ?? "ot"
        }
    }

    /// Walks a testament's (already-ordered) books and splits them into the
    /// traditional sections by canonical order.
    private func groupedSections(_ testament: Testament) -> [BookSection] {
        var out: [BookSection] = []
        var current = ""
        var bucket: [Book] = []
        func flush() { if !bucket.isEmpty { out.append(BookSection(id: current, books: bucket)) } }
        for b in testament.books {
            let s = sectionTitle(order: b.order, testament: testament.id)
            if s != current { flush(); current = s; bucket = [b] }
            else { bucket.append(b) }
        }
        flush()
        return out
    }

    private func sectionTitle(order: Int, testament: String) -> String {
        if testament == "ot" {
            switch order {
            case 1...5:   return "ΠΕΝΤΑΤΕΥΧΟΣ"
            case 6...23:  return "ΙΣΤΟΡΙΚΑ"
            case 24...31: return "ΠΟΙΗΤΙΚΑ & ΣΟΦΙΑΣ"
            default:      return "ΠΡΟΦΗΤΕΣ"
            }
        } else {
            switch order {
            case 1...4:   return "ΕΥΑΓΓΕΛΙΑ"
            case 5:       return "ΠΡΑΞΕΙΣ"
            case 6...26:  return "ΕΠΙΣΤΟΛΕΣ"
            default:      return "ΑΠΟΚΑΛΥΨΙΣ"
            }
        }
    }
}

// MARK: - Shared by the Bible and the whole Λόγος library

struct VerseSearchHit: Identifiable, Sendable {
    let id: String
    let bookID: String
    let bookTitle: String
    let chapter: Int
    let verse: Int
    let text: String

    var route: ChapterRoute { ChapterRoute(bookID: bookID, chapterNumber: chapter) }
    func reference(bookName: String) -> String { "\(bookName) \(chapter):\(verse)" }
}

@MainActor @Observable
final class ScriptureSearch {
    struct Request: Equatable {
        let query: String
        let edition: String?
    }

    private let index = VerseIndex()
    private var completed: Request?
    private(set) var books: [Book] = []
    private(set) var verses: [VerseSearchHit] = []
    private(set) var isLoading = false

    func update(_ query: String, in bible: Bible?) async {
        let request = Request(query: query, edition: bible?.version)
        guard !Task.isCancelled, request != completed else { return }
        completed = nil
        let needle = scriptureSearchKey(query)
        verses = []
        books = []
        isLoading = false
        guard !needle.isEmpty, let bible else { return }
        books = bible.testaments.flatMap(\.books).filter {
            scriptureSearchKey($0.titleGreek).contains(needle) || scriptureSearchKey($0.titleEnglish ?? "").contains(needle)
        }
        isLoading = true
        try? await Task.sleep(for: .milliseconds(160))
        guard !Task.isCancelled else { return }
        let hits = await index.matches(needle, in: bible)
        guard !Task.isCancelled else { return }
        verses = hits
        isLoading = false
        completed = request
    }

    // Fold verse text only once per search session. Keep the completed prefix
    // when a new keystroke cancels a search, and discard it on edition changes.
    private actor VerseIndex {
        private var edition: String?
        private var keys: [Data] = []

        func matches(_ needle: String, in bible: Bible) -> [VerseSearchHit] {
            if edition != bible.version {
                edition = bible.version
                keys.removeAll(keepingCapacity: true)
            }
            var hits: [VerseSearchHit] = []
            // Both sides have already been folded to plain Greek. Byte matching
            // avoids a second Unicode comparison on every verse for each edit.
            let bytes = Data(needle.utf8)
            var position = 0
            for testament in bible.testaments {
                for book in testament.books {
                    for chapter in book.chapters {
                        guard !Task.isCancelled else { return [] }
                        for verse in chapter.verses {
                            if position == keys.count { keys.append(Data(scriptureSearchKey(verse.ancient).utf8)) }
                            let key = keys[position]
                            position += 1
                            guard key.range(of: bytes) != nil else { continue }
                            hits.append(VerseSearchHit(
                                id: "\(book.id)-\(chapter.number)-\(verse.number)",
                                bookID: book.id, bookTitle: book.titleGreek, chapter: chapter.number,
                                verse: verse.number, text: verse.ancient
                            ))
                            if hits.count == 80 { return hits }
                        }
                    }
                }
            }
            return hits
        }
    }
}

private func scriptureSearchKey(_ text: String) -> String {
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

private struct BookCell: View {
    @Environment(\.locale) private var locale
    let book: Book
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                LogosOrthodoxCross()
                    .stroke(LogosObjectKind.foil, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                    .frame(width: 20, height: 29).accessibilityHidden(true)
                Spacer(minLength: 4)
                Text(locale.isOrthodoxEnglish ? String(locale.bibleBookName(book).prefix(3)).uppercased() : book.coverMonogram).font(.system(size: 9, weight: .medium, design: .serif)).tracking(1)
                    .foregroundStyle(LogosObjectKind.foil.opacity(0.85)).accessibilityHidden(true)
            }
            Text(locale.bibleBookName(book))
                .font(.system(size: 19, weight: .semibold, design: .serif))
                .foregroundStyle(LogosObjectKind.scripture.ink)
                .lineLimit(2).minimumScaleFactor(0.85)
                .frame(minHeight: 46, alignment: .topLeading)
            if let opening = book.chapters.first?.verses.first?.ancient, !opening.isEmpty {
                Text(opening)
                    .font(.system(size: 13, design: .serif)).italic()
                    .foregroundStyle(LogosObjectKind.scripture.secondaryInk).lineSpacing(3).lineLimit(2)
                    .frame(minHeight: 36, alignment: .topLeading)
            }
            HStack {
                Text(locale.isOrthodoxEnglish && book.chapters.count == 1 ? "1 chapter" : "\(book.chapters.count) \(locale.orthodox("κεφάλαια"))").font(.system(size: 10))
                Spacer()
                Image(systemName: "arrow.right").font(.caption2).accessibilityHidden(true)
            }.foregroundStyle(LogosObjectKind.foil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 25).padding(.trailing, 17).padding(.vertical, 19)
        .modifier(LogosObjectSurface(kind: .scripture))
        .contentShape(RoundedRectangle(cornerRadius: LogosObjectKind.scripture.radius))
    }
}

struct ScriptureTestamentBar: View {
    @Environment(\.locale) private var locale
    @Environment(\.scriptureGuide) private var guide
    let testaments: [Testament]
    let testamentID: String
    var identifier = "scripture.testament"
    let choose: (String) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(testaments) { t in
                Button {
                    choose(t.id)
                } label: {
                    Text(locale.catalogueTitle(t.titleGreek, english: t.titleEnglish))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(testamentID == t.id ? Paper.ink : Paper.inkMute)
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background {
                            if testamentID == t.id {
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(Paper.card)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(testamentID == t.id ? .isSelected : [])
                .accessibilityIdentifier("\(identifier).\(t.id)")
                .guideFocus(guide?.wrappedValue == .testament && t.id == "nt", radius: 11)
            }
        }
        .padding(4)
        .background(Paper.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.top, 4)
    }
}

private struct VerseHitCell: View {
    @Environment(\.locale) private var locale
    let hit: VerseSearchHit

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "quote.opening")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Paper.gold)
                .frame(width: 24, height: 24)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 5) {
                Text(hit.reference(bookName: locale.orthodox(hit.bookTitle)))
                    .font(.system(size: 11, weight: .semibold)).tracking(1.2)
                    .foregroundStyle(Paper.gold)
                Text(hit.text)
                    .font(.system(size: 15, design: .serif))
                    .foregroundStyle(Paper.ink)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.65))
                .padding(.top, 6)
        }
        .padding(14)
        .scriptureStaticSurface(cornerRadius: 15)
    }
}

private extension View {
    func scriptureStaticSurface(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(
            shape.fill(
                LinearGradient(
                    colors: [
                        Paper.card,
                        Paper.card.opacity(0.82)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        )
        .overlay(shape.stroke(Paper.hairline, lineWidth: 1))
    }
}
