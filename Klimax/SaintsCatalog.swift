//
//  SaintsCatalog.swift  ·  Klimax — Ἅγιοι (the Saints catalogue)
//  ───────────────────────────────────────────────────────────────────────────
//  The "Ἅγιοι" side of the Ladder tab: the full body of Orthodox saints,
//  organised BY RANK (Apostles, Prophets, Hierarchs, Martyrs, Venerables…).
//
//      Ἅγιοι  →  tap a rank  →  saints in that rank  →  tap a saint  →  detail
//
//  Content lives in Sanity and in a bundled saints.json seed — the same
//  Sanity → cache → bundle pattern as Scripture and Prayer. So the list shows
//  immediately from the seed and upgrades to live Sanity content automatically.
//
//  Each saint carries an optional `icon` (an image name in Assets). When we have
//  a real public-domain icon we drop the image in and set that name; until then
//  the saint shows a tasteful symbol for its rank. Each saint also carries a
//  `bio` (filled in the next step) shown on the detail page beneath the image.
//

import SwiftUI
import Observation

func saintSearchKey(_ text: String) -> String {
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

private func saintSearchMatches(queryKey: String, in haystackKey: String) -> Bool {
    if haystackKey.contains(queryKey) { return true }

    let haystackTokens = haystackKey.split(separator: " ").map(String.init)
    let queryTokens = queryKey.split(separator: " ").map(String.init)
    guard !queryTokens.isEmpty else { return false }

    return queryTokens.allSatisfy { token in
        if haystackKey.contains(token) { return true }
        if isSaintHonorificToken(token) {
            return haystackTokens.contains(where: isSaintHonorificToken)
        }
        return false
    }
}

private func isSaintHonorificToken(_ token: String) -> Bool {
    [
        "αγιοσ", "αγιου", "αγια", "αγιασ", "αγιων",
        "οσιοσ", "οσιου", "οσια", "οσιασ", "οσιων",
        "αγ", "οσ",
        "agios", "agiou", "agia", "agias", "agion",
        "ayios", "ayiou", "ayia", "ayias",
        "osios", "osiou", "osia", "osias",
        "hosios", "hosiou", "hosia", "hosias",
        "saint", "st", "holy"
    ].contains(token)
}

// ===========================================================================
// MARK: - Models  (match saints.json and the Sanity result shape)
// ===========================================================================

struct SaintsData: Codable {
    let schemaVersion: Int?
    let language: String?
    let ranks: [SaintRank]
}

struct SaintSearchResult: Identifiable {
    let saint: SaintEntry
    let rank: SaintRank
    var id: String { saint.id }

    static func find(_ query: String, in ranks: [SaintRank]) -> [Self] {
        let queryKey = saintSearchKey(query)
        guard !queryKey.isEmpty else { return [] }

        return ranks.flatMap { rank in
            rank.saints.compactMap { saint in
                let haystack = saintSearchKey([
                    saint.name,
                    saint.nameEnglish ?? "",
                    saint.feast ?? "",
                    saint.rankTitle ?? "",
                    rank.titleGreek,
                    rank.titleEnglish ?? ""
                ].joined(separator: " "))
                return saintSearchMatches(queryKey: queryKey, in: haystack) ? Self(saint: saint, rank: rank) : nil
            }
        }
    }
}

struct SaintRank: Codable, Identifiable, Hashable {
    let id: String
    let titleGreek: String
    let titleEnglish: String?
    let subtitle: String?
    let saints: [SaintEntry]
    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

struct SaintEntry: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let nameEnglish: String?
    let feast: String?
    let icon: String?          // image name in Assets, when we have a real icon
    let rankTitle: String?     // shown on the detail page
    let bio: [String]?         // our own composition, from the facts
    let apolytikion: Apolytikion?   // verbatim traditional hymn (public domain)
    let source: String?
    let sourceUrl: String?
    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var hasBio: Bool { (bio?.contains { !$0.isEmpty }) ?? false }

    /// The calendar/horologion may describe a whole commemoration in `name`.
    /// Cards represent a person, so they use a concise personal title while the
    /// complete liturgical wording remains available in `commemorationTitle`.
    var displayName: String { SaintPresentation.cardName(for: self) }

    var commemorationTitle: String? {
        let title = displayName
        return title == name ? nil : name
    }

    var effectiveBio: [String] {
        let written = (bio ?? []).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return written.isEmpty ? SaintPresentation.fallbackBio(for: self) : written
    }

    var effectiveApolytikion: Apolytikion {
        if let apolytikion, !apolytikion.textEl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return apolytikion
        }
        return SaintPresentation.fallbackApolytikion(for: self)
    }
}

@MainActor
final class SaintFavoritesStore: ObservableObject {
    static let shared = SaintFavoritesStore()

    @Published private(set) var favoriteIDs: Set<String>
    private let storageKey = "klimax.saints.favoriteIDs"

    private init() {
        favoriteIDs = Set(UserDefaults.standard.stringArray(forKey: storageKey) ?? [])
    }

    func contains(_ saint: SaintEntry) -> Bool {
        favoriteIDs.contains(saint.id)
    }

    func add(_ saint: SaintEntry) {
        if !contains(saint) { toggle(saint) }
    }

    func toggle(_ saint: SaintEntry) {
        toggle(id: saint.id)
    }

    func toggle(id: String) {
        if !favoriteIDs.insert(id).inserted { favoriteIDs.remove(id) }
        UserDefaults.standard.set(Array(favoriteIDs).sorted(), forKey: storageKey)
    }

    func favoriteResults(in ranks: [SaintRank]) -> [SaintSearchResult] {
        ranks.flatMap { rank in
            rank.saints.compactMap { saint in
                favoriteIDs.contains(saint.id) ? SaintSearchResult(saint: saint, rank: rank) : nil
            }
        }
    }
}

// The saint's apolytikion. `textEl` is the traditional hymn verbatim (public
// domain); `echos` is its mode (e.g. «Ἦχος δ´»).
struct Apolytikion: Codable, Hashable {
    let echos: String?
    let textEl: String
    let sourceNote: String?
}

private enum SaintPresentation {
    private static let explicitCardNames: [String: String] = [
        "andreasstratilatis": "Ἅγιος Ἀνδρέας ὁ Στρατηλάτης"
    ]

    static func cardName(for saint: SaintEntry) -> String {
        if let explicit = explicitCardNames[saint.id] { return explicit }

        let words = saint.name.split(whereSeparator: \.isWhitespace).map(String.init)
        let keys = words.map(key)
        guard !keys.isEmpty, isSingularSaint(keys[0]) else { return saint.name }

        for index in keys.indices where keys[index] == "και" {
            let tail = Array(keys.suffix(from: index + 1))
            guard marksCompanionGroup(tail) else { continue }
            let concise = words.prefix(index).joined(separator: " ")
            if !concise.isEmpty { return concise }
        }
        return saint.name
    }

    static func fallbackBio(for saint: SaintEntry) -> [String] {
        if saint.id == "andreasstratilatis" {
            return [
                "Ὁ Ἅγιος Ἀνδρέας ἦταν χριστιανὸς ἀξιωματικὸς καὶ στρατηλάτης. Ὅταν τὸ μικρὸ στράτευμα ποὺ διοικοῦσε βρέθηκε ἀπέναντι σὲ πολυάριθμο ἐχθρό, προέτρεψε τοὺς στρατιῶτες νὰ ἐπικαλεστοῦν μὲ πίστη τὸν Χριστό. Μετὰ τὴ νίκη τους, πολλοὶ ἀπὸ αὐτοὺς πίστεψαν καὶ βαπτίστηκαν.",
                "Ὅταν ὁ ἀρχιστράτηγος Ἀντίοχος πληροφορήθηκε τὴ μεταστροφὴ τους, ἔστειλε στρατιῶτες γιὰ νὰ τοὺς ἀφοπλίσουν. Ὁ Ἀνδρέας ὁδήγησε καὶ ἄλλους στὴν πίστη, καὶ τελικὰ ὁ ἴδιος καὶ οἱ 2.593 συναθλητές του μαρτύρησαν γιὰ τὸν Χριστό. Ἡ κοινὴ μνήμη τους τιμᾶται στὶς 19 Αὐγούστου."
            ]
        }

        let identity = key("\(saint.displayName) \(saint.rankTitle ?? "")")
        let article = grammaticalArticle(for: saint.displayName)
        let possessive = article == "Οἱ" ? "τους" : (article == "Ἡ" ? "της" : "του")
        let feastText = saint.feast.flatMap { $0.isEmpty ? nil : $0 }
            .map { " Ἡ μνήμη \(possessive) τιμᾶται στὶς \($0)." } ?? ""

        let service: String
        if identity.contains("αποστολ") {
            service = "τιμᾶται ἀνάμεσα στοὺς Ἀποστόλους καὶ τοὺς κήρυκες τοῦ Εὐαγγελίου."
        } else if identity.contains("προφητ") {
            service = "τιμᾶται ἀνάμεσα στοὺς Προφῆτες, ποὺ διακόνησαν τὸ θέλημα τοῦ Θεοῦ."
        } else if identity.contains("μαρτυρ") {
            service = "τιμᾶται γιὰ τὴ σταθερὴ ὁμολογία τοῦ Χριστοῦ καὶ τὸ μαρτυρικὸ του φρόνημα."
        } else if identity.contains("οσιο") || identity.contains("ασκητ") {
            service = "τιμᾶται γιὰ τὴν ἀσκητικὴ ζωή, τὴν προσευχὴ καὶ τὴν ἀφοσίωσή του στὸν Θεό."
        } else if identity.contains("επισκοπ") || identity.contains("πατριαρχ") || identity.contains("ιεραρχ") {
            service = "τιμᾶται ὡς ποιμένας τῆς Ἐκκλησίας καὶ διδάσκαλος τῆς Ὀρθόδοξης πίστης."
        } else if identity.contains("ομολογητ") {
            service = "τιμᾶται γιὰ τὴ σταθερὴ ὁμολογία καὶ τὴν πιστότητά του στὴν Ἐκκλησία."
        } else {
            service = "τιμᾶται στὸ Ἁγιολόγιο τῆς Ὀρθόδοξης Ἐκκλησίας."
        }

        var paragraphs = ["\(article) \(saint.displayName) \(service)\(feastText)"]
        if let commemoration = saint.commemorationTitle {
            paragraphs.append("Ἡ πλήρης κοινὴ μνήμη τοῦ Ὡρολογίου καταγράφεται ὡς: «\(commemoration)». Οἱ συναθλητὲς καὶ οἱ λοιποὶ τιμώμενοι διατηροῦνται ἔτσι στὴν ἐορτολογικὴ πληροφορία, χωρὶς νὰ μετατρέπονται σὲ ὄνομα τῆς προσωπικῆς κάρτας.")
        }
        return paragraphs
    }

    static func fallbackApolytikion(for saint: SaintEntry) -> Apolytikion {
        if saint.id == "andreasstratilatis" {
            return Apolytikion(
                echos: "Ἦχος γ´. Θείας πίστεως.",
                textEl: "Θείας πίστεως, τῇ δυναστείᾳ, προσενήνοχας, ὡς στρατηγέτης, τῷ Παντάνακτι στρατὸν θεοσύλλεκτον· τύπος γὰρ τούτων Ἀνδρέα γενόμενος, μαρτυρικῶς σὺν αὐτοῖς ἠνδραγάθησας. Μεθ᾿ ὧν πρέσβευε, Κυρίῳ τῷ σὲ δοξάσαντι, δωρήσασθαι ἡμῖν τὸ μέγα ἔλεος.",
                sourceNote: "Ἰδιαίτερον ἀπολυτίκιον τῆς κοινῆς μνήμης (δημόσια κτῆσις)"
            )
        }

        let identity = key("\(saint.displayName) \(saint.rankTitle ?? "")")
        let plural = grammaticalArticle(for: saint.displayName) == "Οἱ" || saint.commemorationTitle != nil
        let female = identity.hasPrefix("αγια ")
            || identity.hasPrefix("οσια ")
            || identity.contains("παρθενομαρτυ")

        if identity.contains("αποστολ") {
            return common("Ἦχος γ´", "Ἀπόστολοι ἅγιοι, πρεσβεύσατε τῷ ἐλεήμονι Θεῷ, ἵνα πταισμάτων ἄφεσιν παράσχῃ ταῖς ψυχαῖς ἡμῶν.", "Κοινὸν Ἀποστόλων")
        }
        if identity.contains("προφητ") {
            return common("Ἦχος β´", "Τῶν Προφητῶν σου τὴν μνήμην, Κύριε, ἑορτάζοντες, δι᾿ αὐτῶν σε δυσωποῦμεν· σῶσον τὰς ψυχὰς ἡμῶν.", "Κοινὸν Προφητῶν")
        }
        if identity.contains("μαρτυρ") {
            if plural {
                return common("Ἦχος δ´", "Οἱ Μάρτυρές σου, Κύριε, ἐν τῇ ἀθλήσει αὐτῶν, στεφάνους ἐκομίσαντο τῆς ἀφθαρσίας, ἐκ σοῦ τοῦ Θεοῦ ἡμῶν· σχόντες γὰρ τὴν ἰσχύν σου, τοὺς τυράννους καθεῖλον, ἔθραυσαν καὶ δαιμόνων τὰ ἀνίσχυρα θράση. Αὐτῶν ταῖς ἱκεσίαις, Χριστὲ ὁ Θεός, σῶσον τὰς ψυχὰς ἡμῶν.", "Κοινὸν πλειόνων Μαρτύρων")
            }
            if female {
                return common("Ἦχος δ´", "Ἡ ἀμνάς σου Ἰησοῦ, κράζει μεγάλῃ τῇ φωνῇ· Σὲ Νυμφίε μου ποθῶ, καὶ σὲ ζητοῦσα ἀθλῶ, καὶ συσταυροῦμαι καὶ συνθάπτομαι τῷ βαπτισμῷ σου· καὶ πάσχω διὰ σέ, ὡς βασιλεύσω σὺν σοί, καὶ θνήσκω ὑπὲρ σοῦ, ἵνα καὶ ζήσω ἐν σοί. Αὐτῆς πρεσβείαις, ὡς ἐλεήμων, σῶσον τὰς ψυχὰς ἡμῶν.", "Κοινὸν Μάρτυρος γυναικός")
            }
            return common("Ἦχος δ´", "Ὁ Μάρτυς σου, Κύριε, ἐν τῇ ἀθλήσει αὐτοῦ, τὸ στέφος ἐκομίσατο τῆς ἀφθαρσίας, ἐκ σοῦ τοῦ Θεοῦ ἡμῶν· ἔχων γὰρ τὴν ἰσχύν σου, τοὺς τυράννους καθεῖλεν, ἔθραυσε καὶ δαιμόνων τὰ ἀνίσχυρα θράση. Αὐτοῦ ταῖς ἱκεσίαις, Χριστὲ ὁ Θεός, σῶσον τὰς ψυχὰς ἡμῶν.", "Κοινὸν ἑνὸς Μάρτυρος")
        }
        if identity.contains("οσιο") || identity.contains("ασκητ") {
            if female {
                return common("Ἦχος πλ. δ´", "Ἐν σοὶ Μῆτερ ἀκριβῶς διεσώθη τὸ κατ᾿ εἰκόνα· λαβοῦσα γὰρ τὸν σταυρόν, ἠκολούθησας τῷ Χριστῷ, καὶ πράττουσα ἐδίδασκες, ὑπερορᾶν μὲν σαρκός, παρέρχεται γάρ, ἐπιμελεῖσθαι δὲ ψυχῆς, πράγματος ἀθανάτου· διὸ καὶ μετὰ Ἀγγέλων συναγάλλεται, Ὁσία, τὸ πνεῦμά σου.", "Κοινὸν Ὁσίας")
            }
            return common("Ἦχος πλ. δ´", "Ἐν σοὶ Πάτερ ἀκριβῶς διεσώθη τὸ κατ᾿ εἰκόνα· λαβὼν γὰρ τὸν σταυρόν, ἠκολούθησας τῷ Χριστῷ, καὶ πράττων ἐδίδασκες, ὑπερορᾶν μὲν σαρκός, παρέρχεται γάρ, ἐπιμελεῖσθαι δὲ ψυχῆς, πράγματος ἀθανάτου· διὸ καὶ μετὰ Ἀγγέλων συναγάλλεται, Ὅσιε, τὸ πνεῦμά σου.", "Κοινὸν Ὁσίου")
        }
        if identity.contains("αναργυρ") {
            return common("Ἦχος πλ. δ´", "Ἅγιοι Ἀνάργυροι καὶ θαυματουργοί, ἐπισκέψασθε τὰς ἀσθενείας ἡμῶν· δωρεὰν ἐλάβετε, δωρεὰν δότε ἡμῖν.", "Κοινὸν Ἀναργύρων")
        }
        if identity.contains("αρχαγγελ") || identity.contains("ασωματ") {
            return common("Ἦχος δ´", "Τῶν οὐρανίων στρατιῶν Ἀρχιστράτηγοι, δυσωποῦμεν ὑμᾶς ἀεὶ ἡμεῖς οἱ ἀνάξιοι, ἵνα ταῖς ὑμῶν δεήσεσι τειχίσητε ἡμᾶς, σκέπῃ τῶν πτερύγων τῆς ἀΰλου ὑμῶν δόξης.", "Κοινὸν Ἀρχαγγέλων")
        }
        if identity.contains("επισκοπ") || identity.contains("πατριαρχ") || identity.contains("ιεραρχ") {
            return common("Ἦχος δ´", "Κανόνα πίστεως καὶ εἰκόνα πραότητος, ἐγκρατείας διδάσκαλον, ἀνέδειξέ σε τῇ ποίμνῃ σου ἡ τῶν πραγμάτων ἀλήθεια· διὰ τοῦτο ἐκτήσω τῇ ταπεινώσει τὰ ὑψηλά, τῇ πτωχείᾳ τὰ πλούσια. Πάτερ Ἱεράρχα, πρέσβευε Χριστῷ τῷ Θεῷ, σωθῆναι τὰς ψυχὰς ἡμῶν.", "Κοινὸν Ἱεράρχου")
        }
        return common("Ἦχος δ´", "Ὁ Θεὸς τῶν Πατέρων ἡμῶν, ὁ ποιῶν ἀεὶ μεθ᾿ ἡμῶν κατὰ τὴν σὴν ἐπιείκειαν, μὴ ἀποστήσῃς τὸ ἔλεός σου ἀφ᾿ ἡμῶν, ἀλλὰ ταῖς αὐτῶν ἱκεσίαις, ἐν εἰρήνῃ κυβέρνησον τὴν ζωὴν ἡμῶν.", "Κοινὸν Ἁγίων")
    }

    private static func common(_ echos: String, _ text: String, _ label: String) -> Apolytikion {
        Apolytikion(echos: echos, textEl: text, sourceNote: "\(label) (δημόσια κτῆσις)")
    }

    private static func grammaticalArticle(for name: String) -> String {
        let first = key(name.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? "")
        if ["αγιοι", "αγιες", "οσιοι", "οσιες"].contains(first) { return "Οἱ" }
        if ["αγια", "οσια", "δικαια", "προφητις"].contains(first) { return "Ἡ" }
        return "Ὁ"
    }

    private static func isSingularSaint(_ first: String) -> Bool {
        ["αγιος", "αγια", "οσιος", "οσια", "δικαιος", "δικαια", "προφητης", "προφητις"].contains(first)
    }

    private static func marksCompanionGroup(_ tail: [String]) -> Bool {
        guard !tail.isEmpty else { return false }
        if tail.starts(with: ["των", "συν"]) || tail.starts(with: ["οι", "συν"]) || tail.starts(with: ["οι", "μαζι"]) { return true }
        if tail.starts(with: ["η", "συνοδεια"]) || tail.starts(with: ["τα", "παιδια"]) || tail.starts(with: ["τα", "τεκνα"]) { return true }
        guard tail[0] == "οι" || tail[0] == "τα" else { return false }
        guard tail.count > 1 else { return false }
        let groupWords: Set<String> = ["δυο", "τρεις", "τρια", "τεσσερις", "πεντε", "εξι", "επτα", "οκτω", "εννεα", "δεκα", "σαραντα", "σαρανταπεντε", "εκατον", "διακοσιοι", "τριακοσιοι", "χιλιοι", "μαρτυρησαντες"]
        return groupWords.contains(tail[1]) || Int(tail[1]) != nil
    }

    private static func key(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el"))
            .lowercased()
            .replacingOccurrences(of: #"[^a-zα-ω0-9]+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// The same silhouette marks a category in the catalogue, collection and iconostasis.
enum SaintGlyph {
    static func forRank(_ id: String, size: CGFloat) -> some View {
        symbol(for: id)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private static func symbol(for id: String) -> Image {
        switch id {
        case "apostoloi":   Image(systemName: "scroll.fill")
        case "profitai":    Image(systemName: "flame.fill")
        case "ierarchai":   Image(.saintGlyphMitre)
        case "martyres":    Image(systemName: "crown.fill")
        case "osioi":       Image(.saintGlyphRope)
        case "omologitai":  Image(.saintGlyphConfession)
        case "anargyroi":   Image(systemName: "cross.case.fill")
        case "neomartyres": Image(.saintGlyphMartyrCross)
        case "dikaioi":     Image(.saintGlyphScales)
        case "agioi":       Image(.saintGlyphHalo)
        case "isapostoloi": Image(.saintGlyphMission)
        case "asomatoi":    Image(.saintGlyphWings)
        case "theotokos":   Image(systemName: "star.circle.fill")
        case "myroforoi":   Image(systemName: "drop.fill")
        case "synaxeis":    Image(systemName: "person.3.fill")
        default:            Image(systemName: "person.fill")
        }
    }
}

// ===========================================================================
// MARK: - Store  (bundled seed → cache → optional Sanity refresh)
// ===========================================================================

@Observable
final class SaintsStore {
    static let shared = SaintsStore()

    private(set) var ranks: [SaintRank] = [] {
        didSet { catalogRevision += 1 }
    }
    private(set) var catalogRevision = 0
    private(set) var isLoading = false
    private(set) var loadError: String?

    private static let projectID = "uqaka7yh"
    private static let dataset   = "production"

    func load() async {
        guard ranks.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let bundled = try? Self.loadBundled()

        // The entire catalogue is available immediately on a clean, offline
        // installation. A network refresh only enriches this local baseline.
        if let bundled {
            ranks = bundled.ranks
            loadError = nil
        }

        if let cached = Self.loadCache(), !cached.ranks.isEmpty {
            ranks = bundled.map { Self.enrich(cached, with: $0).ranks } ?? cached.ranks
            loadError = nil
        }

        do {
            let live = try await Self.fetchFromSanity()
            if !live.ranks.isEmpty {
                let resolved = bundled.map { Self.enrich(live, with: $0) } ?? live
                ranks = resolved.ranks
                loadError = nil
                Self.saveCache(resolved)
                return
            }
        } catch { /* the bundled catalogue remains active */ }

        if ranks.isEmpty {
            loadError = "Δὲν φορτώθηκαν οἱ Ἅγιοι."
        }
    }

    // Flat lookup across every rank — lets the eortologio resolve a day's
    // `saintId` to the saint's catalogue entry and navigate to its page.
    func saint(byId id: String) -> SaintEntry? {
        for rank in ranks {
            if let match = rank.saints.first(where: { $0.id == id }) { return match }
        }
        return nil
    }

    private struct SanityResult: Codable { let result: SaintsData }
    private static func fetchFromSanity() async throws -> SaintsData {
        let groq = """
        {"schemaVersion":1,"language":"grc-polytonic","ranks":\
        *[_type=="saintRank"]|order(order)\
        {"id":rankId,titleGreek,titleEnglish,subtitle,saints}}
        """
        let encoded = groq.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        guard let url = URL(string:
            "https://\(projectID).apicdn.sanity.io/v2021-06-07/data/query/\(dataset)?query=\(encoded)")
        else { throw URLError(.badURL) }
        var req = URLRequest(url: url); req.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200
        else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(SanityResult.self, from: data).result
    }

    private static func loadBundled() throws -> SaintsData {
        guard let url = Bundle.main.url(forResource: "saints", withExtension: "json") else {
            throw NSError(domain: "Klimax", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "saints.json not in the app bundle"])
        }
        return try JSONDecoder().decode(SaintsData.self, from: Data(contentsOf: url))
    }

    /// Sanity controls ordering and editorial updates, while the bundled
    /// catalogue guarantees that a stale live document cannot erase a life,
    /// hymn, or newly imported saint from the application.
    private static func enrich(_ primary: SaintsData, with bundled: SaintsData) -> SaintsData {
        let bundledRanks = Dictionary(uniqueKeysWithValues: bundled.ranks.map { ($0.id, $0) })
        var includedRankIDs = Set<String>()

        var mergedRanks = primary.ranks.map { liveRank -> SaintRank in
            includedRankIDs.insert(liveRank.id)
            guard let seedRank = bundledRanks[liveRank.id] else { return liveRank }

            let seedSaints = Dictionary(uniqueKeysWithValues: seedRank.saints.map { ($0.id, $0) })
            var includedSaintIDs = Set<String>()
            var saints = liveRank.saints.map { liveSaint -> SaintEntry in
                includedSaintIDs.insert(liveSaint.id)
                guard let seed = seedSaints[liveSaint.id] else { return liveSaint }
                return merge(liveSaint, with: seed)
            }
            saints.append(contentsOf: seedRank.saints.filter { !includedSaintIDs.contains($0.id) })

            return SaintRank(
                id: liveRank.id,
                titleGreek: liveRank.titleGreek,
                titleEnglish: liveRank.titleEnglish ?? seedRank.titleEnglish,
                subtitle: liveRank.subtitle ?? seedRank.subtitle,
                saints: saints
            )
        }
        mergedRanks.append(contentsOf: bundled.ranks.filter { !includedRankIDs.contains($0.id) })
        return SaintsData(
            schemaVersion: primary.schemaVersion ?? bundled.schemaVersion,
            language: primary.language ?? bundled.language,
            ranks: mergedRanks
        )
    }

    private static func merge(_ primary: SaintEntry, with bundled: SaintEntry) -> SaintEntry {
        let primaryBio = (primary.bio ?? []).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let bundledBio = (bundled.bio ?? []).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let primaryHymn = primary.apolytikion.flatMap {
            $0.textEl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
        }
        let directBundledSource = bundled.sourceUrl.flatMap { value in
            value == "https://www.saint.gr" || value == "https://saint.gr" ? nil : value
        }
        let primaryIsKlimaxComposition = primary.source?.localizedCaseInsensitiveContains("Klimax") == true
            || primary.source?.localizedCaseInsensitiveContains("Σύνθεση") == true
            || primary.source?.localizedCaseInsensitiveContains("Σημείωση") == true
        let useBundledBio = primaryBio.isEmpty
            || (primaryIsKlimaxComposition
                && directBundledSource != nil
                && bundledBio.joined(separator: " ").count > primaryBio.joined(separator: " ").count)

        return SaintEntry(
            id: primary.id,
            name: primary.name.isEmpty ? bundled.name : primary.name,
            nameEnglish: primary.nameEnglish ?? bundled.nameEnglish,
            feast: primary.feast ?? bundled.feast,
            icon: primary.icon.flatMap {
                $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
            } ?? bundled.icon,
            rankTitle: primary.rankTitle ?? bundled.rankTitle,
            bio: useBundledBio ? bundledBio : primaryBio,
            apolytikion: primaryHymn ?? bundled.apolytikion,
            source: useBundledBio ? (bundled.source ?? primary.source) : (primary.source ?? bundled.source),
            sourceUrl: directBundledSource ?? primary.sourceUrl ?? bundled.sourceUrl
        )
    }

    private static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("saints_cache.json")
    }
    private static func saveCache(_ d: SaintsData) {
        if let data = try? JSONEncoder().encode(d) { try? data.write(to: cacheURL) }
    }
    private static func loadCache() -> SaintsData? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(SaintsData.self, from: data)
    }
}

// ===========================================================================
// MARK: - Catalogue (the "Ἅγιοι" root — list of ranks)
// ===========================================================================

// Keep the catalogue and its search data intact when the interface language changes.
extension Locale {
    func saintName(_ saint: SaintEntry) -> String {
        guard isOrthodoxEnglish else { return saint.displayName }
        let reviewed = orthodox(saint.name)
        if reviewed != saint.name { return reviewed }
        if let name = saint.nameEnglish?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        return saint.displayName
    }

    func saintRank(_ rank: SaintRank) -> String {
        catalogueTitle(rank.titleGreek, english: rank.titleEnglish?.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    // The catalogue includes fixed dates, paired dates and named movable feasts.
    func saintFeast(_ source: String) -> String {
        guard isOrthodoxEnglish else { return source }
        return source.interfaceGreek.components(separatedBy: " & ").map { feast in
            let parts = feast.split(separator: " ", maxSplits: 1)
            guard parts.count == 2, Int(parts[0]) != nil else { return orthodox(feast) }
            return "\(parts[0]) \(orthodox(String(parts[1])))"
        }.joined(separator: " & ")
    }
}

struct SaintsCatalogView: View {
    @Namespace private var rankZoom
    @Namespace private var browseSelection
    var topInset: CGFloat
    let rank: SaintRank?
    @State private var rankID: String?
    @State private var catalog: [SaintCollectionItem]?
    @State private var browsePosition = ScrollPosition(edge: .top)
    @State private var pinned = false
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let tour: SaintsTour?
    private var ranks: [SaintRank] { tour?.ranks ?? store.ranks }

    init(topInset: CGFloat = 12, rank: SaintRank? = nil, startsInCollection: Bool = false, tour: SaintsTour? = nil) {
        self.tour = tour
        self.topInset = topInset
        self.rank = rank
        _showingCollection = State(initialValue: rank == nil && startsInCollection)
    }
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var store = SaintsStore.shared
    @State private var query = ""
    @State private var showingCollection = false
    @ObservedObject private var favorites = SaintFavoritesStore.shared

    private var pageTitle: String {
        rank.map { locale.saintRank($0) } ?? locale.orthodox("Άγιοι")
    }

    private var searchResults: [SaintSearchResult] {
        SaintSearchResult.find(query, in: ranks)
    }

    private var favoriteResults: [SaintSearchResult] {
        favorites.favoriteResults(in: ranks)
    }

    var body: some View {
        ZStack {
            if showingCollection { Paper.bg.ignoresSafeArea() }
            if ranks.isEmpty && store.isLoading {
                ProgressView().tint(Paper.gold)
            } else if ranks.isEmpty, let err = store.loadError {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 26)).foregroundStyle(Paper.gold)
                    Text(locale.orthodox(err)).font(.system(size: 13)).foregroundStyle(Paper.inkMute)
                        .multilineTextAlignment(.center).padding(.horizontal, 40)
                }
            } else if let rank {
                ScrollView { SaintCategoryContent(rank: rank, tour: tour) }
            } else {
                // Keep one scroll view and one picker alive. Only the incoming
                // content rises, without animating the height of the whole gallery.
                ScrollView {
                    VStack(spacing: 12) {
                        inlinePicker.padding(.horizontal, 20).padding(.top, 4)
                        if showingCollection {
                            if let catalog {
                                SaintCollectionView(ranks: ranks, catalog: catalog, rankID: $rankID)
                                    .logosBlockRise(0)
                            } else {
                                ProgressView().tint(Gild.accentForeground).padding(.top, 36)
                            }
                        } else {
                            biographies.logosBlockRise(0)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollPosition($browsePosition)
                .onScrollGeometryChange(for: Bool.self) { scroll in
                    scroll.contentOffset.y + scroll.contentInsets.top > 48
                } action: { _, raised in
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { pinned = raised }
                }
            }
        }
        .navigationTitle(pageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if rank == nil && pinned {
                    SaintBrowsePicker(collection: browseSection, compact: true, selection: browseSelection)
                        .transition(.opacity.combined(with: .offset(y: reduceMotion ? 0 : 7)))
                } else {
                    Text(pageTitle)
                        .font(.headline).lineLimit(1).minimumScaleFactor(0.65)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(pinned ? .visible : .automatic, for: .navigationBar)
        .task { if tour == nil { await store.load() } }
        .task(id: store.catalogRevision) {
            guard tour == nil, rank == nil, !ranks.isEmpty else { return }
            // Validate the quiz bundle and index the cards before the first
            // switch. Rebuild only if a fresh catalogue replaces the ranks.
            let snapshot = ranks
            let items = await Task.detached(priority: .userInitiated) {
                snapshot.saintCollectionItems
            }.value
            guard !Task.isCancelled else { return }
            catalog = items
        }
    }

    private var biographies: some View {
        VStack(spacing: 12) {
            SaintSearchField(query: $query).allowsHitTesting(tour == nil)
                .padding(.bottom, 2)

            if saintSearchKey(query).isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Γνώρισε τους Αγίους")
                        .font(.system(size: 26, weight: .semibold, design: .serif)).foregroundStyle(Paper.ink)
                    Text("Βίοι, λόγοι και μνήμες. Διάλεξε μια κατηγορία για να ξεκινήσεις.")
                        .font(.subheadline).foregroundStyle(Paper.inkMute)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)

                if !favoriteResults.isEmpty {
                    NavigationLink {
                        SaintFavoritesView(ranks: ranks)
                    } label: {
                        SaintFavoritesRow(count: favoriteResults.count)
                    }
                    .buttonStyle(.plain).allowsHitTesting(tour == nil)
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                    ForEach(ranks) { rank in
                        if let tour {
                            if rank.id == "apostoloi" {
                                Button(action: tour.open) { SaintRankRow(rank: rank) }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("guide.saint.rank")
                                    .guideFocus(true)
                            } else {
                                SaintRankRow(rank: rank).accessibilityHidden(true)
                            }
                        } else {
                            NavigationLink {
                                SaintsCatalogView(rank: rank).cardZoom(from: rank.id, in: rankZoom)
                            } label: {
                                SaintRankRow(rank: rank)
                            }
                            .buttonStyle(.plain)
                            .cardZoomSource(rank.id, in: rankZoom)
                        }
                    }
                }
            } else if searchResults.isEmpty {
                emptySearchState
                    .padding(.top, 28)
            } else {
                searchResultsLabel
                LazyVStack(spacing: 12) {
                    ForEach(searchResults) { result in
                        NavigationLink { SaintDetailView(saint: result.saint) } label: {
                            SaintSearchRow(result: result)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Spacer(minLength: 24)
        }
        .padding(.horizontal, 20)
    }

    private var browseSection: Binding<Bool> {
        Binding(get: { showingCollection }, set: { next in
            guard tour == nil, next != showingCollection else { return }
            browsePosition.scrollTo(edge: .top)
            pinned = false
            showingCollection = next
        })
    }

    private var inlinePicker: some View {
        SaintBrowsePicker(collection: browseSection, compact: false, selection: browseSelection)
            .padding(.top, topInset)
            .opacity(pinned ? 0 : 1)
            .allowsHitTesting(!pinned)
            .accessibilityHidden(pinned)
    }

    private var searchResultsLabel: some View {
        Text("ΑΠΟΤΕΛΕΣΜΑΤΑ")
            .font(.system(size: 10, weight: .semibold)).tracking(2.5)
            .foregroundStyle(Paper.gold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 4)
    }

    private var emptySearchState: some View {
        VStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Paper.gold.opacity(0.9))
            Text("Δὲν βρέθηκε ἅγιος")
                .font(.system(size: 18, weight: .regular, design: .serif))
                .foregroundStyle(Paper.ink)
            Text("Δοκίμασε μὲ λιγότερες λέξεις ἢ χωρὶς τόνους.")
                .font(.system(size: 12))
                .foregroundStyle(Paper.inkMute)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
    }
}

struct SaintSearchField: View {
    @Binding var query: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.8))
            TextField("Αναζήτηση αγίου…", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(Paper.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Paper.inkMute.opacity(0.55))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Καθαρισμός αναζήτησης")
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(0.035), radius: 8, x: 0, y: 4)
    }
}

struct SaintBrowsePicker: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var collection: Bool
    let compact: Bool
    let selection: Namespace.ID

    var body: some View {
        HStack(spacing: 2) {
            button("Βίοι Αγίων", symbol: "book.closed", opensCollection: false)
            button("Η συλλογή μου", symbol: "rectangle.stack", opensCollection: true)
        }
        .padding(3)
        .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: collection)
        .background(.thinMaterial, in: Capsule())
        .overlay { Capsule().strokeBorder(Paper.hairline.opacity(0.7)) }
    }

    private func button(_ title: LocalizedStringKey, symbol: String, opensCollection: Bool) -> some View {
        let selected = collection == opensCollection
        return Button { collection = opensCollection } label: {
            HStack(spacing: 5) {
                if !compact { Image(systemName: symbol) }
                Text(title).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.system(size: compact ? 12 : 13, weight: .semibold))
            .padding(.horizontal, compact ? 9 : 6)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 32 : 44)
            .foregroundStyle(selected ? Gild.accentForeground : Paper.inkSoft)
            .background {
                if selected {
                    Capsule().fill(Paper.card).matchedGeometryEffect(id: compact, in: selection)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct SaintCollectionEntryRow: View {
    let hasCollectedCards: Bool

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Paper.gold.opacity(0.11))
                    .frame(width: 31, height: 43)
                    .rotationEffect(.degrees(-8))
                    .offset(x: -5)

                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Paper.gold.opacity(0.78),
                                Paper.gold.opacity(0.34)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 31, height: 43)
                    .rotationEffect(.degrees(5))
                    .offset(x: 5)

                Image(systemName: "cross.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Paper.card)
                    .offset(x: 5)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text("Συλλογὴ Ἁγίων")
                    .font(.system(size: 19, weight: .regular, design: .serif))
                    .foregroundStyle(Paper.ink)

                Text(
                    hasCollectedCards
                        ? "Οἱ κάρτες μνήμης ποὺ κράτησες."
                        : "Γνώρισε τοὺς Ἁγίους μέσα ἀπὸ κάρτες μνήμης."
                )
                .font(.system(size: 12, design: .serif))
                .foregroundStyle(Paper.inkMute)
                .lineLimit(2)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.6))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Paper.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Paper.gold.opacity(0.30), lineWidth: 1)
                )
        )
    }
}

private struct SaintFavoritesRow: View {
    @Environment(\.locale) private var locale
    let count: Int

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Paper.gold.opacity(0.16)).frame(width: 44, height: 44)
                Image(systemName: "star.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Paper.gold)
            }
            SaintCategoryCaption(title: locale.orthodox("Αγαπημένοι"), count: count, alignment: .leading)
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Paper.inkMute.opacity(0.6))
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Paper.card)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Paper.gold.opacity(0.30), lineWidth: 1)))
    }
}

/// A rank is either one name or a pair. Fit the shared type size to the
/// available width before SwiftUI can push part of a word onto another line.
struct SaintRankLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .lineLimit(title.contains(" ") ? 2 : 1)
            .minimumScaleFactor(0.55)
    }
}

private struct SaintCategoryCaption: View {
    let title: String
    let count: Int
    var alignment: HorizontalAlignment = .center

    var body: some View {
        VStack(alignment: alignment, spacing: 5) {
            SaintRankLabel(title: title)
                .font(.system(size: 21, weight: .semibold, design: .serif))
                .foregroundStyle(Paper.ink)
                .multilineTextAlignment(alignment == .leading ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
            (count == 1 ? Text("1 Άγιος") : Text("\(count) Άγιοι"))
                .font(.system(size: 12)).foregroundStyle(Paper.inkMute)
        }
    }
}

struct SaintRankRow: View {
    let rank: SaintRank
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 14) {
            SaintGlyph.forRank(rank.id, size: 44)
                .foregroundStyle(Gild.accentForeground)
                .frame(height: 48)
            SaintCategoryCaption(title: locale.saintRank(rank), count: rank.saints.count)
                .frame(minHeight: 68)
        }
        .frame(maxWidth: .infinity, minHeight: 154)
        .overlay(alignment: .topTrailing) {
            Image(systemName: "arrow.up.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Gild.accentForeground)
                .accessibilityHidden(true)
        }
        .padding(16)
        .modifier(LogosObjectSurface(kind: .iconPanel))
    }
}

private struct SaintFavoritesView: View {
    let ranks: [SaintRank]
    @ObservedObject private var favorites = SaintFavoritesStore.shared

    private var results: [SaintSearchResult] {
        favorites.favoriteResults(in: ranks)
    }

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(results) { result in
                        NavigationLink { SaintDetailView(saint: result.saint) } label: {
                            SaintSearchRow(result: result)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
            }
        }
        .navigationTitle("Αγαπημένοι")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SaintSearchRow: View {
    let result: SaintSearchResult
    var body: some View { SaintRow(saint: result.saint, rankID: result.rank.id) }
}

// MARK: - Saints within a category
private struct SaintCategoryContent: View {
    let rank: SaintRank
    var tour: SaintsTour?
    @Environment(\.locale) private var locale
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("ΒΙΟΙ ΑΓΙΩΝ").font(.system(size: 10, weight: .semibold)).tracking(2)
                        .foregroundStyle(LogosReadingPalette.saints)
                    SaintRankLabel(title: locale.saintRank(rank))
                        .font(.system(size: 28, weight: .semibold, design: .serif)).foregroundStyle(Paper.ink)
                    if let subtitle = rank.subtitle, !subtitle.isEmpty {
                        Text(locale.orthodox(subtitle).interfaceGreek).font(.subheadline).foregroundStyle(Paper.inkSoft)
                    }
                    (rank.saints.count == 1 ? Text("1 βίος") : Text("\(rank.saints.count) βίοι"))
                        .font(.caption).foregroundStyle(Paper.inkMute)
                }
                Spacer(minLength: 0)
                SaintGlyph.forRank(rank.id, size: 32)
                    .foregroundStyle(LogosReadingPalette.saints.opacity(0.65))
            }
            .padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .modifier(LogosObjectSurface(kind: .iconPanel))
            .padding(.bottom, 10)

            ForEach(rank.saints) { saint in
                if let tour {
                    if saint.id == "petros" {
                        Button(action: tour.open) { SaintRow(saint: saint, rankID: rank.id) }
                            .buttonStyle(CalmCardStyle())
                            .accessibilityIdentifier("guide.saint.petros")
                            .guideFocus(true, radius: 22)
                    } else {
                        SaintRow(saint: saint, rankID: rank.id).accessibilityHidden(true)
                    }
                } else {
                    NavigationLink { SaintDetailView(saint: saint).navigationTransition(.automatic) } label: { SaintRow(saint: saint, rankID: rank.id) }
                        .buttonStyle(CalmCardStyle())
                }
            }
        }.padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 40)
    }
}

struct SaintRow: View {
    let saint: SaintEntry
    let rankID: String
    @Environment(\.locale) private var locale
    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(LogosReadingPalette.saints.opacity(0.08))
                SaintGlyph.forRank(rankID, size: 24)
                    .foregroundStyle(LogosReadingPalette.saints)
                if let icon = saint.icon, !icon.isEmpty {
                    PreparedCardArtwork(icon) { image in image.resizable().scaledToFill() }
                }
            }
            .frame(width: 62, height: 78).clipShape(RoundedRectangle(cornerRadius: 14))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 7) {
                Text(locale.saintName(saint))
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(Paper.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let feast = saint.feast, !feast.isEmpty {
                    Label(locale.saintFeast(feast), systemImage: "calendar")
                        .font(.caption).foregroundStyle(Paper.inkMute)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .medium))
                .foregroundStyle(LogosReadingPalette.saints)
        }
        .padding(14)
        .modifier(LogosReadingSurface(tint: LogosReadingPalette.saints, cornerRadius: 22))
    }
}

// Round icon: real image if we have one, otherwise the rank symbol.
private struct SaintAvatar: View {
    let icon: String?
    let rankID: String
    let size: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(Paper.gold.opacity(0.12)).frame(width: size, height: size)
            if let icon, !icon.isEmpty, UIImage(named: icon) != nil {
                Image(icon).resizable().scaledToFill()
                    .frame(width: size, height: size).clipShape(Circle())
            } else {
                SaintGlyph.forRank(rankID, size: size * 0.4)
                    .foregroundStyle(Paper.gold)
            }
        }
    }
}

// ===========================================================================
// MARK: - Detail (icon on top + life beneath — life filled next step)
// ===========================================================================

struct SaintDetailView: View {
    let saint: SaintEntry
    var tourOpenCard: (() -> Void)?
    @Environment(\.locale) private var locale

    private enum Panel: String, CaseIterable {
        case bios = "Βίος"
        case apolytikion = "Απολυτίκιο"
    }
    @State private var showsCompactPortrait = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var panel: Panel = .bios
    @State private var saintsStore = SaintsStore.shared
    @ObservedObject private var favorites = SaintFavoritesStore.shared
    @ObservedObject private var collection = SaintCollectionStore.shared

    var body: some View {
        GeometryReader { viewport in
            let portraitWidth = max(1, min(viewport.size.width - 64, viewport.size.height * 0.48, 390))
            let expandedHeight = portraitWidth * 4 / 3 + 24
            ScrollView {
                VStack(spacing: 0) {
                    saintHeader(portraitWidth: portraitWidth, expandedHeight: expandedHeight)
                    reading
                }
            }
            .coordinateSpace(name: "saintReading")
            .onScrollGeometryChange(for: Bool.self) { scroll in
                let availableScroll = max(0, scroll.contentSize.height + scroll.contentInsets.top
                                          + scroll.contentInsets.bottom - scroll.containerSize.height)
                let offset = min(availableScroll, scroll.contentOffset.y + scroll.contentInsets.top)
                let handoff = min((expandedHeight - 38) * 0.90, availableScroll)
                // A short life can reach its last line before the portrait's normal collapse point.
                return handoff >= 96 && offset >= handoff - 1
            } action: { _, compact in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
                    showsCompactPortrait = compact
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if showsCompactPortrait {
                        portraitBubble
                            .frame(maxWidth: max(44, viewport.size.width - 128))
                            .transition(.opacity)
                    } else {
                        Text("Συναξάρι").font(.headline)
                            .accessibilityAddTraits(.isHeader)
                            .transition(.opacity)
                    }
                }
            }
        }
        .background(Paper.bg.ignoresSafeArea())
        .task { if tourOpenCard == nil { await saintsStore.load() } }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { if tourOpenCard == nil { favorites.toggle(saint) } } label: {
                    Image(systemName: favorites.contains(saint) ? "star.fill" : "star")
                        .foregroundStyle(Gild.accentForeground)
                }
                .accessibilityLabel(favorites.contains(saint) ? "Αφαίρεση από αγαπημένους" : "Προσθήκη στους αγαπημένους")
            }
        }
    }

    private func saintHeader(portraitWidth: CGFloat, expandedHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { header in
                let top = header.frame(in: .named("saintReading")).minY
                let collapse = max(0, -top)
                let progress = min(1, collapse / max(1, expandedHeight - 38))
                portraitHeader(width: header.size.width, portraitWidth: portraitWidth,
                               height: expandedHeight - min(collapse, expandedHeight - 38),
                               progress: progress)
                    .offset(y: collapse)
            }
            .frame(height: expandedHeight)

            identity
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
        }
        .frame(maxWidth: max(350, portraitWidth + 32), alignment: .leading)
        .glassCircleFallback(shape: RoundedRectangle(cornerRadius: 30, style: .continuous), interactive: false)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var reading: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let title = saint.commemorationTitle {
                Label {
                    Text(title).font(.subheadline)
                } icon: { Image(systemName: "person.2") }
                .foregroundStyle(Paper.inkSoft)
                .accessibilityLabel("Κοινή μνήμη. \(title)")
            }

            collectionLink

            Picker("Ανάγνωσμα", selection: $panel.animation(reduceMotion ? nil : .easeInOut(duration: 0.32))) {
                ForEach(Panel.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
            }
            .pickerStyle(.segmented).allowsHitTesting(tourOpenCard == nil)

            SaintReadingLayout(hymnFraction: panel == .apolytikion ? 1 : 0) {
                bioContent
                    .opacity(panel == .bios ? 1 : 0)
                    .allowsHitTesting(panel == .bios)
                    .accessibilityHidden(panel != .bios)
                apolytikionContent
                    .opacity(panel == .apolytikion ? 1 : 0)
                    .allowsHitTesting(panel == .apolytikion)
                    .accessibilityHidden(panel != .apolytikion)
            }
            .clipped()
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 50)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
    }

    private func portraitHeader(width: CGFloat, portraitWidth: CGFloat, height: CGFloat,
                                progress: CGFloat) -> some View {
        let remaining = 1 - progress
        let topInset = 14 * remaining
        let imageWidth = min(48 + (portraitWidth - 48) * remaining, (height - topInset) * 0.75)
        return portrait
            .frame(width: imageWidth, height: imageWidth * 4 / 3)
            .padding(.top, topInset)
            .opacity(showsCompactPortrait ? 0 : 1)
            .accessibilityHidden(true)
            .frame(width: width, height: height, alignment: .top)
    }

    private var portraitBubble: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(Paper.card)
                if let icon = saint.icon, !icon.isEmpty {
                    PreparedCardArtwork(icon) { image in
                        image.resizable().scaledToFill()
                            .frame(width: 38, height: 38, alignment: .top)
                    }
                } else {
                    Image(systemName: "cross.fill").foregroundStyle(Gild.accentForeground)
                }
            }
            .frame(width: 38, height: 38)
            .clipShape(Circle())

            Text(locale.saintName(saint))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Paper.ink)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
        }
        .padding(.leading, 3)
        .padding(.trailing, 14)
        .frame(height: 44)
        .klimaxLiquidGlass(in: Capsule(), interactive: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(locale.saintName(saint))
        .accessibilityAddTraits(.isHeader)
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(locale.saintName(saint))
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(Paper.ink).accessibilityAddTraits(.isHeader)
            if let rank = saint.rankTitle, !rank.isEmpty {
                Text(locale.orthodox(rank)).font(.subheadline).foregroundStyle(Paper.inkSoft)
            }
            if let feast = saint.feast, !feast.isEmpty {
                Label(locale.saintFeast(feast), systemImage: "calendar").font(.footnote.weight(.medium))
                    .foregroundStyle(Gild.accentForeground).accessibilityLabel("Μνήμη \(locale.saintFeast(feast))")
            }
        }.fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var portrait: some View {
        if let icon = saint.icon, !icon.isEmpty {
            PreparedCardArtwork(icon) { image in
                image.resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            LogosOrthodoxCross().stroke(Gild.accentForeground, lineWidth: 2)
                .aspectRatio(2.0 / 3.0, contentMode: .fit).padding(6)
                .foregroundStyle(Gild.accentForeground).accessibilityHidden(true)
        }
    }

    @ViewBuilder private var collectionLink: some View {
        let items = saintsStore.ranks.saintCollectionItems
        if let tourOpenCard {
            Button(action: tourOpenCard) { cardLabel(held: false) }
                .buttonStyle(.plain)
                .id("guide.saint.card")
                .accessibilityIdentifier("guide.saint.card")
                .guideFocus(true)
        } else if let item = items.first(where: { $0.saint.id == saint.id }) {
            NavigationLink {
                SaintCollectibleCardView(item: item, allItems: items, showsCatalogLink: false)
            } label: {
                cardLabel(held: collection.contains(saint))
            }.buttonStyle(.plain)
        }
    }

    private func cardLabel(held: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "rectangle.stack")
            Text(held ? "Η κάρτα μου" : "Κάρτα συλλογής")
            Spacer()
            Image(systemName: "chevron.right").font(.caption.weight(.semibold))
        }
        .font(.subheadline.weight(.semibold)).foregroundStyle(Gild.accentForeground)
        .frame(minHeight: 44).contentShape(Rectangle())
        .overlay(alignment: .bottom) { Rectangle().fill(Paper.hairline).frame(height: 0.5) }
    }

    @ViewBuilder private var bioContent: some View {
        let bio = saint.effectiveBio
        if !bio.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(bio.enumerated()), id: \.offset) { _, para in
                    Text(para)
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Paper.ink).lineSpacing(7)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ActivityReadButton(kind: .saints, itemID: saint.id).disabled(tourOpenCard != nil)
                if let s = saint.source, !s.isEmpty {
                    Text(s).font(.system(size: 11))
                        .foregroundStyle(Paper.inkMute.opacity(0.7)).padding(.top, 8)
                }
            }
        } else {
            Text("Ο βίος προστίθεται σύντομα.")
                .font(.system(size: 14)).foregroundStyle(Paper.inkMute)
                .padding(.top, 8)
        }
    }

    @ViewBuilder private var apolytikionContent: some View {
        let apo = saint.effectiveApolytikion
        if !apo.textEl.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if let e = apo.echos, !e.isEmpty {
                    Text(e)
                        .font(.system(size: 12, weight: .semibold, design: .serif))
                        .tracking(1.5).foregroundStyle(Paper.gold)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                Text(apo.textEl)
                    .font(.system(.body, design: .serif)).italic()
                    .foregroundStyle(Paper.ink).lineSpacing(7)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            Text("Το απολυτίκιο προστίθεται σύντομα.")
                .font(.system(size: 14)).foregroundStyle(Paper.inkMute)
                .padding(.top, 8)
        }
    }
}

/// Resize the actual scroll content throughout the fade so its offset can settle gradually.
private struct SaintReadingLayout: Layout {
    var hymnFraction: CGFloat

    var animatableData: CGFloat {
        get { hymnFraction }
        set { hymnFraction = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let readingWidth = ProposedViewSize(width: proposal.width, height: nil)
        let life = subviews[0].sizeThatFits(readingWidth)
        let hymn = subviews[1].sizeThatFits(readingWidth)
        return CGSize(width: proposal.width ?? max(life.width, hymn.width),
                      height: life.height + (hymn.height - life.height) * hymnFraction)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for reading in subviews {
            reading.place(at: bounds.origin, anchor: .topLeading,
                          proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

struct SaintPortraitCanvas: View {
    let icon: String

    var body: some View {
        ZStack {
            Image(icon)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .scaleEffect(1.08)
                .blur(radius: 22)
                .opacity(0.72)

            Image(icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
        }
        .clipped()
    }
}
