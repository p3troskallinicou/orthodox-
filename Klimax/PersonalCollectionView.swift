import SwiftUI
import Photos

private enum CollectionItem: Identifiable {
    case photo(CollectionPhoto)
    case book(ScripturePrint)

    var id: String {
        switch self {
        case .photo(let photo): photo.id
        case .book(let book): book.id
        }
    }
}

struct CollectionEntryCard: View {
    @ObservedObject private var collection = PersonalCollectionStore.shared

    var body: some View {
        let latest = collection.photos.max { $0.value < $1.value }?.key
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Η συλλογή μου").font(.system(.title3, design: .serif).weight(.semibold))
                Text("Εικόνες προσευχής, κάρτες και κεφάλαια της Αγίας Γραφής").font(.subheadline)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.bold())
        }
        .padding(18).frame(maxWidth: .infinity, minHeight: 90, alignment: .leading)
        .foregroundStyle(.white)
        .background {
            CollectionPhotoImage(asset: latest ?? "PrayerMorning8")
                .modifier(CollectionArtworkVisibility(locked: latest == nil))
                .overlay(LinearGradient(colors: [.black.opacity(0.74), .black.opacity(0.45)], startPoint: .leading, endPoint: .trailing))
        }
        .clipShape(RoundedRectangle(cornerRadius: 20)).contentShape(Rectangle())
    }
}

private struct CollectionArtworkVisibility: ViewModifier {
    let locked: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if locked {
            content.scaleEffect(1.18).blur(radius: 12, opaque: true).clipped()
        } else {
            content
        }
    }
}

struct CollectionPhotoImage: View {
    let asset: String
    var body: some View {
        GeometryReader { geo in
            PreparedCardArtwork(asset) { image in
                image.resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
            }
        }.background(Paper.hairline)
    }
}

struct BookPrintArtwork: View {
    let book: ScripturePrint
    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width, geo.size.height * 0.80)
            let gold = LogosObjectKind.foil
            ZStack {
                Color(red: 0.28, green: 0.085, blue: 0.12)
                Image("LogosMaterialLeather").resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
                    .blendMode(.softLight).opacity(0.62)
                Rectangle().inset(by: width * 0.065).strokeBorder(gold.opacity(0.62), lineWidth: width * 0.003)
                Rectangle().inset(by: width * 0.084).strokeBorder(gold.opacity(0.35), lineWidth: width * 0.002)
                VStack(spacing: width * 0.058) {
                    Text(book.monogram).tracking(width * 0.017)
                        .font(.system(size: width * 0.056, weight: .medium, design: .serif))
                    LogosOrthodoxCross().stroke(gold, style: StrokeStyle(lineWidth: width * 0.011, lineCap: .round))
                        .frame(width: width * 0.13, height: width * 0.21)
                    Text(book.title.interfaceGreek)
                        .font(.system(size: width * 0.103, weight: .semibold, design: .serif))
                        .lineLimit(3).minimumScaleFactor(0.68)
                    if geo.size.height > geo.size.width * 1.5 {
                        Rectangle().fill(gold.opacity(0.65)).frame(width: width * 0.12, height: 1)
                        Text(book.opening).font(.system(size: width * 0.054, design: .serif)).italic()
                            .lineLimit(4)
                    }
                }.multilineTextAlignment(.center).foregroundStyle(gold)
                    .frame(width: width * 0.73)
            }.frame(width: geo.size.width, height: geo.size.height).clipped()
        }.accessibilityHidden(true)
    }
}

struct PersonalCollectionView: View {
    var tourAlbum: (() -> Void)?
    @ObservedObject private var activity = StreakStore.shared
    @Environment(ScriptureStore.self) private var scripture
    @ObservedObject private var collection = PersonalCollectionStore.shared
    @ObservedObject private var saints = SaintCollectionStore.shared
    @State private var saintIDs = Set<String>()

    var body: some View {
        let books = scripture.testaments.flatMap { $0.books.compactMap(ScripturePrint.init) }
        ScrollView {
            VStack(spacing: 18) {
                NavigationLink {
                    PrayerPhotoAlbum()
                } label: {
                    Self.albumLabel("Εικόνες προσευχής", earned: collection.photos.count, total: CollectionPhoto.all.count) {
                        let asset = collection.photos.max { $0.value < $1.value }?.key ?? "PrayerMorning8"
                        CollectionPhotoImage(asset: asset)
                            .modifier(CollectionArtworkVisibility(locked: collection.photos[asset] == nil))
                    }
                }
                .allowsHitTesting(tourAlbum == nil)
                if let tourAlbum {
                    Button(action: tourAlbum) { saintsLabel }
                        .accessibilityIdentifier("guide.saint.album")
                        .guideFocus(true, radius: 20)
                } else {
                    NavigationLink {
                        SaintCardGallery()
                    } label: {
                        Self.albumLabel("Κάρτες Αγίων", earned: saintIDs.intersection(saints.records.keys).count,
                                        total: saintIDs.count) { CardAlbumArtwork() }
                    }
                    .accessibilityIdentifier("collection.cards")
                }
                NavigationLink {
                    ScripturePrintAlbum()
                } label: {
                    let readings = activity.completedScriptureChapters
                    Self.albumLabel("Κεφάλαια της Αγίας Γραφής",
                               earned: books.reduce(0) { $0 + $1.readCount(in: readings) },
                               total: books.reduce(0) { $0 + $1.chapterNumbers.count }) {
                        if let cover = books.first(where: { collection.bookIDs.contains($0.id) }) ?? books.first(where: { $0.id == "john" }) ?? books.first {
                            BookPrintArtwork(book: cover)
                                .modifier(CollectionArtworkVisibility(locked: !collection.bookIDs.contains(cover.id)))
                        } else {
                            LogosObjectKind.scripture.base
                        }
                    }
                }
                .allowsHitTesting(tourAlbum == nil)
            }.buttonStyle(.plain).padding(KSpace.gutter)
        }.background(YouAtmosphere().ignoresSafeArea())
            .navigationTitle("Η συλλογή μου").toolbar(.visible, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .task {
                guard saintIDs.isEmpty else { return }
                saintIDs = await Task.detached(priority: .userInitiated) {
                    SaintCollectionStore.collectibleIDs
                }.value
            }
            .onChange(of: books, initial: true) { _, catalog in
                guard tourAlbum == nil else { return }
                collection.collectFinishedBooks(catalog, readings: StreakStore.shared.completedScriptureChapters)
            }
    }

    private var saintsLabel: some View {
        Self.albumLabel("Κάρτες Αγίων", earned: saintIDs.intersection(saints.records.keys).count,
                        total: saintIDs.count) { CardAlbumArtwork() }
    }

    static func albumLabel<Art: View>(_ title: String, earned: Int, total: Int,
                                      @ViewBuilder art: () -> Art) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 100)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(LocalizedStringKey(title)).font(.system(.title3, design: .serif).weight(.semibold))
                    Text("\(earned) από \(total) στη συλλογή").font(.subheadline)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.bold())
            }.padding(16)
        }.foregroundStyle(.white)
            .background {
                art().accessibilityHidden(true)
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .center, endPoint: .bottom))
            }
            .clipShape(RoundedRectangle(cornerRadius: 20)).contentShape(Rectangle())
    }
}

private let albumColumns = [GridItem(.adaptive(minimum: 134, maximum: 210), spacing: 14)]

private struct PrayerPhotoAlbum: View {
    @Environment(\.locale) private var locale
    @ObservedObject private var collection = PersonalCollectionStore.shared
    @State private var selected: CollectionItem?
    @State private var collectedOnly = !PersonalCollectionStore.shared.photos.isEmpty

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Ολοκλήρωσε την Πρωινή προσευχή ή το Μικρό Απόδειπνο για να κρατήσεις την εικόνα της ημέρας. Αν κλείσεις την κάρτα, μπορείς να σημειώσεις την ίδια προσευχή στις Προσευχές μέχρι τα μεσάνυχτα.")
                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                if !collection.photos.isEmpty { CollectionFilter(collectedOnly: $collectedOnly) }
                ForEach(PrayerInvitationKind.allCases.filter { kind in
                    !collectedOnly || CollectionPhoto.all.contains { $0.kind == kind && collection.photos[$0.id] != nil }
                }, id: \.self) { kind in
                    Text(LocalizedStringKey(kind.title)).font(.title3.bold())
                    LazyVGrid(columns: albumColumns, alignment: .leading, spacing: 17) {
                        ForEach(CollectionPhoto.all.filter { $0.kind == kind && (!collectedOnly || collection.photos[$0.id] != nil) }) { photo in
                            Button { selected = .photo(photo) } label: {
                                CollectionTile(title: locale.orthodox(photo.title), owned: collection.photos[photo.id] != nil) {
                                    CollectionPhotoImage(asset: photo.id)
                                }
                            }
                        }
                    }
                }
            }.padding(KSpace.gutter)
        }.buttonStyle(.plain).background(YouAtmosphere().ignoresSafeArea())
            .navigationTitle("Εικόνες προσευχής").navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selected) { CollectionDetail(item: $0) }
    }
}

private struct ScripturePrintAlbum: View {
    @Environment(\.locale) private var locale
    @Environment(ScriptureStore.self) private var scripture
    @ObservedObject private var activity = StreakStore.shared
    @ObservedObject private var collection = PersonalCollectionStore.shared
    @State private var selected: CollectionItem?
    @State private var collectedOnly = false

    var body: some View {
        let readings = activity.completedScriptureChapters
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                Text("Διάβασε όλα τα κεφάλαια ενός βιβλίου για να κρατήσεις το εξώφυλλό του.")
                    .font(.subheadline).foregroundStyle(Paper.inkSoft)
                if !collection.bookIDs.isEmpty { CollectionFilter(collectedOnly: $collectedOnly) }
                ForEach(scripture.testaments.reversed().filter { testament in
                    !collectedOnly || testament.books.contains { collection.bookIDs.contains($0.id) }
                }) { testament in
                    Text(locale.catalogueTitle(testament.titleGreek, english: testament.titleEnglish)).font(.title3.bold())
                    LazyVGrid(columns: albumColumns, alignment: .leading, spacing: 16) {
                        ForEach(testament.books.compactMap(ScripturePrint.init).filter { !collectedOnly || collection.bookIDs.contains($0.id) }) { book in
                            let count = book.readCount(in: readings)
                            Button { selected = .book(book) } label: {
                                CollectionTile(title: locale.catalogueTitle(book.title, english: scripture.book(id: book.id)?.titleEnglish), owned: collection.bookIDs.contains(book.id),
                                               progress: "\(count)/\(book.chapterNumbers.count) \(locale.orthodox(book.chapterNumbers.count == 1 ? "κεφάλαιο" : "κεφάλαια"))") {
                                    BookPrintArtwork(book: book)
                                }
                            }
                        }
                    }
                }
            }.padding(KSpace.gutter)
        }.buttonStyle(.plain).background(YouAtmosphere().ignoresSafeArea())
            .navigationTitle("Κεφάλαια της Αγίας Γραφής").navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selected) { CollectionDetail(item: $0) }
    }
}

private struct CollectionFilter: View {
    @Binding var collectedOnly: Bool

    var body: some View {
        Picker("Προβολή", selection: $collectedOnly) {
            Text("Όλα").tag(false)
            Text("Στη συλλογή μου").tag(true)
        }.pickerStyle(.segmented)
    }
}

private struct CollectionTile<Art: View>: View {
    let title: String
    let owned: Bool
    var progress: String? = nil
    @ViewBuilder var art: () -> Art

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Color.clear.aspectRatio(1, contentMode: .fit)
                .overlay { art().modifier(CollectionArtworkVisibility(locked: !owned)).accessibilityHidden(true) }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(alignment: .topTrailing) {
                    if !owned {
                        Image(systemName: "lock.fill").font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(7).background(.black.opacity(0.55), in: Circle()).padding(8)
                            .accessibilityHidden(true)
                    }
                }
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
            if let progress { Text(progress).font(.caption).foregroundStyle(Paper.inkSoft) }
        }.frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
            .contentShape(Rectangle()).accessibilityElement(children: .combine)
            .accessibilityValue(LocalizedStringKey(owned ? "Στη συλλογή σου" : "Κλειδωμένο"))
    }
}

private struct CollectionDetail: View {
    @Environment(ScriptureStore.self) private var scripture
    @Environment(\.locale) private var locale
    let item: CollectionItem
    @ObservedObject private var collection = PersonalCollectionStore.shared
    @ObservedObject private var activity = StreakStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var readingRoute: ChapterRoute?
    @State private var saving = false
    @State private var saved = false
    @State private var error: String?

    private var owned: Bool {
        switch item {
        case .photo(let photo): collection.photos[photo.id] != nil
        case .book(let book): collection.bookIDs.contains(book.id)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    switch item {
                    case .photo(let photo):
                        Color.clear.aspectRatio(1, contentMode: .fit)
                            .overlay {
                                CollectionPhotoImage(asset: photo.id)
                                    .modifier(CollectionArtworkVisibility(locked: !owned))
                            }
                    case .book(let book):
                        Color.clear.aspectRatio(9.0 / 17, contentMode: .fit)
                            .overlay {
                                BookPrintArtwork(book: book).modifier(CollectionArtworkVisibility(locked: !owned))
                            }.clipShape(RoundedRectangle(cornerRadius: 18)).frame(maxWidth: 255)
                            .padding(.top, 18)
                    }
                    detailControls
                }
            }.background(YouAtmosphere().ignoresSafeArea())
                .tint(Gild.accentForeground)
                .navigationDestination(item: $readingRoute) {
                    ChapterReadingView(route: $0).environment(\.chapterDock, nil)
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Κλείσιμο", systemImage: "xmark", action: { dismiss() }).labelStyle(.iconOnly)
                    }
                }
        }.presentationDragIndicator(.visible)
    }

    private var displayTitle: String {
        switch item {
        case .photo(let photo): locale.orthodox(photo.title)
        case .book(let book): locale.catalogueTitle(book.title, english: scripture.book(id: book.id)?.titleEnglish)
        }
    }

    private var detailControls: some View {
        VStack(alignment: .center, spacing: 16) {
            Text(displayTitle).font(.system(.title2, design: .serif).weight(.semibold))
                .multilineTextAlignment(.center)
            if owned {
                if case .photo(let photo) = item, let date = collection.photos[photo.id] {
                    Text(date, format: .dateTime.day().month(.wide).year())
                        .font(.subheadline).foregroundStyle(Paper.inkSoft)
                }
                Button {
                    Task { await saveToPhotos() }
                } label: {
                    Label(LocalizedStringKey(saved ? "Αποθηκεύτηκε στις Φωτογραφίες" : "Αποθήκευση στις Φωτογραφίες"),
                          systemImage: saved ? "checkmark" : "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent).disabled(saving || saved)
            } else {
                Label("Κλειδωμένο", systemImage: "lock.fill").font(.subheadline.weight(.semibold))
                switch item {
                case .photo(let photo):
                    Text("Όταν εμφανιστεί στην κάρτα «\(locale.orthodox(photo.kind.title))», ολοκλήρωσε την προσευχή από την κάρτα ή από τις Προσευχές την ίδια μέρα για να κρατήσεις την εικόνα.")
                case .book(let book):
                    let readings = activity.completedScriptureChapters
                    let count = book.readCount(in: readings)
                    if book.chapterNumbers.count == 1 {
                        Text("Διάβασε το μοναδικό κεφάλαιο για να κρατήσεις το εξώφυλλο.")
                    } else {
                        Text("\(count) από \(book.chapterNumbers.count) κεφάλαια. Διάβασε όλο το βιβλίο για να κρατήσεις το εξώφυλλο.")
                    }
                    if let next = book.nextChapter(in: readings) {
                        Button {
                            readingRoute = ChapterRoute(bookID: book.id, chapterNumber: next)
                        } label: {
                            Label(LocalizedStringKey(count == 0 ? "Άνοιγμα βιβλίου" : "Συνέχεια ανάγνωσης"), systemImage: "book")
                                .frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered)
                    }
                }
            }
            if case .book(let book) = item {
                let completed = activity.completedScriptureChapters[book.id] ?? []
                Text("Κεφάλαια").font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 8)], spacing: 8) {
                    ForEach(book.chapterNumbers.sorted(), id: \.self) { number in
                        let read = completed.contains(number)
                        Button {
                            readingRoute = ChapterRoute(bookID: book.id, chapterNumber: number)
                        } label: {
                            Text(String(number)).frame(maxWidth: .infinity, minHeight: 46)
                                .foregroundStyle(read ? Paper.bg : Paper.ink)
                                .background(read ? Paper.ink : Paper.lockedFill, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(alignment: .topTrailing) {
                                    if read {
                                        Image(systemName: "checkmark").font(.system(size: 9, weight: .bold))
                                            .foregroundStyle(Paper.bg).padding(4)
                                    }
                                }
                        }.accessibilityLabel("Κεφάλαιο \(number)")
                            .accessibilityValue(LocalizedStringKey(read ? "Διαβάστηκε" : "Δεν διαβάστηκε"))
                    }
                }
            }
            if let error { Text(LocalizedStringKey(error)).font(.footnote).foregroundStyle(.secondary) }
        }.font(.body).multilineTextAlignment(.center).padding(22)
    }

    @MainActor private func saveToPhotos() async {
        guard owned, !saving else { return }
        saving = true
        defer { saving = false }
        error = nil
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            error = "Για αποθήκευση εικόνων, δώσε πρόσβαση στις Φωτογραφίες από τις Ρυθμίσεις."
            return
        }
        let image: UIImage?
        switch item {
        case .photo(let photo):
            image = await CardArtworkLoader.shared.image(named: photo.id)
        case .book(let book):
            let renderer = ImageRenderer(content: BookPrintArtwork(book: book).frame(width: 430, height: 932))
            renderer.scale = 3
            image = renderer.uiImage
        }
        guard let image else { error = "Η εικόνα δεν είναι διαθέσιμη."; return }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
            saved = true
        } catch {
            self.error = "Η αποθήκευση απέτυχε. Δοκίμασε ξανά."
        }
    }
}
