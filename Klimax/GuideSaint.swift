import SwiftUI

/// The two real entry points converge on one sample card and quiz. This route
/// never opens the live collection or credits a reading, answer or card.
struct GuideSaint: View {
    var fromCollection = false
    let didComplete: () -> Void

    private enum Step: Hashable { case first, apostles, gallery, biography, locked, question, preview }
    @State private var trail: [Step] = []
    @State private var catalog: GuideSaintSamples?
    @State private var rankID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var step: Step { trail.last ?? .first }

    var body: some View {
        Group {
            if let catalog {
                if let peter = catalog.cards.first(where: { $0.id == "petros" && $0.saint.hasBio }) {
                    content(peter, catalog: catalog)
                } else {
                    VStack {
                        ContentUnavailableView("Ο βίος δεν είναι διαθέσιμος", systemImage: "book.closed")
                        nextButton
                    }
                    .padding(20)
                }
            } else {
                ProgressView("Φόρτωση Αγίων…")
            }
        }
        .foregroundStyle(Paper.ink)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: step)
        .guideBack(enabled: step != .first) { back() }
        .task {
            guard catalog == nil else { return }
            let samples = await GuideSaintSamples.load()
            guard !Task.isCancelled else { return }
            catalog = samples
        }
    }

    private func back() {
        if !trail.isEmpty { trail.removeLast() }
    }

    @ViewBuilder private func content(_ peter: SaintCollectionItem, catalog: GuideSaintSamples) -> some View {
        switch step {
        case .first, .apostles, .gallery, .biography:
            NavigationStack {
                Group {
                    switch step {
                    case .first where fromCollection:
                        PersonalCollectionView(tourAlbum: { trail.append(.gallery) })
                            .guideCue("Πάτησε «Κάρτες Αγίων» για να βρεις τα κουίζ και τις κάρτες σου.")
                    case .first:
                        SaintsCatalogView(topInset: 14, tour: .init(ranks: catalog.ranks, open: { trail.append(.apostles) }))
                            .guideCue("Στους «Βίους Αγίων» πάτησε «Απόστολοι».")
                    case .apostles:
                        SaintsCatalogView(rank: peter.rank, tour: .init(ranks: catalog.ranks, open: { trail.append(.biography) }))
                            .guideCue("Πάτησε «Απόστολος Πέτρος» για να διαβάσεις τον βίο του.")
                    case .gallery:
                        ScrollView {
                            SaintCollectionView(ranks: catalog.ranks, catalog: catalog.cards, rankID: $rankID,
                                                showsCatalogHeader: false, tourOpen: { trail.append(.locked) })
                                .padding(.top, 14)
                        }
                        .navigationTitle("Κάρτες Αγίων")
                        .navigationBarTitleDisplayMode(.inline)
                        .guideCue("Πάτησε την κάρτα του Αποστόλου Πέτρου.")
                    case .biography:
                        ScrollViewReader { reader in
                            SaintDetailView(saint: peter.saint, tourOpenCard: {
                                if trail.dropLast().last == .locked { back() }
                                else { trail.append(.locked) }
                            })
                            .onAppear { reader.scrollTo("guide.saint.card", anchor: .center) }
                        }
                        .guideCue("Διάβασε την αρχή του βίου και πάτησε «Κάρτα συλλογής» για να βρεις το κουίζ.")
                    default: EmptyView()
                    }
                }
            }
            .id(step)
        case .locked:
            SaintPracticeDeck(item: peter, isCollected: false) {
                Button { trail.append(.question) } label: {
                    Label("Γνώρισε τον Άγιο", systemImage: "questionmark.bubble")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(Paper.bg).background(Paper.ink, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("guide.saint.start")
                .guideFocus(true, radius: 24)
                .guideCue("Πάτησε «Γνώρισε τον Άγιο» για μία δοκιμαστική ερώτηση. Για να κρατήσεις την κάρτα, ολοκλήρωσε το πλήρες κουίζ.")
                if trail.dropLast().last == .gallery {
                    Button { trail.append(.biography) } label: {
                        Label("Διάβασε τον βίο", systemImage: "book")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Paper.ink).frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("guide.saint.life")
                }
            }
        case .question, .preview:
            ZStack {
                // Keep the solved question available when the reader goes back.
                SaintCardQuizView(item: peter, practice: .init(topic: "first-name", isActive: step == .question) {
                    trail.append(.preview)
                })
                .opacity(step == .question ? 1 : 0)
                .allowsHitTesting(step == .question)
                .accessibilityHidden(step != .question)
                if step == .preview {
                    SaintPracticeDeck(item: peter) {
                        nextButton
                    }
                }
            }
        }
    }

    private var nextButton: some View {
        GuideContinue(message: "Αυτή είναι η προεπισκόπηση της κάρτας. Η δοκιμή δεν την προσθέτει στη συλλογή σου.", action: didComplete)
            .accessibilityIdentifier("guide.saint.continue")
    }
}

struct SaintsTour {
    let ranks: [SaintRank]
    let open: () -> Void
}

/// Read the same local edition for the practice quiz and shelf, even before a first sync.
struct GuideSaintSamples {
    let ranks: [SaintRank]
    let cards: [SaintCollectionItem]

    static func load() async -> Self {
        await Task.detached(priority: .userInitiated) { () -> Self in
            guard let url = Bundle.main.url(forResource: "saints", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let catalog = try? JSONDecoder().decode(SaintsData.self, from: data) else { return Self(ranks: [], cards: []) }
            return Self(ranks: catalog.ranks, cards: catalog.ranks.saintCollectionItems)
        }.value
    }
}
