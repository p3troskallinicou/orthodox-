import Foundation
import Combine

struct CollectionPhoto: Identifiable, Equatable {
    let id: String
    let title: String
    let kind: PrayerInvitationKind

    static let all = PrayerInvitationKind.allCases.flatMap { kind in
        kind.imageTitles.enumerated().map { index, title in
            Self(id: kind.imageName(atIndex: index), title: title, kind: kind)
        }
    }
}

/// A lightweight catalogue entry. Collection navigation never copies or hashes a book's verses.
struct ScripturePrint: Identifiable, Equatable {
    let id: String
    let title: String
    let monogram: String
    let opening: String
    let chapterNumbers: Set<Int>

    init?(_ book: Book) {
        guard !book.chapters.isEmpty, book.chapters.allSatisfy({ !$0.verses.isEmpty }) else { return nil }
        id = book.id
        title = book.titleGreek
        monogram = book.coverMonogram
        opening = book.chapters.first?.verses.first?.ancient ?? ""
        chapterNumbers = Set(book.chapters.map(\.number))
    }

    func readCount(in readings: [String: Set<Int>]) -> Int {
        chapterNumbers.intersection(readings[id] ?? []).count
    }

    func nextChapter(in readings: [String: Set<Int>]) -> Int? {
        chapterNumbers.subtracting(readings[id] ?? []).min()
    }
}

@MainActor
final class PersonalCollectionStore: ObservableObject {
    static let shared = PersonalCollectionStore()
    private let defaults: UserDefaults
    private let photoKey = "collection.prayerPhotos.v1"
    private let bookKey = "collection.scripturePrints.v1"
    @Published private(set) var photos: [String: Date]
    @Published private(set) var bookIDs: Set<String>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        photos = defaults.dictionary(forKey: photoKey) as? [String: Date] ?? [:]
        bookIDs = Set(defaults.stringArray(forKey: bookKey) ?? [])
    }

    @discardableResult
    func completePrayer(id: String, at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let kind = PrayerInvitationKind.allCases.first(where: { $0.prayerID == id }) else { return false }
        // A prayer completed from the library also satisfies any pending prompt.
        // The picture is tied to the prayer and the day, regardless of the hour.
        PrayerInvitationSchedule(defaults: defaults).markPresented(kind, at: date, calendar: calendar)
        return collectInvitation(imageNamed: kind.imageName(at: date, calendar: calendar), at: date)
    }

    @discardableResult
    func collectInvitation(imageNamed asset: String, at date: Date = Date()) -> Bool {
        guard photos[asset] == nil, CollectionPhoto.all.contains(where: { $0.id == asset }) else { return false }
        photos[asset] = date
        defaults.set(photos, forKey: photoKey)
        return true
    }

    @discardableResult
    func collectFinishedBooks(_ books: [ScripturePrint], readings: [String: Set<Int>]) -> Bool {
        let finished = books.filter { !bookIDs.contains($0.id) && $0.chapterNumbers.isSubset(of: readings[$0.id] ?? []) }
        guard !finished.isEmpty else { return false }
        bookIDs.formUnion(finished.map(\.id))
        defaults.set(bookIDs.sorted(), forKey: bookKey)
        return true
    }
}
