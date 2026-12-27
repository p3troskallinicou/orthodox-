import Foundation

/// Display-only annotations. Indices always refer to the original polytonic string,
/// including when a folded copy was used to recognise an instruction.
enum LiturgicalNotation {
    enum Style { case cue, reference, number }
    struct Mark {
        let range: Range<String.Index>
        let style: Style
    }

    struct ReadingLine: Identifiable {
        enum Kind { case reference, chapter, verse, text }
        let id: Int
        let kind: Kind
        let text: String
        let number: String?
        let contentOffset: Int

        // Service search counts Characters in the whole block, including blank lines.
        func localMatch(_ match: Range<Int>?, inNumber: Bool = false) -> Range<Int>? {
            guard let match else { return nil }
            let start = id + (inNumber ? 0 : contentOffset)
            let end = start + (inNumber ? number?.count ?? 0 : text.count)
            let overlap = match.clamped(to: start..<end)
            guard !overlap.isEmpty else { return nil }
            return (overlap.lowerBound - start)..<(overlap.upperBound - start)
        }
    }

    static func isReading(id: String, text: String) -> Bool {
        id.hasSuffix("-gospel") || id.hasSuffix("-apostle") ||
        (id.hasPrefix("en-") && id.hasSuffix("-lesson")) ||
        id == "english-first-lesson" || id == "english-second-lesson" ||
        text.hasPrefix("Εὐαγγέλιον:") || text.hasPrefix("Ἀπόστολος:")
    }

    static func readingLines(_ text: String) -> [ReadingLine] {
        var offset = 0
        var lines: [ReadingLine] = []
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            defer { offset += raw.count + 1 }
            let line = raw.drop(while: \.isWhitespace)
            guard !line.isEmpty else { continue }
            let start = offset + raw.distance(from: raw.startIndex, to: line.startIndex)
            let digits = line.prefix(while: \.isNumber)
            let body = line.dropFirst(digits.count).drop(while: \.isWhitespace)
            // English lections use two spaces after a verse number. A numbered
            // book heading such as “1 Corinthians 12” has just one.
            let numberedBook = text.hasPrefix("[") && !digits.isEmpty && !line.dropFirst(digits.count).hasPrefix("  ")
            if !numberedBook, !digits.isEmpty, !body.isEmpty, body.startIndex > digits.endIndex {
                lines.append(.init(id: start, kind: .verse, text: String(body), number: String(digits),
                                   contentOffset: line.distance(from: line.startIndex, to: body.startIndex)))
            } else {
                let kind: ReadingLine.Kind
                if line.hasPrefix("Εὐαγγέλιον:") || line.hasPrefix("Ἀπόστολος:") ||
                    (lines.isEmpty && line.hasPrefix("[")) || line == "Απόστολος ημέρας" {
                    kind = .reference
                } else if let last = line.split(separator: " ").last, Int(last) != nil, last != line {
                    // The resolver inserts the book title + chapter at every chapter boundary.
                    kind = .chapter
                } else {
                    kind = .text
                }
                lines.append(.init(id: start, kind: kind, text: String(line), number: nil, contentOffset: 0))
            }
        }
        return lines
    }

    private static let brackets = try! NSRegularExpression(pattern: #"\([^()\n]*\)|\[[^\[\]\n]*\]"#)
    // The optional ordinal must not absorb an elided word such as Κατʼ.
    private static let versePrefix = try! NSRegularExpression(
        pattern: #"^(?:\d{1,3}\.(?=\s)|Στ[ιίίὶ]χ(?:ος|οι)?[.,:··](?:\s*[α-ωϛ]['΄´ʹʹʼ’]\.?)?)"#,
        options: [.caseInsensitive, .anchorsMatchLines])
    private static let repetitions = try! NSRegularExpression(
        pattern: #"^(?:(?:ΑΠΑΞ Η )?(?:ΕΚ )?[ΒΓΔΙΜϚ]{1,2}\s*['΄´ʹʹʼ’]|ΕΚ ΤΡΙΤΟΥ|ΑΠΑΞ|ΔΙΣ|ΤΡΙΣ|[1-9]\d?)$"#)
    private static let psalmVerse = try! NSRegularExpression(pattern: #"^[Α-ΩϚ]{1,3}[’ʼʹʹ]\s*\d+(?:–\d+)?$"#)
    private static let serviceDate = try! NSRegularExpression(
        pattern: #"^(?:ΔΙΑ ΤΗΝ |Τ[ΗΩ] [Α-Ω]+,? ΤΗΣ )\d{1,2}[Α-Ω]{2} [Α-Ω]+(?:,? \d{4})?$"#)
    private static let citation = try! NSRegularExpression(
        pattern: #"^(?:[Α-ΩϚ]{1,3}['΄´ʹʹʼ’]\s*)?[Α-ΩϚ]{1,12}\.?\s+(?:ΚΕΦ\.\s*)?(?:[Α-ΩϚ]{1,4}['΄´ʹʹʼ’],?\s*|\d+[:,])[\dΑ-ΩϚ\s'΄´ʹʹʼ’.,:;–—-]+$"#)

    private static func key(_ text: Substring) -> String {
        text.folding(options: .diacriticInsensitive, locale: nil).uppercased()
            .trimmingCharacters(in: .whitespaces)
    }

    private static func matches(_ pattern: NSRegularExpression, _ text: String) -> Bool {
        pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    // A parenthesis can also contain a biblical aside, a response, a date or a
    // grammatical alternative. Only recognise known types of service notation.
    private static func bracketStyle(_ value: String) -> Style? {
        if matches(repetitions, value) { return .cue }
        if value.hasPrefix("ΚΕΦ.") || value.hasPrefix("ΑΛΛΗ ΓΡΑΦΗ") ||
            (value.contains(where: \.isNumber) &&
                (value.contains(":") || matches(citation, value) || matches(psalmVerse, value))) {
            return .reference
        }
        switch value {
        case "ΔΙΑΨΑΛΜΑ", "ΩΔΗ ΔΙΑΨΑΛΜΑΤΟΣ", "ΚΑΙ ΠΑΛΙΝ ΤΟ ΠΡΩΤΟΝ.", "ΚΑΙ ΜΕΤΑ ΑΠΟ ΚΑΘΕ ΑΙΤΗΣΗ",
             "ΔΙΑΒΑΣΤΑ", "ΔΕΙΝΟΣ", "ΔΕΙΝΙ", "ΔΕΙΝΑ", "Ο ΔΕΙΝΑ", "Ο Η Η ΔΕΙΝΑ", "ΤΟΥ ΔΕΙΝΟΣ", "ΤΟΥ ΔΙΕΝΟΣ",
             "ΟΝΟΜΑΤΑ", "ΟΝΟΜΑΤΑ ΚΕΚΟΙΜΗΜΕΝΩΝ", "ΤΟΥΔΕ", "ΤΟΝΔΕ", "ΤΗΝΔΕ", "ΤΟΥΔΕ Η ΤΗΣΔΕ",
             "ΤΟΥ ΑΓΙΟΥ ΤΟΥ ΝΑΟΥ", "Ο ΑΓΙΟΣ ΤΟΥ ΝΑΟΥ", "ΤΟΥ ΑΓΙΟΥ ΤΗΣ ΗΜΕΡΑΣ", "ΤΟΥ ΝΑΟΥ", "ΤΗΣ ΗΜΕΡΑΣ",
             "ΝΑΟΥ", "ΗΜΕΡΑΣ", "ΚΩΝΗ, ΠΟΛΗ", "ΟΡΑ ΑΝΩΤΕΡΩ", "ΚΑΙ ΜΝΗΜΟΝΕΥΕΙ ΟΝΟΜΑΣΤΙ ΤΩΝ ΔΙʼ ΟΥΣ Η ΠΑΡΑΚΛΗΣΙΣ ΤΕΛΕΙΤΑΙ":
            return .cue
        default:
            if value.hasPrefix("ΜΝΗΜΟΝΕΥΕΙ ") || value.hasPrefix("ΟΡΑ ΕΝ ") ||
                value.hasPrefix("ΤΟΥ ΑΓΙΟΥ (ΔΕΙΝΟΣ)") || value.hasPrefix("ΤΟΥ ΑΓΙΟΥ ΟΥ ΤΟ ΟΝΟΜΑ") ||
                value.hasSuffix(" ΤΗΣ ΗΜΕΡΑΣ") || value.allSatisfy({ $0 == "." || $0 == "…" }) { return .cue }
            return nil
        }
    }

    private static func lineStyle(_ value: String) -> Style? {
        if value.hasPrefix("Ο ΛΑΟΣ ΙΣΤΑΤΑΙ ") || value.hasPrefix("ΤΟ ΕΠΟΜΕΝΟΝ ΛΕΓΕΤΑΙ ") ||
            value.hasPrefix("ΤΟΝ ΑΥΤΟΝ ΨΑΛΛΟΜΕΝ ") || value.hasPrefix("ΙΣΤΕΟΝ ΟΤΙ") ||
            value.hasPrefix("ΕΙΣ ΤΗΝ ΤΡΑΠΕΖΑΝ ΓΙΝΕΤΑΙ ") || value.hasPrefix("ΑΝΤΙ ΤΟΥ ΑΛΛΗΛΟΥΙΑ ΤΟΝ ") ||
            value.hasPrefix("Η ΜΝΗΜΗ ") && value.contains(" ΜΕΤΑΤΙΘΕΤΑΙ ") { return .cue }
        if value.contains(where: \.isNumber) && (matches(citation, value) || matches(serviceDate, value)) {
            return .reference
        }
        if value.hasPrefix("ΨΑΛΜΟΣ ") || value.hasPrefix("ΕΞΑΠΟΣΤΕΙΛΑΡΙΟΝ. ΗΧΟΣ ") ||
            value.hasPrefix("ΟΙ ΑΙΝΟΙ. ΗΧΟΣ ") || value.hasPrefix("ΙΔΙΟΜΕΛΟΝ. ΗΧΟΣ ") ||
            value.hasPrefix("ΟΚΤΩΗΧΟΣ - ΗΧΟΣ ") ||
            value.hasPrefix("ΠΡΟΚΕΙΜΕΝΟΝ.") || value.hasPrefix("ΑΠΟΛΥΤΙΚΙΟΝ") ||
            value.hasPrefix("ΑΝΤΙΦΩΝΟΝ ") || value.hasPrefix("ΚΑΘΙΣΜΑ ") || value.hasPrefix("ΚΑΘΙΣΜΑ.") ||
            value.hasPrefix("ΤΡΟΠΑΡΙΟΝ") || value.hasPrefix("ΣΤΙΧΟΙ ΕΙΣ ") || value.hasPrefix("ΗΧΟΣ ") ||
            value.hasPrefix("ΑΠΟΛΥΤΙΚΙΑ.") || value.hasPrefix("ΚΑΤΑΒΑΣΙΑ.") ||
            value.hasPrefix("ΣΤΑΣΙΣ ") && value.contains("ΗΧΟΣ") ||
            value.hasPrefix("ΑΠΟΣΤΟΛΟΣ ") && value.count <= 15 {
            return .reference
        }
        switch value {
        case "ΤΑ ΕΓΚΩΜΙΑ", "ΤΟΥ ΤΡΙΩΔΙΟΥ.", "ΤΟ ΘΕΙΟΝ ΕΥΑΓΓΕΛΙΟΝ", "Ο ΑΠΟΣΤΟΛΟΣ", "ΤΟ ΕΥΑΓΓΕΛΙΟΝ", "ΠΡΟΚΕΙΜΕΝΟΝ", "ΣΤΙΧΟΙ", "ΣΤΙΧΟΙ.", "ΣΤΙΧΗΡΑ ΠΡΟΣΟΜΟΙΑ.",
             "Ο Α’ ΧΟΡΟΣ", "Ο Β’ ΧΟΡΟΣ", "ΑΠΟΛΥΣΙΣ", "ΕΥΧΗ ΤΗΣ ΑΡΤΟΚΛΑΣΙΑΣ.", "ΚΑΤΑΒΑΣΙΑΙ ΤΟΥ ΠΑΣΧΑ",
             "ΥΜΝΟΙ ΚΑΘΩΣ ΜΕΤΑΛΑΜΒΑΝΕΙ Ο ΛΑΟΣ.":
            return .reference
        default:
            return nil
        }
    }

    // The Horologion also prints counts without parentheses after Κύριε ἐλέησον.
    private static let bareCount = try! NSRegularExpression(
        pattern: #"(?:\d{1,2}|[γιμ]β?['΄´ʹʹʼ’])\.?$"#, options: .caseInsensitive)
    private static let speakerPrefixes = [
        "Ὁ ἱερεύς·", "Ὁ Ἱερεὺς ἐκφωνεῖ·", "Ὁ Προεστὼς τὴν Εὐχήν·", "Ὁ ἀναγνώστης·",
        "Ὁ Ἱερεὺς ποιεῖ τὴν τελείαν Ἀπόλυσιν·"
    ]

    static func marks(in text: String, blockID: String? = nil) -> [Mark] {
        var marks: [Mark] = []
        for line in text.split(separator: "\n") {
            if line.count <= 100, let style = lineStyle(key(line)) {
                marks.append(Mark(range: line.startIndex..<line.endIndex, style: style))
                continue
            }
            let span = NSRange(line.startIndex..<line.endIndex, in: text)
            if let prefix = versePrefix.firstMatch(in: text, range: span), let range = Range(prefix.range, in: text) {
                marks.append(Mark(range: range, style: line.first?.isNumber == true ? .number : .reference))
            }
            if line.contains("(") || line.contains("[") {
                for match in brackets.matches(in: text, range: span) {
                    guard let range = Range(match.range, in: text),
                          let style = bracketStyle(key(text[range].dropFirst().dropLast())) else { continue }
                    marks.append(Mark(range: range, style: style))
                }
            }
            if line.count < 32, let count = bareCount.firstMatch(in: text, range: span),
               let range = Range(count.range, in: text),
               key(line[..<range.lowerBound]).replacingOccurrences(of: ",", with: "") == "ΚΥΡΙΕ ΕΛΕΗΣΟΝ" {
                marks.append(Mark(range: range, style: .cue))
            }
            if line.first == "Ὁ", let prefix = speakerPrefixes.first(where: line.hasPrefix) {
                marks.append(Mark(range: line.startIndex..<line.prefix(prefix.count).endIndex, style: .reference))
            }
            if let tone = line.range(of: "Ἦχος "), tone.lowerBound != line.startIndex {
                marks.append(Mark(range: tone.lowerBound..<line.endIndex, style: .reference))
            }
            if let bow = line.range(of: "Μετανοίας (") {
                marks.append(Mark(range: bow.lowerBound..<line.endIndex, style: .cue))
            }
        }
        if let blockID {
            for range in stageDirections(in: text, blockID: blockID) {
                marks.append(Mark(range: range, style: .cue))
            }
        }
        return marks
    }

    // A few Presanctified blocks contain stage directions within the response.
    // Anchor both ends in the original Greek. Offsets stay valid for search,
    // and a changed reading cannot lose its remaining text to a missing marker.
    static func stageDirections(in text: String, blockID: String) -> [Range<String.Index>] {
        func span(_ start: String, _ end: String) -> Range<String.Index>? {
            guard let first = text.range(of: start),
                  let last = text.range(of: end, range: first.upperBound..<text.endIndex) else { return nil }
            return first.lowerBound..<last.upperBound
        }
        let cues: [Range<String.Index>?]
        switch blockID {
        case "opening-block-6":
            cues = [text.range(of: "Και πάλιν.")]
        case "antiphons-block-55":
            cues = [span("Και ο χορός ψάλλει", "του πρώτου ύμνου της Εορτής"),
                    span("Εις τας λέξεις", "κατά την συνήθη τάξην.")]
        case "entrance-readings-block-5-p3":
            cues = [text.range(of: "Δοξαστικόν"), text.range(of: "Θεοτοκίον")]
        case "entrance-readings-block-29", "entrance-readings-block-32",
             "entrance-readings-block-35", "entrance-readings-block-38":
            cues = [span("ερχόμενος", "λέγει εκφώνως."), text.range(of: "Στίχ, β'."), text.range(of: "Στίχ, γ'.")]
        case "catechumens-block-5":
            cues = [span("Ταύτα λέγονται μόνον", "έχουσα ούτως:")]
        case "catechumens-block-9":
            cues = [span("Έως ώδε", "δ΄ εβδομάδος.")]
        case "communion-block-7":
            cues = [span("μετά προσοχής και ευλαβείας", "λέγει:"),
                    span("Μελίσας τον εις χείρας", "εν τω αγίω Δισκαρίω, ούτως")]
        case "communion-block-9":
            cues = [span("λαβών την μερίδα", "Ποτηρίου λέγων:"),
                    span("Και ούτως εμβάλλει", "εις το άγιον Ποτήριον.")]
        case "communion-block-12":
            cues = [span("Και εγχέει ο Διάκονος", "λέγει:"),
                    span("Και υποκλίνας", "της Θείας Μεταλήψεως."),
                    text.range(of: "Και κάνοντας τρις μετάνοιες λέγουν"),
                    span("Ποιεί σχήμα προς τον λαόν", "λέγει τω Διακόνω.")]
        case "communion-block-17":
            cues = [span("Και ούτω μεταλαμβάνει", "πάσης ευλαβείας, λέγων"),
                    span("Και λαμβάνει την Μούσαν", "σπογγίζει το χέρι του.")]
        case "communion-block-25":
            cues = [text.range(of: "Και επιστρέφει εις την αγίαν Τράπεζαν")]
        case "thanksgiving-dismissal-block-20":
            cues = [text.range(of: "λέγει:", options: .anchored),
                    text.range(of: "Εις τον τελευταίως λαβόντα επιλέγει")]
        default:
            return []
        }
        return cues.compactMap { $0 }
    }
}
