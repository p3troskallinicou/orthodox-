//
//  AthosAudioView.swift
//  Klimax
//
//  A cinematic home for the existing spoken-word catalogue.
//

import SwiftUI

enum AthosMediaMode: String, CaseIterable, Identifiable {
    case television
    case audio

    var id: String { rawValue }

    var title: String {
        switch self {
        case .television: "Athos TV"
        case .audio: "Athos Audio"
        }
    }

    var symbol: String {
        switch self {
        case .television: "play.tv.fill"
        case .audio: "waveform"
        }
    }
}

struct AthosMediaBrandMenu: View {
    @Binding var selection: AthosMediaMode
    var foreground: Color = .primary
    var condensed = false

    var body: some View {
        Menu {
            ForEach(AthosMediaMode.allCases) { mode in
                Button {
                    selection = mode
                } label: {
                    Label(LocalizedStringKey(mode.title), systemImage: selection == mode ? "checkmark" : mode.symbol)
                }
            }
        } label: {
            HStack(spacing: 5) {
                AthosMediaWordmark(mode: selection, foreground: foreground, condensed: condensed)

                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(foreground.opacity(0.7))
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Text(LocalizedStringKey(selection.title))), αλλαγή μέσου")
    }
}

private struct AthosMediaWordmark: View {
    let mode: AthosMediaMode
    let foreground: Color
    let condensed: Bool

    var body: some View {
        Text(LocalizedStringKey(mode.title))
            .font(.system(size: condensed ? 26 : 34, weight: .heavy))
            .tracking(-1)
            .foregroundStyle(foreground)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .accessibilityHidden(true)
    }
}

// Build once when catalogue content changes, never during a card transition.
struct AthosAudioCatalogueIndex {
    let subjects: [Subject]
    let episodes: [Homily]
    let playable: [Homily]
    let shortEpisodes: [Homily]
    let speakers: [AthosAudioSpeaker]
    var audioSpeakers: [AthosAudioSpeaker] { speakers.filter { !$0.episodes.isEmpty } }

    init(subjects: [Subject] = []) {
        self.subjects = subjects.compactMap { subject in
            let audio = subject.episodes.filter { !$0.isVideo }
            return audio.isEmpty ? nil : Subject(id: subject.id, episodes: audio)
        }
        episodes = self.subjects.flatMap(\.episodes)
        playable = episodes.filter(\.isAudioAvailable).sorted { $0.id < $1.id }
        shortEpisodes = Array(playable.filter {
            $0.isShort == true || (($0.durationSeconds ?? 0) > 0 && ($0.durationSeconds ?? 0) <= 900)
        }.prefix(10))
        // Empty startup state must not synchronously initialize the TV corpus.
        speakers = subjects.isEmpty ? [] : AthosAudioSpeakerCatalog.profiles(from: episodes)
    }
}

struct AthosAudioView: View {
    @Environment(\.guidedAudio) private var tour

    @ObservedObject private var store = HomilyStore.shared
    // This screen issues playback commands but does not display the playback clock.
    // Keep clock updates confined to the player and mini-player.
    private let player = HomilyPlayer.shared
    @State private var selectedSpeaker: AthosAudioSpeaker?
    @State private var lastListened = LastListened.load()
    @Binding var browseSection: String

    private var audioSubjects: [Subject] { store.audioIndex.subjects }
    private var allEpisodes: [Homily] { store.audioIndex.episodes }
    private var playableEpisodes: [Homily] { store.audioIndex.playable }
    private var speakerProfiles: [AthosAudioSpeaker] { store.audioIndex.audioSpeakers }

    private var listeningSelection: [Homily] {
        let episodes = playableEpisodes
        guard !episodes.isEmpty else { return [] }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        let start = day % episodes.count
        return (0..<min(10, episodes.count)).map { episodes[(start + ($0 * 17)) % episodes.count] }
    }

    private var shortEpisodes: [Homily] { store.audioIndex.shortEpisodes }

    private var editorialEpisodes: [Homily] {
        let items = listeningSelection
        var seen = Set<String>()
        return Array(items.filter { seen.insert($0.id).inserted }.prefix(6))
    }

    var body: some View {
        ScrollViewReader { reader in
            catalogue
                .onChange(of: editorialEpisodes.first?.id, initial: true) { _, id in
                    if tour != nil, id != nil {
                        reader.scrollTo("athos.editorial", anchor: .center)
                    }
                }
        }
            .background { AthosPodcastStyle.background.ignoresSafeArea() }
            .task {
                if tour != nil { await store.loadLocalIfNeeded() }
                else { await store.load() }
            }
            .onAppear {
                lastListened = LastListened.load()
            }
            .onReceive(player.$current.compactMap { $0 }) { episode in
                lastListened = .init(homily: episode, context: episode.subject)
            }
            .navigationDestination(item: $selectedSpeaker) { speaker in
                AthosAudioSpeakerProfileView(speaker: speaker)
            }
    }

    private var catalogue: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 30) {
                switch browseSection {
                case "Λήψεις":
                    AthosDownloadsShelf()
                case _ where store.isLoading && allEpisodes.isEmpty:
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                case _ where allEpisodes.isEmpty:
                    ContentUnavailableView {
                        Label("Athos Audio", systemImage: "waveform")
                    } description: {
                        Text(LocalizedStringKey(store.errorText ?? "Δεν βρέθηκαν διαθέσιμες ομιλίες."))
                    } actions: {
                        Button("Δοκιμή ξανά") { Task { await store.load() } }
                        Button("Άνοιγμα λήψεων") { browseSection = "Λήψεις" }
                    }
                case "Ανακάλυψε":
                    if let snapshot = lastListened,
                       let episode = allEpisodes.first(where: { $0.id == snapshot.homily.id }) {
                        AthosAudioContinueCard(snapshot: .init(homily: episode, context: snapshot.context)) {
                            play(episode, context: episode.subject)
                        }
                    }
                    if !editorialEpisodes.isEmpty {
                        AthosAudioEditorialShelf(episodes: editorialEpisodes, subjects: audioSubjects, speakers: speakerProfiles) {
                            play($0, context: $0.subject)
                        }
                        .id("athos.editorial")
                    }
                    if !audioSubjects.isEmpty {
                        AthosAudioSeriesSection(subjects: audioSubjects, speakers: speakerProfiles,
                                                onShowAll: { browseSection = "Θέματα" })
                    }
                    AthosCatalogueBanner(mode: .audio)

                    if !shortEpisodes.isEmpty {
                        AthosAudioEpisodeShelf(title: "Μικρές αφορμές για σκέψη", episodes: shortEpisodes,
                            onPlay: { play($0, context: $0.subject) })
                    }
                    if !speakerProfiles.isEmpty {
                        AthosAudioSpeakersSection(speakers: speakerProfiles,
                            onSelect: { selectedSpeaker = $0 }, onShowAll: { browseSection = "Ομιλητές" })
                    }
                case "Θέματα":
                    AthosAudioSeriesSection(subjects: audioSubjects, speakers: speakerProfiles, expanded: true)
                case "Αγαπημένα":
                    AthosAudioFavoritesShelf(episodes: allEpisodes, speakers: speakerProfiles)
                default:
                    AthosSpeakerGrid(speakers: speakerProfiles) { selectedSpeaker = $0 }
                }
            }
            .padding(.top, 126).padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .id(browseSection)
    }

    private func play(_ episode: Homily, context: String) {
        let subjectEpisodes = audioSubjects
            .first(where: { $0.name == context })?
            .episodes ?? []
        let upcoming = Array(
            subjectEpisodes
                .drop(while: { $0.id != episode.id })
                .dropFirst()
                .filter(\.isAudioAvailable)
        )
        player.present(episode, context: context, upNext: upcoming)
        lastListened = LastListened.load()
    }
}

enum AthosAudioPage: Hashable {
    // A repeat tap in the player must refocus the same track after scrolling away.
    case subject(String, episodeID: String, visit: UUID? = nil)
    case speaker(String)
}

/// A Home Screen launch may precede the catalogue load. Keep the tapped
/// recording available offline, even if a refresh no longer lists it.
struct AthosAudioPageView: View {
    let page: AthosAudioPage
    @ObservedObject private var store = HomilyStore.shared
    @ObservedObject private var connection = AthosConnection.shared
    @State private var original = HomilyPlayer.shared.current

    private func includingOriginal(_ episodes: [Homily], matching: (Homily) -> Bool) -> [Homily] {
        guard let original, matching(original), !episodes.contains(original) else { return episodes }
        return [original] + episodes
    }

    var body: some View {
        let index = store.audioIndex
        Group {
            switch page {
            case .subject(let title, let id, _) where connection.isOffline:
                AthosDownloadedAlbum(title: title, focusID: id)
                    .id(page)
            case .subject(let title, let id, _):
                let recordings = index.subjects.first { $0.id == title }?.episodes ?? []
                AthosAudioSubjectView(title: title, episodes: includingOriginal(recordings) { $0.subject == title },
                                      speakers: index.speakers, focusID: index.subjects.isEmpty ? nil : id)
                    .id(page)
            case .speaker(let name) where connection.isOffline:
                AthosSavedAudio { saved in
                    let recordings = saved.filter { $0.speakerNames.contains(name) }
                    if recordings.isEmpty {
                        ContentUnavailableView("Εκτός σύνδεσης", systemImage: "wifi.slash",
                            description: Text("Δεν έχεις κατεβάσει ομιλίες από αυτόν τον ομιλητή."))
                            .toolbar(.visible, for: .navigationBar)
                    } else {
                        AthosAudioSpeakerProfileView(speaker: .init(name: name, episodes: recordings, videos: []))
                    }
                }
            case .speaker(let name):
                if let profile = index.speakers.first(where: { $0.name == name }) {
                    AthosAudioSpeakerProfileView(speaker: profile)
                } else {
                    // A recording credit can exist without a directory portrait.
                    let recordings = index.episodes.filter { $0.speakerNames.contains(name) }
                    let episodes = includingOriginal(recordings) { $0.speakerNames.contains(name) }
                    AthosAudioSpeakerProfileView(speaker: .init(name: name, episodes: episodes, videos: []))
                }
            }
        }
        .task { await store.loadLocalIfNeeded() }
    }
}

/// A direct link opens the same shelf as the Audio tab, even before the catalogue has loaded.
struct AthosAudioDownloadsView: View {
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 30) {
                AthosDownloadsShelf()
            }
            .padding(.top, 20).padding(.bottom, 120)
        }
        .background(AthosPodcastStyle.background.ignoresSafeArea())
        .navigationTitle("Λήψεις").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

/// Both the grid and the open album follow changes to the saved files. Never
/// wait for a remote refresh to display a downloaded recording.
private struct AthosSavedAudio<Content: View>: View {
    @ObservedObject private var store = HomilyStore.shared
    @ObservedObject private var downloads = HomilyDownloads.shared
    @State private var checkedCatalogue = false
    @ViewBuilder let content: ([Homily]) -> Content

    var body: some View {
        let saved = downloads.downloadedEpisodes(in: store.audioIndex.episodes)
        Group {
            if saved.isEmpty && !downloads.savedFiles.isEmpty && !checkedCatalogue {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
            } else {
                content(saved)
            }
        }
        .task {
            await store.loadLocalIfNeeded()
            checkedCatalogue = true
        }
    }
}

struct AthosDownloadsShelf: View {
    @Environment(\.locale) private var locale
    @Namespace private var zoom
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        AthosSavedAudio { episodes in
            if episodes.isEmpty {
                ContentUnavailableView("Δεν έχεις λήψεις", systemImage: "arrow.down.circle",
                    description: Text("Πάτησε το βέλος δίπλα σε μια ομιλία για να την ακούσεις χωρίς σύνδεση."))
            } else {
                let albums = Dictionary(grouping: episodes, by: \.subject)
                let titles = albums.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Οι λήψεις μου").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 8)
                        Text(locale.athosTalkCount(episodes.count)).font(.subheadline)
                            .foregroundStyle(AthosPodcastStyle.secondary)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 260 : 145),
                                                 spacing: 14, alignment: .top)], spacing: 22) {
                        ForEach(titles, id: \.self) { title in
                            album(title, count: albums[title]?.count ?? 0)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private func album(_ title: String, count: Int) -> some View {
        let countLabel = count == 1 ? locale.orthodox("1 λήψη") : String(format: locale.orthodox("%lld λήψεις"), count)
        return NavigationLink {
            AthosDownloadedAlbum(title: title)
                .cardZoom(from: title, in: zoom)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                AthosPodcastCover(title: title, showsTitle: false, fades: false)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Text(title.interfaceGreek).font(.subheadline.weight(.semibold))
                    .foregroundStyle(Paper.ink).lineLimit(2, reservesSpace: true)
                Label(countLabel, systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.medium)).foregroundStyle(Gild.accentForeground)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardZoomSource(title, in: zoom)
        .accessibilityLabel("\(title.interfaceGreek), \(countLabel)")
        .accessibilityHint("Άνοιγμα αποθηκευμένων ομιλιών")
        .accessibilityIdentifier("athos.downloads.album.\(title)")
    }
}

struct AthosDownloadedAlbum: View {
    let title: String
    var focusID: String? = nil

    var body: some View {
        AthosSavedAudio { saved in
            let episodes = saved.filter { $0.subject == title }
            if episodes.isEmpty {
                ContentUnavailableView("Δεν υπάρχουν λήψεις", systemImage: "arrow.down.circle",
                    description: Text("Δεν υπάρχουν αποθηκευμένες ομιλίες σε αυτό το θέμα."))
                    .navigationTitle(title.interfaceGreek)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
            } else {
                AthosAudioSubjectView(title: title, episodes: episodes,
                    speakers: AthosAudioSpeakerCatalog.profiles(from: saved, videos: []), focusID: focusID)
            }
        }
    }
}

struct AthosMediaRiseModifier<Trigger: Equatable>: ViewModifier {
    let order: Int
    let trigger: Trigger

    @State private var isSettled = false

    func body(content: Content) -> some View {
        content
            .opacity(isSettled ? 1 : 0)
            .offset(y: isSettled ? 0 : 34)
            .onAppear(perform: animateIntoPlace)
            .onChange(of: trigger) { _, _ in
                isSettled = false
                animateIntoPlace()
            }
            .onDisappear {
                isSettled = false
            }
    }

    private func animateIntoPlace() {
        guard !isSettled else { return }
        withAnimation(
            .spring(response: 0.54, dampingFraction: 0.90)
                .delay(Double(min(order, 6)) * 0.075)
        ) {
            isSettled = true
        }
    }
}

extension View {
    func athosMediaRise<Trigger: Equatable>(
        order: Int,
        trigger: Trigger
    ) -> some View {
        modifier(AthosMediaRiseModifier(order: order, trigger: trigger))
    }
}

enum AthosAudioPalette {
    static let background = AthosPalette.background
    static let elevated = AthosPalette.elevated
    static let panel = AthosPalette.panel
    static let line = AthosPalette.hairline
    static let gold = AthosPalette.gold
    static let secondary = AthosPalette.secondaryText
}

private struct AthosAudioEditorialShelf: View {
    let episodes: [Homily]
    let subjects: [Subject]
    let speakers: [AthosAudioSpeaker]
    @Namespace private var zoom
    let onPlay: (Homily) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AthosSectionHeading(title: "Άκου κάτι που μένει").padding(.horizontal, 20)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(episodes) { episode in
                        if let topic = subjects.first(where: { $0.id == episode.subject }) {
                            AthosAudioEditorialCard(episode: episode, topic: topic, speakers: speakers, zoom: zoom, isFirst: episode.id == episodes.first?.id) {
                                onPlay(episode)
                            }
                            .containerRelativeFrame(.horizontal) { width, _ in min(310, width * 0.76) }
                        }
                    }
                }.scrollTargetLayout()
            }
            .contentMargins(.horizontal, 20, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
        }
    }
}

private struct AthosCreditLink<Label: View>: View {
    let episode: Homily
    @ViewBuilder let label: () -> Label

    var body: some View {
        if let first = episode.speakerNames.first {
            if episode.speakerNames.count == 1 {
                NavigationLink(value: AthosAudioPage.speaker(first), label: label)
                    .accessibilityHint("Άνοιγμα σελίδας ομιλητή")
            } else {
                Menu {
                    ForEach(episode.speakerNames, id: \.self) { name in
                        NavigationLink(name.interfaceGreek, value: AthosAudioPage.speaker(name))
                    }
                } label: { label() }
            }
        } else {
            label()
        }
    }
}

private struct AthosAudioEditorialCard: View {
    @Environment(\.guidedAudio) private var tour
    let episode: Homily
    let topic: Subject
    let speakers: [AthosAudioSpeaker]
    let zoom: Namespace.ID
    let isFirst: Bool
    let onPlay: () -> Void
    private var tone: Color { AthosPodcastStyle.tone(for: AthosAudioCoverLibrary.assetName(for: episode.subject)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink {
                AthosAudioSubjectView(title: topic.name, episodes: topic.episodes, speakers: speakers)
                    .cardZoom(from: episode.id, in: zoom)
            } label: {
                VStack(alignment: .leading, spacing: 18) {
                    AthosPodcastCover(title: episode.subject, showsTitle: false, fades: false)
                        .aspectRatio(1.25, contentMode: .fit)
                        .overlay(alignment: .topLeading) {
                            Label("ATHOS AUDIO", systemImage: "waveform")
                                .font(.system(size: 9, weight: .bold)).tracking(1)
                                .padding(.horizontal, 10).padding(.vertical, 7)
                                .background(.black.opacity(0.32), in: Capsule())
                                .foregroundStyle(.white).padding(14)
                        }
                    Text(episode.subject.interfaceGreek.uppercased())
                        .font(.system(size: 9, weight: .bold)).tracking(1.3)
                        .foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                        .padding(.horizontal, 18)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .cardZoomSource(episode.id, in: zoom)
            .accessibilityLabel(episode.subject.interfaceGreek)
            .accessibilityHint("Άνοιγμα θέματος")
            VStack(alignment: .leading, spacing: 8) {
                NavigationLink(value: AthosAudioPage.subject(episode.subject, episodeID: episode.id)) {
                    Text(episode.title).font(.system(size: 19, weight: .semibold))
                        .lineLimit(3, reservesSpace: true).foregroundStyle(.white)
                        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                if let byline = episode.speakerByline {
                    AthosCreditLink(episode: episode) {
                        HStack(spacing: 8) {
                            AthosSpeakerPortraits(episode: episode, size: 30)
                            Text(byline).font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white.opacity(0.9)).lineLimit(2)
                        }
                        .multilineTextAlignment(.leading).frame(minHeight: 38)
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                HStack {
                    Button(action: onPlay) {
                        AthosPlaybackPill(id: episode.id, duration: Double(episode.durationSeconds ?? 0), surface: .white.opacity(0.96))
                            .environment(\.colorScheme, .light)
                    }.buttonStyle(.plain)
                    Spacer(minLength: 0)
                    HomilyDownloadButton(homily: episode, tint: .white)
                    Menu {
                        Button("Αναπαραγωγή", systemImage: "play.fill", action: onPlay)
                            .disabled(tour != nil)
                        Button("Επόμενο στην ουρά", systemImage: "text.line.first.and.arrowtriangle.forward") { HomilyPlayer.shared.playNext(episode) }
                            .disabled(tour != nil)
                        Button("Προσθήκη στην ουρά", systemImage: "text.append") {
                            if let tour { tour.queued = true }
                            else { HomilyPlayer.shared.addToQueue(episode) }
                        }
                    } label: {
                        Image(systemName: "ellipsis").font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8)).frame(width: 44, height: 44)
                    }.accessibilityLabel("Επιλογές ομιλίας")
                    .guideFocus(isFirst && tour?.queued == false, radius: 23)
                    .guideCue(isFirst && tour?.queued == false ? "Πάτησε τις τρεις τελείες και διάλεξε «Προσθήκη στην ουρά». Η δοκιμή δεν αλλάζει την ουρά σου." : nil)
                }.padding(.top, 4)
            }.padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 18)
        }
        .background(tone)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

private struct AthosAudioContinueCard: View {
    let snapshot: LastListened.Snapshot
    let onPlay: () -> Void

    private var progress: Double {
        PlaybackProgress.fraction(
            for: snapshot.homily.id,
            duration: snapshot.homily.durationSeconds
        )
    }

    var body: some View {
        if MediaProgress.shared.resumeSeconds(for: snapshot.homily.id) > 0 {
            VStack(alignment: .leading, spacing: 12) {
                Text("Συνέχισε την ακρόαση")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(AthosPalette.ink)
                    .padding(.horizontal, 18)

                HStack(spacing: 15) {
                    NavigationLink(value: AthosAudioPage.subject(snapshot.homily.subject, episodeID: snapshot.homily.id)) {
                        AthosAudioArtwork(
                            title: snapshot.homily.subject,
                            prominent: false,
                            showsTitle: false
                        )
                        .frame(width: 68, height: 68)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }.accessibilityLabel(snapshot.homily.subject.interfaceGreek)
                    VStack(alignment: .leading, spacing: 5) {
                        NavigationLink(value: AthosAudioPage.subject(snapshot.homily.subject, episodeID: snapshot.homily.id)) {
                            Text(snapshot.homily.title)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(AthosPalette.ink)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }

                        AthosCreditLink(episode: snapshot.homily) {
                            Text(snapshot.homily.speakerByline ?? snapshot.context.interfaceGreek)
                                .font(.caption)
                                .foregroundStyle(AthosAudioPalette.secondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .frame(minHeight: 30).contentShape(Rectangle())
                        }

                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(AthosPalette.hairline)
                                Capsule()
                                    .fill(AthosAudioPalette.gold)
                                    .frame(width: max(4, geometry.size.width * progress))
                            }
                        }
                        .frame(height: 3)
                    }

                    Button(action: onPlay) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AthosPalette.onAccent)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(AthosAudioPalette.gold))
                    }.accessibilityLabel("Συνέχεια ακρόασης")
                }
                .padding(16)
                .background(
                    Paper.card,
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(AthosAudioPalette.line.opacity(0.42), lineWidth: 0.8)
                )
                .buttonStyle(.plain)
                .padding(.horizontal, 18)
            }
        }
    }
}

private struct AthosAudioEpisodeShelf: View {
    let title: String
    let episodes: [Homily]
    let onPlay: (Homily) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(LocalizedStringKey(title))
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(AthosPalette.ink)
                .padding(.horizontal, 18)

            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(episodes) { episode in
                        VStack(alignment: .leading, spacing: 0) {
                            Button { onPlay(episode) } label: {
                                VStack(alignment: .leading, spacing: 9) {
                                    AthosAudioArtwork(
                                        title: episode.subject,
                                        prominent: false
                                    )
                                    .frame(width: 164, height: 164)
                                    .mediaProgressRow(id: episode.id, duration: Double(episode.durationSeconds ?? 0))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                    Text(episode.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(AthosPalette.ink)
                                        .lineLimit(2, reservesSpace: true)
                                        .multilineTextAlignment(.leading)
                                        .frame(width: 164, alignment: .leading)
                                    if let byline = episode.speakerByline {
                                        Text(byline).font(.caption)
                                            .foregroundStyle(AthosAudioPalette.secondary)
                                            .lineLimit(2, reservesSpace: true)
                                            .multilineTextAlignment(.leading)
                                    }
                                }
                            }
                            .buttonStyle(.plain)

                            HStack(spacing: 0) {
                                if let duration = episode.durationSeconds {
                                    Text(timeLabel(Double(duration)))
                                        .font(.caption)
                                        .foregroundStyle(AthosAudioPalette.secondary)
                                }
                                Spacer(minLength: 0)
                                HomilyDownloadButton(homily: episode, tint: Gild.accentForeground)
                            }
                        }
                        .frame(width: 164)
                    }
                }
                .padding(.horizontal, 18)
            }
            .scrollIndicators(.hidden)
        }
    }

}

struct AthosAudioSeriesSection: View {
    @Environment(\.locale) private var locale
    let subjects: [Subject]
    let speakers: [AthosAudioSpeaker]
    var expanded = false
    var onShowAll: (() -> Void)? = nil
    var sourceSpeaker: String? = nil
    @Namespace private var zoom
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                AthosSectionHeading(title: "Ανά θέμα", action: onShowAll)
                if expanded {
                    Spacer()
                    Text("\(subjects.count)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
            }.padding(.horizontal, 20)
            if expanded {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 260 : 145), spacing: 14, alignment: .top)], alignment: .leading, spacing: 22) {
                    ForEach(subjects) { subject in topic(subject) }
                }.padding(.horizontal, 20)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(subjects) { subject in topic(subject).frame(width: 166) }
                    }.padding(.horizontal, 20).scrollTargetLayout()
                }.scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
            }
        }
    }

    private func topic(_ subject: Subject) -> some View {
        NavigationLink {
            AthosAudioSubjectView(title: subject.name, episodes: subject.episodes,
                                  speakers: speakers, sourceSpeaker: sourceSpeaker)
                .cardZoom(from: subject.id, in: zoom)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                AthosPodcastCover(title: subject.name, showsTitle: false, fades: false)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                Text(subject.name.interfaceGreek).font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Paper.ink).lineLimit(2, reservesSpace: true)
                Text("\(locale.athosTalkCount(subject.episodes.count))")
                    .font(.system(size: 12)).foregroundStyle(Paper.inkMute)
            }.frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardZoomSource(subject.id, in: zoom)
        .accessibilityHint("Άνοιγμα θέματος")
        .accessibilityLabel("\(subject.name.interfaceGreek), \(locale.athosTalkCount(subject.episodes.count))")
    }
}

struct AthosAudioArtwork: View {
    let title: String
    let prominent: Bool
    var showsTitle = true

    var body: some View {
        GeometryReader { geometry in
        ZStack(alignment: .leading) {
            PreparedCardArtwork(AthosAudioCoverLibrary.assetName(for: title)) {
                $0.resizable().interpolation(.high).scaledToFill()
            }
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)

            LinearGradient(
                colors: [
                    Color(red: 0.99, green: 0.97, blue: 0.91)
                        .opacity(prominent ? 0.78 : 0.70),
                    Color(red: 0.99, green: 0.97, blue: 0.91)
                        .opacity(prominent ? 0.30 : 0.22),
                    Color.clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            if showsTitle {
                VStack(alignment: .leading, spacing: 7) {
                    Text("ATHOS AUDIO")
                        .font(.system(size: prominent ? 9 : 7, weight: .bold))
                        .tracking(prominent ? 2.5 : 1.8)
                        .foregroundStyle(Color(red: 0.52, green: 0.39, blue: 0.12))

                    Text(title.interfaceGreek)
                        .font(.system(
                            size: prominent ? 22 : 13,
                            weight: .semibold,
                            design: .serif
                        ))
                        .foregroundStyle(Color(red: 0.14, green: 0.14, blue: 0.13))
                        .lineLimit(prominent ? 3 : 2)
                        .minimumScaleFactor(0.72)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: prominent ? 190 : 112, alignment: .leading)
                }
                .padding(prominent ? 18 : 12)
            }
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .clipped()
        }
    }
}

enum AthosAudioCoverLibrary {
    static func assetName(for topic: String) -> String {
        switch topic {
        case "Πνευματικὴ ζωὴ & ἀγώνας":
            "AthosAudioCoverSpiritualLife"
        case "Πνευματικὸς πόλεμος":
            "AthosAudioCoverSpiritualWar"
        case "Μετάνοια, πένθος & ταπείνωση":
            "AthosAudioCoverRepentance"
        case "Προσευχή":
            "AthosAudioCoverPrayer"
        case "Πάθη & λογισμοί":
            "AthosAudioCoverThoughts"
        case "Ἀρετὲς & καρποὶ τοῦ Πνεύματος":
            "AthosAudioCoverVirtues"
        case "Αὐτογνωσία":
            "AthosAudioCoverSelfKnowledge"
        case "Οἱ Δέκα Ἐντολές":
            "AthosAudioCoverCommandments"
        case "Οἱ Μακαρισμοί":
            "AthosAudioCoverBeatitudes"
        case "Πίστη & σχέση μὲ τὸν Θεό":
            "AthosAudioCoverSpiritualLife"
        case "Θεία χάρις & πνευματικὰ χαρίσματα":
            "AthosAudioCoverTheology"
        case "Διάκριση & πνευματικὴ σοφία":
            "AthosAudioCoverSelfKnowledge"
        case "Θεολογία & ἀνθρωπολογία":
            "AthosAudioCoverTheology"
        case "Μυστήρια & Ἐκκλησία":
            "AthosAudioCoverChurch"
        case "Δεσποτικὲς ἑορτὲς & Τριῴδιο":
            "AthosAudioCoverFeasts"
        case "Ἑρμηνεία τῆς Ἀποκαλύψεως":
            "AthosAudioCoverApocalypse"
        case "Παναγία, Ἅγιοι & βίοι":
            "AthosAudioCoverSaints"
        case "Γάμος & οἰκογένεια":
            "AthosAudioCoverMarriage"
        case "Νέοι & παιδεία":
            "AthosAudioCoverModernWorld"
        case "Σύγχρονος κόσμος & κοινωνία":
            "AthosAudioCoverModernWorld"
        case "Θλίψεις & δοκιμασίες":
            "AthosAudioCoverTrials"
        case "Θάνατος & αἰώνια ζωή":
            "AthosAudioCoverTrials"
        case "Νηστεία & πνευματικὴ ἄσκηση":
            "AthosAudioCoverSpiritualWar"
        case "Ὀρθόδοξη πίστη & ὁμολογία":
            "AthosAudioCoverChurch"
        case "Ἐρωτήσεις & πνευματικοὶ διάλογοι":
            "AthosAudioCoverThoughts"
        case "Ἁγία Γραφὴ & ἑρμηνεία":
            "AthosAudioCoverTheology"
        case "Ἀκολουθίες & λατρεία":
            "AthosAudioCoverChurch"
        case "Βυζαντινὴ μουσικὴ & ψαλμωδία":
            "AthosAudioCoverPrayer"
        case "Χιοῦμορ (σύντομα κλιπ)":
            "AthosAudioCoverHumor"
        default:
            "AthosAudioCoverSpiritualLife"
        }
    }
}

private struct AthosAudioSubjectView: View {
    @Environment(\.locale) private var locale
    let title: String
    let episodes: [Homily]
    let speakers: [AthosAudioSpeaker]
    var sourceSpeaker: String? = nil
    var focusID: String? = nil
    @State private var didFocus = false
    @Environment(\.dismiss) private var dismiss
    private let player = HomilyPlayer.shared
    @State private var selectedSpeaker: AthosAudioSpeaker?
    @State private var filter: AthosEpisodeFilter = .all
    @State private var reversed = false
    @State private var overEpisodes = false
    @State private var toolbarBottomY: CGFloat = 0
    @State private var scrollFrame: CGRect = .zero
    @State private var headingHeight: CGFloat = 70
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var tone: Color { AthosPodcastStyle.tone(for: AthosAudioCoverLibrary.assetName(for: title)) }
    private var visibleEpisodes: [Homily] {
        let matching = episodes.filter { filter.includes(id: $0.id) }
        return reversed ? Array(matching.reversed()) : matching
    }

    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .top) {
                AthosPodcastStyle.background.ignoresSafeArea(edges: .bottom)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        VStack(spacing: 0) {
                            AthosPodcastCover(title: title).aspectRatio(1, contentMode: .fit)
                            VStack(alignment: .leading, spacing: 16) {
                                if let first = episodes.first(where: \.isAudioAvailable) {
                                    AthosPodcastPlayButton(tone: tone) { play(first) }
                                        .frame(maxWidth: .infinity)
                                }
                                if let name = sourceSpeaker ?? soleSpeaker {
                                    if sourceSpeaker != nil || speakers.contains(where: { $0.name == name }) {
                                        Button { openSpeaker(name) } label: {
                                            HStack(spacing: 8) {
                                                if let speaker = speakers.first(where: { $0.name == name }) {
                                                    AthosAudioSpeakerAvatar(speaker: speaker, size: 36, cornerRadius: 18)
                                                }
                                                Text(name.interfaceGreek)
                                                Image(systemName: "chevron.right").font(.caption)
                                            }.font(.system(size: 16, weight: .medium))
                                        }.buttonStyle(.plain)
                                    } else {
                                        Text(name.interfaceGreek).font(.headline)
                                    }
                                }
                                Label("\(locale.athosTalkCount(episodes.count)) · \(locale.athosDuration(episodes.compactMap(\.durationSeconds).reduce(0, +)))",
                                      systemImage: "headphones")
                                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.65))
                            }
                            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 24)
                        }
                        .foregroundStyle(.white).background { tone.ignoresSafeArea(edges: .top) }
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).maxY <= toolbarBottomY + 8 } action: { overEpisodes = $0 }
                        HStack {
                            Text("Επεισόδια").font(.system(size: 25, weight: .bold))
                            Image(systemName: "chevron.right").font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.tertiary)
                            Spacer()
                            Text("\(visibleEpisodes.count)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 16)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headingHeight = $0 }
                        .id("athos-audio-episodes")
                        ForEach(visibleEpisodes) { episode in
                            let number = (episodes.firstIndex { $0.id == episode.id } ?? 0) + 1
                            AthosAudioEpisodeRow(number: number, episode: episode, speakers: speakers,
                                highlighted: episode.id == focusID,
                                onSpeakerTap: openSpeaker) {
                                play(episode)
                            }
                            .id(episode.id)
                        }
                        if visibleEpisodes.isEmpty {
                            ContentUnavailableView("Δεν υπάρχουν επεισόδια", systemImage: "line.3.horizontal.decrease",
                                description: Text("Δοκίμασε άλλο φίλτρο."))
                        }
                        Color.clear.frame(height: 90)
                    }
                }
                .scrollIndicators(.hidden)
                .contentMargins(.top, 0, for: .scrollContent)
                .ignoresSafeArea(.container, edges: .top)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { scrollFrame = $0 }
                .onChange(of: scrollFrame.height > 0 && episodes.contains { $0.id == focusID }, initial: true) { _, ready in
                    guard ready, let focusID, !didFocus else { return }
                    didFocus = true
                    proxy.scrollTo(focusID, anchor: .center)
                }
                AthosSeriesGlassToolbar(filter: $filter, reversed: $reversed, overContent: overEpisodes,
                    onBack: { dismiss() },
                    onEpisodes: {
                        filter = .all
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                            proxy.scrollTo("athos-audio-episodes", anchor: UnitPoint(x: 0.5, y: min(1, (max(0, toolbarBottomY - scrollFrame.minY) + 52) / max(1, scrollFrame.height - headingHeight))))
                        }
                    },
                    onPlayFirst: { if let first = episodes.first(where: \.isAudioAvailable) { play(first) } },
                    onPlayLatest: { if let last = episodes.last(where: \.isAudioAvailable) { play(last) } })
                    .background {
                        Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .top)
                            .opacity(overEpisodes ? 1 : 0)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { toolbarBottomY = $0 }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: overEpisodes)
            }
            .background { tone.ignoresSafeArea(edges: .top) }
        }
        .foregroundStyle(Color.primary)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $selectedSpeaker) { speaker in AthosAudioSpeakerProfileView(speaker: speaker) }
    }

    private var soleSpeaker: String? {
        let names = Set(episodes.flatMap(\.speakerNames))
        return names.count == 1 ? names.first : nil
    }

    private func openSpeaker(_ name: String) {
        if name == sourceSpeaker {
            dismiss()
        } else {
            selectedSpeaker = speakers.first { $0.name == name }
        }
    }

    private func play(_ episode: Homily) {
        guard episode.isAudioAvailable else { return }
        player.present(episode, context: title,
            upNext: Array(episodes.drop(while: { $0.id != episode.id }).dropFirst()).filter(\.isAudioAvailable))
    }
}

@MainActor
final class AthosAudioFavoritesStore: ObservableObject {
    static let shared = AthosAudioFavoritesStore()

    private let defaults: UserDefaults
    private let storageKey = "athosAudio.favoriteEpisodeIDs"
    @Published private(set) var episodeIDs: [String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        episodeIDs = defaults.stringArray(forKey: storageKey) ?? []
    }

    func contains(_ episode: Homily) -> Bool {
        episodeIDs.contains(episode.id)
    }

    func toggle(_ episode: Homily) {
        guard !episode.isVideo else { return }
        if contains(episode) {
            episodeIDs.removeAll { $0 == episode.id }
        } else {
            guard episode.isAudioAvailable else { return }
            episodeIDs.insert(episode.id, at: 0)
        }
        defaults.set(episodeIDs, forKey: storageKey)
    }

    // Keep only IDs on disk. A refreshed stream or an offline copy can replace
    // the original URL without changing the saved order.
    func episodes(in catalogue: [Homily]) -> [Homily] {
        guard !episodeIDs.isEmpty else { return [] }
        var playable: [String: Homily] = [:]
        for item in catalogue where !item.isVideo && item.isAudioAvailable {
            playable[item.id] = item
        }
        return episodeIDs.compactMap { playable[$0] }
    }
}

struct AthosAudioFavoriteButton: View {
    let episode: Homily
    var inMenu = false
    @ObservedObject private var favorites = AthosAudioFavoritesStore.shared

    var body: some View {
        let saved = favorites.contains(episode)
        Group {
            if inMenu {
                Button(LocalizedStringKey(saved ? "Αφαίρεση από τα αγαπημένα" : "Προσθήκη στα αγαπημένα"),
                       systemImage: saved ? "heart.slash" : "heart") {
                    favorites.toggle(episode)
                }
            } else {
                AthosFavoriteButton(isFavorite: saved) { favorites.toggle(episode) }
                    .frame(width: 44, height: 44)
            }
        }
        .accessibilityIdentifier("athos.audio.favorite.\(episode.id)")
    }
}

struct AthosAudioFavoritesShelf: View {
    let episodes: [Homily]
    let speakers: [AthosAudioSpeaker]
    @ObservedObject private var favorites = AthosAudioFavoritesStore.shared

    var body: some View {
        let saved = favorites.episodes(in: episodes)
        if saved.isEmpty {
            if favorites.episodeIDs.isEmpty {
                ContentUnavailableView("Δεν έχεις αγαπημένες ομιλίες", systemImage: "heart",
                    description: Text("Πάτησε την καρδιά σε μια ομιλία για να τη βρίσκεις εδώ."))
                    .padding(.top, 48)
            } else {
                ContentUnavailableView("Οι αγαπημένες σου ομιλίες δεν είναι διαθέσιμες", systemImage: "heart",
                    description: Text("Οι επιλογές σου παραμένουν αποθηκευμένες."))
                    .padding(.top, 48)
            }
        } else {
            AthosSectionHeading(title: "Τα αγαπημένα σου").padding(.horizontal, 20)
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(saved.enumerated()), id: \.element.id) { index, episode in
                    AthosAudioEpisodeRow(number: nil, episode: episode, speakers: speakers,
                                         highlighted: false, onSpeakerTap: nil) {
                        HomilyPlayer.shared.present(episode, context: "Αγαπημένα",
                            upNext: Array(saved.dropFirst(index + 1)))
                    }
                }
            }
        }
    }
}

private struct AthosAudioEpisodeRow: View {
    let number: Int?
    let episode: Homily
    let speakers: [AthosAudioSpeaker]
    let highlighted: Bool
    let onSpeakerTap: ((String) -> Void)?
    let onPlay: () -> Void
    private var finished: Bool { MediaProgress.shared.isFinished(episode.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 5) {
                if highlighted { Image(systemName: "waveform").accessibilityHidden(true) }
                if let number {
                    Text("ΕΠΕΙΣΟΔΙΟ \(number)")
                } else {
                    NavigationLink(value: AthosAudioPage.subject(episode.subject, episodeID: episode.id)) {
                        HStack(spacing: 4) {
                            Text(episode.subject.interfaceGreek).textCase(.uppercase)
                            Image(systemName: "chevron.right")
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Άνοιγμα θέματος")
                }
            }
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(highlighted ? Gild.accentForeground : AthosPodcastStyle.secondary)
            HStack(alignment: .top, spacing: 6) {
                Button(action: onPlay) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(episode.title).font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.primary).multilineTextAlignment(.leading).lineLimit(3)
                        if let hook = episode.hook, !hook.isEmpty {
                            Text(hook).font(.system(size: 14)).foregroundStyle(AthosPodcastStyle.secondary)
                                .lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(!episode.isAudioAvailable)
                if episode.isAudioAvailable {
                    AthosAudioFavoriteButton(episode: episode)
                }
            }
            ForEach(episode.speakerNames, id: \.self) { name in
                if let speaker = speakers.first(where: { $0.name == name }) {
                    let credit = HStack(spacing: 7) {
                        AthosAudioSpeakerAvatar(speaker: speaker, size: 26, cornerRadius: 13)
                        Text(name.interfaceGreek)
                        Image(systemName: "chevron.right").font(.caption2)
                    }.contentShape(Rectangle())
                    if let onSpeakerTap {
                        Button { onSpeakerTap(name) } label: { credit }.buttonStyle(.plain)
                    } else {
                        NavigationLink(value: AthosAudioPage.speaker(name)) { credit }.buttonStyle(.plain)
                    }
                } else {
                    Text(name.interfaceGreek)
                }
            }
            .font(.system(size: 13)).foregroundStyle(AthosPodcastStyle.secondary)
            HStack {
                Button(action: onPlay) {
                    AthosPlaybackPill(id: episode.id, duration: Double(episode.durationSeconds ?? 0))
                }.buttonStyle(.plain).disabled(!episode.isAudioAvailable)
                Spacer()
                if episode.isAudioAvailable {
                    HomilyDownloadButton(homily: episode, compact: true,
                        tint: Gild.accentForeground, muted: AthosPodcastStyle.secondary)
                        .frame(width: 44, height: 44)
                }
                if !episode.isAudioAvailable {
                    Label("Μη διαθέσιμο", systemImage: "externaldrive.badge.exclamationmark")
                        .font(.caption).foregroundStyle(AthosPodcastStyle.secondary)
                }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .background(highlighted ? Gild.accentForeground.opacity(0.07) : .clear)
        .background(finished ? AthosPlaybackStatus.green.opacity(0.08) : .clear)
        .overlay(alignment: .bottom) {
            Rectangle().fill(AthosPodcastStyle.separator).frame(height: 0.5).padding(.leading, 20)
        }
    }
}

struct AthosAudioSearchView: View {
    @Environment(\.locale) private var locale
    let episodes: [Homily]
    let speakers: [AthosAudioSpeaker]
    @Binding var query: String
    var downloadsOnly = false
    let onPlay: (Homily) -> Void
    @Namespace private var resultZoom
    @State private var scope = "Όλα"
    private var scopes: [String] {
        // Downloads supply episodes only. Keep the scope stable as the search term changes.
        let audio = ["Όλα", "Σειρές", "Επεισόδια"]
        return speakers.isEmpty ? audio : audio + ["Ομιλητές"]
    }
    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var results: [Homily] { term.isEmpty ? episodes : episodes.filter { $0.matchesSearch(term) } }
    private var speakerResults: [AthosAudioSpeaker] {
        term.isEmpty ? speakers : speakers.filter {
            $0.name.localizedCaseInsensitiveContains(term)
            || $0.role.localizedCaseInsensitiveContains(term)
            || locale.orthodox($0.role).localizedCaseInsensitiveContains(term)
            || $0.topics.contains { $0.name.localizedCaseInsensitiveContains(term) }
        }
    }
    private var series: [String] {
        Array(Set(episodes.map(\.subject))).filter {
            term.isEmpty || $0.interfaceGreek.localizedCaseInsensitiveContains(term)
        }.sorted()
    }

    var body: some View {
        VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(scopes, id: \.self) { item in
                            Button { scope = item } label: {
                                Text(LocalizedStringKey(item)).font(.system(size: 13, weight: .semibold))
                                    .padding(.horizontal, 13).padding(.vertical, 10)
                                    .foregroundStyle(scope == item ? .white : .primary)
                                    .background(scope == item ? Paper.gold : .clear, in: Capsule())
                            }.accessibilityAddTraits(scope == item ? .isSelected : [])
                        }
                    }.padding(.horizontal, 20).padding(.vertical, 10)
                }
                List {
                    if scope == "Όλα" || scope == "Ομιλητές" {
                        ForEach(Array(speakerResults.prefix(scope == "Όλα" ? 3 : speakerResults.count))) { speaker in
                            NavigationLink {
                                AthosAudioSpeakerProfileView(speaker: speaker)
                            } label: {
                                HStack(spacing: 12) {
                                    AthosAudioSpeakerAvatar(speaker: speaker, size: 58)
                                    searchText(speaker.name.interfaceGreek, detail: "\(locale.orthodox("Ομιλητής")) · \(speaker.mediaSummary(in: locale))")
                                }.padding(.vertical, 5)
                            }
                            .listRowBackground(AthosPodcastStyle.background)
                        }
                    }
                    if scope == "Όλα" || scope == "Σειρές" {
                        ForEach(Array(series.prefix(scope == "Όλα" ? 6 : series.count)), id: \.self) { subject in
                            NavigationLink {
                                Group {
                                    if downloadsOnly {
                                        AthosDownloadedAlbum(title: subject)
                                    } else {
                                        AthosAudioSubjectView(title: subject, episodes: episodes.filter { $0.subject == subject }, speakers: speakers)
                                    }
                                }
                                .cardZoom(from: subject, in: resultZoom)
                            } label: {
                                HStack(spacing: 12) {
                                    AthosPodcastCover(title: subject, showsTitle: false, fades: false)
                                        .frame(width: 58, height: 58).clipShape(RoundedRectangle(cornerRadius: 5))
                                    searchText(subject.interfaceGreek, detail: locale.orthodox("Σειρά · Athos Audio"))
                                }.padding(.vertical, 5)
                            }
                            .cardZoomSource(subject, in: resultZoom)
                            .listRowBackground(AthosPodcastStyle.background)
                        }
                    }
                    if scope == "Όλα" || scope == "Επεισόδια" {
                        ForEach(Array(results.prefix(scope == "Όλα" ? 20 : results.count))) { episode in
                            HStack(spacing: 12) {
                                Button {
                                    guard episode.isAudioAvailable else { return }
                                    onPlay(episode)
                                } label: {
                                    HStack(spacing: 12) {
                                        AthosPodcastCover(title: episode.subject, showsTitle: false, fades: false)
                                            .frame(width: 58, height: 58).clipShape(RoundedRectangle(cornerRadius: 5))
                                        VStack(alignment: .leading, spacing: 5) {
                                            searchText(episode.title, detail: episode.subject.interfaceGreek)
                                            if let byline = episode.speakerByline {
                                                Text(byline).font(.caption).foregroundStyle(AthosPodcastStyle.secondary)
                                                    .multilineTextAlignment(.leading).lineLimit(2)
                                            }
                                            AthosPlaybackPill(id: episode.id, duration: Double(episode.durationSeconds ?? 0))
                                        }
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain).disabled(!episode.isAudioAvailable)
                                Spacer(minLength: 0)
                                if episode.isAudioAvailable {
                                    HomilyDownloadButton(homily: episode, compact: true,
                                        tint: Gild.accentForeground, muted: AthosPodcastStyle.secondary)
                                        .frame(width: 32, height: 44)
                                }
                            }.padding(.vertical, 5)
                            .listRowBackground(AthosPodcastStyle.background)
                        }
                    }
                    if (scope == "Όλα" && results.isEmpty && speakerResults.isEmpty && series.isEmpty)
                        || (scope == "Επεισόδια" && results.isEmpty)
                        || (scope == "Σειρές" && series.isEmpty)
                        || (scope == "Ομιλητές" && speakerResults.isEmpty) {
                        ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain).scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively)
            }
            .onChange(of: scopes) { _, available in
                if !available.contains(scope) { scope = "Όλα" }
            }
            .background(AthosPodcastStyle.background).foregroundStyle(Color.primary)
            .toolbar(.hidden, for: .navigationBar)
    }
    private func searchText(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.primary).lineLimit(2)
            Text(detail).font(.system(size: 14)).foregroundStyle(AthosPodcastStyle.secondary).lineLimit(1)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if DEBUG
/// Isolated visual fixtures: no playback, downloads, progress writes or account data.
struct AthosReferencePreview: View {
    let screen: String
    private let topic = "Προσευχή"
    private let samples: [Homily] = [
        Homily(id: "reference-prayer-1", title: "Η προσευχή στην καθημερινή ζωή", audioUrl: "file:///reference-preview.mp3", durationSeconds: 1920,
               hook: "Μια ομιλία για τη δύναμη της προσευχής και την ειρήνη της καρδιάς.", topic: "Προσευχή", speaker: "Athos Audio"),
        Homily(id: "reference-prayer-2", title: "Η ησυχία και η καρδιά", audioUrl: "file:///reference-preview.mp3", durationSeconds: 1380, topic: "Προσευχή"),
        Homily(id: "reference-prayer-3", title: "Πίστη, ελπίδα και αγάπη", audioUrl: "file:///reference-preview.mp3", durationSeconds: 1680, topic: "Προσευχή")
    ]
    init(screen: String) {
        self.screen = screen
        if screen == "player" || screen == "queue" {
            HomilyPlayer.shared.current = samples[0]
            HomilyPlayer.shared.contextTitle = topic
            HomilyPlayer.shared.duration = 1920
            HomilyPlayer.shared.currentTime = 720
            HomilyPlayer.shared.queue = Array(samples.dropFirst())
        }
    }
    var body: some View {
        Group {
            if screen == "progress" {
                VStack(alignment: .leading, spacing: 28) {
                    Text("Πρόοδος ακρόασης").font(.title2.bold())
                    ForEach([false, true], id: \.self) { dark in
                        VStack(alignment: .leading, spacing: 16) {
                            Text(dark ? "Σκοτεινή εμφάνιση" : "Φωτεινή εμφάνιση").font(.headline)
                            AthosPlaybackPillLabel(duration: 2280, fraction: 0, started: false, finished: false)
                            AthosPlaybackPillLabel(duration: 2280, fraction: 0.42, started: true, finished: false)
                            AthosPlaybackPillLabel(duration: 2280, fraction: 1, started: false, finished: true)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
                            .background(AthosPodcastStyle.background, in: RoundedRectangle(cornerRadius: 16))
                            .environment(\.colorScheme, dark ? .dark : .light)
                    }
                }.padding(20).frame(maxHeight: .infinity).background(Color(uiColor: .systemGroupedBackground))
            } else if screen == "player" || screen == "queue" {
                HomilyPlayerView(episode: samples[0], context: topic, initiallyShowingQueue: screen == "queue")
            } else if screen == "search" {
                AthosAudioSearchView(episodes: samples, speakers: [], query: .constant(""), onPlay: { _ in })
            } else if screen == "tv" {
                AthosVideoReferencePreview()
            } else if screen.hasPrefix("tv-series:") {
                AthosVideoReferencePreview(collectionID: String(screen.dropFirst("tv-series:".count)))
            } else if screen == "tv-rows" {
                AthosEpisodeSpacingPreview()
            } else if screen == "tv-artwork" {
                AthosSeriesArtworkPreview()
            } else if screen == "audio-home" {
                NavigationStack { AthosAudioView(browseSection: .constant("Ανακάλυψε")) }
            } else {
                NavigationStack {
                    AthosAudioSubjectView(title: topic, episodes: samples, speakers: [])
                }
            }
        }
        .allowsHitTesting(false)
    }
}
#endif
