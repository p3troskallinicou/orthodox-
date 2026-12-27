//
//  LiturgicalServiceView.swift
//  Klimax
//

import SwiftUI

struct ServiceSpeakerLabel: View {
    @Environment(\.locale) private var locale
    let speaker: String
    let voice: LiturgyVoice?
    let typography: LiturgicalTypography

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(locale.orthodox(speaker).uppercased())
                .font(.system(size: typography.size(10), weight: .semibold, design: .serif))
                .tracking(1.2)
                .foregroundStyle(Paper.gold)
            if let voice {
                Text("·  " + locale.orthodox(voice.caption))
                    .font(.system(size: typography.size(14), weight: .medium, design: .serif)).italic()
                    .foregroundStyle(Paper.ink)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Apply notation and the current search hit independently. Searching a count or a
/// reference must never make it look like part of the words being recited.
struct LiturgicalTypography {
    let bodySize: CGFloat

    /// Keep cues and verse numbers distinct, including at the smallest setting.
    func size(_ atDefault: CGFloat) -> CGFloat {
        max(min(12, atDefault), atDefault * bodySize / 21)
    }

    func text(_ source: String, match: Range<Int>? = nil, blockID: String? = nil,
              annotate: Bool = true, invitationInk: Color? = nil) -> Text {
        let marks = annotate ? LiturgicalNotation.marks(in: source, blockID: blockID) : []
        guard !marks.isEmpty || match != nil else { return Text(verbatim: source) }

        var styled = AttributedString(source)
        for mark in marks {
            guard let range = Range(mark.range, in: styled) else { continue }
            switch mark.style {
            case .cue:
                styled[range].font = .system(size: size(14), weight: .medium, design: .serif).italic()
                styled[range].foregroundColor = invitationInk?.opacity(0.76) ?? Paper.inkSoft
            case .reference:
                styled[range].font = .system(size: size(14), weight: .medium, design: .serif)
                styled[range].foregroundColor = invitationInk?.opacity(0.76) ?? Paper.gold
            case .number:
                styled[range].font = .system(size: size(12), weight: .semibold, design: .serif)
                styled[range].foregroundColor = invitationInk?.opacity(0.76) ?? Paper.gold
            }
        }
        if let match, !match.isEmpty, match.lowerBound >= 0, match.upperBound <= source.count {
            let start = styled.characters.index(styled.startIndex, offsetBy: match.lowerBound)
            let end = styled.characters.index(start, offsetBy: match.count)
            styled[start..<end].foregroundColor = Paper.gold
            styled[start..<end].inlinePresentationIntent = .stronglyEmphasized
            styled[start..<end].underlineStyle = .single
        }
        return Text(styled)
    }
}

/// The timeless library is separate from the date-specific calendar.
struct LiturgicalServicesLibraryView: View {
    @Environment(\.locale) private var locale
    var topPadding: CGFloat = 8

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Θείες Λειτουργίες")
                    .font(.system(size: 28, weight: .semibold, design: .serif))
                    .foregroundStyle(Paper.ink)
                Text("Διάλεξε ημερομηνία για τα κείμενα της ημέρας ή άνοιξε μία από τις τρεις Λειτουργίες.")
                    .font(.subheadline).foregroundStyle(Paper.inkMute)
                NavigationLink {
                    DivineLiturgyView(date: Date())
                } label: {
                    libraryRow("Η Λειτουργία της ημέρας", subtitle: "Σήμερα ή οποιαδήποτε ημερομηνία", icon: "calendar")
                }
                Divider().padding(.vertical, 6)
                ForEach([BaseLiturgyKind.chrysostom, .basil, .presanctified], id: \.self) { kind in
                    let day = locale.isOrthodoxEnglish ? EnglishServiceBook.libraryDate(for: kind, from: Date()) : nil
                    NavigationLink {
                        DivineLiturgyView(date: day ?? Date(), baseKind: day == nil ? kind : nil)
                    } label: {
                        libraryRow(kind.libraryTitle, subtitle: day?.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale))
                                   ?? (locale.isOrthodoxEnglish ? "Greek text" : "Σταθερό κείμενο"), icon: "book.closed")
                    }
                }
                if locale.isOrthodoxEnglish {
                    ForEach(EnglishServiceBook.Selection.Kind.allCases, id: \.self) { kind in
                        if let selection = EnglishServiceBook.selection(from: Date(), kind: kind) {
                            NavigationLink { DivineLiturgyView(selection: selection) } label: {
                                libraryRow(kind.libraryTitle,
                                           subtitle: selection.date.formatted(.dateTime.day().month(.wide).year().locale(locale)),
                                           icon: "book.pages")
                            }
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20).padding(.top, topPadding).padding(.bottom, 100)
        }
        .background { AppAtmosphere().ignoresSafeArea() }
        .navigationTitle("Θείες Λειτουργίες")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func libraryRow(_ title: String, subtitle: String, icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).foregroundStyle(Paper.gold).frame(width: 30)
            VStack(alignment: .leading, spacing: 5) {
                Text(LocalizedStringKey(title)).font(.system(size: 19, weight: .medium, design: .serif)).foregroundStyle(Paper.ink)
                Text(LocalizedStringKey(subtitle)).font(.caption).foregroundStyle(Paper.inkMute)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Paper.inkMute)
        }
        .padding(18)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Paper.hairline, lineWidth: 1))
    }
}

extension BaseLiturgyKind {
    var libraryTitle: String {
        switch self {
        case .chrysostom: "Ιωάννου του Χρυσοστόμου"
        case .basil: "Μεγάλου Βασιλείου"
        case .presanctified: "Προηγιασμένων Τιμίων Δώρων"
        }
    }
}

// The illustration after the fraction rubric, Sveshnikov, printed page 48.
// The priest faces east. The accompanying rubrics explain each portion.
private struct DiskosDiagram: View {
    var body: some View {
        ZStack {
            Circle().stroke(Paper.gold.opacity(0.55), lineWidth: 1)
            VStack(spacing: 5) {
                portion("IC")
                Text("Chalice")
                HStack(spacing: 8) {
                    portion("NI")
                    Text("Faithful").frame(width: 62)
                    portion("KA")
                }
                Text("Clergy")
                portion("XC")
            }
            .font(.system(size: 13, design: .serif))
            .foregroundStyle(Paper.inkMute)
        }
        .frame(width: 206, height: 206)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The four portions on the diskos. IC at the top for the chalice, XC at the bottom for the clergy, NI on the left and KA on the right for the faithful.")
    }

    private func portion(_ label: String) -> some View {
        Text(verbatim: label).font(.system(size: 17, weight: .semibold, design: .serif))
            .foregroundStyle(Paper.gold)
            .frame(width: 34, height: 34)
            .overlay(Rectangle().stroke(Paper.gold.opacity(0.55), lineWidth: 1))
    }
}

struct DivineLiturgyView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @AppStorage("scriptureFontSize") private var fontSize: Double = 21
    @ScaledMetric(relativeTo: .headline) private var sectionHeadingSize: CGFloat = 17
    private var typography: LiturgicalTypography { LiturgicalTypography(bodySize: fontSize) }

    // Ἡ ἐπιλεγμένη προβλεπόμενη τέλεση τοῦ ἐτήσιου Τυπικοῦ.
    @State private var selectedDate: Date
    @State private var showDatePicker = false

    @State private var package: SundayServicePackage?
    @State private var schedules: [LiturgicalYearSchedule] = []
    @State private var baseLiturgies: [BaseLiturgy] = []
    @State private var loadError: String?
    @State private var isSearchExpanded = false
    @State private var query = ""
    @State private var searchResults: [ServiceSearchResult] = []
    @State private var currentMatchIndex: Int?
    @State private var selectedResult: ServiceSearchResult?
    @FocusState private var searchFieldFocused: Bool

    private let baseKind: BaseLiturgyKind?
    private let companion: EnglishServiceBook.Companion?
    private var prayerCompletion: AnyView?
    @State private var englishSections: [AssembledServiceSection]?
    @State private var selection: EnglishServiceBook.Selection?

    private var searchableSections: [AssembledServiceSection]? {
        companion?.sections ?? selection?.sections ?? englishSections ?? package?.services.divineLiturgy.sections
    }

    init(date: Date, baseKind: BaseLiturgyKind? = nil) {
        _selectedDate = State(initialValue: date)
        self.baseKind = baseKind
        companion = nil
    }

    init(selection: EnglishServiceBook.Selection) {
        _selectedDate = State(initialValue: selection.date)
        _selection = State(initialValue: selection)
        baseKind = nil
        companion = nil
    }

    init(companion: EnglishServiceBook.Companion, completion: AnyView? = nil) {
        _selectedDate = State(initialValue: Date())
        self.companion = companion
        prayerCompletion = completion
        baseKind = nil
    }

    private var selectedScheduleEntry: LiturgicalYearEntry? {
        LiturgicalDate.entry(on: selectedDate, schedules: schedules)
    }

    var body: some View {
        ZStack {
            Paper.bg.ignoresSafeArea()
            if let companion, locale.isOrthodoxEnglish {
                serviceContent(companion.sections)
            } else if let selection, locale.isOrthodoxEnglish {
                serviceContent(selection.sections, selection: selection)
                    .id(selection.id)
            } else if let baseKind, let base = baseLiturgies.first(where: { $0.id == baseKind }) {
                baseLiturgyContent(base)
            } else if let package {
                serviceContent(englishSections ?? package.services.divineLiturgy.sections, package: package)
            } else if let loadError {
                pendingDateContent(loadError)
            } else {
                ProgressView().tint(Paper.gold)
            }
        }
        .navigationTitle(companion == nil ? Text("Θεία Λειτουργία")
                         : Text(verbatim: companion?.office.directTitle ?? "Readings"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if companion != nil || selection != nil || baseKind != nil || package != nil {
                ReaderToolbar(fontSize: $fontSize,
                              searchLabel: companion == nil ? "Αναζήτηση στη Θεία Λειτουργία" : "Αναζήτηση στο κείμενο",
                              search: searchableSections != nil && !isSearchExpanded ? expandSearch : nil)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if isSearchExpanded, let service = searchableSections {
                inlineSearchBar(service)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.84), value: isSearchExpanded)
        .sheet(isPresented: $showDatePicker) {
            ScrollingCalendarSheet(title: "Επιλογή ημερομηνίας", date: selectedDate, calendar: LiturgicalDate.calendar) { selectedDate = $0 }
        }
        .task(id: selectedDate) {
            if selection == nil && companion == nil { await load() }
            else if !locale.isOrthodoxEnglish { dismiss() }
        }
        .onChange(of: locale.isOrthodoxEnglish) { _, english in
            collapseSearch()
            if !english, selection != nil || companion != nil { dismiss(); return }
            englishSections = english ? package.flatMap { EnglishServiceBook.bundled?.sections(for: $0) } : nil
        }
        .onChange(of: selectedDate) { _, _ in
            collapseSearch()
        }
    }

    // MARK: - Ἐπιλογέας ἡμερομηνίας

    private var dateNavigationBar: some View {
        HStack(spacing: 10) {
            stepButton(systemName: "chevron.left") { step(by: -1) }
                .accessibilityLabel("Προηγούμενη ημέρα")
            Button { openDatePicker() } label: {
                HStack(spacing: 7) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Paper.gold)
                    Text(selectedDate.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale)))
                        .font(.system(size: 14, weight: .medium, design: .serif))
                        .foregroundStyle(Paper.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .padding(.horizontal, 14)
                .background(Paper.card, in: Capsule())
                .overlay(Capsule().stroke(Paper.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Επιλογή ημερομηνίας")
            stepButton(systemName: "chevron.right") { step(by: 1) }
                .accessibilityLabel("Επόμενη ημέρα")
        }
    }

    private func stepButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Paper.gold)
                .frame(width: 40, height: 40)
                .background(Paper.card, in: Circle())
                .overlay(Circle().stroke(Paper.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func openDatePicker() {
        showDatePicker = true
    }

    private func step(by offset: Int) {
        guard let next = LiturgicalDate.calendar.date(byAdding: .day, value: offset, to: selectedDate) else { return }
        selectedDate = next
    }

    private func pendingDateContent(_ message: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                dateNavigationBar
                Text(locale.orthodox(selectedScheduleEntry?.title ?? "Θεία Λειτουργία"))
                    .font(.system(size: 25, weight: .semibold, design: .serif)).foregroundStyle(Paper.ink)
                Text(locale.orthodox(message))
                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                if locale.isOrthodoxEnglish {
                    EnglishLiturgyLinks(date: selectedDate, typography: typography)
                }
                if !baseLiturgies.isEmpty {
                    Divider()
                    Text("Κείμενα Θείας Λειτουργίας")
                        .font(.system(size: 23, design: .serif)).foregroundStyle(Paper.ink)
                    Text("Τα σταθερά κείμενα είναι διαθέσιμα ανεξάρτητα από την ημέρα. Τα αναγνώσματα και τα τροπάρια διαφέρουν ανά ημερομηνία και εορτή.")
                        .font(.subheadline).foregroundStyle(Paper.inkSoft)
                    ForEach(baseLiturgies, id: \.id) { base in
                        let day = locale.isOrthodoxEnglish ? EnglishServiceBook.libraryDate(for: base.id, from: selectedDate) : nil
                        NavigationLink {
                            DivineLiturgyView(date: day ?? selectedDate, baseKind: day == nil ? base.id : nil)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "book.closed")
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(locale.orthodox(base.titleEl))
                                    if locale.isOrthodoxEnglish {
                                        Text(day?.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale)) ?? "Greek text")
                                            .font(.caption).foregroundStyle(Paper.inkMute)
                                    }
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "chevron.right")
                            }
                            .font(.system(size: 17, design: .serif)).foregroundStyle(Paper.ink)
                            .padding(16)
                            .background(Paper.card, in: RoundedRectangle(cornerRadius: 18))
                        }.buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 110)
        }
    }

    private func baseLiturgyContent(_ base: BaseLiturgy) -> some View {
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    Text(locale.orthodox(base.titleEl)).font(.system(size: 27, design: .serif)).foregroundStyle(Paper.ink)
                    greekBaseSections(base)
                    ActivityReadButton(kind: .services, itemID: "liturgy:\(base.id)")
                }
                .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 110)
            }
            .modifier(ReaderSearchScroll(proxy: proxy, matchID: selectedResult?.id,
                                         rowID: selectedResult?.blockId))
        }
        .background(Paper.bg.ignoresSafeArea())
        .navigationTitle("Κείμενο Λειτουργίας").navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func greekBaseSections(_ base: BaseLiturgy) -> some View {
        let cues = LiturgyVoice.changes(in: base.sections.map(\.blocks))
        Text(locale.isOrthodoxEnglish ? "Greek text" : "Σταθερό κείμενο της Λειτουργίας. Τα αναγνώσματα και τα τροπάρια διαφέρουν ανά ημέρα.")
            .font(.subheadline).foregroundStyle(Paper.inkMute)
        ForEach(base.sections) { section in
            Text(locale.orthodox(section.titleEl))
                .font(.system(size: typography.size(sectionHeadingSize), weight: .semibold))
                .foregroundStyle(Paper.gold)
            ForEach(section.blocks) { block in
                liturgyBlock(AssembledServiceBlock(
                    id: block.id, speaker: block.speaker, kind: block.kind,
                    textEl: baseReadingText(block.textEl, placeholders: base.placeholders),
                    voice: block.voice, rubricKind: block.rubricKind
                ), voice: cues[block.id], result: nil)
            }
            if section.blocks.isEmpty {
                typography.text(baseReadingText(section.textEl, placeholders: base.placeholders))
                    .font(.system(size: fontSize, design: .serif)).foregroundStyle(Paper.ink)
            }
        }
    }

    private func baseReadingText(_ text: String, placeholders: LiturgyPlaceholders) -> String {
        let replacements = [
            (placeholders.gospel, locale.orthodox("[Ευαγγέλιο της ημέρας]")),
            (placeholders.apostle, locale.orthodox("[Απόστολος της ημέρας]")),
            (placeholders.troparia, locale.orthodox("[Τροπάρια της ημέρας]")),
            (placeholders.kontakia, locale.orthodox("[Κοντάκια της ημέρας]")),
            (placeholders.prokeimenon, locale.orthodox("[Προκείμενο της ημέρας]")),
            (placeholders.koinonikon, locale.orthodox("[Κοινωνικό της ημέρας]")),
            (placeholders.hierarch, "(δεῖνος)"),
            (placeholders.commemorations, "(δεῖνος)"),
            (placeholders.deceased, locale.orthodox("(ονόματα κεκοιμημένων)"))
        ]
        return replacements.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    private func gospelReference(_ gospel: GospelRef) -> String {
        guard locale.isOrthodoxEnglish, !gospel.ref.isEmpty else { return locale.orthodox(gospel.displayEl) }
        // A combined reading can name a second Gospel only in the display reference.
        return gospel.displayEl.components(separatedBy: " ").map { word in
            word.hasSuffix(".") ? locale.orthodox(word) : word
        }.joined(separator: " ")
    }

    private func selectionHeading(_ current: EnglishServiceBook.Selection) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Menu {
                ForEach(EnglishServiceBook.selections.filter { $0.kind == current.kind }) { item in
                    Button {
                        collapseSearch()
                        selection = item
                    } label: {
                        let label = item.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year().locale(locale))
                        if item.id == current.id { Label(label, systemImage: "checkmark") }
                        else { Text(verbatim: label) }
                        if let occasion = item.occasion { Text(verbatim: occasion) }
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "calendar")
                    Text(current.date.formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale)))
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }
                .font(.subheadline.weight(.medium)).foregroundStyle(Paper.ink)
                .padding(.horizontal, 15).padding(.vertical, 11)
                .background(Paper.card, in: Capsule())
                .overlay(Capsule().stroke(Paper.hairline, lineWidth: 1))
            }
            Text(verbatim: current.kind.title)
                .font(.system(size: 27, design: .serif)).foregroundStyle(Paper.ink)
            if let occasion = current.occasion {
                Text(verbatim: occasion).font(.headline).foregroundStyle(Paper.ink)
            }
            Text(verbatim: current.kind == .basil
                 ? "The prayers and readings follow the selected day. Some changing hymns are indicated by their opening words or by instructions."
                 : "Prayers, psalms and appointed readings. The changing hymns at “Lord, I Have Cried” are not included.")
                .font(.subheadline).foregroundStyle(Paper.inkMute)
            Text(verbatim: current.references)
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Paper.gold)
            if current.kind == .basil && LiturgicalDate.paschalOffset(on: current.date) == -3 {
                Text(verbatim: "The Gospel follows the Church of Greece Diptychs through Matthew 27:5.")
                    .font(.caption).foregroundStyle(Paper.inkMute)
            }
        }
    }

    private func readingsHeading(_ companion: EnglishServiceBook.Companion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: companion.office.title)
                .font(.system(size: 27, design: .serif)).foregroundStyle(Paper.ink)
            if let note = companion.note {
                Text(verbatim: note).font(.subheadline).foregroundStyle(Paper.inkMute)
            } else {
                Text(verbatim: companion.scriptureSource)
                    .font(.caption).foregroundStyle(Paper.inkMute)
            }
            if companion.office == .funeral {
                Text(verbatim: "The Greek Archdiocese’s service book brackets the last verse of the Epistle (1 Thessalonians 4:18).")
                    .font(.caption).foregroundStyle(Paper.inkMute)
            }
        }
    }

    // Keep the readings within reach even when the opening psalms alone
    // occupy several screens of the menu. Every section remains addressable.
    private struct SectionGroup: Identifiable {
        let id: String
        let title: String?
        var sections: [AssembledServiceSection]
    }

    private func menuGroups(_ sections: [AssembledServiceSection]) -> [SectionGroup] {
        let starts: [String: String]
        if companion?.office == .royalHours {
            starts = ["en-royalHours-1-opening": "First Hour", "en-royalHours-3-opening": "Third Hour",
                      "en-royalHours-6-opening": "Sixth Hour", "en-royalHours-9-opening": "Ninth Hour",
                      "en-royalHours-typika-beatitudes": "Typika"]
        } else if companion?.office == .unction {
            var groups = ["en-unction-opening": "Opening prayers", "en-unction-ode-i": "Canon",
                          "en-unction-exaposteilarion": "Praises", "en-unction-great-litany": "Blessing of the oil",
                          "anointing": "Anointing", "forgiveness": "Forgiveness and dismissal"]
            for number in 1...7 {
                groups["en-unction-prokeimenon-\(number)"] = "\(number) · Readings and prayer"
            }
            starts = groups
        } else if companion?.office == .passion {
            var groups = ["en-passion-beginning": "Opening prayers", "en-passion-six": "Six Psalms and litany",
                          "en-passion-canon": "Canon", "en-passion-thanksgiving": "Thanksgiving and dismissal"]
            for number in 1...12 { groups["en-passion-\(number - 1)"] = "Gospel \(number)" }
            starts = groups
        } else if companion?.office == .funeral {
            starts = ["en-funeral-opening": "At the house", "en-psalm-90": "In church · Psalms",
                      "en-funeral-evlogetaria": "Evlogetaria", "en-funeral-ode-i": "Canon",
                      "en-funeral-hymns": "Hymns and Beatitudes", "en-funeral-prokeimenon": "Readings",
                      "en-funeral-repose": "Prayers and farewell", "en-funeral-parting": "Parting and burial"]
        } else if selection?.kind == .basil {
            starts = ["opening": "Opening prayers", "vesperal-opening": "Vespers",
                      "vesperal-entrance": "Entrance and prophecies", "trisagion": "Trisagion",
                      "before-epistle": "Epistle and Gospel", "supplication": "Litanies and Great Entrance",
                      "creed": "Creed and Anaphora", "prayer": "The Lord’s Prayer and Communion",
                      "thanksgiving": "Thanksgiving and dismissal"]
        } else if selection?.kind == .presanctified {
            starts = ["opening": "Opening prayers", "en-psalm-119": "First Antiphon · Psalms 119–123",
                      "en-psalm-124": "Second Antiphon · Psalms 124–128",
                      "en-psalm-129": "Third Antiphon · Psalms 129–133", "vespers": "Entrance and hymns",
                      "lessons": "Readings and incense", "supplication": "Litanies and prayers",
                      "great-entrance": "Great Entrance and Communion", "thanksgiving": "Thanksgiving and dismissal"]
        } else {
            return [SectionGroup(id: "all", title: nil, sections: sections)]
        }
        var groups: [SectionGroup] = []
        for section in sections {
            if groups.isEmpty || starts[section.id] != nil {
                groups.append(SectionGroup(id: section.id, title: starts[section.id], sections: []))
            }
            groups[groups.count - 1].sections.append(section)
        }
        return groups
    }

    private func readingsMenu(_ sections: [AssembledServiceSection], references: [String: String] = [:],
                              proxy: ScrollViewProxy) -> some View {
        let readingsOnly = sections.allSatisfy { references[$0.id] != nil }
        func links(_ group: SectionGroup) -> some View {
            ForEach(group.sections) { section in
                Button {
                    collapseSearch()
                    proxy.scrollTo(section.id, anchor: .top)
                } label: {
                    Text(verbatim: section.titleEl)
                    // The system menu truncates long composite references.
                    // Each passage retains its full heading in the reader.
                    if let reference = references[section.id] {
                        Text(verbatim: section.blocks.count > 2 ? "\(section.blocks.count) passages" : reference)
                    }
                }
            }
        }
        return Menu {
            ForEach(menuGroups(sections)) { group in
                if let title = group.title {
                    Menu { links(group) } label: { Text(verbatim: title) }
                } else {
                    links(group)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(verbatim: readingsOnly ? "Readings" : "Sections").font(.headline)
                Image(systemName: "chevron.down.circle.fill").font(.caption)
            }.foregroundStyle(Paper.ink)
        }.accessibilityLabel(Text(verbatim: readingsOnly ? "Jump to reading" : "Jump to section"))
    }

    // A single Gospel can span five chapters. Estimating the offscreen heights
    // from it overshoots later headings in a series of much shorter passages.
    @ViewBuilder private func serviceStack<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if companion != nil || selection != nil {
            VStack(alignment: .leading, spacing: 0, content: content)
        } else {
            LazyVStack(alignment: .leading, spacing: 0, content: content)
        }
    }

    private func serviceContent(_ sections: [AssembledServiceSection], package: SundayServicePackage? = nil,
                                selection: EnglishServiceBook.Selection? = nil) -> some View {
        let cues = LiturgyVoice.changes(in: sections.map(\.blocks))
        return ScrollViewReader { proxy in
            ScrollView {
                serviceStack {
                    VStack(alignment: .leading, spacing: 22) {
                        if let companion {
                            readingsHeading(companion)
                        } else if let selection {
                            selectionHeading(selection)
                        } else if let package {
                            dateNavigationBar
                            if locale.isOrthodoxEnglish {
                                EnglishLiturgyLinks(date: selectedDate, typography: typography)
                            }

                            VStack(alignment: .leading, spacing: 7) {
                                Text(locale.isOrthodoxEnglish ? package.sunday.titleEn ?? locale.orthodox(package.sunday.titleEl) : locale.orthodox(package.sunday.titleEl))
                                    .font(.system(size: 27, design: .serif)).foregroundStyle(Paper.ink)
                                Text(locale.orthodox(package.services.divineLiturgy.titleEl))
                                    .font(.system(size: 14, design: .serif)).foregroundStyle(Paper.inkMute)
                                if englishSections != nil {
                                    Text(verbatim: "Gospel · " + EnglishServiceBook.gospels(for: package.services.divineLiturgy).map(\.label).joined(separator: " · "))
                                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Paper.gold)
                                    Text("Russian Orthodox Church Outside of Russia · US parish edition")
                                        .font(.caption).foregroundStyle(Paper.inkMute)
                                } else {
                                    Text("Ευαγγέλιον: \(gospelReference(package.services.divineLiturgy.gospel))")
                                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Paper.gold)
                                    if locale.isOrthodoxEnglish {
                                        Text(verbatim: "Greek text").font(.caption).foregroundStyle(Paper.inkMute)
                                    }
                                }
                            }
                        }
                        Rectangle().fill(Paper.gold.opacity(0.45)).frame(width: 52, height: 1.5)
                    }.padding(.bottom, 22)
                    ForEach(sections) { section in
                        Text(locale.orthodox(section.titleEl).uppercased())
                            .font(.system(size: typography.size(12), weight: .semibold, design: .serif))
                            .tracking(1.5).foregroundStyle(Paper.gold)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 12).padding(.bottom, 16)
                            .id(section.id)
                        ForEach(section.blocks) { block in
                            let activeResult = selectedResult?.blockId == block.id ? selectedResult : nil
                            liturgyBlock(
                                block,
                                voice: cues[block.id],
                                result: activeResult
                            )
                            .overlay(alignment: .topLeading) {
                                if let activeResult {
                                    searchMatchAnchor(activeResult, textLength: block.textEl.count)
                                }
                            }
                            .padding(.bottom, block.id == section.blocks.last?.id
                                     ? (section.id == sections.last?.id ? 0 : 22)
                                     : 14)
                            .id(block.id)
                        }
                    }
                    if let companion, let source = companion.prayerSource {
                        Text(verbatim: source + "\n" + companion.scriptureSource)
                            .font(.caption).foregroundStyle(Paper.inkMute).padding(.top, 16)
                        prayerCompletion
                    } else if let selection {
                        Text(verbatim: selection.source)
                            .font(.caption).foregroundStyle(Paper.inkMute).padding(.top, 16)
                    } else if let package {
                        if englishSections != nil, let edition = EnglishServiceBook.liturgy(package.baseLiturgy) {
                            Text(verbatim: edition.source).font(.caption).foregroundStyle(Paper.inkMute).padding(.top, 16)
                        }
                        ActivityReadButton(kind: .services, itemID: "liturgy:\(package.sunday.id)")
                            .padding(.top, 20)
                    }
                }
                .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 48)
            }
            .modifier(ReaderSearchScroll(proxy: proxy, matchID: selectedResult?.id,
                                         rowID: selectedResult?.blockId))
            .toolbar {
                if let companion, companion.sections.count > 1 {
                    ToolbarItem(placement: .principal) {
                        readingsMenu(companion.sections, references: companion.references, proxy: proxy)
                    }
                } else if let selection {
                    ToolbarItem(placement: .principal) {
                        readingsMenu(selection.sections, proxy: proxy)
                    }
                }
            }
        }
    }

    private func inlineSearchBar(
        _ service: [AssembledServiceSection]
    ) -> some View {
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
                .task(id: query) { await updateSearch(in: service) }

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
                .accessibilityLabel("Προηγούμενο αποτέλεσμα")

                Button { moveMatch(by: 1) } label: {
                    Image(systemName: "chevron.down")
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .disabled(searchResults.isEmpty)
                .accessibilityLabel("Επόμενο αποτέλεσμα")
            }

            Button { collapseSearch() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 26, height: 26)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Κλείσιμο αναζήτησης")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Paper.inkSoft)
        .padding(.horizontal, 13)
        .frame(height: 44)
        // This is a container with its own controls; the glass surface itself
        // must not consume taps intended for the arrow buttons or text field.
        .glassCircleFallback(shape: Capsule(), interactive: false)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private func searchMatchAnchor(_ result: ServiceSearchResult, textLength: Int) -> some View {
        GeometryReader { geometry in
            let fraction = textLength > 0
                ? min(1, max(0, Double(result.startOffset) / Double(textLength)))
                : 0
            VStack(spacing: 0) {
                Color.clear.frame(height: max(0, geometry.size.height * fraction - 1))
                Color.clear.frame(width: 1, height: 1).id(result.id)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .preference(key: ReaderMatchReadyKey.self,
                        value: geometry.size.height > 0 ? Set([result.id]) : [])
        }
        .allowsHitTesting(false)
    }

    private var matchCounter: String {
        guard !searchResults.isEmpty, let currentMatchIndex else { return "0 / 0" }
        return "\(currentMatchIndex + 1) / \(searchResults.count)"
    }

    private func expandSearch() {
        withAnimation { isSearchExpanded = true }
        DispatchQueue.main.async { searchFieldFocused = true }
    }

    private func collapseSearch() {
        searchFieldFocused = false
        query = ""
        searchResults = []
        currentMatchIndex = nil
        selectedResult = nil
        withAnimation { isSearchExpanded = false }
    }

    private func updateSearch(in service: [AssembledServiceSection]) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        searchResults = []
        currentMatchIndex = nil
        selectedResult = nil
        guard !trimmed.isEmpty else { return }
        do { try await Task.sleep(for: .milliseconds(140)) } catch { return }
        let worker = Task.detached(priority: .userInitiated) { ServiceSearch.search(service, query: trimmed) }
        let results = await withTaskCancellationHandler {
            await worker.value
        } onCancel: { worker.cancel() }
        guard !Task.isCancelled else { return }
        searchResults = results
        currentMatchIndex = results.isEmpty ? nil : 0
        selectedResult = results.first
    }

    private func moveMatch(by step: Int) {
        guard !searchResults.isEmpty else { return }
        let current = currentMatchIndex ?? 0
        let next = (current + step + searchResults.count) % searchResults.count
        currentMatchIndex = next
        selectedResult = searchResults[next]
    }

    @ViewBuilder
    private func liturgyBlock(_ block: AssembledServiceBlock, voice: LiturgyVoice?, result: ServiceSearchResult?) -> some View {
        let match = result.map { $0.startOffset..<$0.endOffset }
        if block.kind == .rubric {
            typography.text(block.textEl, match: match, annotate: false)
                .font(.system(size: typography.size(14), design: .serif)).italic()
                .foregroundStyle(Paper.inkMute)
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.vertical, 5)
                .textSelection(.enabled)
            if block.id == "chrysostom-en-elevation-16" {
                DiskosDiagram().frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if let speaker = block.speaker {
                    ServiceSpeakerLabel(speaker: speaker, voice: voice, typography: typography)
                }
                if LiturgicalNotation.isReading(id: block.id, text: block.textEl) {
                    readingBlock(block.textEl, match: match)
                } else {
                    typography.text(block.textEl, match: match, blockID: block.id)
                        .font(.system(size: fontSize, design: .serif))
                        .foregroundStyle(Paper.ink).lineSpacing(8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 5)
            .textSelection(.enabled)
        }
    }

    private func readingBlock(_ text: String, match: Range<Int>?) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            ForEach(LiturgicalNotation.readingLines(text)) { line in
                let words = typography.text(line.text, match: line.localMatch(match), annotate: false)
                switch line.kind {
                case .reference:
                    words.font(.system(size: typography.size(15), weight: .semibold, design: .serif))
                        .foregroundStyle(Paper.gold)
                case .chapter:
                    words.font(.system(size: typography.size(14), weight: .medium, design: .serif))
                        .foregroundStyle(Paper.inkSoft)
                        .padding(.top, 5)
                case .verse:
                    HStack(alignment: .firstTextBaseline, spacing: 11) {
                        typography.text(line.number ?? "", match: line.localMatch(match, inNumber: true), annotate: false)
                            .font(.system(size: typography.size(12), weight: .semibold, design: .serif))
                            .foregroundStyle(Paper.gold)
                            .fixedSize()
                            .frame(minWidth: typography.size(24), alignment: .trailing)
                        words.font(.system(size: fontSize, design: .serif))
                            .foregroundStyle(Paper.ink).lineSpacing(8)
                    }
                case .text:
                    words.font(.system(size: fontSize, design: .serif))
                        .foregroundStyle(Paper.ink).lineSpacing(8)
                }
            }
        }
    }

    private func load() async {
        loadError = nil
        package = nil
        englishSections = nil
        let date = selectedDate
        let kind = baseKind
        do {
            let result = try await Task.detached(priority: .userInitiated) {
                let repository = try LiturgicalRepository.load()
                let bases = try [BaseLiturgyKind.chrysostom, .basil, .presanctified].map { try repository.baseLiturgy($0) }
                let schedules = kind == nil ? try LiturgicalYearSchedule.loadAvailable() : []
                let entry = LiturgicalDate.entry(on: date, schedules: schedules)
                let package = kind == nil ? try ServiceAssembler.assemble(
                    date, repository: repository, bible: LiturgicalRepository.bundledBible(), scheduledEntry: entry
                ) : nil
                return (bases, schedules, package, entry?.divineLiturgy)
            }.value
            // A quick date change must never publish the previous day's text.
            guard !Task.isCancelled else { return }
            baseLiturgies = result.0
            schedules = result.1
            if locale.isOrthodoxEnglish, let dated = result.2 {
                englishSections = EnglishServiceBook.bundled?.sections(for: dated)
            }
            package = result.2
            if kind == nil && package == nil {
                loadError = result.3 == false
                    ? "Για αυτή την ημέρα δεν προβλέπεται Θεία Λειτουργία. Θα βρεις τις ακολουθίες της στο ημερολόγιο ακολουθιών."
                    : "Διάλεξε το κείμενο της Θείας Λειτουργίας που θέλεις να διαβάσεις."
            }
        } catch {
            guard !Task.isCancelled else { return }
            loadError = "Το κείμενο δεν φορτώθηκε. Δοκίμασε ξανά ανοίγοντας τη σελίδα."
        }
    }
}
