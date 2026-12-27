//
//  ProfileView.swift
//  Klimax
//

import PhotosUI
import SwiftUI
import AVFoundation

struct ProfileView: View {
    var tour: ProfileTour?
    @Environment(\.locale) private var locale
    @AppStorage("profile.displayName") private var displayName: String?
    @AppStorage("profile.joinedAt") private var joinedAt = 0.0
    @AppStorage("profile.favoriteSaying") private var favoriteSaying: String?
    @AppStorage("profile.photoData") private var photoData = Data()
    @AppStorage("profile.backgroundFigure.v1") private var figureID = ProfileFigure.christ.rawValue
    @ObservedObject private var notes = NotebookStore.shared
    @ObservedObject private var goals = StreakStore.shared
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showingEditor = false
    @State private var showingAppearance = false
    @State private var showingGuide = false
    @State private var headerIsRaised = false
    @Namespace private var navigationZoom

    private var figure: ProfileFigure { ProfileFigure(rawValue: figureID) ?? .christ }
    private var joinedDate: Date { joinedAt > 0 ? Date(timeIntervalSince1970: joinedAt) : Date() }

    // Defaults follow the interface language. Saving a photo alone must never
    // replace them with a fixed translation or alter the user's own words.
    private func profileField(_ saved: Binding<String?>, fallback: String) -> Binding<String> {
        let placeholder = locale.orthodox(fallback)
        return Binding(get: { saved.wrappedValue ?? placeholder }, set: { value in
            if saved.wrappedValue != nil || value != placeholder { saved.wrappedValue = value }
        })
    }

    private var nameField: Binding<String> { profileField($displayName, fallback: "Προσκυνητής") }
    private var sayingField: Binding<String> { profileField($favoriteSaying, fallback: "Μικρά βήματα. Σταθερή καρδιά.") }

    var body: some View {
        ZStack(alignment: .top) {
            YouAtmosphere().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    identity.allowsHitTesting(tour == nil)
                    if typeSize.isAccessibilitySize {
                        VStack(spacing: 12) { destinations }
                    } else {
                        HStack(alignment: .top, spacing: 12) { destinations }
                    }
                    YouSectionHeading(title: "Ο δικός σου χώρος", subtitle: "Όσα θέλεις να κρατάς κοντά σου.")
                    VirtualIconostasisCard(tour: tour)
                        .id(GuideTopic.iconostasis)
                    profileLink(id: "collection") {
                        PersonalCollectionView().cardZoom(from: "collection", in: navigationZoom)
                    } label: {
                        CollectionEntryCard()
                    }.buttonStyle(.plain).cardZoomSource("collection", in: navigationZoom)
                    #if PROFILE_KELLI
                    ProgressionSummaryCard()
                    #endif
                    VStack(spacing: KSpace.sm) {
                        VStack(spacing: 0) {
                            profileLink(id: "notifications", topic: .reminders) {
                                NotificationSettingsView()
                            } label: {
                                profileSetting("Ειδοποιήσεις", symbol: "bell")
                            }
                            .id(GuideTopic.reminders)
                            Divider()
                            #if !GREEK_ONLY
                            AppLanguageMenu(inSettings: true).allowsHitTesting(tour == nil)
                            Divider()
                            #endif
                            profileInfoLink(.support)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 4).modifier(YouCardSurface())
                        profileInfoLink(.privacy)
                            .padding(.horizontal, 16).padding(.vertical, 4).modifier(YouCardSurface())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Paper.ink)
                }
                .padding(.horizontal, KSpace.gutter)
                .padding(.top, 72)
                .padding(.bottom, 112)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 120 } action: { _, raised in
                withAnimation(.easeInOut(duration: 0.2)) { headerIsRaised = raised }
            }
            profileHeader.allowsHitTesting(tour == nil)
        }
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showingGuide) {
            ApplicationGuide { showingGuide = false }
                .onOpenURL { url in
                    if url.opensSaintsQuiz || (url.scheme == "klimax" && url.host == "widget") {
                        showingGuide = false
                    }
                }
        }
        .onAppear { if tour == nil && joinedAt <= 0 { joinedAt = Date().timeIntervalSince1970 } }
        .task(priority: .utility) {
            // Prepare the selected portrait first, then the appearance gallery.
            for item in [figure] + ProfileFigure.allCases.filter({ $0 != figure }) {
                guard !Task.isCancelled else { return }
                _ = await ProfileImageLoader.shared.portrait(item.asset)
            }
        }
        .sheet(isPresented: $showingEditor) {
            ProfileEditorSheet(displayName: nameField, favoriteSaying: sayingField, photoData: $photoData)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showingAppearance) {
            ProfileAppearanceSheet(selection: $figureID)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder private func profileLink<Destination: View, Label: View>(
        id: String, topic: GuideTopic? = nil,
        @ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label
    ) -> some View {
        if let tour {
            let active = topic != nil && tour.target == topic && !tour.previewing
            Button {
                if let topic { tour.select(topic) } else { tour.openCollection() }
            } label: { label() }
            .allowsHitTesting(!tour.previewing && (tour.target == nil || active))
            .accessibilityHidden(tour.previewing || (tour.target != nil && !active))
            .accessibilityIdentifier(topic.map { "guide.open.\($0.id)" } ?? "guide.profile.collection")
            .guideFocus(active)
        } else {
            NavigationLink { destination() } label: { label() }
                .accessibilityIdentifier("profile.\(id)")
        }
    }

    private func profileInfoLink(_ page: OrthodoxInfoPage) -> some View {
        NavigationLink {
            OrthodoxInfoView(page: page)
        } label: {
            profileSetting(page.title, symbol: page.symbol)
        }.allowsHitTesting(tour == nil)
    }

    private func profileSetting(_ title: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Gild.accentForeground)
                .frame(width: 24)
            Text(LocalizedStringKey(title)).font(.subheadline.weight(.medium))
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Paper.inkMute)
        }
        .frame(minHeight: 50).contentShape(Rectangle())
    }

    private var identity: some View {
        let name = nameField.wrappedValue
        let favoriteSaying = sayingField.wrappedValue
        let visibleName = name.isEmpty ? locale.orthodox("Προσκυνητής") : name
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                Button { showingEditor = true } label: {
                    ProfileAvatar(photoData: photoData, name: visibleName, size: 64)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "pencil").font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Paper.ink).frame(width: 24, height: 24)
                                .background(Paper.card, in: Circle())
                        }
                }.buttonStyle(.plain).accessibilityLabel("Επεξεργασία προφίλ")
                Spacer()
            }
            Spacer(minLength: 126)
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: visibleName)
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(Paper.ink).fixedSize(horizontal: false, vertical: true)
                if !favoriteSaying.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(favoriteSaying).font(.system(.body, design: .serif)).lineSpacing(4)
                        .foregroundStyle(Paper.inkSoft).padding(.top, 8)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(alignment: .center, spacing: 8) {
                Text("Μαζί από \(joinedDate.formatted(.dateTime.month(.abbreviated).year().locale(locale)))")
                    .font(.caption).foregroundStyle(Paper.inkMute)
                Spacer(minLength: 4)
                Button { showingAppearance = true } label: {
                    Label("Εμφάνιση", systemImage: "paintpalette")
                        .font(.caption.weight(.semibold)).foregroundStyle(Gild.accentForeground)
                        .padding(.horizontal, 12).padding(.vertical, 11)
                        .glassCircleFallback(shape: Capsule())
                }.buttonStyle(.plain)
            }.padding(.top, 4)
        }
        .padding(.top, 12)
        .background(alignment: .topTrailing) {
            // Leave room for the full cross halo beneath the profile controls.
            ProfilePortrait(figure: figure)
                .frame(width: 275, height: figure == .christ ? 345 : 370)
                .mask(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: .white, location: 0.58), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .offset(x: 32, y: figure == .christ ? -10 : -34)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder private var destinations: some View {
        profileLink(id: "notes", topic: .notes) {
            NotebookView().cardZoom(from: "notes", in: navigationZoom)
        } label: {
            ProfileDestinationTile(title: "Σημειώσεις", value: "\(notes.notes.count)",
                                   detail: notes.notes.count == 1 ? "σελίδα σκέψεων" : "σελίδες σκέψεων", icon: "book.pages", tint: Gild.accentForeground)
        }.buttonStyle(.plain).cardZoomSource("notes", in: navigationZoom)
            .id(GuideTopic.notes)
        NavigationLink {
            StreakDashboardView(store: goals).cardZoom(from: "goals", in: navigationZoom)
        } label: {
            let today = Date()
            let daily = goals.dailyGoalTally(on: today)
            let tally = daily.scheduled > 0 ? daily : goals.weeklyGoalTally(on: today)
            ProfileDestinationTile(title: "Στόχοι", value: "\(tally.completed)/\(tally.scheduled)",
                                   detail: daily.scheduled == 0 && tally.scheduled > 0 ? "αυτή την εβδομάδα" : "ολοκληρώθηκαν σήμερα",
                                   icon: "checkmark.seal", tint: Color.adaptive(Color(red: 0.22, green: 0.39, blue: 0.32), Color(red: 0.57, green: 0.75, blue: 0.63)))
        }.buttonStyle(.plain).cardZoomSource("goals", in: navigationZoom)
            .allowsHitTesting(tour == nil)
    }

    private var profileHeader: some View {
        HStack {
            Text("Προφίλ").rootTabTitle()
                .padding(.leading, 12)
            Spacer()
            Button { showingGuide = true } label: {
                Image(systemName: "questionmark").font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Paper.ink).frame(width: 44, height: 44).logosSectionGlass()
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Οδηγός εφαρμογής")
                .accessibilityIdentifier("profile.guide")
            Button { showingAppearance = true } label: {
                Image(systemName: "slider.horizontal.3").font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Paper.ink).frame(width: 44, height: 44).logosSectionGlass()
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Εμφάνιση προφίλ")
        }
        .padding(.horizontal, KSpace.gutter).frame(height: 68)
        .background { if headerIsRaised { Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .top) } }
    }
}

// Profile appearance has its own preference; it never changes Today's artwork.
enum ProfileFigure: String, CaseIterable, Identifiable {
    case christ, theotokos, paisios, porphyrios, iakovos
    var id: String { rawValue }
    var title: String {
        switch self {
        case .christ: "Χριστός"
        case .theotokos: "Παναγία"
        case .paisios: "Άγιος Παΐσιος"
        case .porphyrios: "Άγιος Πορφύριος"
        case .iakovos: "Άγιος Ιάκωβος Τσαλίκης"
        }
    }
    var asset: String {
        switch self {
        case .christ: "ProfileChrist"
        case .theotokos: "ProfileTheotokos"
        case .paisios: "ProfilePaisios"
        case .porphyrios: "ProfilePorphyrios"
        case .iakovos: "ProfileIakovos"
        }
    }
}

// NSCache is thread-safe; the actor serializes decoding and avoids duplicate
// work when the profile and the appearance sheet request the same image.
private final class ProfileImageCache: @unchecked Sendable {
    static let shared = ProfileImageCache()
    let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 40 * 1024 * 1024
        return cache
    }()
}

private actor ProfileImageLoader {
    static let shared = ProfileImageLoader()
    private var avatarData: Data?
    private var avatarImage: UIImage?

    func portrait(_ asset: String) -> UIImage? {
        let cache = ProfileImageCache.shared.images
        if let image = cache.object(forKey: asset as NSString) { return image }
        guard !Task.isCancelled, let source = UIImage(named: asset) else { return nil }
        let image = source.preparingForDisplay() ?? source
        let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
        cache.setObject(image, forKey: asset as NSString, cost: cost)
        return image
    }

    func avatar(_ data: Data) -> UIImage? {
        if data == avatarData { return avatarImage }
        let image = UIImage(data: data)?.preparingThumbnail(of: CGSize(width: 320, height: 320))
        avatarData = data
        avatarImage = image
        return image
    }
}

private struct ProfilePortrait: View {
    let figure: ProfileFigure
    @Environment(\.colorScheme) private var scheme
    @State private var prepared: UIImage?

    init(figure: ProfileFigure) {
        self.figure = figure
        _prepared = State(initialValue: ProfileImageCache.shared.images.object(forKey: figure.asset as NSString))
    }

    var body: some View {
        GeometryReader { proxy in
            Group {
                if let prepared {
                    Image(uiImage: prepared).resizable().scaledToFit()
                } else { Color.clear }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .opacity(scheme == .dark ? 0.72 : 0.83)
            .blendMode(scheme == .dark ? .normal : .multiply)
        }.clipped().accessibilityHidden(true)
            .task(id: figure) {
                let image = await ProfileImageLoader.shared.portrait(figure.asset)
                guard !Task.isCancelled else { return }
                prepared = image
            }
    }
}

struct YouAtmosphere: View {
    var body: some View {
        LinearGradient(colors: [Color.adaptive(Color(red: 0.97, green: 0.965, blue: 0.95), Color(red: 0.095, green: 0.09, blue: 0.085)),
                                Color.adaptive(.white, Color(red: 0.055, green: 0.052, blue: 0.05))],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct YouSectionHeading: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(LocalizedStringKey(title)).font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(Paper.ink)
            if let subtitle { Text(LocalizedStringKey(subtitle)).font(.subheadline).foregroundStyle(Paper.inkMute) }
        }.accessibilityAddTraits(.isHeader)
    }
}

struct ProfileDestinationTile: View {
    let title: String
    let value: String
    let detail: String
    let icon: String
    let tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: icon).font(.system(size: 22, weight: .regular)).foregroundStyle(tint)
                Spacer()
                Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Paper.inkMute)
            }
            Text(LocalizedStringKey(title)).font(.system(.headline, design: .serif)).foregroundStyle(Paper.ink)
            VStack(alignment: .leading, spacing: 3) {
                Text(value).font(.system(size: 27, weight: .medium, design: .rounded)).foregroundStyle(Paper.ink)
                Text(LocalizedStringKey(detail)).font(.caption).foregroundStyle(Paper.inkMute).fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 34, alignment: .top)
            }
        }.padding(18).frame(minWidth: 125, maxWidth: .infinity, alignment: .leading)
            .modifier(YouCardSurface())
    }
}

private struct ProfileAppearanceSheet: View {
    @Binding var selection: String
    @State private var figure: ProfileFigure
    @Environment(\.dismiss) private var dismiss

    init(selection: Binding<String>) {
        _selection = selection
        _figure = State(initialValue: ProfileFigure(rawValue: selection.wrappedValue) ?? .christ)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140, maximum: 240), spacing: 12)], spacing: 12) {
                    ForEach(ProfileFigure.allCases) { item in
                        choice(item)
                    }
                }.padding(20)
            }
            .background(YouAtmosphere().ignoresSafeArea())
            .navigationTitle("Εμφάνιση προφίλ").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Άκυρο") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Εφαρμογή") {
                        selection = figure.rawValue
                        dismiss()
                    }.fontWeight(.semibold)
                }
            }
        }.tint(Gild.accentForeground)
    }

    private func choice(_ item: ProfileFigure) -> some View {
        let selected = item == figure
        return Button { figure = item } label: {
            VStack(alignment: .leading, spacing: 7) {
                Color.clear.aspectRatio(1, contentMode: .fit)
                    .overlay { ProfilePortrait(figure: item).background(Paper.card) }
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                                .padding(7).background(.black.opacity(0.72), in: Circle()).padding(8)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? Gild.accentForeground : Paper.hairline, lineWidth: selected ? 2 : 0.7))
                Text(LocalizedStringKey(item.title)).font(.subheadline.weight(.semibold)).foregroundStyle(Paper.ink)
                    .multilineTextAlignment(.leading)
            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(LocalizedStringKey(item.title)).accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ProfileAvatar: View {
    let photoData: Data
    let name: String
    let size: CGFloat
    @State private var preparedPhoto: UIImage?

    private var initials: String {
        let pieces = name.split(separator: " ")
        let letters = pieces.prefix(2).compactMap { $0.first }
        let result = String(letters).uppercased()
        return result.isEmpty ? "Κ" : result
    }

    var body: some View {
        ZStack {
            if let uiImage = preparedPhoto {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [
                        Paper.gold.opacity(0.95),
                        Color.adaptive(Color(red: 0.55, green: 0.78, blue: 1.0), Color(red: 0.10, green: 0.25, blue: 0.42))
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Text(initials)
                    .font(.system(size: size * 0.34, weight: .black, design: .rounded))
                    .foregroundStyle(Color.white)
            }
        }
        .frame(width: size, height: size)
        .task(id: photoData) {
            let image = await ProfileImageLoader.shared.avatar(photoData)
            guard !Task.isCancelled else { return }
            preparedPhoto = image
        }
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white.opacity(0.42), lineWidth: 1.2))
        .shadow(color: Paper.gold.opacity(0.20), radius: 14, x: 0, y: 7)
    }
}

private struct ProfileEditorSheet: View {
    @Binding var displayName: String
    @Binding var favoriteSaying: String
    @Binding var photoData: Data
    @Environment(\.dismiss) private var dismiss
    @State private var selectedItem: PhotosPickerItem?
    @State private var nameDraft: String
    @State private var sayingDraft: String
    @State private var photoDraft: Data

    init(displayName: Binding<String>, favoriteSaying: Binding<String>, photoData: Binding<Data>) {
        _displayName = displayName
        _favoriteSaying = favoriteSaying
        _photoData = photoData
        _nameDraft = State(initialValue: displayName.wrappedValue)
        _sayingDraft = State(initialValue: favoriteSaying.wrappedValue)
        _photoDraft = State(initialValue: photoData.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(spacing: 14) {
                        ProfileAvatar(photoData: photoDraft, name: nameDraft, size: 94)
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            Label("Αλλαγή φωτογραφίας", systemImage: "camera")
                                .font(.subheadline.weight(.semibold))
                        }
                        if !photoDraft.isEmpty {
                            Button("Αφαίρεση φωτογραφίας", role: .destructive) { photoDraft = Data() }
                                .font(.caption)
                        }
                    }.frame(maxWidth: .infinity).padding(.vertical, 16)
                    VStack(alignment: .leading, spacing: 12) {
                        YouSectionHeading(title: "Πώς σε λένε")
                        TextField("Το όνομά σου", text: $nameDraft).font(.title3)
                            .textContentType(.givenName).textInputAutocapitalization(.words)
                    }.padding(20).modifier(YouCardSurface())
                    VStack(alignment: .leading, spacing: 12) {
                        YouSectionHeading(title: "Μια φράση για σένα", subtitle: "Οι λέξεις που θέλεις να σε συνοδεύουν.")
                        TextField("Γράψε τη φράση σου…", text: $sayingDraft, axis: .vertical)
                            .font(.system(.title3, design: .serif)).lineLimit(3...6)
                    }.padding(20).modifier(YouCardSurface())
                }.padding(20).padding(.bottom, 32)
            }.background(YouAtmosphere().ignoresSafeArea())
                .navigationTitle("Το προφίλ σου").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Άκυρο") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Αποθήκευση") {
                            displayName = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            favoriteSaying = sayingDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            photoData = photoDraft
                            dismiss()
                        }.fontWeight(.semibold)
                    }
                }
                .task(id: selectedItem) {
                    guard let selectedItem,
                          let data = try? await selectedItem.loadTransferable(type: Data.self),
                          !Task.isCancelled, let image = UIImage(data: data),
                          let compressed = image.jpegData(compressionQuality: 0.72) else { return }
                    photoDraft = compressed
                }
        }.tint(Gild.accentForeground)
    }
}

private struct ProfileVersePickerSheet: View {
    let selectedID: String
    let choices: [ProfileVerseChoice]
    let select: (ProfileVerseChoice) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var visibleChoices: [ProfileVerseChoice] {
        let needle = query
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el"))
            .lowercased()
        guard !needle.isEmpty else { return choices }
        return choices.filter {
            "\($0.reference) \($0.text)"
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "el"))
                .lowercased()
                .contains(needle)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(visibleChoices) { choice in
                        Button { select(choice) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: selectedID == choice.id ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(selectedID == choice.id ? Paper.gold : Paper.inkMute)
                                    .padding(.top, 1)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(choice.reference)
                                        .font(.system(size: 12, weight: .bold))
                                        .tracking(1.1)
                                        .foregroundStyle(Paper.gold)
                                    Text(choice.text)
                                        .font(.system(size: 16, weight: .medium, design: .serif))
                                        .foregroundStyle(Paper.ink)
                                        .lineLimit(4)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(15)
                            .background(Paper.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
                        }
                        .buttonStyle(CalmCardStyle())
                    }
                }
                .padding(20)
            }
            .searchable(text: $query, prompt: "Αναζήτηση σε χωρία")
            .background(Paper.bg.ignoresSafeArea())
            .navigationTitle("Διάλεξε χωρίο")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Άκυρο") { dismiss() }
                }
            }
        }
        .tint(Paper.gold)
    }
}

private struct ProfileVerseChoice: Identifiable, Equatable {
    let id: String
    let reference: String
    let text: String

    init(id: String, reference: String, text: String) {
        self.id = id
        self.reference = reference
        self.text = text
    }

    init(book: Book, chapter: Chapter, verse: Verse) {
        id = "\(book.id)-\(chapter.number)-\(verse.number)"
        reference = "\(book.titleGreek) \(chapter.number):\(verse.number)"
        text = verse.ancient
    }

    var chapterRouteValue: String? {
        let pieces = id.split(separator: "-").map(String.init)
        guard pieces.count >= 3, let chapter = Int(pieces[pieces.count - 2]) else { return nil }
        let bookID = pieces.dropLast(2).joined(separator: "-")
        return "\(bookID):\(chapter)"
    }

    static let fallback = ProfileVerseChoice(
        id: "fallback",
        reference: "Κατὰ Ἰωάννην 1:5",
        text: "Καὶ τὸ φῶς ἐν τῇ σκοτίᾳ φαίνει."
    )

    static func choices(from store: ScriptureStore) -> [ProfileVerseChoice] {
        let all = store.testaments.flatMap { testament in
            testament.books.flatMap { book in
                book.chapters.flatMap { chapter in
                    chapter.verses.map { ProfileVerseChoice(book: book, chapter: chapter, verse: $0) }
                }
            }
        }
        guard !all.isEmpty else { return [fallback] }

        let featuredRefs = [
            "john-1-5", "john-3-16", "john-14-27", "matthew-5-8", "matthew-6-33",
            "luke-1-37", "romans-8-28", "1corinthians-13-4", "philippians-4-13",
            "psalms-22-1", "psalms-26-1", "psalms-50-12", "proverbs-3-5"
        ]
        let featured = featuredRefs.compactMap { id in all.first { $0.id == id } }
        let compact = all.filter { $0.text.count <= 190 }
        let every = max(1, compact.count / 90)
        let sampled = compact.enumerated().compactMap { index, choice in
            index % every == 0 ? choice : nil
        }
        var seen = Set<String>()
        return (featured + sampled).filter { seen.insert($0.id).inserted }.prefix(120).map { $0 }
    }

    static func allChoices(from store: ScriptureStore) -> [ProfileVerseChoice] {
        store.testaments.flatMap { testament in
            testament.books.flatMap { book in
                book.chapters.flatMap { chapter in
                    chapter.verses.map { ProfileVerseChoice(book: book, chapter: chapter, verse: $0) }
                }
            }
        }
    }
}

// MARK: - Notebook

enum NotebookCategory: String, Codable, CaseIterable, Identifiable {
    case confession
    case scripture
    case gerontikon
    case saintSayings
    case didaches
    case prayer
    case personal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .confession: "Εξομολόγηση"
        case .scripture: "Αγία Γραφή"
        case .gerontikon: "Γεροντικόν"
        case .saintSayings: "Λόγοι Αγίων"
        case .didaches: "Διδαχές"
        case .prayer: "Προσευχή"
        case .personal: "Προσωπικά"
        }
    }

    var icon: String {
        switch self {
        case .confession: "heart.text.square.fill"
        case .scripture: "book.closed.fill"
        case .gerontikon: "quote.bubble.fill"
        case .saintSayings: "quote.opening"
        case .didaches: "waveform"
        case .prayer: "flame.fill"
        case .personal: "pencil.and.scribble"
        }
    }

    var tint: Color {
        switch self {
        case .confession: Color(red: 0.66, green: 0.35, blue: 0.78)
        case .scripture: Paper.gold
        case .gerontikon: Color(red: 0.74, green: 0.49, blue: 0.25)
        case .saintSayings: Gild.accentForeground
        case .didaches: Color(red: 0.36, green: 0.62, blue: 0.93)
        case .prayer: Color(red: 0.95, green: 0.43, blue: 0.25)
        case .personal: Color(red: 0.34, green: 0.71, blue: 0.58)
        }
    }
}

enum NotebookAnchorKind: String, Codable, CaseIterable, Identifiable {
    case scripture
    case gerontikon
    case saintSayings
    case didaches
    case prayer
    case personal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scripture: "Αγία Γραφή"
        case .gerontikon: "Γεροντικόν"
        case .saintSayings: "Λόγοι Αγίων"
        case .didaches: "Διδαχές"
        case .prayer: "Προσευχή"
        case .personal: "Προσωπικό"
        }
    }

    var icon: String {
        switch self {
        case .scripture: "book.closed.fill"
        case .gerontikon: "quote.bubble.fill"
        case .saintSayings: "quote.opening"
        case .didaches: "waveform"
        case .prayer: "flame.fill"
        case .personal: "paperclip"
        }
    }

    var tint: Color {
        switch self {
        case .scripture: Paper.gold
        case .gerontikon: Color(red: 0.74, green: 0.49, blue: 0.25)
        case .saintSayings: Gild.accentForeground
        case .didaches: Color(red: 0.36, green: 0.62, blue: 0.93)
        case .prayer: Color(red: 0.95, green: 0.43, blue: 0.25)
        case .personal: Color(red: 0.34, green: 0.71, blue: 0.58)
        }
    }
}

struct NotebookAnchor: Codable, Hashable, Identifiable {
    var id = UUID()
    var kind: NotebookAnchorKind
    var title: String
    var excerpt: String
    var routeValue: String?
    var startTime: TimeInterval?
    var endTime: TimeInterval? = nil
    var audioUrl: String? = nil
    var contextTitle: String? = nil

    var cleanTitle: String {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return kind.title }
        return kind == .didaches ? AudioEpisodeTitle.display(title) : title
    }

    var cleanExcerpt: String {
        excerpt.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var scriptureRoute: ChapterRoute? {
        guard kind == .scripture, let routeValue else { return nil }
        let pieces = routeValue.split(separator: ":").map(String.init)
        guard pieces.count == 2, let chapter = Int(pieces[1]) else { return nil }
        return ChapterRoute(bookID: pieces[0], chapterNumber: chapter)
    }
}

struct NotebookNote: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String
    var body: String
    var category: NotebookCategory?
    var anchors: [NotebookAnchor]
    var createdAt: Date
    var updatedAt: Date

    static func blank(category: NotebookCategory? = nil) -> NotebookNote {
        NotebookNote(
            title: "",
            body: "",
            category: category,
            anchors: [],
            createdAt: Date(),
            updatedAt: Date()
        )
    }
}

@MainActor
final class NotebookStore: ObservableObject {
    static let shared = NotebookStore()

    @Published private(set) var notes: [NotebookNote] = []

    private let key = "klimax.notebook.notes.v1"

    private init() {
        load()
    }

    func notes(in category: NotebookCategory?) -> [NotebookNote] {
        let base = category.map { selected in notes.filter { $0.category == selected } } ?? notes
        return base.sorted { $0.updatedAt > $1.updatedAt }
    }

    func count(in category: NotebookCategory) -> Int {
        notes.filter { $0.category == category }.count
    }

    func note(id: UUID) -> NotebookNote? {
        notes.first { $0.id == id }
    }

    func upsert(_ note: NotebookNote, notify: Bool = true) {
        var next = note
        let cleanTitle = next.title.trimmingCharacters(in: .whitespacesAndNewlines)
        next.title = cleanTitle.isEmpty ? "Άτιτλη σελίδα" : cleanTitle
        next.updatedAt = Date()

        if let index = notes.firstIndex(where: { $0.id == next.id }) {
            notes[index] = next
        } else {
            notes.insert(next, at: 0)
        }
        save()
        if notify { NotebookNoticeCenter.shared.show("Η σημείωση αποθηκεύτηκε") }
    }

    func delete(_ note: NotebookNote) {
        notes.removeAll { $0.id == note.id }
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([NotebookNote].self, from: data)
        else { return }
        notes = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(notes) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

struct NotebookNotice: Identifiable {
    let id = UUID()
    let title: String
}

@MainActor
final class NotebookNoticeCenter: ObservableObject {
    static let shared = NotebookNoticeCenter()
    @Published var notice: NotebookNotice?

    private init() {}

    func show(_ title: String) {
        notice = NotebookNotice(title: title)
    }
}

struct NotebookSourceNoteDraft: Identifiable {
    let id = UUID()
    var title: String
    var category: NotebookCategory
    var anchor: NotebookAnchor
    var body: String = ""
}

struct NotebookSourceNoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let draft: NotebookSourceNoteDraft
    let onSaved: ((NotebookNote) -> Void)?
    @State private var excerpt: String
    @State private var bodyText: String

    init(draft: NotebookSourceNoteDraft, onSaved: ((NotebookNote) -> Void)? = nil) {
        self.onSaved = onSaved
        self.draft = draft
        _excerpt = State(initialValue: draft.anchor.excerpt)
        _bodyText = State(initialValue: draft.body)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if onSaved != nil {
                        GuideHint("Κράτησε τον λόγο", "Αν θέλεις, γράψε κάτι στις «Σκέψεις». Πάτησε «Αποθήκευση» πάνω δεξιά. Η σημείωση θα μείνει στο σημειωματάριό σου.")
                    }
                    NotebookSourcePreview(anchor: previewAnchor, showsOpenHint: false)
                    DisclosureGroup("Απόσπασμα στη σημείωση") {
                        TextEditor(text: $excerpt)
                            .font(.system(.body, design: .serif))
                            .foregroundStyle(Paper.ink)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 130).padding(10)
                            .background(Paper.card, in: RoundedRectangle(cornerRadius: 16))
                    }.font(.subheadline).tint(Paper.inkMute)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("ΣΚΕΨΕΙΣ")
                            .font(.system(size: 11, weight: .black))
                            .tracking(3)
                            .foregroundStyle(Paper.gold)
                        TextEditor(text: $bodyText)
                            .font(.system(size: 18, weight: .regular, design: .serif))
                            .foregroundStyle(Paper.ink)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 210)
                            .padding(12)
                            .background(Paper.card.opacity(0.72), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
                    }


                }
                .padding(20)
            }
            .background(AppAtmosphere().ignoresSafeArea())
            .navigationTitle("Νέα σημείωση")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Άκυρο") { dismiss() }
                        .tint(Paper.ink)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Αποθήκευση") {
                        save(body: bodyText)
                    }
                    .fontWeight(.bold)
                    .tint(Paper.gold)
                }
            }
        }
    }

    private var previewAnchor: NotebookAnchor {
        var anchor = draft.anchor
        anchor.excerpt = excerpt
        return anchor
    }

    private func save(body: String) {
        var anchor = draft.anchor
        let cleanExcerpt = excerpt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanExcerpt.isEmpty {
            anchor.excerpt = cleanExcerpt
        }

        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? anchor.cleanTitle : draft.title
        let note = NotebookNote(
            title: title,
            body: body.trimmingCharacters(in: .whitespacesAndNewlines),
            category: draft.category,
            anchors: [anchor],
            createdAt: Date(),
            updatedAt: Date()
        )
        NotebookStore.shared.upsert(note, notify: onSaved == nil)
        onSaved?(note)
        dismiss()
    }
}

struct NotebookSummaryCard: View {
    @ObservedObject private var store = NotebookStore.shared

    private var latestNote: NotebookNote? {
        store.notes.sorted { $0.updatedAt > $1.updatedAt }.first
    }

    var body: some View {
        NavigationLink {
            NotebookView()
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 15).fill(Paper.gold.opacity(0.09))
                        Image(systemName: "note.text")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Gild.accentForeground)
                    }
                    .frame(width: 46, height: 46)

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Σημειωματάριο")
                            .font(.system(size: 22, weight: .semibold, design: .serif))
                            .foregroundStyle(Paper.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                        Group {
                            if store.notes.count == 1 { Text("1 σελίδα") }
                            else { Text("\(store.notes.count) σελίδες") }
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Paper.inkMute)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Paper.inkMute.opacity(0.75))
                }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(NotebookCategory.allCases) { category in
                            NotebookMiniCategory(category: category, count: store.count(in: category))
                        }
                    }

                if let latestNote {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Τελευταία σημείωση")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Paper.inkMute)
                        Text(latestNote.title)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Paper.ink)
                            .lineLimit(1)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Paper.card.opacity(0.62), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
                }
            }
            .padding(20)
            .modifier(YouCardSurface())
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct NotebookMiniCategory: View {
    let category: NotebookCategory
    let count: Int

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 6) {
            Image(systemName: category.icon)
                .font(.system(size: 10, weight: .bold))
            Text("\(count)")
                .font(.system(size: 12, weight: .black))
            }
            Text(LocalizedStringKey(category.title)).font(.system(size: 10, weight: .medium))
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(category.tint)
        .padding(.vertical, 7)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .background(category.tint.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

struct NotebookView: View {
    var body: some View {
        NotebookHomeView()
    }
}

private struct NotebookCategoryFilterChip: View {
    let title: String
    let icon: String
    let tint: Color
    let count: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                Text("\(count)")
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(selected ? tint : Paper.inkMute)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Paper.card.opacity(0.7), in: Capsule())
            }
            .foregroundStyle(selected ? .white : tint)
            .padding(.vertical, 10)
            .padding(.horizontal, 13)
            .background(selected ? tint : Paper.card.opacity(0.72), in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : Paper.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct NotebookNoteCard: View {
    let note: NotebookNote

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                if let category = note.category {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(category.tint.opacity(0.14))
                        Image(systemName: category.icon)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(category.tint)
                    }
                    .frame(width: 45, height: 45)
                }

                VStack(alignment: .leading, spacing: 5) {
                    if let category = note.category {
                        Text(LocalizedStringKey(category.title))
                            .font(.system(size: 10, weight: .black))
                            .tracking(2.4)
                            .foregroundStyle(category.tint)
                    }
                    Text(note.title)
                        .font(.system(size: 21, weight: .heavy, design: .rounded))
                        .foregroundStyle(Paper.ink)
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Paper.inkMute.opacity(0.72))
            }

            if !note.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(note.body)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Paper.inkMute)
                    .lineLimit(3)
            }

            if !note.anchors.isEmpty {
                HStack(spacing: 7) {
                    ForEach(note.anchors.prefix(3)) { anchor in
                        HStack(spacing: 5) {
                            Image(systemName: anchor.kind.icon)
                            Text(LocalizedStringKey(anchor.kind.title))
                        }
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(anchor.kind.tint)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 8)
                        .background(anchor.kind.tint.opacity(0.10), in: Capsule())
                    }
                }
            }
        }
        .padding(18)
        .profileLiquidGlass(cornerRadius: 24)
    }
}

private struct NotebookNoteDetailView: View {
    @ObservedObject private var store = NotebookStore.shared
    @Environment(\.dismiss) private var dismiss
    let noteID: UUID
    @State private var editingNote: NotebookNote?
    @State private var confirmingDelete = false

    private var note: NotebookNote? {
        store.note(id: noteID)
    }

    var body: some View {
        Group {
            if let note {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            if let category = note.category {
                                Label(LocalizedStringKey(category.title), systemImage: category.icon)
                                    .font(.system(size: 12, weight: .black))
                                    .tracking(2.6)
                                    .foregroundStyle(category.tint)
                            }

                            Text(note.title)
                                .font(.system(size: 34, weight: .heavy, design: .rounded))
                                .foregroundStyle(Paper.ink)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(note.updatedAt, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Paper.inkMute)
                        }
                        .padding(.horizontal, 4)

                        if !note.anchors.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("ΠΗΓΕΣ")
                                    .font(.system(size: 11, weight: .black))
                                    .tracking(3)
                                    .foregroundStyle(Paper.gold)

                                ForEach(note.anchors) { anchor in
                                    NotebookAnchorCard(anchor: anchor)
                                }
                            }
                        }

                        Text(note.body.isEmpty ? " " : note.body)
                            .font(.system(size: 18, weight: .regular, design: .serif))
                            .lineSpacing(7)
                            .foregroundStyle(Paper.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(20)
                            .profileLiquidGlass(cornerRadius: 26)
                    }
                    .padding(.horizontal, KSpace.gutter)
                    .padding(.top, KSpace.lg)
                    .padding(.bottom, KSpace.xxl)
                }
                .background(Paper.bg.ignoresSafeArea())
                .navigationTitle("Σημείωση")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button(role: .destructive) {
                            confirmingDelete = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 16, weight: .bold))
                        }
                        Button {
                            editingNote = note
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .tint(Paper.gold)
                    }
                }
                .alert("Διαγραφή σημείωσης;", isPresented: $confirmingDelete) {
                    Button("Άκυρο", role: .cancel) {}
                    Button("Διαγραφή", role: .destructive) {
                        store.delete(note)
                        dismiss()
                    }
                } message: {
                    Text("Η σελίδα θα αφαιρεθεί από το σημειωματάριο.")
                }
                .sheet(item: $editingNote) { note in
                    NotebookEditorSheet(note: note) { saved in
                        store.upsert(saved)
                    }
                    .presentationDetents([.large])
                }
            } else {
                ContentUnavailableView("Η σημείωση δεν υπάρχει", systemImage: "note.text")
                    .background(Paper.bg.ignoresSafeArea())
            }
        }
    }
}

struct NotebookAnchorCard: View {
    let anchor: NotebookAnchor
    @ObservedObject private var homilies = HomilyStore.shared

    private var originalHomily: Homily? {
        homilies.subjects.lazy.flatMap(\.episodes).first { $0.id == anchor.routeValue }
    }

    private var resolvedAnchor: NotebookAnchor {
        var source = anchor
        if source.kind == .didaches, let homily = originalHomily {
            source.audioUrl = homily.isVideo ? nil : homily.audioURL?.absoluteString
            source.contextTitle = source.contextTitle ?? homily.subject
        }
        return source
    }

    var body: some View {
        switch anchor.kind {
        case .scripture:
            if let route = anchor.scriptureRoute {
                NavigationLink { ChapterReadingView(route: route) } label: { content }
                    .buttonStyle(.plain)
            } else {
                NavigationLink { ScriptureLibraryView() } label: { content }
                    .buttonStyle(.plain)
            }
        case .gerontikon:
            GerontikonAnchorButton(anchor: anchor) { content }
        case .saintSayings:
            SaintSayingNotebookLink(anchor: anchor)
        case .didaches:
            didachesContent
        case .prayer:
            PrayerAnchorLink(anchor: anchor) { content }
        case .personal:
            content
        }
    }

    private var didachesContent: some View {
        let stream = Homily.streamURL(resolvedAnchor.audioUrl)
        return VStack(alignment: .leading, spacing: 0) {
            Button { openFullHomily() } label: { content }
                .buttonStyle(.plain)
                .disabled(stream == nil)
            HStack(spacing: 10) {
                NotebookClipPreviewButton(stream: stream, start: anchor.startTime ?? 0,
                                          end: anchor.endTime ?? ((anchor.startTime ?? 0) + 15))
                Spacer(minLength: 0)
                Button { openFullHomily() } label: {
                    Label("Άνοιγμα ομιλίας", systemImage: "arrow.up.right")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(anchor.kind.tint)
                        .frame(minHeight: 44)
                }.buttonStyle(.plain)
                    .disabled(stream == nil)
            }.padding(.horizontal, 18).padding(.bottom, 10)
        }
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Paper.hairline, lineWidth: 0.5))
        .task { await homilies.load() }
    }

    private func openFullHomily() {
        guard let stream = Homily.streamURL(resolvedAnchor.audioUrl) else { return }
        let homily = originalHomily ?? Homily(
            id: anchor.routeValue ?? UUID().uuidString,
            title: anchor.cleanTitle,
            episodeNumber: nil,
            audioUrl: stream.absoluteString,
            durationSeconds: nil,
            hook: anchor.cleanExcerpt,
            isShort: nil,
            topic: anchor.contextTitle,
            youtubeVideoId: nil,
            mediaType: nil,
            seriesTitle: anchor.contextTitle
        )
        HomilyPlayer.shared.present(homily, context: anchor.contextTitle ?? "Διδαχές")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            HomilyPlayer.shared.seek(to: anchor.startTime ?? 0)
        }
    }

    private var content: some View {
        NotebookSourcePreview(anchor: resolvedAnchor)
    }

    private func timeText(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

private struct GerontikonAnchorButton<Label: View>: View {
    let anchor: NotebookAnchor
    let label: () -> Label
    @ObservedObject private var store = ShortStoriesStore.shared
    @State private var readerStories: [PatericStory] = []
    @State private var readerIndex = 0
    @State private var showingReader = false
    @State private var isOpening = false
    @State private var unavailable = false

    var body: some View {
        Button {
            Task { await openStory() }
        } label: {
            ZStack(alignment: .trailing) {
                label()
                if isOpening {
                    ProgressView()
                        .controlSize(.small)
                        .tint(anchor.kind.tint)
                        .padding(.trailing, 16)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isOpening)
        .task { await store.load() }
        .fullScreenCover(isPresented: $showingReader) {
            StoryReaderView(stories: readerStories, startIndex: readerIndex) {
                showingReader = false
            }
        }
        .alert("Η πηγή δεν είναι διαθέσιμη", isPresented: $unavailable) {
            Button("Εντάξει", role: .cancel) {}
        } message: { Text("Το αποθηκευμένο απόσπασμα παραμένει στη σημείωσή σου.") }
    }

    private func openStory() async {
        guard !isOpening else { return }
        isOpening = true
        defer { isOpening = false }

        if store.stories.isEmpty {
            await store.load()
        }

        guard !store.stories.isEmpty else {
            unavailable = true
            return
        }

        guard let id = anchor.routeValue,
              let index = store.stories.firstIndex(where: { $0.id == id }) else {
            unavailable = true
            return
        }
        readerStories = store.stories
        readerIndex = index
        showingReader = true
    }
}

private struct PrayerAnchorLink<Label: View>: View {
    let anchor: NotebookAnchor
    let label: () -> Label
    @State private var store = PrayerStore()

    private var route: PrayerRoute? {
        guard let routeValue = anchor.routeValue else { return nil }
        let pieces = routeValue.split(separator: ":").map(String.init)
        guard pieces.count == 2 else { return nil }
        guard let category = store.categories.first(where: { $0.id == pieces[0] }),
              let prayer = category.prayers.first(where: { $0.id == pieces[1] })
        else { return nil }
        return PrayerRoute(category: category, prayer: prayer)
    }

    var body: some View {
        Group {
            if let route {
                NavigationLink {
                    PrayerReadingView(route: route, categories: store.categories)
                } label: {
                    label()
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink {
                    PrayerLibraryView()
                } label: {
                    label()
                }
                .buttonStyle(.plain)
            }
        }
        .task { await store.load() }
    }
}

private struct NotebookEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: NotebookNote
    @State private var showingAnchorComposer = false
    let onSave: (NotebookNote) -> Void

    init(note: NotebookNote, onSave: @escaping (NotebookNote) -> Void) {
        _draft = State(initialValue: note)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ΤΙΤΛΟΣ")
                            .font(.system(size: 11, weight: .black))
                            .tracking(3)
                            .foregroundStyle(Paper.gold)
                        TextField("Τίτλος σημείωσης", text: $draft.title, axis: .vertical)
                            .font(.system(size: 24, weight: .heavy, design: .rounded))
                            .foregroundStyle(Paper.ink)
                            .padding(16)
                            .background(Paper.card.opacity(0.70), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("ΚΑΤΗΓΟΡΙΑ · ΠΡΟΑΙΡΕΤΙΚΗ")
                            .font(.system(size: 11, weight: .black))
                            .tracking(3)
                            .foregroundStyle(Paper.gold)
                        NotebookCategoryMenu(selection: $draft.category)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("ΠΗΓΕΣ")
                                .font(.system(size: 11, weight: .black))
                                .tracking(3)
                                .foregroundStyle(Paper.gold)
                            Spacer()
                            Button {
                                showingAnchorComposer = true
                            } label: {
                                Label("Πηγή", systemImage: "plus")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            .tint(Paper.gold)
                        }

                        if draft.anchors.isEmpty {
                            Text("Καμία πηγή")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Paper.inkMute)
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Paper.card.opacity(0.58), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        } else {
                            VStack(spacing: 9) {
                                ForEach(draft.anchors) { anchor in
                                    NotebookEditableSource(anchor: anchor) {
                                        draft.anchors.removeAll { $0.id == anchor.id }
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("ΣΗΜΕΙΩΣΕΙΣ")
                            .font(.system(size: 11, weight: .black))
                            .tracking(3)
                            .foregroundStyle(Paper.gold)
                        TextEditor(text: $draft.body)
                            .font(.system(size: 18, weight: .regular, design: .serif))
                            .foregroundStyle(Paper.ink)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 230)
                            .padding(12)
                            .background(Paper.card.opacity(0.70), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                }
                .padding(20)
            }
            .background(AppAtmosphere().ignoresSafeArea())
            .navigationTitle("Σελίδα")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Άκυρο") { dismiss() }
                        .tint(Paper.ink)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Αποθήκευση") {
                        onSave(draft)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .tint(Paper.gold)
                }
            }
            .sheet(isPresented: $showingAnchorComposer) {
                AnchorComposerSheet { anchor in
                    draft.anchors.append(anchor)
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
}

struct AnchorComposerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ScriptureStore.self) private var scripture
    @State private var kind: NotebookAnchorKind = .scripture
    @State private var title = ""
    @State private var excerpt = ""
    let onAdd: (NotebookAnchor) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ΕΙΔΟΣ")
                            .font(.system(size: 11, weight: .black))
                            .tracking(3)
                            .foregroundStyle(Paper.gold)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 9) {
                                ForEach(NotebookAnchorKind.allCases) { item in
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.18)) { kind = item }
                                    } label: {
                                        HStack(spacing: 7) {
                                            Image(systemName: item.icon)
                                            Text(LocalizedStringKey(item.title))
                                        }
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(kind == item ? .white : item.tint)
                                        .padding(.vertical, 10)
                                        .padding(.horizontal, 13)
                                        .background(kind == item ? item.tint : Paper.card.opacity(0.72), in: Capsule())
                                        .overlay(Capsule().stroke(kind == item ? Color.clear : Paper.hairline, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    switch kind {
                    case .saintSayings:
                        SaintSayingSourcePicker { anchor in
                            onAdd(anchor)
                            dismiss()
                        }
                    case .scripture:
                        ScriptureSourcePicker(choices: ProfileVerseChoice.allChoices(from: scripture)) { choice in
                            onAdd(
                                NotebookAnchor(
                                    kind: .scripture,
                                    title: choice.reference,
                                    excerpt: choice.text,
                                    routeValue: choice.chapterRouteValue
                                )
                            )
                            dismiss()
                        }
                    case .gerontikon:
                        GerontikonSourcePicker { story in
                            onAdd(
                                NotebookAnchor(
                                    kind: .gerontikon,
                                    title: story.reference ?? story.source ?? story.theme ?? "Γεροντικόν",
                                    excerpt: story.text,
                                    routeValue: story.id
                                )
                            )
                            dismiss()
                        }
                    case .didaches:
                        DidachesSourcePicker { homily, start, end in
                            onAdd(
                                NotebookAnchor(
                                    kind: .didaches,
                                    title: homily.title,
                                    excerpt: homily.hook ?? "Απόσπασμα \(timeLabel(start)) έως \(timeLabel(end))",
                                    routeValue: homily.id,
                                    startTime: start,
                                    endTime: end,
                                    audioUrl: homily.audioURL?.absoluteString,
                                    contextTitle: homily.subject
                                )
                            )
                            dismiss()
                        }
                    case .prayer:
                        PrayerSourcePicker { category, prayer in
                            onAdd(
                                NotebookAnchor(
                                    kind: .prayer,
                                    title: prayer.titleGreek,
                                    excerpt: prayer.spokenExcerpt ?? category.titleGreek,
                                    routeValue: "\(category.id):\(prayer.id)"
                                )
                            )
                            dismiss()
                        }
                    case .personal:
                        PersonalSourceComposer(title: $title, excerpt: $excerpt) {
                            onAdd(
                                NotebookAnchor(
                                    kind: .personal,
                                    title: title,
                                    excerpt: excerpt
                                )
                            )
                            dismiss()
                        }
                    }
                }
                .padding(20)
            }
            .background(AppAtmosphere().ignoresSafeArea())
            .navigationTitle("Νέα πηγή")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Άκυρο") { dismiss() }
                }
            }
        }
    }
}

private func notebookSearchKey(_ text: String) -> String {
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

private struct ScriptureSourcePicker: View {
    let choices: [ProfileVerseChoice]
    let onPick: (ProfileVerseChoice) -> Void
    @State private var query = ""

    private var visibleChoices: [ProfileVerseChoice] {
        let needle = notebookSearchKey(query)
        guard !needle.isEmpty else { return Array(choices.prefix(40)) }
        return choices.filter { notebookSearchKey("\($0.reference) \($0.text)").contains(needle) }.prefix(80).map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NotebookPickerSearchField(text: $query, placeholder: "Αναζήτηση σε χωρία")
            LazyVStack(spacing: 10) {
                ForEach(visibleChoices) { choice in
                    Button { onPick(choice) } label: {
                        NotebookSourceRow(
                            icon: "book.closed.fill",
                            tint: Paper.gold,
                            title: choice.reference,
                            subtitle: choice.text
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct GerontikonSourcePicker: View {
    @ObservedObject private var store = ShortStoriesStore.shared
    @State private var query = ""
    let onPick: (PatericStory) -> Void

    private var visibleStories: [PatericStory] {
        let needle = notebookSearchKey(query)
        guard !needle.isEmpty else { return Array(store.stories.prefix(40)) }
        return store.stories.filter {
            notebookSearchKey("\($0.theme ?? "") \($0.text) \($0.reference ?? "")").contains(needle)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NotebookPickerSearchField(text: $query, placeholder: "Αναζήτηση στο Γεροντικόν")
            if store.isLoading && store.stories.isEmpty {
                ProgressView("Φόρτωση…")
                    .tint(Paper.gold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(visibleStories) { story in
                        Button { onPick(story) } label: {
                            NotebookSourceRow(
                                icon: "quote.bubble.fill",
                                tint: NotebookAnchorKind.gerontikon.tint,
                                title: story.reference ?? story.source ?? story.theme ?? "Γεροντικόν",
                                subtitle: story.text
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .task { await store.load() }
    }
}

private struct DidachesSourcePicker: View {
    @ObservedObject private var store = HomilyStore.shared
    @State private var query = ""
    @State private var selectedHomily: Homily?
    @State private var start: Double = 0
    @State private var length: Double = 15
    let onPick: (Homily, Double, Double) -> Void

    private var allHomilies: [Homily] {
        store.subjects.flatMap(\.episodes).filter { !$0.isVideo && $0.isAudioAvailable }
    }

    private var visibleHomilies: [Homily] {
        let needle = notebookSearchKey(query)
        guard !needle.isEmpty else { return Array(allHomilies.prefix(50)) }
        return allHomilies.filter { notebookSearchKey("\($0.title) \($0.subject) \($0.hook ?? "")").contains(needle) }
    }

    private var duration: Double {
        Double(selectedHomily?.durationSeconds ?? 0)
    }

    private var end: Double {
        min(duration > 0 ? duration : start + length, start + length)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NotebookPickerSearchField(text: $query, placeholder: "Αναζήτηση στις Διδαχές")

            if let selectedHomily {
                VStack(alignment: .leading, spacing: 14) {
                    NotebookSourceRow(
                        icon: "waveform",
                        tint: NotebookAnchorKind.didaches.tint,
                        title: selectedHomily.title,
                        subtitle: selectedHomily.subject
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Αρχή")
                            Spacer()
                            Text(timeLabel(start))
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Paper.inkMute)
                        Slider(value: $start, in: 0...max(1, max(duration - 5, 1)), step: 1)
                            .tint(NotebookAnchorKind.didaches.tint)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Διάρκεια")
                            Spacer()
                            Text("\(timeLabel(start)) έως \(timeLabel(end))")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Paper.inkMute)
                        Slider(value: $length, in: 5...max(5, min(60, max(duration - start, 5))), step: 1)
                            .tint(NotebookAnchorKind.didaches.tint)
                    }

                    HStack(spacing: 10) {
                        NotebookClipPreviewButton(stream: selectedHomily.audioURL, start: start, end: end)
                        Button {
                            onPick(selectedHomily, start, end)
                        } label: {
                            Label("Προσθήκη", systemImage: "plus")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(NotebookAnchorKind.didaches.tint, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(15)
                .profileLiquidGlass(cornerRadius: 22)

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { self.selectedHomily = nil }
                } label: {
                    Label("Άλλη ομιλία", systemImage: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                }
                .tint(Paper.gold)
            } else if store.isLoading && store.subjects.isEmpty {
                ProgressView("Φόρτωση…")
                    .tint(Paper.gold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(visibleHomilies) { homily in
                        Button {
                            let duration = Double(homily.durationSeconds ?? 0)
                            start = min(PlaybackProgress.seconds(for: homily.id), max(0, duration - 15))
                            length = 15
                            withAnimation(.easeInOut(duration: 0.18)) { selectedHomily = homily }
                        } label: {
                            NotebookSourceRow(
                                icon: "waveform",
                                tint: NotebookAnchorKind.didaches.tint,
                                title: homily.title,
                                subtitle: "\(homily.subject)  \(timeLabel(Double(homily.durationSeconds ?? 0)))"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .task { if store.subjects.isEmpty { await store.load() } }
    }
}

private struct PrayerSourcePicker: View {
    @State private var store = PrayerStore()
    @State private var query = ""
    let onPick: (PrayerCategory, Prayer) -> Void

    private var visiblePairs: [(PrayerCategory, Prayer)] {
        let pairs = store.categories.flatMap { category in
            category.prayers.map { (category, $0) }
        }
        let needle = notebookSearchKey(query)
        guard !needle.isEmpty else { return Array(pairs.prefix(50)) }
        return pairs.filter { category, prayer in
            notebookSearchKey("\(category.titleGreek) \(prayer.titleGreek) \(prayer.body.joined(separator: " "))").contains(needle)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NotebookPickerSearchField(text: $query, placeholder: "Αναζήτηση στις Προσευχές")
            if store.isLoading && store.categories.isEmpty {
                ProgressView("Φόρτωση…")
                    .tint(Paper.gold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(Array(visiblePairs.enumerated()), id: \.element.1.id) { _, pair in
                        let category = pair.0
                        let prayer = pair.1
                        Button { onPick(category, prayer) } label: {
                            NotebookSourceRow(
                                icon: "flame.fill",
                                tint: NotebookAnchorKind.prayer.tint,
                                title: prayer.titleGreek,
                                subtitle: category.titleGreek
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .task { await store.load() }
    }
}

private struct PersonalSourceComposer: View {
    @Binding var title: String
    @Binding var excerpt: String
    let onAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Τίτλος", text: $title)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(Paper.ink)
                .padding(15)
                .background(Paper.card.opacity(0.70), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            TextField("Απόσπασμα", text: $excerpt, axis: .vertical)
                .lineLimit(4...8)
                .font(.system(size: 16, design: .serif))
                .foregroundStyle(Paper.ink)
                .padding(15)
                .background(Paper.card.opacity(0.70), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Button(action: onAdd) {
                Label("Προσθήκη", systemImage: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(NotebookAnchorKind.personal.tint, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

private struct NotebookPickerSearchField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Paper.inkMute)
            TextField(LocalizedStringKey(placeholder), text: $text)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Paper.ink)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Paper.inkMute.opacity(0.75))
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(Paper.card.opacity(0.70), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
    }
}

private struct NotebookSourceRow: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(tint)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(Paper.ink)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundStyle(Paper.inkMute)
                    .lineLimit(3)
            }

            Spacer(minLength: 0)
        }
        .padding(15)
        .background(Paper.card.opacity(0.64), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Paper.hairline, lineWidth: 1))
    }
}

private struct NotebookClipPreviewButton: View {
    let stream: URL?
    let start: Double
    let end: Double
    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var stopTask: Task<Void, Never>?

    var body: some View {
        Button {
            isPlaying ? stop() : play()
        } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(NotebookAnchorKind.didaches.tint, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(stream == nil)
        .opacity(stream == nil ? 0.45 : 1)
        .onChange(of: stream) { _, _ in stop() }
        .onDisappear { stop() }
    }

    private func play() {
        guard let stream else { return }
        stop()
        let player = AVPlayer(url: stream)
        self.player = player
        player.seek(to: CMTime(seconds: start, preferredTimescale: 600))
        player.play()
        isPlaying = true
        let duration = max(1, end - start)
        stopTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            await MainActor.run { stop() }
        }
    }

    private func stop() {
        stopTask?.cancel()
        stopTask = nil
        player?.pause()
        player = nil
        isPlaying = false
    }
}

/// Static shared surface for the personal library, with the app's adaptive
/// palette. Keeps large scrolling collections free of per-card glass effects.
struct YouCardSurface: ViewModifier {
    var cornerRadius: CGFloat = 24
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                // Shadow the card silhouette, not its text/image subtree. During
                // a navigation zoom the latter needs a new alpha mask per frame.
                shape.fill(Color.adaptive(Color.white.opacity(0.82), Color(white: 0.12)))
                    .overlay(shape.fill(LinearGradient(colors: [Color.white.opacity(0.08), .clear],
                        startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .shadow(color: Color.black.opacity(0.025), radius: 14, y: 5)
            }
            .overlay(shape.stroke(Paper.hairline.opacity(0.65), lineWidth: 0.7))
    }
}

extension View {
    func profileLiquidGlass(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color.adaptive(Color(red: 0.80, green: 0.91, blue: 1.0).opacity(0.24),
                                           Color(red: 0.10, green: 0.15, blue: 0.23).opacity(0.72)),
                            Paper.card,
                            Paper.gold.opacity(0.07)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: [
                            Color.adaptive(.white.opacity(0.72), Color(red: 0.50, green: 0.66, blue: 0.88).opacity(0.28)),
                            Paper.hairline.opacity(0.72),
                            Paper.gold.opacity(0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
    }
}

#Preview("Profile") {
    NavigationStack {
        ProfileView()
            .environment(ScriptureStore())
    }
}

// The same documents can be published as support pages. Keep them available offline.
enum OrthodoxInfoPage: String, CaseIterable {
    case privacy = "PrivacyPolicy"
    case support = "Support"

    var title: String { self == .privacy ? "Πολιτική απορρήτου" : "Υποστήριξη" }
    var symbol: String { self == .privacy ? "hand.raised" : "questionmark.circle" }

    func paragraphs(english: Bool) -> [String] {
        let resource = rawValue + (english ? "-en" : "")
        guard let url = Bundle.main.url(forResource: resource, withExtension: "md"),
              let document = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return document.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("# ") }
    }
}

struct OrthodoxInfoView: View {
    let page: OrthodoxInfoPage
    private let greekText: [String]
    #if GREEK_ONLY
    private var english: Bool { false }
    private var paragraphs: [String] { greekText }
    #else
    private let englishText: [String]
    @Environment(\.locale) private var locale
    @State private var englishOverride: Bool?
    private var english: Bool { englishOverride ?? locale.isOrthodoxEnglish }
    private var paragraphs: [String] { english ? englishText : greekText }
    #endif
    @AppStorage(AthosVideoAccess.key) private var videoAllowed = false
    @State private var justRevoked = false

    init(page: OrthodoxInfoPage) {
        self.page = page
        greekText = page.paragraphs(english: false)
        #if !GREEK_ONLY
        englishText = page.paragraphs(english: true)
        #endif
    }

    private var online: URL {
        let path = page == .privacy ? "privacy/" : ""
        return URL(string: "https://p3troskallinicou.github.io/orthodoxplusapp/" + path + (english ? "#en" : "#el"))!
    }

    var body: some View {
        VStack(spacing: 0) {
            #if !GREEK_ONLY
            Picker(english ? "Language" : "Γλώσσα", selection: Binding(get: { english }, set: { englishOverride = $0 })) {
                Text(verbatim: "Ελληνικά").tag(false)
                Text(verbatim: "English").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 620)
            .padding(.horizontal, KSpace.gutter).padding(.vertical, 10)
            .accessibilityIdentifier("orthodox.info.language")
            #endif
            Group {
                if page == .support {
                    SupportGuide(paragraphs: paragraphs, english: english, online: online)
                } else {
                    document
                }
            }
            .id(english)
            .environment(\.locale, Locale(identifier: english ? "en" : "el_GR"))
        }
        .foregroundStyle(Paper.ink).background(Paper.bg.ignoresSafeArea())
        .tint(Gild.accentForeground)
        .navigationTitle(english ? (page == .privacy ? "Privacy Policy" : "Support") : page.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private var document: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                Link(destination: online) {
                    Label(english ? "View privacy policy online" : "Πολιτική απορρήτου στο διαδίκτυο",
                          systemImage: "arrow.up.right.square")
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("orthodox.privacy.online")
                if videoAllowed {
                    Button(english ? "Withdraw YouTube consent" : "Ανάκληση συγκατάθεσης για το YouTube") {
                        videoAllowed = false
                        justRevoked = true
                    }
                    .frame(minHeight: 44).accessibilityIdentifier("athos.youtube.revoke")
                } else if justRevoked {
                    Label(english ? "YouTube is now off." : "Το YouTube απενεργοποιήθηκε.", systemImage: "checkmark.circle")
                        .font(.subheadline)
                }
                ForEach(paragraphs, id: \.self) { paragraph in
                    if paragraph.hasPrefix("## ") {
                        Text(paragraph.dropFirst(3)).font(.title3.bold())
                            .padding(.top, 8).accessibilityAddTraits(.isHeader)
                    } else if let address = OrthodoxEmailContact.address(in: paragraph) {
                        OrthodoxEmailContact(address: address, english: english)
                    } else {
                        Text(LocalizedStringKey(paragraph))
                            .lineSpacing(4).textSelection(.enabled)
                    }
                }
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(.horizontal, KSpace.gutter).padding(.vertical, 22).padding(.bottom, 66)
        }
    }
}

private struct SupportGuide: View {
    struct Topic: Identifiable {
        let question: String
        let answer: String
        var id: String { question }
    }

    struct Section: Identifiable {
        let title: String
        var topics: [Topic] = []
        var id: String { title }
    }

    private let intro: String
    private let address: String?
    private let sections: [Section]
    private let english: Bool
    private let online: URL
    @State private var search = ""
    @FocusState private var searching: Bool

    init(paragraphs: [String], english: Bool, online: URL) {
        self.english = english
        self.online = online
        intro = paragraphs.first ?? ""
        address = paragraphs.compactMap(OrthodoxEmailContact.address(in:)).first
        var groups: [Section] = []
        for (index, line) in paragraphs.enumerated() {
            if line.hasPrefix("## ") {
                groups.append(Section(title: String(line.dropFirst(3))))
            } else if line.hasPrefix("### "), !groups.isEmpty, index + 1 < paragraphs.count {
                groups[groups.count - 1].topics.append(Topic(question: String(line.dropFirst(4)),
                                                             answer: paragraphs[index + 1]))
            }
        }
        sections = groups
    }

    private var matches: [Section] {
        let words = search.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return sections }
        return sections.compactMap { group in
            let topics = group.topics.filter { topic in
                let text = group.title + " " + topic.question + " " + topic.answer
                return words.allSatisfy { text.localizedStandardContains(String($0)) }
            }
            return topics.isEmpty ? nil : Section(title: group.title, topics: topics)
        }
    }

    var body: some View {
        let groups = matches
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if search.isEmpty {
                    Text(intro).font(.subheadline).foregroundStyle(Paper.inkSoft)
                }
                if groups.isEmpty {
                    ContentUnavailableView {
                        Label(english ? "No topics found" : "Δεν βρέθηκε θέμα", systemImage: "magnifyingglass")
                    } description: {
                        Text(english ? "Try another word or email us." : "Δοκίμασε άλλη λέξη ή γράψε μας.")
                    }
                }
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        YouSectionHeading(title: group.title)
                        VStack(spacing: 0) {
                            ForEach(group.topics) { topic in
                                if topic.id != group.topics.first?.id { Divider() }
                                DisclosureGroup {
                                    Text(topic.answer)
                                        .font(.subheadline).foregroundStyle(Paper.inkSoft)
                                        .lineSpacing(4).textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.bottom, 14)
                                } label: {
                                    Text(topic.question)
                                        .font(.body.weight(.medium)).foregroundStyle(Paper.ink)
                                        .multilineTextAlignment(.leading)
                                        .padding(.vertical, 13).frame(minHeight: 50)
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                .simultaneousGesture(TapGesture().onEnded { searching = false })
                            }
                        }
                        .padding(.horizontal, 16).modifier(YouCardSurface())
                    }
                }
                if let address { OrthodoxEmailContact(address: address, english: english) }
                Link(destination: online) {
                    Label(english ? "View support online" : "Υποστήριξη στο διαδίκτυο", systemImage: "arrow.up.right.square")
                        .frame(minHeight: 44)
                }
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(.horizontal, KSpace.gutter).padding(.top, 16).padding(.bottom, 96)
        }
        .scrollDismissesKeyboard(.interactively)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text(english ? "Search help" : "Αναζήτηση βοήθειας"))
        .searchFocused($searching)
    }
}

private struct OrthodoxEmailContact: View {
    let address: String
    let english: Bool
    @Environment(\.openURL) private var openURL
    @State private var mailUnavailable = false
    @State private var copied = false

    // Keep the address identical to the one published in the web documents.
    static func address(in paragraph: String) -> String? {
        guard paragraph.hasPrefix("["), let end = paragraph.firstIndex(of: "]") else { return nil }
        let address = String(paragraph[paragraph.index(after: paragraph.startIndex)..<end])
        guard paragraph == "[\(address)](mailto:\(address))", address.contains("@") else { return nil }
        return address
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: address)
                .font(.headline)
                .foregroundStyle(Gild.accentForeground)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 22) { actions }
                VStack(alignment: .leading, spacing: 0) { actions }
            }
            .font(.subheadline.weight(.medium))
            .buttonStyle(.borderless)
            if mailUnavailable {
                Text(english ? "Copy the address and use your preferred email app." : "Αντίγραψε τη διεύθυνση και χρησιμοποίησέ τη στην εφαρμογή ηλεκτρονικής αλληλογραφίας που προτιμάς.")
                    .font(.footnote)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Gild.accentForeground.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    @ViewBuilder private var actions: some View {
        Button {
            guard let url = URL(string: "mailto:\(address)") else { mailUnavailable = true; return }
            openURL(url) { accepted in mailUnavailable = !accepted }
        } label: {
            Label(english ? "New email" : "Νέο μήνυμα", systemImage: "envelope").frame(minHeight: 44)
        }
        .accessibilityIdentifier("support.email")
        Button {
            UIPasteboard.general.string = address
            copied = true
        } label: {
            Label(english ? (copied ? "Copied" : "Copy") : (copied ? "Αντιγράφηκε" : "Αντιγραφή"),
                  systemImage: copied ? "checkmark" : "doc.on.doc")
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("support.copy")
    }
}
