import Foundation

// Compiled with the actual app resolver, assembler and Codable models.
@main struct LiturgicalRuntimeTest {
    static func checkNotation() {
        func fragments(_ text: String, _ style: LiturgicalNotation.Style) -> [String] {
            LiturgicalNotation.marks(in: text).filter { $0.style == style }.map { String(text[$0.range]) }
        }
        for count in ["(3)", "[3]", "(ἐκ γ')", "(γ ´)", "(γ´)", "(ιβʹ)", "(μ΄)", "(δίς)", "(ἐκ τρίτου)", "(ἅπαξ ἢ ἐκ γ΄)", "40"] {
            precondition(fragments("Κύριε, ἐλέησον \(count)", .cue) == [count], count)
        }
        precondition(fragments("Στίχ. αʹ. Ἐκ νυκτὸς", .reference) == ["Στίχ. αʹ."])
        precondition(fragments("Στίχ. Κατʼ ἀρχάς", .reference) == ["Στίχ."])
        precondition(fragments("1. Αἰνεῖτε\n12. Δόξα", .number) == ["1.", "12."])
        precondition(fragments("Ὁ ἱερεύς· Νῦν ἀπολύεις", .reference) == ["Ὁ ἱερεύς·"])
        precondition(fragments("Κέλευσον, δέσποτα ἅγιε. Ἦχος αʹ.", .reference) == ["Ἦχος αʹ."])
        precondition(fragments("Ματθ. 27:62 – 66", .reference) == ["Ματθ. 27:62 – 66"])
        precondition(fragments("Λόγος (39:11) (Κεφ. ιδʹ)", .reference) == ["(39:11)", "(Κεφ. ιδʹ)"])
        for spoken in ["(Ἀμήν.)", "(τῇ δούλῃ)", "ἐν ἔτει (1784)", "δὶς", "(τὸ γὰρ γνῶναι Νόμον, διανοίας ἐστὶν ἀγαθῆς)"] {
            precondition(LiturgicalNotation.marks(in: spoken).isEmpty, spoken)
        }
        let sample = "Ἀπόστολος: Ἑβρ. 11:32\n\n  32  Καὶ τί"
        let verse = LiturgicalNotation.readingLines(sample).last!
        let index = sample.count - "32  Καὶ τί".count
        precondition(verse.id == index && verse.text == "Καὶ τί")
        precondition(verse.localMatch(index..<(index + 2)) == nil)
        precondition(verse.localMatch(index..<(index + 7), inNumber: true) == 0..<2)
        precondition(verse.localMatch(index..<(index + 7)) == 0..<3)
        precondition(verse.localMatch(0..<4) == nil)
    }

    // Exercise real mixed lines in addition to the examples above. Years in the
    // Synaxarion are spoken, so do not treat every number as an instruction.
    static func checkOfficeNotation(_ paragraphs: [String]) throws {
        let indicator = try NSRegularExpression(pattern:
            #"^\d{1,3}\.(?=\s)|\d+:\d+|^Στ[ίίι]χ[.,]|\((?:δ[ίίὶ]ς|ἐκ τρίτου|[1-9]\d?|(?:ἐκ )?(?:γ|ιβ|μ)\s*['΄´ʹʹʼ’]\s*)\)"#)
        for raw in paragraphs where !raw.hasPrefix("@") || raw.hasPrefix("@s:") {
            let text = raw.hasPrefix("@s:") ? String(raw.split(separator: "|", maxSplits: 1).last!) : raw
            let matches = indicator.matches(in: text, range: NSRange(text.startIndex..., in: text))
            guard !matches.isEmpty else { continue }
            let marks = LiturgicalNotation.marks(in: text)
            for match in matches {
                let range = Range(match.range, in: text)!
                precondition(marks.contains { $0.range.lowerBound <= range.lowerBound && $0.range.upperBound >= range.upperBound },
                             "Unmarked \(text[range]) in \(text.prefix(75))")
            }
        }
    }

    static func checkReadings(_ package: SundayServicePackage, date: String) {
        let blocks = package.services.divineLiturgy.sections.flatMap(\.blocks)
        for heading in ["Ἀπόστολος:", "Εὐαγγέλιον:"] {
            guard let block = blocks.first(where: { $0.textEl.hasPrefix(heading) }) else {
                preconditionFailure("Missing \(heading) \(date)")
            }
            precondition(LiturgicalNotation.isReading(id: block.id, text: block.textEl))
            let lines = LiturgicalNotation.readingLines(block.textEl)
            precondition(lines.first?.kind == .reference && lines.count > 1, date)
            precondition(lines.dropFirst().allSatisfy { $0.kind == .chapter || $0.kind == .verse }, date)
            for line in lines where line.kind == .verse {
                let original = block.textEl.dropFirst(line.id).prefix(while: { $0 != "\n" })
                precondition(original == "\(line.number!)  \(line.text)", date)
            }
            if date == "2026-07-05" {
                precondition(lines.filter { $0.kind == .chapter }.count == 2)
            }
            if date == "2026-12-20" && heading == "Ἀπόστολος:" {
                precondition(lines.compactMap(\.number) == ([9, 10] + Array(32...40)).map(String.init))
            }
        }
    }

    // The publisher's verse numbering can differ. Check the addresses that
    // actually appear in the reader, including gaps and chapter boundaries.
    static func checkEnglishAddresses(_ book: EnglishServiceBook, bible: Bible) {
        for (key, text) in book.readings {
            let parts = key.components(separatedBy: "|")
            precondition(parts.count == 2 && !text.isEmpty, key)
            // The calendar indexes whole verses. Liturgical readings can
            // begin or end inside a verse. Check their words separately.
            let wholeVerses = parts[1].replacingOccurrences(of: #"(?<=\d)[ab]\b"#, with: "", options: .regularExpression)
            let original: String?
            if let gospel = GospelBook(rawValue: parts[0].capitalized) {
                let ref = GospelRef(book: gospel, ref: wholeVerses, displayEl: "", textEl: nil, textSource: nil)
                original = ScripturePassageResolver.text(for: ref, in: bible)
            } else {
                let ref = ApostleRef(book: parts[0], ref: wholeVerses, displayEl: "", textEl: nil, textSource: nil)
                original = ScripturePassageResolver.text(for: ref, in: bible)
            }
            guard let original else { preconditionFailure("Unknown calendar reference \(key)") }
            let expected = original.components(separatedBy: "\n")
            let lines = LiturgicalNotation.readingLines("[\(key)]\n\n\(text)").dropFirst()
            precondition(lines.count == expected.count, key)
            for (raw, line) in zip(expected, lines) {
                let prefix = raw.components(separatedBy: "  ")[0]
                if Int(prefix) != nil {
                    precondition(line.kind == .verse && line.number == prefix && !line.text.isEmpty, key)
                } else {
                    precondition(line.kind == .chapter && raw.split(separator: " ").last == line.text.split(separator: " ").last, key)
                }
            }
        }
    }

    static func checkEnglishOffices(_ book: EnglishServiceBook) {
        let pascha = book.prayers["feast-paschal-hours"]!
        let complineOfPascha = book.prayers["feast-paschal-compline"]!
        precondition(pascha.body == complineOfPascha.body && pascha.body.count == 33)
        precondition(pascha.selectionID == nil && complineOfPascha.selectionID == nil)
        precondition(pascha.body.filter { $0 == "@r:(Thrice.)" }.count == 4)
        precondition(pascha.body.filter { $0 == "@r:(Forty times.)" }.count == 1)
        precondition(pascha.body.contains { $0.contains("peace unto thine Apostles") })
        precondition(pascha.body.suffix(2).first?.contains("have mercy upon us, and save us") == true)
        precondition(pascha.body.last == "@s:Choir|Amen.")
        let hours = [1: [5, 89, 100], 3: [16, 24, 50], 6: [53, 54, 90], 9: [83, 84, 85]]
        for (hour, psalms) in hours {
            let body = book.prayers["orthodox-prayer-book-ora\(hour)"]!.body
            precondition(body.filter { $0.hasPrefix("@h:Psalm ") } == psalms.map { "@h:Psalm \($0)" })
            precondition(body.contains { $0.hasPrefix("@r:") && $0.contains("troparion") })
            precondition(body.contains { $0.hasPrefix("@r:") && $0.contains("kontakion") })
            precondition(body.last == "@s:Choir|Amen.")
        }
        let hymn = book.prayers["chairetismoi-theotokou"]!.body
        let headings = (1...24).map { "@h:Stanza \($0)" }
        precondition(hymn.filter { $0.hasPrefix("@h:Stanza ") } == headings)
        let boundaries = headings.map { hymn.firstIndex(of: $0)! } + [hymn.firstIndex(of: "@r:And again the first Stanza:")!]
        for friday in 1...4 {
            let entry = book.prayers["orthodox-prayer-book-xairetismoi-\(friday)"]!
            precondition(entry.selectionID == nil)
            let compline = book.prayers["mikron-apodeipnon"]!.body
            let creedEnd = compline.firstIndex { $0.hasPrefix("@link:") }!
            precondition(entry.body.starts(with: compline.prefix(creedEnd)))
            precondition(!entry.body.contains { $0.hasPrefix("@link:") || $0.contains(". . .") })
            precondition(entry.body.filter { $0.hasPrefix("@h:") && $0.contains("Ode") }.count == 8)
            let start = entry.body.firstIndex { $0.hasPrefix("@h:") && $0.hasSuffix(" Stasis") }!
            let text = hymn[boundaries[6 * (friday - 1)]..<boundaries[6 * friday]].filter { !$0.hasPrefix("@h:") }
            let trisagion = entry.body.firstIndex(of: "@h:The Trisagion")!
            precondition(entry.body[(start + 1)..<(trisagion - 2)].elementsEqual(text))
            precondition(entry.body[(trisagion - 2)..<trisagion].elementsEqual(hymn.suffix(2)))
            let isFirst = friday == 1
            precondition(entry.body.contains("@h:Kontakion of St. Theodore · Tone 8") == isFirst)
            precondition(entry.body.contains("@h:Kontakion of the Martyrs") != isFirst)
            let gospel = entry.body.firstIndex(of: "@h:John 15:1–7")
            precondition((gospel != nil) == isFirst)
            let dismissal = entry.body.firstIndex(of: "@h:Dismissal")!
            if let gospel {
                precondition(gospel > trisagion && gospel + 3 == dismissal)
                precondition(entry.body[gospel+1].hasPrefix("@s:Priest|I am the true vine"))
                precondition(entry.body[gospel+1].hasSuffix("it shall be done unto you."))
            }
            precondition(entry.body[dismissal...].elementsEqual(compline[compline.firstIndex(of: "@h:Dismissal")!...]))
        }
        precondition(book.additionalPrayers["en-six-preparation"]!.body.filter { $0.hasPrefix("@h:") }.count == 6)
        precondition(book.additionalPrayers["en-st-basil-morning"]!.body.filter { $0.hasPrefix("@h:") }.count == 2)
        precondition(book.additionalPrayers["en-st-john-kronstadt-morning"]!.body.count == 1)
        let bedtime = book.additionalPrayers["en-before-sleep"]!.body
        precondition(bedtime.filter { $0.hasPrefix("@h:") }.count == 2)
        precondition(bedtime.filter { $0.hasSuffix("Amen.") }.count == 2)
        let compline = book.prayers["mikron-apodeipnon"]!
        precondition(compline.selectionID == nil && compline.body != bedtime)
        precondition(compline.body[compline.anchors!["apodeipnon.tin-pasan-elpida-mou"]!].contains("all my hope I set"))
        let finalBlessing = compline.anchors!["apodeipnon.di-euchon-teliko"]!
        precondition(compline.body[finalBlessing].hasPrefix("@s:Priest|Through the prayers"))
        precondition(finalBlessing == compline.body.count - 2 && compline.body.last == "@s:Choir|Amen.")
        precondition(!compline.body.joined().lowercased().contains("kings"))
        precondition(compline.body.contains("@s:Priest|For our absent fathers and brethren."))
        let targets = compline.body.filter { $0.hasPrefix("@link:") }.map { String($0.dropFirst(6).prefix { $0 != "|" }) }
        precondition(targets == ["chairetismoi-theotokou", "orthodox-prayer-book-metalipseos-apodeipnon"])
        let canon = book.prayers[targets[1]]!.body
        precondition(!canon.contains { $0.hasPrefix("@r:Glory.") || $0 == "@r:Both now." })
        precondition(canon.filter { $0.hasPrefix("Glory to the Father,") }.count == 8)
        precondition(canon.filter { $0.hasPrefix("@h:Ode ") }.count == 8)
        precondition(canon.filter { $0.hasPrefix("@h:Condakion") }.count == 1)
        precondition(book.additionalPrayers["en-thanksgiving-after-meals"]!.body.count == 2)
        let breakfast = book.additionalPrayers["en-psalm-before-breakfast"]!.body
        let psalter = book.prayers["orthodox-prayer-book-psaltirion-20"]!.body
        let opening = psalter.firstIndex(of: breakfast[0])!
        precondition(breakfast.count == 2 && psalter[opening...].prefix(2).elementsEqual(breakfast))

        let offices = EnglishServiceBook.companions
        precondition(offices.count == EnglishServiceBook.ScriptureOffice.allCases.count)
        let direct = Set(offices.keys.filter { $0.directTitle != nil })
        precondition(direct == [.baptism, .unction, .funeral, .waters, .royalHours, .descent])
        for office in direct {
            let reader = offices[office]!
            precondition(reader.prayerSource != nil && reader.sections.count > reader.readings.count)
        }
        func checkSeries(_ office: EnglishServiceBook.ScriptureOffice, _ references: [String]) {
            let series = offices[office]!
            precondition(series.readings.compactMap { series.references[$0.id] } == references)
            for (section, reference) in zip(series.readings, references) {
                let parts = reference.components(separatedBy: " · ")
                precondition(section.blocks.count == parts.count)
                for (block, fragment) in zip(section.blocks, parts) {
                    precondition(block.textEl.hasPrefix("[\(fragment)]\n\n"))
                }
            }
        }
        checkSeries(.passion, [
            "John 13:31b–18:1", "John 18:1–28", "Matthew 26:57–75", "John 18:28–19:16a",
            "Matthew 27:3–32", "Mark 15:16–32", "Matthew 27:33–54", "Luke 23:32–49",
            "John 19:25–37", "Mark 15:43–47", "John 19:38–42", "Matthew 27:62–66"
        ])
        checkSeries(.unction, [
            "James 5:10–16", "Luke 10:25–37", "Romans 15:1–7", "Luke 19:1–10",
            "1 Corinthians 12:27–13:8a", "Matthew 10:1,5–8", "2 Corinthians 6:16b–7:1", "Matthew 8:14–23",
            "2 Corinthians 1:8–11", "Matthew 25:1–13", "Galatians 5:22–6:2", "Matthew 15:21–28",
            "1 Thessalonians 5:14–23", "Matthew 9:9–13"
        ])
        checkSeries(.funeral, ["1 Thessalonians 4:13–18", "John 5:24–30"])
        checkSeries(.baptism, ["Romans 6:3–11", "Matthew 28:16–20"])
        checkSeries(.waters, ["Isaiah 35:1–10", "Isaiah 55:1–13", "Isaiah 12:3–6",
                              "1 Corinthians 10:1–4", "Mark 1:9–11"])
        let eve = EnglishServiceBook.companion(prayerID: "feast-lights-eve-water", eothinon: nil)!
        let feast = EnglishServiceBook.companion(prayerID: "feast-lights-water", eothinon: nil)!
        precondition(eve.office == .waters && feast.office == .waters)
        precondition(eve.sections.map(\.id) == [
            "en-waters-procession", "en-waters-first-prophecy", "en-waters-0", "en-waters-second-prophecy",
            "en-waters-1", "en-waters-third-prophecy", "en-waters-2", "en-waters-prokeimenon",
            "en-waters-3", "en-waters-alleluia", "en-waters-4", "en-waters-litany", "en-waters-quiet",
            "en-waters-blessing", "en-waters-heads", "en-waters-cross", "en-waters-return",
            "en-waters-name", "en-psalm-33", "en-waters-liturgy", "en-waters-vespers", "en-waters-dismissal"
        ])
        precondition(feast.sections.map(\.id) == eve.sections.map(\.id).filter { $0 != "en-waters-vespers" })
        precondition(feast.sections[18].blocks.count == 22)
        precondition(feast.readings.map(\.textEl) == eve.readings.map(\.textEl))
        precondition(feast.scriptureSource.contains("LXX2012") && feast.scriptureSource.contains("World English Bible"))
        let voices = LiturgyVoice.changes(in: feast.sections.map(\.blocks))
        precondition(voices == ["en-waters-quiet-2": .silent, "en-waters-blessing-1": .aloud,
                                "en-waters-heads-6": .silent, "en-waters-heads-7": .aloud])
        precondition(feast.sections[12].blocks.dropFirst().allSatisfy { $0.voice == .silent })
        precondition(LiturgyVoice.changes(in: eve.sections.map(\.blocks)) == voices)
        checkSeries(.smallParaklesis, ["Luke 1:39–49,56"])
        checkSeries(.greatParaklesis, ["Luke 10:38–42,11:27–28"])
        checkSeries(.holyMonday, ["Matthew 21:18–43"])
        checkSeries(.holyTuesday, ["Matthew 22:15–23:39"])
        checkSeries(.holyWednesday, ["John 12:17–50"])
        let jeremiah = "Jeremiah 11:18–23,12:1–5a,9b–11a,14–15"
        checkSeries(.holyThursday, ["Luke 22:1–39", jeremiah])
        checkSeries(.royalHours, [
            "Zechariah 11:10–13", "Galatians 6:14–18", "Matthew 27:1–56",
            "Isaiah 50:4–11", "Romans 5:6–10", "Mark 15:16–41",
            "Isaiah 52:13–54:1a", "Hebrews 2:11–18", "Luke 23:32–49",
            jeremiah, "Hebrews 10:19–31", "John 19:23–37"
        ])
        checkSeries(.nativityHours, [
            "Micah 5:2–4", "Hebrews 1:1–12", "Matthew 1:18–25",
            "Baruch 3:35–4:4", "Galatians 3:23–4:5", "Luke 2:1–20",
            "Isaiah 7:10–16a,8:1–4,8b–10", "Hebrews 1:10–2:3", "Matthew 2:1–12",
            "Isaiah 9:6–7", "Hebrews 2:11–18", "Matthew 2:13–23"
        ])
        checkSeries(.theophanyHours, [
            "Isaiah 35:1–10", "Acts 13:25–33a", "Matthew 3:1–6",
            "Isaiah 1:16–20", "Acts 19:1–8", "Mark 1:1–8",
            "Isaiah 12:3–6", "Romans 6:3–11", "Mark 1:9–11",
            "Isaiah 49:8–15", "Titus 2:11–14,3:4–7", "Luke 3:1–18"
        ])
        precondition(book.readings["acts|13:25-33a"]!.hasSuffix("raised up Jesus."))
        precondition(book.readings["acts|13:25-33"]!.contains("second psalm"))
        precondition(book.oldTestament["isaiah|9:6-7"]!.contains("The zeal of the Lord"))
        precondition(book.oldTestament["isaiah|49:8-15"]!.contains("for the Lord has had mercy"))
        precondition(book.oldTestament["isaiah|7:10-16a,8:1-4,8b-10"]!.contains("8  [O] God with us."))
        checkSeries(.descent, [
            "Exodus 33:11–23", "Job 42:12–17a", "Isaiah 52:13–54:1a", "1 Corinthians 1:18–2:2",
            "Matthew 27:1b–38 · Luke 23:39–43 · Matthew 27:39–54 · John 19:31–37 · Matthew 27:55–61"
        ])
        checkSeries(.lamentations, ["Ezekiel 37:1–14", "1 Corinthians 5:6b–8 · Galatians 3:13–14", "Matthew 27:62–66"])
        precondition(book.readings["john|13:31b-18:1"]!.hasPrefix("John 13\n31  Jesus said,"))
        precondition(book.readings["john|18:28-19:16a"]!.hasSuffix("to be crucified."))
        precondition(book.readings["1corinthians|5:6b-8"]!.hasPrefix("6  A little yeast"))
        precondition(book.readings["matthew|27:1b-38"]!.hasPrefix("1  All the chief priests"))
        precondition(book.readings["matthew|27:1-56"]!.hasPrefix("1  Now when morning had come"))
        precondition(book.oldTestament["job|42:12-17a"]!.hasSuffix("fifth from Abraam."))
        precondition(book.oldTestament["isaiah|52:13-54:1a"]!.hasSuffix("has a husband."))
        let prophecy = offices[.royalHours]!.readings[9].textEl
        precondition(prophecy == offices[.holyThursday]!.readings[1].textEl)
        precondition(prophecy.contains("cause you to faint.\n9  Gather") && prophecy.contains("complete ruin.\n14  "))
        let matins = "goarch-matins-ordinary"
        let gospels = ["Matthew 28:16–20", "Mark 16:1–8", "Mark 16:9–20",
                       "Luke 24:1–12", "Luke 24:12–35", "Luke 24:36–53",
                       "John 20:1–10", "John 20:11–18", "John 20:19–31", "John 21:1–14", "John 21:14–25"]
        for (index, ref) in gospels.enumerated() {
            let reader = EnglishServiceBook.companion(prayerID: matins, eothinon: index + 1)!
            precondition(reader.sections.count == 1 && reader.sections[0].textEl.hasPrefix("[\(ref)]"))
            precondition(reader.linkTitle.hasSuffix(ref))
        }
        for absent in [nil, 0, 12] {
            precondition(EnglishServiceBook.companion(prayerID: matins, eothinon: absent) == nil)
        }
        precondition(EnglishServiceBook.companion(prayerID: "goarch-vespers-ordinary", eothinon: 1) == nil)
        for (office, companion) in offices {
            let blocks = companion.sections.flatMap(\.blocks)
            precondition(companion.readings.count == office.count)
            precondition(Set(blocks.map(\.id)).count == blocks.count)
            precondition(blocks.allSatisfy { $0.kind != .placeholder && !$0.textEl.isEmpty })
            for block in companion.readings.flatMap(\.blocks) {
                precondition(LiturgicalNotation.isReading(id: block.id, text: block.textEl))
                precondition(LiturgicalNotation.readingLines(block.textEl).first?.kind == .reference)
            }
        }
    }

    static func checkHolyFridayHoursAndVespers() {
        let hours = EnglishServiceBook.companion(
            prayerID: "orthodox-prayer-book-megali-paraskevi-ores", eothinon: nil
        )!
        let vespers = EnglishServiceBook.companion(
            prayerID: "orthodox-prayer-book-megali-paraskevi-apokathilosis", eothinon: nil
        )!
        precondition(hours.office == .royalHours && vespers.office == .descent)

        // Check the appointed Psalm groups and the full verse counts in the English Psalter.
        let groups = [[5, 2, 21], [34, 108, 50], [53, 139, 90], [68, 69, 85]]
        let counts = [13, 12, 32, 28, 30, 19, 7, 13, 16, 37, 6, 17, 35]
        let sections = hours.sections + vespers.sections
        let byID = Dictionary(uniqueKeysWithValues: sections.map { ($0.id, $0) })
        func psalmID(_ n: Int) -> String { n == 50 ? "en-matins-psalm50" : "en-psalm-\(n)" }
        for (number, count) in zip(groups.flatMap({ $0 }) + [103], counts) {
            let verses = byID[psalmID(number)]!.blocks
            precondition(verses.count == count && verses.allSatisfy { $0.kind == .spoken })
            precondition(verses.first?.speaker == "Reader" && verses.dropFirst().allSatisfy { $0.speaker == nil })
        }

        // Each hour has three idiomela separated by a Psalm verse and the doxology.
        let idiomela = [
            ["To-day the vail of the Temple", "O Christ the King, thou didst come", "Thou, O Lord, whilst permitting"],
            ["Through fear of the Jews", "O Lord, when the soldiers mocked", "O Lord, when thou wast extended"],
            ["Thus saith the Lord to the Jews", "The company of the Apostles", "Come, ye Christ-bearing people"],
            ["There was wonder to behold", "When the transgressors nailed", "To-day is hung upon the Tree"]
        ]
        let versePsalms = [2, 5, 68, 21]
        var expected: [String] = []
        for (index, hour) in [1, 3, 6, 9].enumerated() {
            let prefix = "en-royalHours-\(hour)-"
            let readings = hours.readings[(index * 3)..<(index * 3 + 3)].map(\.id)
            expected.append(prefix + "opening")
            expected += groups[index].map(psalmID)
            expected += [prefix + "troparion", prefix + "hymns", prefix + "prokeimenon", readings[0],
                         prefix + "epistle", readings[1], prefix + "gospel", readings[2],
                         prefix + "verses", prefix + "prayer"]
            let hymns = byID[prefix + "hymns"]!.blocks
            let sung = hymns.filter { $0.kind == .spoken }
            precondition(sung.count == (hour == 9 ? 12 : 5))
            precondition(hymns.contains { $0.kind == .rubric && $0.textEl == "Verse from Psalm \(versePsalms[index])." })
            precondition(sung[3].textEl.hasPrefix("Glory be to the Father"))
            for (position, opening) in zip([0, 2, 4], idiomela[index]) {
                precondition(sung[position].textEl.hasPrefix(opening), prefix + opening)
                precondition(sung[position].speaker == (hour == 9 && position == 4 ? "Reader" : "Choir"))
            }
            let afterGospel = byID[prefix + "verses"]!.blocks
            precondition(afterGospel.first?.speaker == "Choir" && afterGospel[1].speaker == "Reader")
            precondition(afterGospel.last?.textEl.hasPrefix("Come, all ye, let us sing") == true)
            let prayers = byID[prefix + "prayer"]!.blocks
            precondition(prayers.filter { $0.kind == .rubric && $0.textEl == "(Forty times.)" }.count == 1)
            precondition(prayers.last?.textEl == "Amen." && prayers.last?.speaker == "Reader")
        }
        expected += ["en-royalHours-typika-beatitudes", "en-royalHours-typika-creed",
                     "en-royalHours-typika-prayers", "en-psalm-33", "en-royalHours-typika-dismissal"]
        precondition(hours.sections.map(\.id) == expected)
        precondition(byID["en-psalm-33"]!.blocks.count == 22)
        precondition(hours.sections.last?.blocks.last?.textEl == "Amen.")
        let repeated = byID["en-royalHours-9-troparion"]!.blocks
        precondition(repeated[0].kind == .rubric && repeated[1].textEl == byID["en-psalm-85"]!.blocks.last?.textEl)
        let cross = byID["en-royalHours-9-hymns"]!.blocks.suffix(12)
        precondition(cross.prefix(6).map(\.textEl) == cross.suffix(6).map(\.textEl))
        precondition(cross.prefix(6).compactMap(\.speaker) == Array(repeating: "Reader", count: 4))
        precondition(cross.suffix(6).compactMap(\.speaker) == Array(repeating: "Choir", count: 4))
        precondition(cross.filter { $0.kind == .rubric && $0.textEl == "(Thrice.)" }.count == 4)

        precondition(vespers.sections.map(\.id) == [
            "en-descent-opening", "en-descent-light", "en-psalm-103", "en-descent-psalm-end", "en-descent-peace",
            "en-descent-psalm140", "en-descent-stichologia", "en-descent-stichera", "en-descent-entrance",
            "en-descent-exodus", "en-descent-0", "en-descent-job", "en-descent-1",
            "en-descent-isaiah", "en-descent-2", "en-descent-epistle", "en-descent-3",
            "en-descent-alleluia", "en-descent-gospel", "en-descent-4", "en-descent-response",
            "en-descent-supplication", "en-descent-vouchsafe", "en-descent-completion",
            "en-descent-aposticha", "en-descent-simeon", "en-descent-trisagion",
            "en-descent-apolytikia", "en-descent-dismissal"
        ])
        let gospel = vespers.readings.last!.blocks
        precondition(gospel.count == 5 && gospel.compactMap(\.speaker) == ["Deacon"])
        let voices = LiturgyVoice.changes(in: vespers.sections.map(\.blocks))
        precondition(byID["en-descent-light"]!.blocks.filter { $0.voice == .silent }.count == 7)
        precondition(byID["en-descent-stichologia"]!.blocks.count == 24)
        precondition(voices["en-descent-supplication-26"] == .silent && voices["en-descent-supplication-27"] == .aloud)
        precondition(voices["en-descent-entrance-3"] == .silent && voices["en-descent-entrance-5"] == .aloud)
        precondition(voices["en-descent-completion-25"] == .silent && voices["en-descent-completion-26"] == .aloud)
        let alleluia = byID["en-descent-alleluia"]!.blocks
        precondition(alleluia.filter { $0.speaker == "Choir" && $0.textEl == "Alleluia. Alleluia. Alleluia." }.count == 4)
        precondition(byID["en-descent-apolytikia"]!.blocks.filter { $0.speaker == "Choir" }.count == 2)
    }

    static func checkIncompletePsalter() throws {
        // A missing line must never produce a silently shortened office.
        // Only the office using that particular psalm should be unavailable.
        let url = Bundle.main.url(forResource: "services.en", withExtension: "json")!
        var json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        var prayers = json["prayers"] as! [String: [String: Any]]
        let key = "orthodox-prayer-book-psaltirion-3"
        var body = prayers[key]!["body"] as! [String]
        let line = body.firstIndex(of: "They part my garments among them: and cast lots upon my vesture.")!
        body.remove(at: line)
        prayers[key]!["body"] = body
        json["prayers"] = prayers
        let data = try JSONSerialization.data(withJSONObject: json)
        let book = try JSONDecoder().decode(EnglishServiceBook.self, from: data)
        precondition(book.companion(for: .royalHours) == nil)
        precondition(book.companion(for: .descent)?.readings.count == 5)
        precondition(book.companion(for: .lamentations)?.readings.count == 3)

        // Dropping an entire prayer order while keeping all the Scripture
        // readings must also disable the full-service route.
        var offices = json["officePrayers"] as! [String: Any]
        offices.removeValue(forKey: "baptism")
        json["officePrayers"] = offices
        let missing = try JSONDecoder().decode(EnglishServiceBook.self, from: JSONSerialization.data(withJSONObject: json))
        precondition(missing.companion(for: .baptism) == nil)
        precondition(missing.companion(for: .matins)?.readings.count == 11)
    }

    static func checkHolySaturdayMatins(_ book: EnglishServiceBook) {
        let service = EnglishServiceBook.companion(
            prayerID: "orthodox-prayer-book-megali-paraskevi-epitafios", eothinon: nil
        )!
        let ids = service.sections.map(\.id)
        let prefix = "en-lamentations-"
        let six = [3, 37, 62, 87, 102, 142].map { prefix + "psalm\($0)" }
        precondition(ids[2...7].elementsEqual(six))
        for (section, count) in zip(service.sections[2...7], [8, 22, 12, 18, 22, 12]) {
            let verses = section.blocks.prefix { $0.id.hasPrefix(section.id + "-verse-") }
            precondition(verses.count == count && verses.first?.speaker == "Reader")
            precondition(section.blocks[count].kind == .rubric)
        }

        precondition(ids[8...16].elementsEqual([
            prefix + "peace", prefix + "apolytikia", prefix + "litany0", prefix + "sessional",
            "en-matins-psalm50", prefix + "irmoi1", prefix + "kontakion", prefix + "synaxarion", prefix + "irmoi2"
        ]))
        precondition(service.sections[9].blocks.filter { $0.textEl.hasPrefix("God is the Lord,") }.count == 4)
        let litany = service.sections[10].blocks
        precondition(litany.count == 8 && litany.first?.speaker == "Priest" && litany.last?.textEl == "Amen.")
        let kontakion = service.sections[14].blocks
        precondition(kontakion.count == 4 && kontakion[2].kind == .rubric && kontakion[2].textEl == "Oikos.")
        precondition(kontakion[3].speaker == "Reader" && kontakion[3].textEl.hasPrefix("He Who holds all things"))
        precondition(kontakion[3].textEl.hasSuffix("shall arise on the third day."))

        // The 159 Psalm verses in this edition alternate with the Lamentations.
        // Reprises and the opening refrains do not change the verse numbering.
        let psalm = book.prayers["orthodox-prayer-book-psaltirion-17"]!.body.filter { !$0.hasPrefix("@") }
        precondition(psalm.count == 176 && psalm[144].hasPrefix("I call with my whole heart"))
        precondition(psalm[148].contains("according unto thy loving-kindness"))
        let paired = [
            (1...72).filter { ![12, 22, 26, 43, 57].contains($0) },
            (73...131).filter { ![86, 106, 113, 116, 122, 130].contains($0) },
            (132...176).filter { ![137, 138, 139, 142, 143, 174].contains($0) }
        ]
        let first = ids.firstIndex(of: prefix + "stasis1")!
        for (offset, numbers) in paired.enumerated() {
            let i = first + 2 * offset
            precondition(ids[i] == prefix + "stasis\(offset + 1)" && ids[i + 1] == prefix + "litany\(offset + 1)")
            let hymns = service.sections[i].blocks
            var index = 2
            for number in numbers {
                let verse = hymns[index]
                precondition(LiturgicalNotation.isReading(id: verse.id, text: verse.textEl))
                let lines = LiturgicalNotation.readingLines(verse.textEl)
                precondition(lines.first?.kind == .reference && lines.first?.text == "[Psalm 118:\(number)]")
                precondition(lines.last?.text == psalm[number - 1])
                let hymn = hymns[index + 1]
                precondition(hymn.kind == .spoken && hymn.speaker == (number == 1 ? "Clergy" : "Choir"))
                index += 2
                if number == 175 {
                    precondition(hymns[index].kind == .rubric && hymns[index].textEl.contains("sprinkles"))
                    precondition(hymns[index + 1].speaker == "Choir" && hymns[index + 1].textEl == hymn.textEl)
                    index += 2
                }
            }
            precondition(hymns.count == index + 6 && hymns[index].textEl.hasPrefix("Glory be to the Father"))
            let opening = hymns[offset == 0 ? 3 : 1]
            precondition(opening.speaker == "Clergy" && hymns.last?.textEl == opening.textEl)
        }
        precondition(ids.suffix(12).elementsEqual([
            "en-lamentations-stations",
            "en-lamentations-procession", "en-lamentations-prophecy", "en-lamentations-0",
            "en-lamentations-epistle", "en-lamentations-1", "en-lamentations-alleluia",
            "en-lamentations-gospel", "en-lamentations-2", "en-lamentations-supplication",
            "en-passion-litany", "en-lamentations-dismissal"
        ]))
        let voices = LiturgyVoice.changes(in: service.sections.map(\.blocks))
        precondition(voices[prefix + "gospel-1"] == .silent && voices[prefix + "gospel-3"] == .aloud)
        let canon = service.sections.first { $0.id == prefix + "irmoi1" }!
        precondition(canon.blocks.filter { $0.speaker == "Priest" }.count == 2)
        let stations = service.sections.first { $0.id == prefix + "stations" }!.blocks
        precondition(stations.filter { $0.kind == .rubric && $0.textEl.contains(" station · ") }.count == 4)
        precondition(stations.filter { $0.speaker == "Choir" && $0.textEl.hasPrefix("O Holy God,") }.count == 4)
        precondition(stations.filter { $0.speaker == "Choir" && $0.textEl == "Amen." }.count == 4)
        let prophecy = service.sections.first { $0.id == prefix + "procession" }!.blocks
        precondition(prophecy[7].textEl == prophecy.last?.textEl && prophecy.last?.speaker == "Choir")
        precondition(!service.sections.contains { $0.textEl.lowercased().contains("our kings") })
    }

    static func checkLentenOffices(_ book: EnglishServiceBook) {
        let ninth = book.prayers["orthodox-prayer-book-ora9-tessarakostis"]!.body
        let links = ninth.filter { $0.hasPrefix("@link:") }.map { String($0.dropFirst(6).prefix { $0 != "|" }) }
        precondition(links == [9, 16, 5, 12, 18, 6, 11].map { "orthodox-prayer-book-psaltirion-\($0)" })
        precondition(links.allSatisfy { book.prayers[$0] != nil })
        precondition(ninth.filter { $0.contains("at the Ninth Hour,") }.map { $0.split(separator: "|")[0] }
                     == ["@s:Priest", "@s:Choir", "@s:Choir", "@s:Choir"])
        precondition(ninth.filter { $0 == "@r:(Prostration.)" }.count == 6)
        let great = book.prayers["orthodox-prayer-book-apodeipno-mega"]!.body
        precondition(great.filter { $0.hasPrefix("@h:Psalm ") } ==
                     [4, 6, 12, 24, 30, 90, 50, 101, 69, 142].map { "@h:Psalm \($0)" })
        precondition(great.filter { $0.hasSuffix(" part") && $0.hasPrefix("@h:") } ==
                     ["@h:First part", "@h:Second part", "@h:Third part"])
        precondition(great.filter { $0 == "@r:(Forty times.)" }.count == 3)
        precondition(great.filter { $0 == "@r:(Twelve times.)" }.count == 2)
        precondition(great.last == "@s:Choir|Amen.")
        precondition(!great.joined().lowercased().contains("our kings"))

        let offices = EnglishServiceBook.companions
        let invocations: [(EnglishServiceBook.ScriptureOffice, String)] = [
            (.holyMonday, "Heavenly Hosts"), (.holyTuesday, "Forerunner"), (.holyWednesday, "Thy Cross")
        ]
        for (office, invocation) in invocations {
            let sections = offices[office]!.sections
            let ids = sections.map(\.id)
            let base = "en-\(office.rawValue)-"
            let opening = ids.firstIndex(of: base + "opening")!
            precondition(sections[opening].textEl.contains(invocation))
            precondition(ids[opening+1] == "en-bridegroom-litany" && ids[opening+2] == base + "sessional")
            let k = ids.firstIndex(of: base + "kontakion")!
            precondition(ids[k-1] == "en-matins-king-peace" && ids[k+1] == base + "synaxarion")
            precondition(ids[k+2] == base + "ode8" && ids[k+3] == base + "ode9" && ids[k+4] == "en-matins-powers")
            let eighth = sections[k+2].blocks
            let blessing = eighth.firstIndex { $0.textEl.hasPrefix("Let us bless the Father") }!
            precondition(eighth[blessing+1].textEl == eighth[blessing+3].textEl)
            precondition(eighth[blessing+2].textEl.hasPrefix("Now, and for ever"))
            if office != .holyMonday { precondition(eighth[1].textEl == eighth.last?.textEl) }
            precondition(ids.contains(base + "canon") == (office != .holyTuesday))
            let kontakion = sections[k].blocks
            precondition(kontakion.count == 4 && kontakion[2].kind == .rubric && kontakion[2].textEl == "Oikos.")
            precondition(kontakion[1].speaker == "Reader" && kontakion[3].speaker == "Reader")
            precondition(ids[k+5] == "en-matins-bridal" && sections[k+5].blocks.last?.kind == .rubric)
            precondition(ids[ids.firstIndex(of: "en-passion-litany")!+1] == base + "aposticha")
            precondition(ids.suffix(5).elementsEqual(["en-matins-concluding-trisagion", base + "reprise",
                          "en-bridegroom-responses", "en-bridegroom-ephrem", "en-bridegroom-dismissal"]))
            if office == .holyWednesday {
                precondition(ids[ids.count-6] == "en-holyWednesday-kassiani")
            }
        }
        let thursday = offices[.holyThursday]!.sections
        let psalm40 = thursday.firstIndex { $0.id == "en-holyThursday-aposticha" }!
        precondition(thursday[psalm40-1].id == "en-passion-litany" && thursday[psalm40+1].id == "en-matins-concluding-trisagion")
        let verses = thursday[psalm40].blocks.filter { $0.textEl.hasPrefix("Psalm 40:") }
        precondition(verses.map(\.textEl) == ["Psalm 40:9", "Psalm 40:6–7", "Psalm 40:8"])
        precondition(verses.allSatisfy { $0.kind == .rubric })
        let irmoi = thursday.firstIndex { $0.id == "en-holyThursday-irmoi1" }!
        precondition(thursday[irmoi].blocks.contains { $0.textEl == "Little Litany after Ode III." })
        precondition(thursday[irmoi...].prefix(6).map(\.id) == ["en-holyThursday-irmoi1", "en-matins-king-peace",
                    "en-holyThursday-kontakion", "en-holyThursday-synaxarion", "en-holyThursday-irmoi2", "en-matins-powers"])
        precondition(thursday.suffix(5).map(\.id) == ["en-holyThursday-prophecy", "en-holyThursday-1",
                     "en-holyThursday-after-prophecy", "en-holyThursday-supplication", "en-holyThursday-dismissal"])
        let psalter = book.prayers["orthodox-prayer-book-psaltirion-7"]!.body
        let start = psalter.firstIndex(of: "@h:Psalm 50")! + 2
        let end = psalter.firstIndex(of: "@h:Third Stasis")!
        for office in [EnglishServiceBook.ScriptureOffice.holyMonday, .holyTuesday, .holyWednesday, .holyThursday, .passion] {
            let service = offices[office]!
            let ids = service.sections.map(\.id)
            let gospel = service.readings[office == .passion ? 6 : 0]
            let gospelIndex = ids.firstIndex(of: gospel.id)!
            if office != .passion {
                precondition(ids.prefix(13).elementsEqual(offices[.passion]!.sections.prefix(13).map(\.id)))
                precondition(ids[gospelIndex-1] == "en-\(office.rawValue)-gospel")
                precondition(ids[gospelIndex+1] == "en-matins-gospel-response")
            }
            let psalm = service.sections[gospelIndex + (office == .passion ? 1 : 2)]
            precondition(psalm.id == "en-matins-psalm50")
            precondition(psalm.blocks.map(\.textEl).elementsEqual(psalter[start..<end]))
            let litany = ids.firstIndex(of: "en-passion-litany")!
            precondition(ids[litany - 1] == "en-passion-doxology")
            if office != .passion {
                precondition(ids[litany - 2] == "en-\(office.rawValue)-lauds")
            }
            let voices = LiturgyVoice.changes(in: service.sections.map(\.blocks))
            precondition(voices["en-passion-litany-25"] == .silent && voices["en-passion-litany-26"] == .aloud)
        }

        for office in [EnglishServiceBook.ScriptureOffice.holyMonday, .holyTuesday, .holyWednesday,
                       .holyThursday, .passion, .lamentations] {
            let prefix = office == .lamentations ? "en-lamentations-opening-" : "en-passion-trisagion-"
            let keys = office == .lamentations ? [17, 19] : [12, 14]
            let blocks = offices[office]!.sections.flatMap(\.blocks)
            for key in keys {
                let hymn = blocks.first { $0.id == prefix + String(key) }!
                precondition(hymn.kind == .spoken && hymn.speaker == "Reader")
                precondition(hymn.textEl.contains("[title and name]") && !hymn.textEl.lowercased().contains("our kings"))
            }
        }
        // Each of the first five Passion Gospels is followed by three antiphons and a kathisma.
        let passion = offices[.passion]!
        let byID = Dictionary(uniqueKeysWithValues: passion.sections.map { ($0.id, $0) })
        let prefix = "en-passion-"
        var expected = ["beginning", "psalm19", "psalm20", "trisagion", "six", "psalm3", "psalm37", "psalm62",
                        "psalm87", "psalm102", "psalm142", "peace", "alleluia", "opening", "responses"].map { prefix + $0 }
        let sungCounts = [5, 4, 8, 5, 4, 5, 4, 4, 4, 4, 5, 5, 4, 4, 12]
        for group in 0..<5 {
            expected.append(prefix + String(group))
            for number in (group * 3 + 1)...(group * 3 + 3) {
                let id = prefix + "antiphon\(number)"
                expected.append(id)
                let hymn = byID[id]!.blocks
                precondition(hymn.filter { $0.kind == .spoken }.count == sungCounts[number - 1], id)
                let rubric = hymn[hymn.count - 2]
                precondition(rubric.kind == .rubric && rubric.textEl == "Theotokion." && hymn.last?.speaker == "Choir")
            }
            let kathisma = prefix + (group == 4 ? "kathisma" : "kathisma\(group + 1)")
            expected.append(kathisma)
            precondition(byID[kathisma]!.blocks.last?.speaker == "Choir")
        }
        expected += [prefix + "5", prefix + "beatitudes", prefix + "prokeimenon", prefix + "6", "en-matins-psalm50"]
        expected += ["7", "canon", "kontakion", "synaxarion", "ode8", "ode9", "exaposteilarion", "8", "lauds",
                     "9", "doxology", "litany", "10", "aposticha", "11", "thanksgiving", "apolytikion",
                     "supplication", "dismissal"].map { prefix + $0 }
        precondition(passion.sections.map(\.id) == expected)
        let readers = passion.readings.compactMap { $0.blocks.first?.speaker }
        precondition(readers == Array(repeating: "Priest", count: 11) + ["Deacon"])
        let cross = byID[prefix + "antiphon15"]!.blocks
        precondition(cross[1...6].map(\.textEl) == cross[7...12].map(\.textEl))
        precondition(cross[1...6].compactMap(\.speaker) == Array(repeating: "Priest", count: 4))
        precondition(cross[7...12].compactMap(\.speaker) == Array(repeating: "Choir", count: 4))
        let beatitudes = byID[prefix + "beatitudes"]!.blocks
        precondition(beatitudes.count == 24 && beatitudes.filter { $0.textEl.hasPrefix("Blessed are ") }.count == 9)
        precondition(byID[prefix + "kontakion"]!.blocks[2].textEl == "Oikos.")
        for (ode, first, reprise) in [("canon", 1, 10), ("ode8", 1, 13), ("ode9", 3, 14)] {
            let blocks = byID[prefix + ode]!.blocks
            precondition(blocks[first].textEl == blocks[reprise].textEl && blocks[reprise].speaker == "Choir")
            precondition(blocks.contains { $0.kind == .rubric && $0.textEl == "Little Litany." } == (ode != "ode8"))
        }
    }

    static func checkSacraments(_ book: EnglishServiceBook) {
        let funeral = EnglishServiceBook.companion(prayerID: "goarch-funeral", eothinon: nil)!
        let order = funeral.sections.map(\.id)
        precondition(order.count == 42 && order[12] == "en-matins-psalm50")
        precondition(order.prefix(5).elementsEqual(["en-funeral-opening", "en-funeral-house",
            "en-funeral-procession", "en-psalm-90", "en-funeral-stasis-1"]))
        let psalm = book.prayers["orthodox-prayer-book-psaltirion-17"]!.body.filter { !$0.hasPrefix("@") }
        var verses: [String] = []
        for (index, start, count) in [(4, 2, 71), (6, 0, 60), (8, 0, 45)] {
            let stasis = funeral.sections[index].blocks
            for i in 0..<count { verses.append(stasis[start + 2 * i].textEl) }
        }
        precondition(psalm.count == 176 && verses == psalm)
        precondition(order[22] == "en-funeral-kontakion")
        precondition(order.suffix(14).elementsEqual([
            "en-funeral-hymns", "en-funeral-beatitudes", "en-funeral-prokeimenon", "en-funeral-0",
            "en-funeral-alleluia", "en-funeral-1", "en-funeral-repose", "en-funeral-farewell",
            "en-funeral-conclusion", "en-funeral-dismissal", "en-funeral-memory", "en-funeral-parting",
            "en-funeral-grave-procession", "en-funeral-burial"
        ]))
        let memory = funeral.sections[38].blocks
        precondition(memory.suffix(2).map(\.textEl) == ["Memory eternal!", "(Thrice.)"])
        precondition(memory.last?.kind == .rubric)
        for office in EnglishServiceBook.ScriptureOffice.allCases where book.officePrayers[office.rawValue] != nil {
            let companion = EnglishServiceBook.companions[office]!
            precondition(companion.prayerSource != nil && companion.note != nil)
            let blocks = companion.sections.flatMap(\.blocks)
            precondition(Set(blocks.map(\.id)).count == blocks.count)
            precondition(blocks.allSatisfy { !$0.textEl.isEmpty && $0.kind != .placeholder })
            for (section, reading) in zip(companion.readings, office.order) {
                let gospel = (office == .funeral || office == .descent
                              || section.id == "en-passion-11") ? "Deacon" : "Priest"
                precondition(section.blocks.first?.speaker == (reading.lesson == .gospel ? gospel : "Reader"))
            }
        }
        let baptism = EnglishServiceBook.companion(prayerID: "goarch-baptism", eothinon: nil)!
        precondition(baptism.prayerSource != nil && baptism.sections.count == 19)
        let ids = baptism.sections.map(\.id)
        precondition(ids[11...16].elementsEqual(["en-baptism-chrism", "en-baptism-prokeimenon", "en-baptism-0",
                                               "en-baptism-alleluia", "en-baptism-1", "en-baptism-ablution"]))
        let voices = LiturgyVoice.changes(in: baptism.sections.map(\.blocks))
        precondition(voices["en-baptism-priest-2"] == .silent && voices["en-baptism-water-1"] == .aloud)
        let closing = baptism.sections.last!.blocks
        let responses = closing.indices.filter { closing[$0].speaker == "Choir" && closing[$0].textEl == "Lord, have mercy." }
        precondition(baptism.sections[5].blocks.filter { $0.textEl == "Lord, have mercy." }.count == 20)
        precondition(responses.count == 6 && responses.allSatisfy {
            closing[$0 + 1].kind == .rubric && closing[$0 + 1].textEl == "(Thrice.)"
        })
        let unction = EnglishServiceBook.companion(prayerID: "goarch-unction", eothinon: nil)!
        let wednesday = EnglishServiceBook.companion(prayerID: "orthodox-prayer-book-megali-tetarti-euxelaio", eothinon: nil)!
        precondition(unction.sections.count == 60 && unction.sections.first?.id == "en-unction-opening")
        precondition(unction.sections[19].id == "oil")
        precondition(unction.sections.suffix(4).map(\.id) == ["anointing", "forgiveness",
            "en-unction-dismissal", "en-unction-conclusion"])
        precondition(wednesday.sections.map(\.id) == unction.sections.map(\.id).filter { $0 != "anointing" })
        for i in 0..<7 {
            let start = 21 + 5 * i
            let group = unction.sections[start..<(start + 5)]
            precondition(group.map(\.id) == ["en-unction-prokeimenon-\(i+1)", "en-unction-\(i*2)",
                "en-unction-alleluia-\(i+1)", "en-unction-\(i*2+1)", "prayer-\(i+1)"])
            precondition(group.last!.blocks.last?.textEl == "Amen.")
        }
        precondition(unction.sections[50].textEl.contains("Ezekias"))
        precondition(unction.readings[4].textEl.hasSuffix("8  Love never fails."))
        precondition(unction.readings[6].textEl.contains("16  For you are a temple of the living God."))
        precondition(book.readings["1corinthians|12:27-13:8"]!.contains("But where there are prophecies"))
        precondition(book.readings["2corinthians|6:16-7:1"]!.contains("What agreement"))
        for id in ["en-prayer-for-the-sick", "en-holy-unmercenaries", "en-thanksgiving-after-recovery",
                   "en-before-scripture", "en-before-journey", "en-hymns-thanksgiving", "en-prayer-departed"] {
            let prayer = EnglishServiceBook.reading(id)!
            precondition(prayer.title != nil && prayer.selectionID == nil && prayer.body.allSatisfy { !$0.isEmpty })
        }
    }

    static func checkSelections(_ book: EnglishServiceBook, _ repository: LiturgicalRepository,
                                _ schedules: [LiturgicalYearSchedule]) {
        let all = EnglishServiceBook.selections.filter { $0.kind == .presanctified }
        precondition(all.count == 32 && all.map(\.id) == book.lentenDates.keys.sorted())
        // Check the dates from independent calendar sources. Losing a date
        // from the English index and its menu at once must still fail.
        let scheduled = schedules.flatMap(\.entries).filter { $0.divineLiturgy && $0.liturgyKind == .presanctified }
        let feastDates = repository.feasts.offices.keys.filter { $0.hasSuffix("-presanctified") }
            .map { String($0.prefix(10)) }
        let holyWeek = ["2027-04-26", "2027-04-27", "2027-04-28"]
        precondition(Set(all.map(\.id)) == Set(scheduled.map(\.date) + feastDates + holyWeek))
        precondition(Set(book.lentenPropers.keys) == Set(book.lentenDates.values.map(\.first)))
        let lentenKeys = Set(all.flatMap { $0.passages.prefix(2).map(\.key) })
        let officeKeys = Set(book.readingSeries.values.flatMap { $0 }.flatMap { $0.components(separatedBy: "+") })
        precondition(officeKeys.intersection(book.oldTestament.keys).count == 16)
        precondition(lentenKeys.union(officeKeys.subtracting(book.readings.keys)) == Set(book.oldTestament.keys))
        precondition(EnglishServiceBook.liturgy(.presanctified) == nil)
        precondition(book.lentenDates["2027-03-24"] == nil)
        precondition(all.filter { $0.sections.contains { $0.id == "illumination" } }.count == 19)
        for selection in all {
            let key = selection.id
            let event = LiturgicalDate.liturgyEvent(on: selection.date, schedules: schedules, repository: repository)
            precondition(event?.title == "Λειτουργία των Προηγιασμένων", key)
            let blocks = selection.sections.flatMap(\.blocks)
            let ids = selection.sections.map(\.id)
            precondition(Set(ids).count == ids.count && ids.first == "opening" && ids.last == "conclusion", key)
            let psalms = ids.filter { $0.hasPrefix("en-psalm-") }
            precondition(psalms == ([103] + Array(119...133) + [33, 144]).map { "en-psalm-\($0)" }, key)
            precondition(ids.filter { ["lessons", "light", "second", "incense"].contains($0) }
                         == ["lessons", "light", "second", "incense"], key)
            let chants = selection.sections.first { $0.id == "lessons" }!.blocks
            precondition(chants.filter { $0.kind == .rubric && $0.textEl.contains(" · Psalm ") }.count == 2, key)
            precondition(ids.contains("illumination") == (LiturgicalDate.paschalOffset(on: selection.date) >= -25), key)
            precondition(ids.contains("epistle") == (selection.passages.count == 4), key)
            precondition(ids.contains("gospel") == (selection.passages.count > 2), key)
            let hymn = blocks.first { $0.id == "presanctified-en-communion-14" }!
            let communion = selection.sections.first { $0.id == "communion" }!.blocks
            precondition(communion[1...8].allSatisfy { $0.speaker == "People" && $0.kind == .spoken }, key)
            precondition(communion[3].textEl == communion[8].textEl, key)
            let request = communion.firstIndex { $0.id == "presanctified-en-communion-exalt" }!
            precondition(communion[request].speaker == "Deacon" && communion[request].voice == .silent, key)
            precondition(LiturgyVoice.changes(in: [communion])[communion[request].id] == .silent, key)
            precondition(communion[request+1].kind == .rubric && communion[request+2].speaker == "Priest", key)
            precondition(hymn.textEl.hasPrefix("The righteous shall") == ids.contains("epistle"), key)
            let dismissal = blocks.first { $0.id == "presanctified-en-dismissal-10" }!
            precondition(dismissal.textEl.contains("endured the Passion") == (selection.occasion != nil), key)
            if let epistle = selection.sections.first(where: { $0.id == "epistle" }) {
                precondition(epistle.blocks.filter { $0.textEl == "Alleluia. Alleluia. Alleluia." }.count == 3)
            }
            precondition(blocks.last?.textEl == "Amen.", key)
            precondition(Set(blocks.map(\.id)).count == blocks.count, key)
            precondition(blocks.allSatisfy { $0.kind != .placeholder && !$0.textEl.isEmpty && !$0.textEl.contains("{{") }, key)
            let readings = blocks.filter { LiturgicalNotation.isReading(id: $0.id, text: $0.textEl) }
            precondition(readings.count == selection.passages.count, key)
            for (reading, reference) in zip(readings, selection.passages) {
                let lines = LiturgicalNotation.readingLines(reading.textEl)
                precondition(lines.first?.text == "[\(reference.label)]" && lines.first?.kind == .reference, key)
                precondition(lines.count > 1 && lines.dropFirst().allSatisfy { $0.kind == .verse || $0.kind == .chapter }, key)
                precondition(lines.last?.kind == .verse && lines.last?.number == reference.ref.split(separator: "-").last?.split(separator: ":").last.map(String.init), key)
            }
            let refs = selection.passages.map(\.key)
            switch key {
            case "2026-02-24":
                precondition(refs.suffix(2) == ["2corinthians|4:6-15", "matthew|11:2-15"])
            case "2026-03-09":
                precondition(refs.suffix(2) == ["hebrews|12:1-10", "matthew|20:1-16"])
            case "2026-04-06", "2027-04-26":
                precondition(refs == ["exodus|1:1-20", "job|1:1-12", "matthew|24:3-35"])
            case "2026-04-07", "2027-04-27":
                precondition(refs == ["exodus|2:5-10", "job|1:13-22", "matthew|24:36-26:2"])
            case "2026-04-08", "2027-04-28":
                precondition(refs == ["exodus|2:11-22, 18:4", "job|2:1-10", "matthew|26:6-16"])
                precondition(readings[0].textEl.contains("Exodus 18\n4  And the name of the second Eliezer"))
                precondition(selection.occasion == "Holy Wednesday")
            case "2026-03-18", "2027-04-07":
                precondition(refs == ["genesis|9:18-10:1", "proverbs|12:23-13:9"])
                precondition(readings[1].textEl.contains("6  Righteousness preserves the simple"))
            case "2027-04-14":
                precondition(refs == ["genesis|17:1-9", "proverbs|15:22-33, 36-38, 16:1-5, 15:34-35"])
                let verses = LiturgicalNotation.readingLines(readings[1].textEl).compactMap(\.number)
                precondition(verses == (Array(22...33) + [36, 37, 38, 1, 2, 3, 4, 5, 34, 35]).map(String.init))
            default:
                precondition(refs.count == 2 && refs[0].hasPrefix("genesis|") && refs[1].hasPrefix("proverbs|"), key)
            }
        }
        precondition(book.oldTestament["genesis|5:32-6:8"]!.hasPrefix("Genesis 5\n32  And Noe"))
        precondition(book.oldTestament["genesis|8:4-21"]!.hasSuffix("smell of sweetness."))
        precondition(book.oldTestament["genesis|22:1-18"]!.hasSuffix("listened to my voice."))
        precondition(book.oldTestament["proverbs|17:17-18:5"]!.contains("Let brethren be useful in distress"))
    }

    static func checkBasilAndTrisagion(_ date: (String) -> Date) {
        let basil = EnglishServiceBook.selections.filter { $0.kind == .basil }
        let days = ["2026-01-01", "2026-01-05", "2026-03-01", "2026-03-08", "2026-03-15",
                    "2026-03-22", "2026-03-29", "2026-04-09", "2026-04-11", "2026-12-24",
                    "2027-01-01", "2027-01-05", "2027-03-21", "2027-03-28", "2027-04-04",
                    "2027-04-11", "2027-04-18", "2027-04-29", "2027-05-01", "2027-12-24"]
        precondition(basil.map(\.id) == days, "Missing Basil dates \(Set(days).subtracting(basil.map(\.id)))")
        precondition(EnglishServiceBook.liturgy(.basil) == nil)
        precondition(EnglishServiceBook.selection(on: date("2027-01-06")) == nil)
        precondition(EnglishServiceBook.selection(from: date("2026-12-23"), kind: .basil)?.id == "2026-12-24")
        let thanksgiving = EnglishServiceBook.reading("orthodox-prayer-book-metalipseos-meta")!
        let tones = [5, 6, 7, 8, 1, 1, 2, 3, 4, 5]
        let sundays = [2, 3, 4, 5, 6, 12, 13, 14, 15, 16]
        for (index, tone) in zip(sundays, tones) {
            precondition(basil[index].sections.contains { $0.id == "resurrection-\(tone)" })
        }
        for (index, item) in basil.enumerated() {
            let order = item.sections.map(\.id)
            precondition(item.occasion != nil && order.count >= 41 && Set(order).count == order.count)
            precondition(item.sections.allSatisfy { !$0.blocks.isEmpty })
            precondition(order.contains("anaphora") && order.contains("epiclesis") && order.last == "prayer-of-basil")
            if [1, 7, 8, 9].contains(index % 10) {
                precondition(order.first == "vesperal-opening" && order[1] == "vesperal-en-psalm-103")
                precondition(item.sections[1].blocks.count == 35)
            } else if item.id.hasSuffix("01-01") {
                precondition(order.first == "opening" && order[2...4].elementsEqual(
                    ["antiphons-circumcision", "entrance-circumcision", "circumcision"]))
                let sung = item.sections.flatMap(\.blocks).filter { $0.speaker == "Choir" }.map(\.textEl)
                precondition(sung.filter { $0.hasPrefix("At the intercessions of the Theotokos") }.count == 5)
                precondition(sung.filter { $0.contains("who wast circumcised in the flesh") }.count == 5)
                precondition(sung.filter { $0.hasPrefix("The form of man thou hast assumed") }.count == 3)
            } else {
                precondition(order.first == "opening" && order[2] == "antiphons")
            }
            let blocks = item.sections.flatMap(\.blocks)
            precondition(Set(blocks.map(\.id)).count == blocks.count)
            precondition(blocks.last?.speaker == nil && blocks.last?.textEl == thanksgiving.body[5])
            precondition(blocks.allSatisfy {
                $0.kind != .placeholder && !$0.textEl.isEmpty && !$0.textEl.lowercased().contains("our kings")
            })
            let announcements = blocks.filter { $0.id.hasPrefix("basil-en-lessons-") }
            precondition(announcements.allSatisfy { !$0.textEl.contains("[name]") })
            precondition(announcements.first { $0.id == "basil-en-lessons-10" }?.textEl == item.passages.first?.label)
            let readings = item.sections.filter { $0.id == "en-basil-epistle" || $0.id == "en-basil-gospel" }
            precondition(readings.map(\.id) == ["en-basil-epistle", "en-basil-gospel"])
            let refs = item.passages.map(\.key)
            if item.id.hasSuffix("01-05") {
                precondition(refs == ["1corinthians|9:19-27", "luke|3:1-18"])
            }
            if item.id == "2026-04-09" || item.id == "2027-04-29" {
                precondition(refs == ["1corinthians|11:23-32", "matthew|26:2-20", "john|13:3-17",
                                      "matthew|26:21-39", "luke|22:43-44", "matthew|26:40-27:5"])
                precondition(readings[1].blocks.count == 5)
            } else {
                precondition(refs.count == 2)
            }
            let lessons = readings.flatMap(\.blocks)
            precondition(lessons.count == item.passages.count)
            for (block, ref) in zip(lessons, item.passages) {
                precondition(LiturgicalNotation.isReading(id: block.id, text: block.textEl))
                precondition(block.textEl.hasPrefix("[\(ref.label)]\n\n"))
            }
        }
        func opening(_ day: String) -> [String] {
            EnglishServiceBook.reading("en-trisagion-prayers", on: date(day))!.body
        }
        let regular = opening("2026-04-11")
        precondition(regular.first!.hasPrefix("O heavenly King") && regular[1].hasPrefix("O Holy God"))
        for day in ["2026-04-12", "2026-05-20", "2027-05-02", "2027-06-09"] {
            let paschal = opening(day)
            precondition(paschal.first!.hasPrefix("Christ is risen") && paschal[1] == "@r:(Thrice.)")
            precondition(paschal.dropFirst(2).elementsEqual(regular.dropFirst()))
        }
        for day in ["2026-05-21", "2026-05-30", "2027-06-10", "2027-06-19"] {
            precondition(opening(day).elementsEqual(regular.dropFirst()))
        }
        precondition(opening("2026-05-31") == regular && opening("2027-06-20") == regular)
        for day in ["2027-05-01", "2027-05-02", "2027-06-09", "2027-06-10", "2027-06-19", "2027-06-20"] {
            let morning = EnglishServiceBook.reading("en-morning-opening", on: date(day))!.body
            precondition(morning.first!.hasPrefix("In the Name") && morning[1].hasPrefix("Glory to thee"))
            let hymn = morning.firstIndex(of: "@h:Troparia to the Holy Trinity")!
            precondition(morning[2..<hymn].elementsEqual(opening(day)))
            precondition(morning.last == "@r:(Twelve times.)")
        }
    }

    static func checkEnglish(_ book: EnglishServiceBook, _ package: SundayServicePackage) {
        guard package.baseLiturgy == .chrysostom else {
            precondition(book.sections(for: package) == nil)
            return
        }
        guard let sections = book.sections(for: package) else {
            preconditionFailure("Incomplete English readings for \(package.date)")
        }
        let blocks = sections.flatMap(\.blocks)
        precondition(Set(blocks.map(\.id)).count == blocks.count && sections.count == 23)
        precondition(!blocks.contains { $0.kind == .placeholder || $0.textEl.isEmpty })
        let cues = LiturgyVoice.changes(in: sections.map(\.blocks))
        precondition(cues.values.contains(.silent) && cues.values.contains(.aloud))
        let epistle = blocks.first { $0.id == "english-apostle" }!.textEl
        let gospel = blocks.first { $0.id == "english-gospel" }!.textEl
        for text in [epistle, gospel] {
            let lines = LiturgicalNotation.readingLines(text)
            precondition(lines.first?.kind == .reference && lines.count > 1)
            precondition(lines.dropFirst().allSatisfy { $0.kind == .chapter || $0.kind == .verse })
            for line in lines where line.kind == .verse {
                precondition(text.dropFirst(line.id).hasPrefix("\(line.number!)  \(line.text)"))
            }
        }
        switch package.date {
        case "2026-12-25":
            precondition(epistle.hasPrefix("[Galatians 4:4–7]") && epistle.contains("fullness of the time"))
            precondition(gospel.hasPrefix("[Matthew 2:1–12]"))
        case "2026-12-13":
            precondition(gospel.hasPrefix("[Luke 14:16–24 · Matthew 22:14]") && gospel.contains("few chosen"))
        case "2026-04-12", "2027-05-02":
            precondition(epistle.hasPrefix("[Acts 1:1–8]") && gospel.hasPrefix("[John 1:1–17]"))
        default: break
        }
    }

    static func main() throws {
        checkNotation()
        let repository = try LiturgicalRepository.load()
        let bible = try LiturgicalRepository.bundledBible()
        var configuration = LiturgicalConfiguration()
        configuration.timeZone = TimeZone(identifier: "Europe/Athens")!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = configuration.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        func date(_ key: String) -> Date { formatter.date(from: key + " 12:00")! }
        // The UI calendar accepts every civil day, including weekdays and
        // Holy Week, and preserves explicit no-Liturgy dates.
        let schedules = try LiturgicalYearSchedule.loadAvailable()
        guard let english = EnglishServiceBook.bundled else { preconditionFailure("Missing offline English book") }
        checkEnglishAddresses(english, bible: bible)
        // A dated calendar may supersede these readings for a particular
        // year. The recurring appointments still need a complete passage.
        for item in repository.apostleDateOverrides {
            let ref = EnglishServiceBook.Passage(book: item.apostle.book, ref: item.apostle.ref)
            precondition(english.passage([ref]) != nil, ref.key)
        }
        for item in repository.overrides {
            let ref = EnglishServiceBook.Passage(book: item.gospel.book.rawValue, ref: item.gospel.ref)
            precondition(english.passage([ref]) != nil, ref.key)
        }
        precondition(english.readings["acts|8:26-39"]?.contains("\n37  Philip said,") == true)
        checkEnglishOffices(english)
        checkHolyFridayHoursAndVespers()
        checkHolySaturdayMatins(english)
        try checkIncompletePsalter()
        checkLentenOffices(english)
        checkSacraments(english)
        checkSelections(english, repository, schedules)
        checkBasilAndTrisagion(date)
        let thanksgiving = EnglishServiceBook.reading("orthodox-prayer-book-metalipseos-meta")!
        precondition(thanksgiving.body.count == 15 && thanksgiving.body[1] == "@r:(Thrice.)")
        precondition(thanksgiving.body.filter { $0.hasPrefix("@h:") }.count == 4)
        let optina = EnglishServiceBook.reading("en-optina-elders")!
        precondition(optina.body.count == 10 && optina.license == "CC BY-ND 4.0" && optina.sourceURL != nil)
        precondition(EnglishServiceBook.reading("en-immediately-before-communion")?.body.count == 3)
        precondition(EnglishServiceBook.reading("en-prayer-ephrem")?.body.filter { $0.hasPrefix("@r:") }.count == 3)
        precondition(EnglishServiceBook.reading("prooimiaki") == nil)
        precondition(EnglishServiceBook.selection(from: date("2026-12-23"), kind: .presanctified)?.id == "2027-03-17")
        let psalms = (1...20).flatMap { number -> [Int] in
            let reading = EnglishServiceBook.reading("orthodox-prayer-book-psaltirion-\(number)")!
            precondition(reading.body.filter { $0.hasPrefix("@h:") && $0.hasSuffix(" Stasis") }.count == 3)
            return reading.body.filter { $0.hasPrefix("@h:Psalm ") }.compactMap { Int($0.dropFirst(9)) }
        }
        precondition(psalms == Array(1...151))
        precondition(english.passage([.init(book: "Luke", ref: "14:16-24"), .init(book: "Matthew", ref: "99:1")]) == nil)
        precondition(EnglishServiceBook.libraryDate(for: .basil, from: date("2026-12-23")) == nil)
        let next = EnglishServiceBook.libraryDate(for: .chrysostom, from: date("2026-12-23"))
        precondition(next.map { LiturgicalDate.key($0) } == "2026-12-25")
        precondition(!EnglishServiceBook.hasLiturgy(on: date("2026-04-10")))
        for key in ["2026-04-12", "2027-05-02", "2026-12-25", "2026-12-13"] {
            precondition(EnglishServiceBook.hasLiturgy(on: date(key)), key)
            let package = try ServiceAssembler.assemble(date(key), repository: repository, configuration: configuration)!
            checkEnglish(english, package)
        }
        // Calendar highlights are real dated occasions, not a daily template.
        precondition(LiturgicalDate.featuredLiturgy(on: date("2026-11-25"), schedules: schedules, repository: repository) == nil)
        precondition(LiturgicalDate.featuredLiturgy(on: date("2026-11-29"), schedules: schedules, repository: repository) != nil)
        precondition(LiturgicalDate.featuredLiturgy(on: date("2026-04-08"), schedules: schedules, repository: repository)?.kind == .presanctified)
        precondition(LiturgicalDate.featuredLiturgy(on: date("2026-04-09"), schedules: schedules, repository: repository)?.title == "Μεγάλη Πέμπτη")
        precondition(LiturgicalDate.featuredLiturgy(on: date("2026-04-10"), schedules: schedules, repository: repository) == nil)
        precondition(LiturgicalDate.featuredLiturgy(on: date("2027-01-03"), schedules: schedules, repository: repository) != nil)
        let wednesday = date("2026-04-08")
        let holyWeek = LiturgicalDate.week(containing: wednesday)
        precondition(holyWeek.map { LiturgicalDate.key($0) } == [
            "2026-04-06", "2026-04-07", "2026-04-08", "2026-04-09",
            "2026-04-10", "2026-04-11", "2026-04-12"])
        precondition(LiturgicalDate.entry(on: wednesday, schedules: schedules)?.liturgyKind == .presanctified)
        precondition(LiturgicalDate.entry(on: date("2026-04-09"), schedules: schedules)?.liturgyKind == .basil)
        precondition(LiturgicalDate.entry(on: date("2026-04-10"), schedules: schedules)?.divineLiturgy == false)
        precondition(LiturgicalDate.entry(on: date("2026-11-25"), schedules: schedules) == nil)
        precondition(LiturgicalDate.holyWeekOffices(on: date("2026-11-25")).isEmpty)
        precondition(LiturgicalDate.holyWeekOffices(on: wednesday).count == 2)
        precondition(LiturgicalDate.holyWeekOffices(on: date("2026-04-10")).count == 3)
        precondition(LiturgicalDate.holyWeekOffices(on: date("2027-04-30")).count == 3)
        // The civil-day timeline must distinguish Friday's three offices,
        // Saturday morning's combined service and the following Paschal night.
        func events(_ key: String) -> [LiturgicalDate.CalendarEvent] {
            LiturgicalDate.events(on: date(key), schedules: schedules, repository: repository)
        }
        func liturgy(_ key: String) -> LiturgicalDate.CalendarEvent? {
            LiturgicalDate.liturgyEvent(on: date(key), schedules: schedules, repository: repository)
        }
        // Check the actual civil-day destinations. Services celebrated the
        // previous evening must not borrow the next day's Gospel.
        let commemorations = [
            "2026-04-05": "Eftychios", "2026-04-06": "Kalliopios", "2026-04-07": "Herodion",
            "2026-04-08": "Eupsychios", "2026-04-09": "Terence", "2026-04-10": "Antipas",
            "2027-04-25": "Vasilevs", "2027-04-26": "Simeon", "2027-04-27": "Theognis",
            "2027-04-28": "Jason", "2027-04-29": "Apostle James", "2027-04-30": "Prophet Jeremiah"
        ]
        var checkedEvenings = Set<String>()
        func checkOffices(_ days: [String], _ expected: [EnglishServiceBook.ScriptureOffice]) {
            for key in days {
                let offices = events(key).compactMap { event -> EnglishServiceBook.ScriptureOffice? in
                    guard case let .prayer(id, _) = event.destination else { return nil }
                    guard let service = EnglishServiceBook.companion(prayerID: id, eothinon: nil, on: date(key)) else {
                        return nil
                    }
                    if let name = commemorations[key], let synaxarion = service.sections.first(where: { $0.id.hasSuffix("-synaxarion") }) {
                        let heading = synaxarion.blocks[0]
                        precondition(heading.kind == .rubric && heading.textEl.contains(name), key)
                        if key == "2027-04-30" { precondition(heading.textEl.contains("1 May 2027")) }
                        let outside = EnglishServiceBook.companion(prayerID: id, eothinon: nil, on: date("2028-04-05"))!
                        let plain = EnglishServiceBook.companion(prayerID: id, eothinon: nil)!
                        let fallback = outside.sections.first { $0.id == synaxarion.id }!.blocks[0].textEl
                        precondition(fallback == plain.sections.first { $0.id == synaxarion.id }!.blocks[0].textEl)
                        precondition(!fallback.contains(name) && checkedEvenings.insert(key).inserted, key)
                    }
                    return service.office
                }
                precondition(offices == expected, "English readings on \(key): \(offices)")
            }
        }
        checkOffices(["2026-04-05", "2027-04-25"], [.holyMonday])
        checkOffices(["2026-04-06", "2027-04-26"], [.holyTuesday])
        checkOffices(["2026-04-07", "2027-04-27"], [.holyWednesday])
        checkOffices(["2026-04-08", "2027-04-28"], [.unction, .holyThursday])
        checkOffices(["2026-04-09", "2027-04-29"], [.passion])
        checkOffices(["2026-04-10", "2027-04-30"], [.royalHours, .descent, .lamentations])
        precondition(checkedEvenings == Set(commemorations.keys))
        checkOffices(["2026-12-24", "2027-12-24"], [.nativityHours])
        checkOffices(["2026-01-05", "2027-01-05"], [.theophanyHours])
        // Reuse the calendar's actual destination for Today. A prayer link can be
        // a Liturgy, but ordinary evening offices and Good Friday never qualify.
        for key in ["2026-11-25", "2026-08-04", "2026-04-10", "2027-04-30"] {
            precondition(liturgy(key) == nil, "Unexpected Liturgy invitation \(key)")
        }
        guard case .liturgy? = liturgy("2026-11-29")?.destination,
              case .prayer("feast-2027-03-25-liturgy", _)? = liturgy("2027-03-25")?.destination,
              case .prayer("feast-2027-03-17-presanctified", _)? = liturgy("2027-03-17")?.destination else {
            preconditionFailure("Today must preserve Sunday, weekday feast and Presanctified routes")
        }
        precondition(liturgy("2026-12-24")?.id == "vesperal")
        precondition(liturgy("2027-12-25")?.id == "liturgy")
        precondition(events("2026-11-25").isEmpty)
        precondition(events("2026-11-29").count == 1)
        for key in ["2026-01-05", "2026-01-06", "2027-01-05", "2027-01-06"] {
            precondition(events(key).filter { ($0.title + $0.subtitle).contains("Μέγας Αγιασμός") }.count == 1)
            let blessing = EnglishServiceBook.blessingOfWaters(on: date(key))!
            precondition(blessing.readings.count == 5)
            let id = key.hasSuffix("01-05") ? "feast-lights-eve-water" : "feast-lights-water"
            let library = EnglishServiceBook.companion(prayerID: id, eothinon: nil)!
            precondition(blessing.sections.map(\.id) == library.sections.map(\.id) && blessing.note == library.note)
        }
        for key in ["2026-01-04", "2027-01-07", "2027-02-05"] {
            precondition(EnglishServiceBook.blessingOfWaters(on: date(key)) == nil)
        }
        for item in EnglishServiceBook.selections where item.kind == .basil {
            precondition(liturgy(item.id) != nil, "Basil calendar link \(item.id)")
        }
        let wrongDay = LiturgicalDate.entry(on: date("2026-04-09"), schedules: schedules)!
        precondition(english.selection(on: date("2026-01-05"), entry: wrongDay) == nil)
        for key in ["2026-04-06", "2026-04-07", "2026-04-08", "2027-04-26", "2027-04-27", "2027-04-28"] {
            let titles = events(key).map(\.title)
            precondition(titles.prefix(2) == ["Ώρες και Τυπικά", "Λειτουργία των Προηγιασμένων"])
            precondition(liturgy(key)?.id == events(key)[1].id)
            precondition(titles.filter { $0.contains("Απόδειπνο") }.count == 1)
        }
        for day in 1...14 {
            let key = String(format: "2026-08-%02d", day)
            let expected = [2,4,6,9,11,13].contains(day) ? "Μεγάλη Παράκληση" :
                [3,7,10,12].contains(day) ? "Μικρή Παράκληση" : nil
            let titles = events(key).map(\.title).filter { $0.contains("Παράκληση") }
            precondition(titles == (expected.map { ["Εσπερινός και " + $0] } ?? []))
        }
        precondition(events("2026-12-24").map(\.id) == ["goarch-matins-ordinary", "feast-nativity-hours", "vesperal", "feast-nativity-vigil"])
        precondition(events("2027-12-24").map(\.id) == ["feast-nativity-hours", "vesperal", "feast-nativity-vigil"])
        precondition(events("2027-12-25").map(\.id) == ["feast-nativity-matins", "liturgy"])
        let fridayEvents = events("2026-04-10")
        precondition(fridayEvents.map(\.title) == ["Μεγάλες Ώρες", "Αποκαθήλωση", "Επιτάφιος Θρήνος"])
        for event in fridayEvents {
            guard case .prayer(_, let day) = event.destination else { preconditionFailure("Friday is not three Liturgies") }
            precondition(LiturgicalDate.key(day) == "2026-04-10")
        }
        let thursdayEvents = events("2026-04-09")
        precondition(thursdayEvents.count == 3)
        guard case .prayer("goarch-vespers-ordinary", let holyThursday) = thursdayEvents[1].destination else {
            preconditionFailure("Holy Thursday needs the complete Vesperal Liturgy")
        }
        precondition(LiturgicalDate.key(holyThursday) == "2026-04-09")
        // Calendar routing is annual; it does not certify or copy annual texts.
        for (saturdayKey, paschaKey) in [("2026-04-11", "2026-04-12"), ("2027-05-01", "2027-05-02")] {
            let saturday = events(saturdayKey)
            precondition(liturgy(saturdayKey)?.id == "vesperal")
            precondition(liturgy(paschaKey)?.id == "paschal-liturgy")
            precondition(saturday.map(\.id) == ["vesperal", "feast-before-pascha", "resurrection-night"])
            guard case .prayer(let mID, let morning) = saturday[0].destination,
                  case .day(let night) = saturday[2].destination else { preconditionFailure("Missing Paschal bridge") }
            precondition(mID == (saturdayKey.hasPrefix("2026") ? "goarch-vespers-ordinary" : "feast-holy-saturday"))
            precondition(LiturgicalDate.key(morning) == saturdayKey)
            precondition(LiturgicalDate.key(night) == paschaKey)
            let paschalEvents = events(paschaKey)
            precondition(paschalEvents.map(\.id) == ["paschal-matins", "feast-paschal-hours", "paschal-liturgy", "paschal-vespers", "feast-paschal-compline"])
            // Compline on Bright Saturday evening belongs to the next day.
            // Only the Hours recur on the leave-taking.
            for offset in Array(0...7) + [37, 38, 39] {
                let day = LiturgicalDate.calendar.date(byAdding: .day, value: offset, to: date(paschaKey))!
                let offices = events(LiturgicalDate.key(day)).filter {
                    $0.id == "feast-paschal-hours" || $0.id == "feast-paschal-compline"
                }
                var expected: [String] = []
                if offset <= 6 || offset == 38 { expected.append("feast-paschal-hours") }
                if offset <= 5 { expected.append("feast-paschal-compline") }
                precondition(offices.map(\.id) == expected)
                for event in offices {
                    guard case .prayer(let id, _) = event.destination else { preconditionFailure() }
                    precondition(id == event.id && EnglishServiceBook.reading(id, on: day) != nil)
                }
            }
            for event in paschalEvents {
                guard case .prayer(let id, let when) = event.destination else { preconditionFailure() }
                precondition(LiturgicalDate.key(when) == paschaKey)
                if paschaKey.hasPrefix("2027") { precondition(id.hasPrefix("feast-")) }
            }
            precondition(LiturgicalDate.paschalTitle(on: date(paschaKey)) == "Κυριακή του Πάσχα")
        }
        let prayerJSON = try Data(contentsOf: Bundle.main.url(forResource: "prayers", withExtension: "json")!)
        struct PrayerIndex: Decodable {
            struct Category: Decodable {
                struct Item: Decodable { let id: String; let body: [String] }
                let prayers: [Item]
            }
            let categories: [Category]
        }
        let prayers = try JSONDecoder().decode(PrayerIndex.self, from: prayerJSON).categories.flatMap(\.prayers)
        struct OfficeText: Decodable {
            struct Entry: Decodable { let date: String; let eothinon: Int? }
            let strings: [String]
            let entries: [Entry]
        }
        let daily = try Data(contentsOf: Bundle.main.url(forResource: "sunday-offices-2026", withExtension: "json")!)
        try checkOfficeNotation(prayers.flatMap(\.body))
        try checkOfficeNotation(repository.feasts.strings)
        let corpus = try JSONDecoder().decode(OfficeText.self, from: daily)
        try checkOfficeNotation(corpus.strings)
        for day in corpus.entries {
            let gospel = EnglishServiceBook.companion(prayerID: "goarch-matins-ordinary", eothinon: day.eothinon)
            precondition((gospel != nil) == (day.eothinon != nil), day.date)
        }
        let prayerIDs = Set(prayers.filter { !$0.body.isEmpty }.map(\.id))
        let allIDs = prayerIDs.union(repository.feasts.offices.keys.map { "feast-" + $0 })
        precondition(Set(english.prayers.keys).isSubset(of: allIDs))
        precondition(Set(english.additionalPrayers.keys).isDisjoint(with: allIDs))
        // Count actual library routes, including those without a direct English
        // equivalent. Independent prayers must not conceal a missing office.
        let originals = Set(prayers.map(\.id))
        let direct = originals.intersection(english.prayers.keys)
        let linked = originals.subtracting(direct).filter { id in
            guard let office = EnglishServiceBook.ScriptureOffice(prayerID: id) else { return false }
            return EnglishServiceBook.companions[office] != nil
        }
        let remaining = originals.subtracting(direct).subtracting(linked)
        let usableTexts = direct.filter { english.prayers[$0]?.selectionID == nil }
        let usableOffices = linked.filter { EnglishServiceBook.ScriptureOffice(prayerID: $0)?.directTitle != nil }
        let recordable = usableTexts.union(usableOffices)
        let partial = originals.subtracting(recordable).subtracting(remaining)
        print("English prayer library: \(originals.count) originals, \(recordable.count) with their original completion action, \(partial.count) partial, \(remaining.count) missing. \(english.additionalPrayers.count) independent prayers counted separately.")
        precondition(recordable.count >= 40, "An existing English prayer lost its completion action")
        precondition(remaining.count <= 15, remaining.sorted().joined(separator: ", "))
        let selections = english.prayers.values.compactMap(\.selectionID)
        precondition(Set(selections).count == selections.count && Set(selections).isDisjoint(with: allIDs))
        let mapped = allIDs.compactMap { EnglishServiceBook.ScriptureOffice(prayerID: $0) }
        let offices = Set(EnglishServiceBook.ScriptureOffice.allCases)
        precondition(mapped.count == offices.count + 2 && Set(mapped) == offices)
        // In 2027 the calendar uses the shared Holy Week texts directly. The
        // 2026 routes above instead include the corresponding dated editions.
        let week = ["04-25", "04-26", "04-27", "04-28", "04-29", "04-30", "05-01"]
        let sequence = week.enumerated().flatMap { index, day -> [String] in
            let dayEvents = events("2027-" + day)
            let selected = index == 0 ? dayEvents.suffix(1) : dayEvents[...]
            return selected.compactMap {
                if case .prayer(let id, _) = $0.destination { return id }
                return nil
            }
        }
        precondition(sequence == FeastOfficeBook.holyWeekOrder, "Holy Week order diverged from calendar: \(sequence)")
        precondition(Set(sequence).count == 22 && sequence.count == 22)
        for id in sequence where !prayerIDs.contains(id) {
            let key = String(id.dropFirst("feast-".count))
            let office = repository.feasts.offices[key]!
            precondition(office.libraryTitle != nil && !repository.feasts.lines(for: office).isEmpty, key)
        }
        var opened = Set<String>()
        for index in 0..<730 {
            let day = formatter.calendar.date(byAdding: .day, value: index, to: date("2026-01-01"))!
            let key = LiturgicalDate.key(day)
            let links = events(key)
            precondition(Set(links.map(\.id)).count == links.count, "Duplicate event \(key)")
            let invitations = links.filter(\.isLiturgy)
            precondition(invitations.count <= 1 && invitations.first?.id == liturgy(key)?.id, "Liturgy selection \(key)")
            if LiturgicalDate.calendar.component(.weekday, from: day) == 1 {
                precondition(invitations.count == 1, "Missing Sunday Liturgy \(key)")
            }
            if let scheduled = LiturgicalDate.entry(on: day, schedules: schedules) {
                precondition(scheduled.divineLiturgy == !invitations.isEmpty, "Typikon disagreement \(key)")
            }
            if LiturgicalDate.specialTitle(on: day, repository: repository) != nil {
                precondition(!links.isEmpty, "Missing event \(key)")
            }
            for link in links {
                switch link.destination {
                case .prayer(let id, let when):
                    precondition(LiturgicalDate.key(when) == key)
                    if id.hasPrefix("goarch-") { precondition(key.hasPrefix("2026")) }
                    if id.hasPrefix("feast-") {
                        let ref = String(id.dropFirst(6))
                        let office = repository.feasts.offices[ref]!
                        precondition(!repository.feasts.lines(for: office).isEmpty, id)
                        precondition(office.libraryTitle != nil || ref.hasPrefix(key))
                        opened.insert(ref)
                    } else {
                        precondition(prayerIDs.contains(id), id)
                    }
                case .liturgy(let when):
                    precondition(link.isLiturgy, "Unmarked Liturgy \(key)")
                    let service = try ServiceAssembler.assemble(when, repository: repository,
                        configuration: configuration, bible: bible)
                    precondition(service != nil, key)
                case .day(let when): precondition(!events(LiturgicalDate.key(when)).isEmpty)
                }
            }
        }
        let unused = Set(repository.feasts.offices.keys).subtracting(opened)
        precondition(unused == ["lights-eve-water"] && repository.feasts.offices["lights-eve-water"]?.libraryTitle != nil, "Unreachable feast offices \(unused)")
        for zone in ["Europe/Athens", "America/Los_Angeles", "Pacific/Auckland"] {
            var local = Calendar(identifier: .gregorian)
            local.timeZone = TimeZone(identifier: zone)!
            let friday = local.date(from: DateComponents(year: 2027, month: 4, day: 30, hour: 0))!
            precondition(LiturgicalDate.holyWeekOffices(on: friday, calendar: local).count == 3)
            precondition(LiturgicalDate.paschalOffset(on: friday, calendar: local) == -2)
            precondition(LiturgicalDate.key(friday, calendar: local) == "2027-04-30")
        }
        for row in repository.yearlySundays {
            if row.hasAvailableReadings {
                let package = try ServiceAssembler.assemble(date(row.date), repository: repository, configuration: configuration)!
                checkEnglish(english, package)
            }
            let resolved = SundayResolver.resolve(date(row.date), repository: repository, configuration: configuration)
            if row.hasAvailableReadings {
                precondition(resolved != nil, "Missing available date \(row.date)")
                precondition(resolved!.divineLiturgyGospel == row.gospel)
                precondition(SundayResolver.apostle(for: date(row.date), sunday: resolved!, repository: repository, configuration: configuration) == row.apostle)
                precondition(ScripturePassageResolver.text(for: row.gospel, in: bible) != nil)
                precondition(ScripturePassageResolver.text(for: row.apostle, in: bible) != nil)
                let assembled = try ServiceAssembler.assemble(date(row.date), repository: repository, configuration: configuration, bible: bible)
                precondition(assembled != nil, "Assembly failed \(row.date)")
                precondition(assembled!.services.divineLiturgy.gospel == row.gospel)
                checkReadings(assembled!, date: row.date)
                precondition(!assembled!.warnings.isEmpty)
            } else {
                precondition(resolved == nil, "Incomplete annual entry escaped gate \(row.date)")
                let assembled = try ServiceAssembler.assemble(date(row.date), repository: repository, configuration: configuration, bible: bible)
                precondition(assembled == nil)
            }
        }
        // Reading the remaining Sundays must not mark their sources checked.
        precondition(repository.yearlySundays.filter(\.hasCheckedGreekSundayReadings).count == 51)
        for key in ["2026-12-27"] {
            let row = repository.yearlySundays.first { $0.date == key }!
            precondition(row.hasAvailableReadings && !row.hasCheckedGreekSundayReadings)
            let package = try ServiceAssembler.assemble(date(key), repository: repository, configuration: configuration, bible: bible)!
            precondition(package.warnings.contains { $0.contains("Εκκρεμεί εσωτερικός έλεγχος") })
        }
        // The Patriarchate's Kanonion adds Sunday readings, not a daily typikon.
        let sundays2027 = repository.yearlySundays.filter { $0.date.hasPrefix("2027-") }
        precondition(sundays2027.count == 52)
        let basilSundays: Set<String> = ["2027-03-21", "2027-03-28", "2027-04-04", "2027-04-11", "2027-04-18"]
        for row in sundays2027 {
            let when = date(row.date)
            precondition(row.hasAvailableReadings && !row.hasCheckedGreekSundayReadings, row.date)
            let package = try ServiceAssembler.assemble(when, repository: repository, configuration: configuration, bible: bible)!
            let service = package.services.divineLiturgy
            precondition(service.apostle == row.apostle && service.additionalGospels == (row.additionalGospels ?? []), row.date)
            precondition(service.echos?.number == row.echos && service.eothinon == row.eothinon, row.date)
            precondition(service.baseLiturgy == (basilSundays.contains(row.date) ? .basil : .chrysostom), row.date)
            precondition(LiturgicalDate.featuredLiturgy(on: when, schedules: schedules, repository: repository)?.kind == service.baseLiturgy, row.date)
        }
        // Unlisted dates keep existing feast and future-year handling.
        for key in ["2027-01-01", "2028-01-02"] {
            let resolved = SundayResolver.resolve(date(key), repository: repository, configuration: configuration)
            precondition(resolved != nil, "Calendar blocked outside annual data: \(key)")
            precondition(SundayResolver.yearlyEntry(for: date(key), repository: repository, configuration: configuration) == nil)
            let assembled = try ServiceAssembler.assemble(date(key), repository: repository, configuration: configuration, bible: bible)
            precondition(assembled != nil, "Calendar assembly failed: \(key)")
            precondition(assembled!.warnings.contains { $0.contains("Εκκρεμεί εσωτερικός έλεγχος") })
        }
        for year in [2027, 2028] {
            let first = LiturgicalDateForTest.firstSunday(year, calendar: formatter.calendar!, timeZone: configuration.timeZone)
            var day = first
            while formatter.calendar.component(.year, from: day) == year {
                let annual = SundayResolver.yearlyEntry(for: day, repository: repository, configuration: configuration)
                precondition((annual != nil) == (year == 2027), formatter.string(from: day))
                precondition(SundayResolver.resolve(day, repository: repository, configuration: configuration) != nil,
                             "Calendar Sunday blocked: \(formatter.string(from: day))")
                let package = try ServiceAssembler.assemble(day, repository: repository, configuration: configuration, bible: bible)
                precondition(package != nil, "Sunday service blocked: \(formatter.string(from: day))")
                precondition(package!.warnings.contains { $0.contains("Εκκρεμεί εσωτερικός έλεγχος") })
                day = formatter.calendar.date(byAdding: .day, value: 7, to: day)!
            }
        }
        let corrections: [(String, String, String)] = [
            ("2026-08-23", "10:38-42,11:27-28", "2:5-11"),
            ("2026-09-06", "22:2-14", "1:21-2:4"),
            ("2026-10-04", "6:31-36", "9:6-11")
        ]
        for (key, gospel, apostle) in corrections {
            let row = SundayResolver.yearlyEntry(for: date(key), repository: repository, configuration: configuration)!
            precondition(row.gospel.ref == gospel && row.apostle.ref == apostle)
            precondition(SundayResolver.resolve(date(key), repository: repository, configuration: configuration)?.titleEl == row.liturgicalOccasion)
        }
        let october = repository.yearlySundays.first { $0.date == "2026-10-25" }!
        precondition(october.gospel.ref == "8:27-39")
        let november = repository.yearlySundays.first { $0.date == "2026-11-29" }!
        precondition(november.apostle.book == "ephesians" && november.apostle.ref == "5:8-19")
        let schedule = try LiturgicalYearSchedule.load(year: 2026)
        let datedReadings = schedule.entries.filter { $0.apostle != nil && $0.gospel != nil }
        precondition(datedReadings.count == 43)
        for entry in datedReadings {
            let package = try ServiceAssembler.assemble(date(entry.date), repository: repository,
                configuration: configuration, bible: bible)!
            let apostleText = ScripturePassageResolver.text(for: entry.apostle!, in: bible)!
            guard let gospelText = ServiceAssembler.gospelText(
                for: [entry.gospel!] + (entry.additionalGospels ?? []), bible: bible) else { preconditionFailure(entry.date) }
            precondition(package.baseLiturgy == entry.liturgyKind)
            precondition(package.services.divineLiturgy.gospel == entry.gospel)
            checkEnglish(english, package)
            checkReadings(package, date: entry.date)
            precondition(package.services.divineLiturgy.textEl.contains(apostleText), "Missing dated Epistle: \(entry.date)")
            precondition(package.services.divineLiturgy.textEl.contains(gospelText), "Missing dated Gospel: \(entry.date)")
        }
        let bright = datedReadings.first { $0.date == "2026-04-15" }!
        let verses = ScripturePassageResolver.text(for: bright.gospel!, in: bible)!.components(separatedBy: "\n")
        precondition(verses.count == 18 && verses[4].hasPrefix("39  Τί ζητεῖτε") && verses[17].hasPrefix("52  Καὶ λέγει"))
        let ascension = datedReadings.first { $0.date == "2026-05-21" }!
        precondition(ascension.apostle!.ref == "26:1,12-20")
        let thursday = datedReadings.first { $0.date == "2026-04-09" }!
        precondition(thursday.additionalGospels!.map(\.book) == [.John, .Matthew, .Luke, .Matthew])
        // A stale selection must never leak another date's readings or type.
        let stale = try ServiceAssembler.assemble(date("2026-12-25"), repository: repository,
            configuration: configuration, bible: bible, scheduledEntry: thursday)!
        precondition(stale.baseLiturgy == .chrysostom && stale.services.divineLiturgy.gospel.ref == "2:1-12")
        let goodFriday = try ServiceAssembler.assemble(date("2026-04-10"), repository: repository,
            configuration: configuration, bible: bible)
        precondition(goodFriday == nil)
        let basilBase = try repository.baseLiturgy(.basil)
        let originalBasilBlocks = basilBase.sections.flatMap(\.blocks)
        for key in ["2026-04-09", "2026-04-11"] {
            let entry = schedule.entries.first { $0.date == key }!
            let overrides = entry.blockTextOverrides!
            let package = try ServiceAssembler.assemble(date(key), repository: repository,
                configuration: configuration, bible: bible)!
            let blocks = package.services.divineLiturgy.sections.flatMap(\.blocks)
            for (id, text) in overrides {
                precondition(originalBasilBlocks.contains { $0.id == id }, "Unknown dated block: \(id)")
                precondition(blocks.first { $0.id == id }!.textEl == text)
            }
        }
        // A dated hymn must not leak into another service using the same base.
        let januaryBasil = try ServiceAssembler.assemble(date("2026-01-01"), repository: repository,
            configuration: configuration, bible: bible)!
        let cherubicID = "cherubic-great-entrance-block-2-text-2"
        precondition(januaryBasil.services.divineLiturgy.sections.flatMap(\.blocks)
            .first { $0.id == cherubicID }!.textEl == originalBasilBlocks.first { $0.id == cherubicID }!.textEl)
        for (key, expectedGospel) in [("2026-04-06", "24:3-35"),
                                      ("2026-04-07", "24:36-26:2"),
                                      ("2026-04-08", "26:6-16")] {
            let package = try ServiceAssembler.assemble(date(key), repository: repository,
                configuration: configuration, bible: bible)!
            precondition(package.baseLiturgy == .presanctified)
            precondition(package.services.divineLiturgy.gospel.ref == expectedGospel)
            let blocks = package.services.divineLiturgy.sections.flatMap(\.blocks)
            precondition(!blocks.contains { $0.id == "presanctified-dated-apostle" })
            let readingIndex = blocks.firstIndex { $0.id == "presanctified-dated-gospel" }!
            let precedingIndex = blocks.firstIndex { $0.id == "entrance-readings-block-43" }!
            let followingIndex = blocks.firstIndex { $0.id == "entrance-readings-block-44" }!
            precondition(precedingIndex < readingIndex && readingIndex < followingIndex)
            let expectedText = ScripturePassageResolver.text(for: package.services.divineLiturgy.gospel, in: bible)!
            precondition(blocks[readingIndex].textEl.contains(expectedText))
        }
        // Ordinary Presanctified services have no New Testament lections.
        let ordinaryPresanctified = try ServiceAssembler.assemble(date("2026-03-04"), repository: repository,
            configuration: configuration, bible: bible)!
        precondition(!ordinaryPresanctified.services.divineLiturgy.sections.flatMap(\.blocks)
            .contains { $0.id.hasPrefix("presanctified-dated-") })
        for key in ["2026-02-24", "2026-03-09"] {
            let package = try ServiceAssembler.assemble(date(key), repository: repository,
                configuration: configuration, bible: bible)!
            let blocks = package.services.divineLiturgy.sections.flatMap(\.blocks)
            precondition(blocks.firstIndex { $0.id == "presanctified-dated-apostle" }!
                < blocks.firstIndex { $0.id == "presanctified-dated-gospel" }!)
        }
        let pascha = SundayResolver.resolve(date("2026-04-12"), repository: repository, configuration: configuration)!
        precondition(pascha.id == "pascha")
        precondition(SundayResolver.echos(for: date("2026-04-12"), sunday: pascha, repository: repository, configuration: configuration) == nil)
        let john = GospelRef(book: .John, ref: "1:44-52", displayEl: "", textEl: nil, textSource: nil)
        let text = ScripturePassageResolver.text(for: john, in: bible)!
        precondition(text.hasPrefix("44  ") && text.contains("\n52  ") && text.split(separator: "\n").count == 9)
        // The Forefathers' reading includes a second Gospel fragment. Both
        // must appear in order; a missing fragment must not be silently lost.
        let forefathers = repository.yearlySundays.first { $0.date == "2026-12-13" }!
        let references = [forefathers.gospel] + (forefathers.additionalGospels ?? [])
        let completeReading = ServiceAssembler.gospelText(for: references, bible: bible)!
        let expectedReading = references.map { ScripturePassageResolver.text(for: $0, in: bible)! }.joined(separator: "\n\n")
        precondition(completeReading == expectedReading)
        let missingFragment = GospelRef(book: .Matthew, ref: "99:1", displayEl: "", textEl: nil, textSource: nil)
        precondition(ServiceAssembler.gospelText(for: [forefathers.gospel, missingFragment], bible: bible) == nil)
        precondition(ServiceAssembler.gospelText(for: [], bible: bible) == nil)
        let compositePackage = try ServiceAssembler.assemble(date("2026-12-13"), repository: repository, configuration: configuration, bible: bible)!
        precondition(compositePackage.services.divineLiturgy.textEl.contains(expectedReading))
        let july = repository.apostleDateOverrides.first { $0.dateNewCalendar == "07-15" }!
        precondition(july.apostle.ref == "13:11-13,14:1-5")
        precondition(ScripturePassageResolver.text(for: july.apostle, in: bible) != nil)
        for kind in [BaseLiturgyKind.chrysostom, .basil, .presanctified] {
            let base = try repository.baseLiturgy(kind)
            precondition(base.sourceStatus == "transcription_requires_liturgical_review")
            precondition(!base.sections.isEmpty)
            let blocks = base.sections.flatMap(\.blocks)
            try checkOfficeNotation(blocks.filter { $0.kind == .spoken }.map(\.textEl))
            let directions = blocks.filter { $0.kind == .spoken }.flatMap {
                LiturgicalNotation.stageDirections(in: $0.textEl, blockID: $0.id)
            }
            precondition(directions.count == (kind == .presanctified ? 26 : 0))
            let cues = LiturgyVoice.changes(in: base.sections.map(\.blocks))
            precondition(cues["opening-block-3"] == nil)
            precondition(blocks.filter { cues[$0.id] != nil }.allSatisfy {
                $0.kind == .spoken && $0.speaker == "Ἱερεύς"
            })
            if kind == .presanctified {
                precondition(cues["opening-block-11"] == .silent)
                precondition(cues["opening-block-11-ekf"] == .aloud)
                precondition(cues["catechumens-block-13"] == .silent)
                precondition(cues["great-entrance-block-1"] == .aloud)
                precondition(cues["great-entrance-block-8-ekf"] == .aloud)
                precondition(cues["thanksgiving-dismissal-block-1-instruction"] == nil)
                precondition(cues["thanksgiving-dismissal-block-1-ekf"] == .aloud)
            } else {
                precondition(cues["trisagion-readings-block-2"] == .silent)
                precondition(cues["trisagion-readings-block-2-ekf"] == .aloud)
                precondition(cues["litanies-block-4"] == nil)
                precondition(cues["communion-block-27"] == .silent)
                precondition(cues["communion-block-29"] == nil)
                precondition(cues["communion-pantote"] == .aloud)
                if kind == .basil {
                    precondition(cues["anaphora-block-21"] == .silent)
                    precondition(cues["anaphora-block-23"] == nil)
                    precondition(cues["anaphora-block-30"] == .aloud)
                } else {
                    precondition(cues["anaphora-cup"] == .silent)
                    precondition(cues["anaphora-block-11"] == .aloud)
                }
            }
        }
        let thursdayOffice = repository.feasts.offices["holy-thursday"]!
        let lines = repository.feasts.lines(for: thursdayOffice)
        let anaphora = lines.firstIndex { $0.hasPrefix("@s:Ἱερεύς|Ὁ ὤν") }!
        let hymn = lines.firstIndex { $0.hasPrefix("@s:Ἱερεύς|Τὸν ἐπινίκιον") }!
        precondition(thursdayOffice.priestVoices?[anaphora] == .silent)
        precondition(thursdayOffice.priestVoices?[hymn] == .aloud)
        struct Reading: Decodable { let kind: String; let book: String; let ref: String }
        let inputs = try JSONDecoder().decode([Reading].self, from: Data(contentsOf: Bundle.main.url(forResource: "readings_test_input", withExtension: "json")!))
        for input in inputs {
            let result: String?
            if input.kind == "gospel" {
                result = ScripturePassageResolver.text(for: GospelRef(book: GospelBook(rawValue: input.book)!, ref: input.ref, displayEl: "", textEl: nil, textSource: nil), in: bible)
            } else {
                result = ScripturePassageResolver.text(forBookID: input.book, ref: input.ref, in: bible)
            }
            precondition(result?.isEmpty == false, "Unresolved \(input.book) \(input.ref)")
        }
        print("PASS: actual app runtime; 104 annual Sunday assemblies across 2026 and 2027, 46 dated weekday assemblies including Presanctified exceptions, \(inputs.count) passages, feast precedence, all Sundays 2027/2028 readable with pending internal review, three liturgies")
        print("PASS: offline English Psalter, \(english.readings.count) reading addresses and dated Chrysostom services")
        print("PASS: English personal prayers, seasonal openings, 20 St. Basil and 32 Presanctified selections")
    }
}

private enum LiturgicalDateForTest {
    static func firstSunday(_ year: Int, calendar: Calendar, timeZone: TimeZone) -> Date {
        var c = calendar
        c.timeZone = timeZone
        let first = c.date(from: DateComponents(year: year, month: 1, day: 1, hour: 12))!
        return c.component(.weekday, from: first) == 1 ? first : c.nextDate(after: first, matching: DateComponents(hour: 12, weekday: 1), matchingPolicy: .nextTime)!
    }
}
