//
//  ScriptureModels.swift
//  Klimax
//
//  The Bible as DATA. These types are deliberately shaped to match the shape
//  the content CMS will hand back later (Sanity / a JSON API), so when we move
//  from the bundled scripture.json to live content nothing here changes — only
//  where ScriptureStore fetches from.
//
//  Hierarchy:  Bible → Testament → Book → Chapter → Verse
//  Only decode the original Greek, even from legacy caches and CMS responses.
//

import Foundation

struct Bible: Codable, Hashable {
    var version: String
    var testaments: [Testament]

    var verseCount: Int {
        testaments.reduce(0) { total, testament in
            total + testament.books.reduce(0) { subtotal, book in
                subtotal + book.chapters.reduce(0) { $0 + $1.verses.count }
            }
        }
    }

    // A complete older edition can have fewer verse numbers (e.g. Revelation 15:8–9).
    // Compare editions only once known changes in numbering have been applied.
    func correctedForRefresh(from bundled: Bible?, replacing current: Bible?) -> Bible? {
        var candidate = self
        candidate.applyCorrections(from: bundled)
        // A missing chapter can be masked by extra verses elsewhere. Keep
        // every local reading address and study range valid across refreshes.
        // Keep the old recovery path if the package itself couldn't be read.
        let baseline = bundled ?? current ?? candidate
        guard !baseline.testaments.isEmpty, candidate.testaments.count == baseline.testaments.count else { return nil }
        for (next, old) in zip(candidate.testaments, baseline.testaments) {
            guard next.id == old.id, !next.books.isEmpty, next.books.count == old.books.count else { return nil }
            for (book, previous) in zip(next.books, old.books) {
                guard book.id == previous.id, !book.chapters.isEmpty,
                      book.chapters.count == previous.chapters.count else { return nil }
                for (chapter, prior) in zip(book.chapters, previous.chapters) {
                    guard chapter.number == prior.number, !chapter.verses.isEmpty,
                          chapter.verses.elementsEqual(prior.verses, by: { verse, original in
                              verse.number == original.number && verse.ancient.contains { !$0.isWhitespace }
                          }) else { return nil }
                }
            }
        }
        return candidate
    }

    // A cached or live edition can still carry a transcription corrected in the bundle.
    // Only replace the exact old reading at the same address. Preserve subsequent edits.
    mutating func applyCorrections(from bundled: Bible?) {
        guard let bundled else { return }
        for testament in bundled.testaments {
            guard let t = testaments.firstIndex(where: { $0.id == testament.id }) else { continue }
            for book in testament.books {
                guard let b = testaments[t].books.firstIndex(where: { $0.id == book.id }) else { continue }
                for chapter in book.chapters where chapter.replacesEnding != nil || chapter.verses.contains(where: { $0.replaces != nil }) {
                    guard let c = testaments[t].books[b].chapters.firstIndex(where: { $0.number == chapter.number }) else { continue }
                    var target = testaments[t].books[b].chapters[c]
                    if target.verses.count != chapter.verses.count {
                        // Migrate the whole ending only when every old number and reading matches.
                        guard let old = chapter.replacesEnding, let start = old.first?.number,
                              start > 0, start <= chapter.verses.count,
                              target.verses.count == start - 1 + old.count,
                              target.verses.suffix(old.count).elementsEqual(old),
                              target.verses.enumerated().allSatisfy({ $0.element.number == $0.offset + 1 })
                        else { continue }
                        target.verses.replaceSubrange((start - 1)..., with: chapter.verses[(start - 1)...])
                    }
                    for (i, verse) in chapter.verses.enumerated() {
                        guard target.verses[i].number == verse.number,
                              verse.replacesReading(target.verses[i].ancient) else { continue }
                        // A phrase moving across a verse boundary must never be half-applied.
                        if let paired = verse.pairedVerse {
                            guard let j = chapter.verses.firstIndex(where: { $0.number == paired }),
                                  chapter.verses[j].pairedVerse == verse.number,
                                  target.verses[j].number == paired,
                                  chapter.verses[j].replacesReading(target.verses[j].ancient) ||
                                  target.verses[j].ancient == chapter.verses[j].ancient else { continue }
                        }
                        target.verses[i].ancient = verse.ancient
                    }
                    testaments[t].books[b].chapters[c] = target
                }
            }
        }
    }
}

struct Testament: Codable, Hashable, Identifiable {
    var id: String          // "ot" | "nt"
    var titleGreek: String  // "Παλαιὰ Διαθήκη"
    var titleEnglish: String?
    var books: [Book]
}

struct Book: Codable, Hashable, Identifiable {
    var id: String          // "john", "genesis"
    var titleGreek: String  // "Κατὰ Ἰωάννην"
    var titleEnglish: String?
    var order: Int
    var chapters: [Chapter]

    /// Display-only cover lettering; never changes the canonical title or text.
    var coverMonogram: String {
        switch id {
        case "genesis": "ΓΕΝ"
        case "exodus": "ΕΞ"
        case "leviticus": "ΛΕΥ"
        case "numbers": "ΑΡΙΘ"
        case "deuteronomy": "ΔΕΥΤ"
        case "joshua": "ΝΑΥΗ"
        case "judges": "ΚΡΙΤ"
        case "ruth": "ΡΟΥΘ"
        case "1kingdoms": "ΒΑΣ Α"
        case "2kingdoms": "ΒΑΣ Β"
        case "3kingdoms": "ΒΑΣ Γ"
        case "4kingdoms": "ΒΑΣ Δ"
        case "1chron": "ΠΑΡ Α"
        case "2chron": "ΠΑΡ Β"
        case "1esdras": "ΕΣΔ Α"
        case "2esdras": "ΕΣΔ Β"
        case "esther": "ΕΣΘ"
        case "judith": "ΙΟΥΔΙΘ"
        case "tobit": "ΤΩΒ"
        case "1macc": "ΜΑΚ Α"
        case "2macc": "ΜΑΚ Β"
        case "3macc": "ΜΑΚ Γ"
        case "4macc": "ΜΑΚ Δ"
        case "psalms": "ΨΑΛ"
        case "odes": "ΩΔ"
        case "proverbs": "ΠΑΡΟΙΜ"
        case "ecclesiastes": "ΕΚΚΛ"
        case "song": "ΑΣΜΑ"
        case "job": "ΙΩΒ"
        case "wisdom": "ΣΟΛ"
        case "sirach": "ΣΕΙΡ"
        case "hosea": "ΩΣ"
        case "amos": "ΑΜ"
        case "micah": "ΜΙΧ"
        case "joel": "ΙΩΗΛ"
        case "obadiah": "ΑΒΔ"
        case "jonah": "ΙΩΝ"
        case "nahum": "ΝΑΟΥΜ"
        case "habakkuk": "ΑΒΒ"
        case "zephaniah": "ΣΟΦ"
        case "haggai": "ΑΓΓ"
        case "zechariah": "ΖΑΧ"
        case "malachi": "ΜΑΛ"
        case "isaiah": "ΗΣ"
        case "jeremiah": "ΙΕΡ"
        case "baruch": "ΒΑΡ"
        case "lamentations": "ΘΡΗΝ"
        case "epjeremiah": "ΕΠ ΙΕΡ"
        case "ezekiel": "ΙΕΖ"
        case "daniel": "ΔΑΝ"
        case "susanna": "ΣΩΣ"
        case "beldragon": "ΒΗΛ"
        case "matthew": "ΜΤΘ"
        case "mark": "ΜΚ"
        case "luke": "ΛΚ"
        case "john": "ΙΩ"
        case "acts": "ΠΡΑΞ"
        case "romans": "ΡΩΜ"
        case "1cor": "ΚΟΡ Α"
        case "2cor": "ΚΟΡ Β"
        case "galatians": "ΓΑΛ"
        case "ephesians": "ΕΦ"
        case "philippians": "ΦΙΛ"
        case "colossians": "ΚΟΛ"
        case "1thess": "ΘΕΣ Α"
        case "2thess": "ΘΕΣ Β"
        case "1tim": "ΤΙΜ Α"
        case "2tim": "ΤΙΜ Β"
        case "titus": "ΤΙΤ"
        case "philemon": "ΦΛΜ"
        case "hebrews": "ΕΒΡ"
        case "james": "ΙΑΚ"
        case "1peter": "ΠΕΤ Α"
        case "2peter": "ΠΕΤ Β"
        case "1john": "ΙΩ Α"
        case "2john": "ΙΩ Β"
        case "3john": "ΙΩ Γ"
        case "jude": "ΙΟΥΔ"
        case "revelation": "ΑΠΟΚ"
        default: String(titleGreek.prefix(3)).uppercased()
        }
    }

    /// How far through the book the reader is (0...1). Wired to real progress
    /// later (SwiftData/CloudKit); not part of the content payload.
    var progress: Double = 0

    private enum CodingKeys: String, CodingKey {
        case id, titleGreek, titleEnglish, order, chapters
    }
}

struct Chapter: Codable, Hashable, Identifiable {
    var number: Int
    var verses: [Verse]
    var replacesEnding: [Verse]? = nil
    var id: Int { number }
}

struct Verse: Codable, Hashable, Identifiable {
    var number: Int
    var ancient: String
    // A device may have cached the original text or an earlier bundled correction.
    var replaces: String? = nil
    var previousCorrection: String? = nil
    var pairedVerse: Int? = nil
    var id: Int { number }

    fileprivate func replacesReading(_ text: String) -> Bool {
        text == replaces || text == previousCorrection
    }
}

/// A navigation value identifying one chapter inside a book.
struct ChapterRoute: Hashable {
    var bookID: String
    var chapterNumber: Int
}

extension ChapterRoute: Codable {}

/// Editorial material lives outside the Bible model and its CMS/cache payload.
struct ScriptureStudy: Decodable, Identifiable {
    let bookID: String
    let chapter: Int
    let title: String
    let passages: [Passage]
    var id: ChapterRoute { ChapterRoute(bookID: bookID, chapterNumber: chapter) }

    struct Passage: Decodable, Identifiable {
        let start: Int
        let end: Int
        let title: String
        let summary: String
        let question: String
        let interpretation: String
        let sources: [Source]
        var id: Int { start }
        var rangeLabel: String { start == end ? "\(start)" : "\(start)–\(end)" }
    }

    struct Source: Decodable {
        let label: String
    }

    private static let library: [ChapterRoute: [ScriptureStudy]] = {
        guard let url = Bundle.main.url(forResource: "scripture-study", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let studies = try? JSONDecoder().decode([ScriptureStudy].self, from: data)
        else { return [:] }
        return Dictionary(grouping: studies, by: \.id)
    }()

    /// Decode the shared study index off the main thread before the first
    /// passage needs it during a navigation transition.
    static func prepareForReading() async {
        await Task.detached(priority: .utility) { _ = library.count }.value
    }

    static func lookup(bookID: String, chapter: Chapter) -> ScriptureStudy? {
        let key = ChapterRoute(bookID: bookID, chapterNumber: chapter.number)
        guard let matches = library[key], matches.count == 1,
              let study = matches.first, study.covers(chapter) else { return nil }
        return study
    }

    // A cached or live edition may have different numbering from the bundled one.
    func covers(_ text: Chapter) -> Bool {
        guard chapter == text.number, !passages.isEmpty,
              text.verses.enumerated().allSatisfy({ $0.element.number == $0.offset + 1 })
        else { return false }
        var next = 1
        for passage in passages {
            guard passage.start == next, passage.end >= next, passage.end <= text.verses.count,
                  !passage.sources.isEmpty else { return false }
            next = passage.end + 1
        }
        return next == text.verses.count + 1
    }
}
