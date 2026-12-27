//
//  ScriptureStore.swift
//  Klimax
//
//  The single source of Scripture for the app.
//
//  The complete Scripture corpus is bundled with the app and displayed first.
//  Sanity remains an optional editorial refresh; it is never required to open a
//  book or chapter on a clean installation.
//

import Foundation
import Observation

@Observable
final class ScriptureStore {
    private(set) var bible: Bible?
    private(set) var isLoading = false
    private(set) var loadError: String?

    var testaments: [Testament] { bible?.testaments ?? [] }

    // Recent visits and automatic reading credit must never move the bookmark.
    private let defaults: UserDefaults
    private static let bookmarkKey = "rs.lastMarkedChapter.v1"
    private(set) var lastMarkedChapter: ChapterRoute?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.bookmarkKey) {
            lastMarkedChapter = try? JSONDecoder().decode(ChapterRoute.self, from: data)
        }
    }

    // MARK: - Sanity project (Klimax)
    private static let projectID = "uqaka7yh"
    private static let dataset   = "production"

    // MARK: - Loading

    func load() async {
        guard bible == nil, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        // 1) Publish the complete bundled Bible before awaiting the network.
        do {
            self.bible = try Self.loadBundled()
            self.loadError = nil
        } catch {
            self.loadError = "Could not load Scripture: \(error.localizedDescription)"
        }

        // 2) A cached edition must preserve the entire bundled verse index.
        let bundled = bible
        if let cached = Self.loadCache()?.correctedForRefresh(from: bundled, replacing: bible) {
            self.bible = cached
            self.loadError = nil
        }

        // 3) Stop showing a loading state as soon as local reading is available.
        // A failed refresh must leave the local edition intact.
        if bible != nil { isLoading = false }
        do {
            let fetched = try await Self.fetchFromSanity()
            if let live = fetched.correctedForRefresh(from: bundled, replacing: bible) {
                self.bible = live
                self.loadError = nil
                Self.saveCache(live)
            }
        } catch {
            if bible == nil {
                self.loadError = "Could not load Scripture: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Sources

    /// One GROQ query that returns the whole Bible already shaped like `Bible`.
    private static func fetchFromSanity() async throws -> Bible {
        let fields = #""id":bookId,titleGreek,titleEnglish,order,chapters[]{number,verses[]{number,ancient}}"#
        let groq = """
        {"version":"sanity-live","testaments":[\
        {"id":"ot","titleGreek":"Παλαιὰ Διαθήκη","titleEnglish":"Old Testament",\
        "books":*[_type=="book"&&testament=="ot"]|order(order){\(fields)}},\
        {"id":"nt","titleGreek":"Καινὴ Διαθήκη","titleEnglish":"New Testament",\
        "books":*[_type=="book"&&testament=="nt"]|order(order){\(fields)}}\
        ]}
        """
        let unreserved = CharacterSet(charactersIn:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let encoded = groq.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
        guard let url = URL(string:
            "https://\(projectID).apicdn.sanity.io/v2021-06-07/data/query/\(dataset)?query=\(encoded)")
        else { throw URLError(.badURL) }

        var req = URLRequest(url: url)
        req.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(SanityResponse.self, from: data).result
    }

    private struct SanityResponse: Decodable { let result: Bible }

    private static func loadBundled() throws -> Bible {
        guard let url = Bundle.main.url(forResource: "scripture", withExtension: "json") else {
            throw NSError(domain: "Klimax", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "scripture.json not found in bundle"])
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Bible.self, from: data)
    }

    // MARK: - On-device cache (Caches directory)

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
            .first?.appendingPathComponent("klimax-scripture-cache.json")
    }

    private static func saveCache(_ bible: Bible) {
        guard let url = cacheURL, let data = try? JSONEncoder().encode(bible) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static func loadCache() -> Bible? {
        guard let url = cacheURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Bible.self, from: data)
    }

    // MARK: - Lookups (unchanged)

    func book(id: String) -> Book? {
        for t in testaments { if let b = t.books.first(where: { $0.id == id }) { return b } }
        return nil
    }

    func chapter(_ route: ChapterRoute) -> Chapter? {
        book(id: route.bookID)?.chapters.first { $0.number == route.chapterNumber }
    }

    /// A single verse to feature on the Today screen ("verse of the day").
    /// Stable for a given day so it doesn't flicker on every launch.
    func verseOfTheDay() -> (book: Book, chapter: Chapter, verse: Verse)? {
        let verseCount = bible?.verseCount ?? 0
        guard verseCount > 0 else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        var remaining = day % verseCount
        // Skip whole chapters instead of allocating a tuple for every verse
        // each time a Today card or phone widget refreshes.
        for testament in testaments {
            for book in testament.books {
                for chapter in book.chapters {
                    if remaining < chapter.verses.count {
                        return (book, chapter, chapter.verses[remaining])
                    }
                    remaining -= chapter.verses.count
                }
            }
        }
        return nil
    }

    func markRead(_ route: ChapterRoute) {
        guard lastMarkedChapter != route, chapter(route)?.verses.isEmpty == false,
              let data = try? JSONEncoder().encode(route) else { return }
        defaults.set(data, forKey: Self.bookmarkKey)
        lastMarkedChapter = route
    }

    /// Follow the edition's order, even when the reader jumps between books.
    /// Both the end of the Old Testament and the end of Revelation lead to Matthew.
    func continueReading(skipping completed: Set<String> = []) -> ChapterRoute? {
        var previous = lastMarkedChapter
        // A chapter can earn automatic credit before the reader explicitly
        // moves their bookmark. Never propose that same chapter again today.
        for _ in 0...completed.count {
            guard let next = nextChapter(after: previous) else { return nil }
            if !completed.contains("\(next.bookID):\(next.chapterNumber)") { return next }
            previous = next
        }
        return nil
    }

    private func nextChapter(after last: ChapterRoute?) -> ChapterRoute? {
        if let last {
            for testament in testaments {
                guard let index = testament.books.firstIndex(where: { $0.id == last.bookID }) else { continue }
                let chapters = testament.books[index].chapters
                guard let position = chapters.firstIndex(where: { $0.number == last.chapterNumber }) else { break }
                if let next = chapters.dropFirst(position + 1).first {
                    return ChapterRoute(bookID: last.bookID, chapterNumber: next.number)
                }
                for book in testament.books.dropFirst(index + 1) {
                    if let first = book.chapters.first {
                        return ChapterRoute(bookID: book.id, chapterNumber: first.number)
                    }
                }
                break
            }
        }
        guard let first = testaments.first(where: { $0.id == "nt" })?.books.first,
              let chapter = first.chapters.first else { return nil }
        return ChapterRoute(bookID: first.id, chapterNumber: chapter.number)
    }
}
