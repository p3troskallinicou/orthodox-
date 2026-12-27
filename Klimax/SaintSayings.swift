import Foundation
import CoreGraphics

struct SaintSaying: Codable, Identifiable, Hashable {
    let id: String
    let saintID: String
    let categoryID: String
    let text: String
    let source: String
    let sourceNote: String
    let sourceStatus: String
    let sourceChecked: Bool
    let featured: Bool
    let photoID: String
}

struct SayingSaint: Codable, Identifiable {
    let id: String
    let name: String
    let shortName: String
    let subtitle: String
    let photoID: String
    /// Ordered rotation when multiple portraits are available. The first is the avatar.
    let photoIDs: [String]?

    /// Use the same name on the portrait strip and for alphabetising the directory.
    var browsingName: String {
        let titles = ["Άγιος ", "Όσιος ", "Μέγας ", "Απόστολος "]
        guard let title = titles.first(where: { shortName.hasPrefix($0) }) else { return shortName }
        return String(shortName.dropFirst(title.count))
    }

    /// Share stars with Βίοι Αγίων without changing the historical saying IDs.
    /// Isaac the Syrian has no biography yet, so his own ID is used.
    var favoriteID: String {
        switch id {
        case "paisios": "paisios-agioreitis"
        case "iakovos-tsalikis": "iakovostheoforos"
        case "evmenios-saridakis": "eymeniosneos"
        case "chrysostomos": "ioannis-chrysostomos"
        case "silouanos": "silouanos-athoni"
        case "serafeim-sarof": "serafeimsarof"
        case "sophronios-essex": "sofronios-essex"
        case "amfilochios-makris": "amfilochiosmakris"
        case "iosif-isychastis": "iosifisychastis"
        case "efraim-katounakiotis": "efraimkatoynakiotis"
        case "loukas-iatros": "loukas-krimaias"
        case "dorotheos-gazis": "dorotheos"
        case "antonios": "antonios-megas"
        case "ioannis-kronstadt": "ioanniskronstandis"
        case "pavlos": "paulos"
        case "iakovos-adelfotheos": "iakovosapostolos_2"
        default: id
        }
    }
}

struct SayingCategory: Codable, Identifiable {
    let id: String
    let title: String
    let shortTitle: String
    let symbol: String
}

struct SayingPhoto: Codable, Identifiable {
    let id: String
    let asset: String
    /// Reviewed subject boundary. The full-bleed crop is top-aligned, so its
    /// vertical location remains predictable across tile and reader sizes.
    let subjectTop: Double
    let width: Double
    let height: Double
    /// Face centre in the original portrait. Full-length icons often place it near the top.
    let faceY: Double?
    /// Optional lower text region for portraits with no headroom. Measured in
    /// source-image coordinates below the faces, before the top-aligned crop.
    let textStart: Double?

    /// Gallery-only crop for a landscape photo sharing a taller portrait row.
    /// Existing photographs keep their natural aspect and text placement.
    let fillsCard: Bool?
    let cardFocusX: Double?
    /// Horizontal focus for the full-screen feed; older photos retain their crop.
    let reelFocusX: Double?

    var reelHorizontalFocus: Double {
        reelFocusX ?? (width > height ? 0.75 : 0.5)
    }

    var isLandscape: Bool { width > height }

    enum GalleryLayout { case avatar, feature, tile }

    /// Measured face centres in the originals, and the width of a square
    /// portrait as a fraction of the photograph's width.
    private var galleryFocus: (x: CGFloat, y: CGFloat, span: CGFloat) {
        switch id {
        case "paisios-01": (0.42, 0.27, 0.39)
        case "paisios-02": (0.46, 0.43, 0.42)
        case "paisios-03": (0.56, 0.34, 0.46)
        case "paisios-05": (0.43, 0.29, 0.61)
        case "paisios-06": (0.37, 0.41, 0.57)
        case "paisios-07": (0.535, 0.495, 0.40)
        case "paisios-08": (0.51, 0.22, 0.41)
        case "porfyrios-01": (0.51, 0.30, 0.58)
        case "porfyrios-02": (0.46, 0.23, 0.79)
        case "porfyrios-03": (0.52, 0.14, 0.53)
        case "porfyrios-04": (0.49, 0.31, 0.94)
        case "porfyrios-05": (0.49, 0.30, 0.59)
        case "porfyrios-06": (0.68, 0.41, 0.63)
        case "porfyrios-07": (0.22, 0.32, 0.37)
        case "iakovos-01": (0.54, 0.24, 0.38)
        case "iakovos-02": (0.34, 0.30, 0.44)
        case "iakovos-03": (0.44, 0.38, 0.95)
        case "iakovos-05": (0.465, 0.21, 0.72)
        case "evmenios-02": (0.48, 0.30, 0.52)
        case "evmenios-04": (0.47, 0.16, 0.38)
        case "evmenios-06": (0.44, 0.44, 0.81)
        case "evmenios-07": (0.47, 0.14, 0.46)
        case "evmenios-08": (0.49, 0.33, 0.90)
        default: (subjectX, faceY ?? 0.30, 0.8)
        }
    }

    func galleryRect(in size: CGSize, layout: GalleryLayout) -> CGRect {
        let focus = galleryFocus
        let centerX = size.width * (layout == .feature ? 0.65 : 0.5)
        let centerY = size.height * (layout == .avatar ? 0.5 : 0.26)
        // Leave the left side of the feature and the lower half of a tile free for type.
        var scale = max(size.width / width, size.height / height)
        if layout == .avatar {
            scale = max(scale, size.width / (focus.span * width))
        } else {
            scale = max(scale, (size.height - centerY) / ((1 - focus.y) * height))
            if layout == .feature { scale = max(scale, centerX / (max(0.2, focus.x) * width)) }
        }
        if let faceY {
            scale = max(scale, min(scale * 1.5, centerY / (faceY * height)))
        }
        let w = width * scale, h = height * scale
        return CGRect(x: min(0, max(size.width - w, centerX - focus.x * w)),
                      y: min(0, max(size.height - h, centerY - focus.y * h)), width: w, height: h)
    }

    /// Subject locations reviewed against the originals. These are image
    /// coordinates, not fractions of the cropped overflow.
    var subjectX: CGFloat {
        switch id {
        case "paisios-01", "paisios-02", "paisios-06": return 0.44
        case "paisios-03": return 0.56
        case "paisios-05": return 0.42
        case "paisios-07", "paisios-08": return 0.53
        case "porfyrios-07": return 0.22
        case "iakovos-02": return 0.34
        case "iakovos-03": return 0.44
        case "evmenios-04": return 0.47
        case "evmenios-06": return 0.43
        default: return cardFocusX ?? 0.5
        }
    }

    /// Minimum aspect-fill crop, top aligned to preserve headroom. Clamp the
    /// crop to the original so that every edge is always covered.
    func immersiveImageRect(in size: CGSize) -> CGRect {
        var scale = max(size.width / width, size.height / height)
        if let faceY {
            // Leave room for the controls above faces in tall icons.
            scale = max(scale, min(scale * 1.6, size.height * 0.22 / (faceY * height)))
        }
        let x = min(0, max(size.width - width * scale, size.width / 2 - width * scale * subjectX))
        return CGRect(x: x,
                      y: 0, width: width * scale, height: height * scale)
    }

    func cardImageRect(in size: CGSize) -> CGRect {
        immersiveImageRect(in: size)
    }

    func cardTextRegion(in size: CGSize) -> CGRect {
        let imageHeight = fillsCard == true ? size.height : size.width * height / width
        let start = min(size.height, imageHeight * (textStart ?? 0))
        let available = textStart == nil ? imageHeight * subjectTop : size.height - start
        return CGRect(x: 0, y: start, width: size.width, height: max(0, min(available, size.height - start)))
    }
}

/// Keep the start of each quote level when paging, independent of the photo crop.
struct SaintSayingReaderLayout {
    let top: CGFloat
    let readingHeight: CGFloat

    init(height: CGFloat, bottomInset: CGFloat) {
        let footerTop = height - bottomInset - 84
        // In landscape, leave space to read at least the topic and two lines.
        top = max(86, min(height * 0.60, footerTop - 120))
        readingHeight = max(44, footerTop - top)
    }
}

struct SaintSayingsCatalog: Codable {
    let version: Int
    let saints: [SayingSaint]
    let categories: [SayingCategory]
    let photos: [SayingPhoto]
    let sayings: [SaintSaying]

    static let bundled: SaintSayingsCatalog? = {
        guard let url = Bundle.main.url(forResource: "saint-sayings", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(Self.self, from: data),
              catalog.isValid else { return nil }
        return catalog
    }()

    var isValid: Bool {
        let photoIDs = Set(photos.map(\.id))
        return !saints.isEmpty && !categories.isEmpty && !photos.isEmpty &&
        saints.allSatisfy { saint in
            guard photoIDs.contains(saint.photoID) else { return false }
            guard let rotation = saint.photoIDs else { return true }
            return rotation.first == saint.photoID && Set(rotation).count == rotation.count &&
                photoIDs.isSuperset(of: rotation)
        } &&
        Set(sayings.map(\.id)).count == sayings.count &&
        photos.allSatisfy {
            (0...0.8).contains($0.subjectTop) && $0.width > 0 && $0.height > 0 &&
            ($0.faceY.map { $0 > 0 && $0 < 1 } ?? true) &&
            ($0.textStart.map { (0..<1).contains($0) } ?? true) &&
            ($0.cardFocusX.map { (0...1).contains($0) } ?? true) &&
            ($0.reelFocusX.map { (0...1).contains($0) } ?? true)
        } &&
        sayings.allSatisfy { saying in
            guard let author = saints.first(where: { $0.id == saying.saintID }) else { return false }
            return !saying.text.isEmpty && categories.contains { $0.id == saying.categoryID } &&
                (author.photoIDs?.contains(saying.photoID) ?? photoIDs.contains(saying.photoID))
        }
    }

    func categories(for saintID: String) -> [SayingCategory] {
        let ids = Set(sayings.filter { $0.saintID == saintID }.map(\.categoryID))
        return categories.filter { ids.contains($0.id) }
    }

    func saints(matching query: String) -> [SayingSaint] {
        let greek = Locale(identifier: "el")
        let words = Self.searchKey(query).split(whereSeparator: { !$0.isLetter })
        return saints.filter { saint in
            guard !words.isEmpty else { return true }
            let key = Self.searchKey([saint.name, saint.shortName, saint.subtitle, saint.id].joined(separator: " "))
            return words.allSatisfy { key.contains($0) }
        }.sorted {
            $0.browsingName.compare($1.browsingName, options: [.diacriticInsensitive, .caseInsensitive],
                                    locale: greek) == .orderedAscending
        }
    }

    func filtered(saintID: String, categoryID: String?, query: String) -> [SaintSaying] {
        collection(saintID: saintID, categoryID: categoryID, query: query)
    }

    private static func civilDay(_ date: Date, calendar: Calendar) -> Int? {
        // Count civil midnights. Ordinality within an era can turn over at UTC
        // midnight, which may already be partway through the local day.
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = calendar.timeZone
        guard let anchor = civil.date(from: DateComponents(year: 2001, month: 1, day: 1)),
              let elapsed = civil.dateComponents([.day], from: anchor, to: civil.startOfDay(for: date)).day else { return nil }
        return abs(elapsed)
    }

    /// Keep the lead saying in the gallery and both Today widgets in sync.
    /// Rotate the author daily and advance their excerpt on each return.
    func dailySayings(on date: Date, limit: Int, calendar: Calendar = .current) -> [SaintSaying] {
        guard limit > 0, !saints.isEmpty, let day = Self.civilDay(date, calendar: calendar) else { return [] }
        return (0..<min(limit, saints.count)).compactMap { offset in
            let author = saints[(day + offset) % saints.count]
            let entries = collection(saintID: author.id)
            guard !entries.isEmpty else { return nil }
            let short = offset == 0 ? entries.filter { $0.text.count <= 105 } : []
            let pool = short.isEmpty ? entries : short
            return pool[((day + offset) / saints.count) % pool.count]
        }
    }

    /// Filtering preserves the supplied shuffle order instead of grouping saints.
    func collection(saintID: String? = nil, categoryID: String? = nil, query: String = "", favoriteIDs: Set<String>? = nil, order: [String]? = nil) -> [SaintSaying] {
        let words = Self.searchKey(query).split(separator: " ")
        let positions = Dictionary((order ?? []).enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { min($0, $1) })
        return sayings.filter { saying in
            (saintID == nil || saying.saintID == saintID) &&
            (favoriteIDs.map { $0.contains(saying.id) } ?? true) &&
            (categoryID == nil || saying.categoryID == categoryID) &&
            words.allSatisfy { Self.searchKey(saying.text).contains($0) }
        }.sorted { a, b in
            if order != nil {
                let left = positions[a.id] ?? Int.max, right = positions[b.id] ?? Int.max
                return left == right ? a.id < b.id : left < right
            }
            if a.featured != b.featured { return a.featured }
            return a.id < b.id
        }
    }

    private static func searchKey(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el"))
            .replacingOccurrences(of: "ς", with: "σ")
    }

    /// Vary even a saint with only one saying. The same saying keeps its image
    /// across the gallery, feed, reader and share sheet throughout the local day.
    func photo(for saying: SaintSaying, on date: Date = Date(), calendar: Calendar = .current) -> SayingPhoto {
        var id = saying.photoID
        if let rotation = saint(for: saying).photoIDs, rotation.count > 1,
           let start = rotation.firstIndex(of: id) {
            let day = Self.civilDay(date, calendar: calendar) ?? 0
            id = rotation[(start + day) % rotation.count]
        }
        return photos.first { $0.id == id } ?? photos[0]
    }
    func saint(for saying: SaintSaying) -> SayingSaint { saints.first { $0.id == saying.saintID } ?? saints[0] }
    func category(for saying: SaintSaying) -> SayingCategory { categories.first { $0.id == saying.categoryID } ?? categories[0] }
}

/// Fits complete shorter quotes and reserves a bounded excerpt for long ones.
struct SaintSayingTextLayout {
    let naturalHeight: CGFloat
    let availableHeight: CGFloat
    let lineHeight: CGFloat

    var needsExpansion: Bool { naturalHeight > max(0, availableHeight) }
    func height(expanded: Bool) -> CGFloat {
        let full = max(0, min(naturalHeight, availableHeight))
        return needsExpansion && !expanded ? min(full, max(0, lineHeight) * 6) : full
    }
}

/// Local, versioned favourites. Unknown IDs are harmless and never alter content.
enum SaintSayingFavorites {
    static let storageKey = "klimax.saintSayings.favoriteIDs.v1"

    static func decode(_ data: Data) -> Set<String> {
        Set((try? JSONDecoder().decode([String].self, from: data)) ?? [])
    }

    static func encode(_ ids: Set<String>) -> Data {
        (try? JSONEncoder().encode(ids.sorted())) ?? Data()
    }
}
