//
//  AthosAudioSpeakers.swift
//  Klimax
//
//  Speaker directory and profile pages shared by Athos Audio and Athos TV.
//

import SwiftUI

struct AthosAudioSpeaker: Identifiable, Hashable {
    let name: String
    let episodes: [Homily]
    let videos: [AthosTVVideo]

    var id: String { name }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }

    var role: String {
        if name.hasPrefix("Μητροπολίτης") { return "Μητροπολίτης" }
        if name.hasPrefix("Γέροντας") { return "Γέροντας" }
        if name.hasPrefix("Αρχιμανδρίτης") { return "Αρχιμανδρίτης" }
        if name.hasPrefix("Μοναχός") { return "Μοναχός" }
        if name.hasPrefix("π.") { return "Κληρικός" }
        return "Ομιλητής"
    }

    var totalMediaCount: Int {
        episodes.count + videos.count
    }

    var portraitAsset: String? {
        Self.portraitAsset(for: name)
    }

    static func portraitAsset(for name: String) -> String? {
        switch name {
        case "Μητροπολίτης Λεμεσού Αθανάσιος": "SpeakerAthanasios"
        case "Γέροντας Ιωσήφ Βατοπαιδινός": "SpeakerJoseph"
        case "Γέροντας Εφραίμ Βατοπαιδινός": "SpeakerEphraim"
        case "Αρχιμανδρίτης Βασίλειος Γοντικάκης": "SpeakerVasileios"
        case "π. Ζαχαρίας του Έσσεξ": "SpeakerZacharias"
        case "π. Αθανάσιος Σιμωνοπετρίτης": "SpeakerSimonopetritis"
        case "Νίκος Νικολαΐδης": "SpeakerNikolaidis"
        case "Δρ. Παύλος Κυμίσης": "SpeakerKymissis"
        case "Ιωάννης Κορναράκης": "SpeakerKornarakis"
        case "π. Φιλόθεος Γρηγοριάτης": "SpeakerPhilotheos"
        case "π. Αρσένιος (Ι.Μ. Οσίου Αρσενίου)": "SpeakerArsenios"
        default: nil
        }
    }

    var topics: [Subject] {
        Dictionary(grouping: episodes, by: \.subject)
            .map { Subject(id: $0.key, episodes: $0.value) }
            .sorted {
                if $0.episodes.count != $1.episodes.count { return $0.episodes.count > $1.episodes.count }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
    }

    var videoSeries: [AthosTVCollection] {
        guard !videos.isEmpty else { return [] }
        let ids = Set(videos.map(\.videoId))
        var series = AthosTVCatalogue.presentation.collections
            .map { $0.limited(to: ids) }.filter { !$0.videos.isEmpty }
        let included = Set(series.flatMap { $0.videos.map(\.videoId) })
        let remaining = videos.filter { !included.contains($0.videoId) }
        if !remaining.isEmpty {
            let other = AthosTVSeriesDefinition(id: "other-" + id, title: "Άλλα βίντεο",
                                               sourceTitles: [], coverAssetName: nil)
            series.append(AthosTVCollection(definition: other, videos: remaining))
        }
        return series
    }
}

enum AthosAudioSpeakerCatalog {
    static func profiles(
        from episodes: [Homily],
        videos: [AthosTVVideo] = AthosTVCatalogue.presentation.videos
    ) -> [AthosAudioSpeaker] {
        var groupedAudio: [String: [Homily]] = [:]
        var groupedVideo: [String: [AthosTVVideo]] = [:]

        for episode in episodes {
            for name in episode.speakerNames where !name.isEmpty {
                groupedAudio[name, default: []].append(episode)
            }
        }

        for video in videos {
            for name in video.speakerNames where !name.isEmpty {
                groupedVideo[name, default: []].append(video)
            }
        }

        // Keep the recording credits intact. Only link speakers with a portrait.
        let names = Set(groupedAudio.keys).union(groupedVideo.keys)
        return names.map { name in
            AthosAudioSpeaker(
                name: name,
                episodes: groupedAudio[name, default: []].sorted {
                    ($0.episodeNumber ?? 9999, $0.title) < ($1.episodeNumber ?? 9999, $1.title)
                },
                videos: groupedVideo[name, default: []].sorted {
                    $0.publishedAt > $1.publishedAt
                }
            )
        }
        .filter { $0.portraitAsset != nil }
        .sorted {
            if $0.totalMediaCount != $1.totalMediaCount {
                return $0.totalMediaCount > $1.totalMediaCount
            }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}

struct AthosAudioSpeakerAvatar: View {
    let speaker: AthosAudioSpeaker
    var size: CGFloat = 84

    var cornerRadius: CGFloat? = nil

    var body: some View {
        if let asset = speaker.portraitAsset {
            Image(asset).resizable().scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius ?? size * 0.18, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}

extension Homily {
    var speakerByline: String? {
        let names = speakerNames.filter { !$0.isEmpty }.map(\.interfaceGreek)
        return names.isEmpty ? nil : names.joined(separator: " · ")
    }
}

extension AthosAudioSpeaker {
    func mediaSummary(in locale: Locale) -> String {
        var parts: [String] = []
        if !episodes.isEmpty { parts.append(locale.athosTalkCount(episodes.count)) }
        if !videos.isEmpty {
            parts.append(videos.count == 1 ? locale.orthodox("1 βίντεο στο YouTube")
                         : String(format: locale.orthodox("%lld βίντεο στο YouTube"), videos.count))
        }
        return parts.joined(separator: "  •  ")
    }
}

struct AthosSpeakerPortraits: View {
    let episode: Homily
    let size: CGFloat

    var body: some View {
        let names = episode.speakerNames
        let portraits = names.compactMap { AthosAudioSpeaker.portraitAsset(for: $0) }
        // A lone photo beside two names would credit the wrong person.
        if !portraits.isEmpty && portraits.count == names.count {
            HStack(spacing: -size * 0.22) {
                ForEach(portraits, id: \.self) { asset in
                    Image(asset).resizable().scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.65), lineWidth: 1))
                }
            }
            .accessibilityHidden(true)
        }
    }
}

struct AthosAudioSpeakersSection: View {
    let speakers: [AthosAudioSpeaker]
    let onSelect: (AthosAudioSpeaker) -> Void
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AthosSectionHeading(title: "Ομιλητές", action: onShowAll)
                .padding(.horizontal, 20)
            AthosSpeakerGrid(speakers: Array(speakers.prefix(4)), onSelect: onSelect)
        }
    }
}

struct AthosSpeakerGrid: View {
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .subheadline) private var nameHeight: CGFloat = 40
    let speakers: [AthosAudioSpeaker]
    let onSelect: (AthosAudioSpeaker) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 2),
                  spacing: 18) {
            ForEach(speakers) { speaker in
                Button { onSelect(speaker) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                            .overlay {
                                GeometryReader { proxy in
                                    AthosAudioSpeakerAvatar(speaker: speaker, size: proxy.size.width, cornerRadius: 0)
                                }
                            }
                            .overlay(alignment: .bottom) {
                                LinearGradient(colors: [.clear, Color(white: 0.08)],
                                               startPoint: .top, endPoint: .bottom)
                                    .frame(height: 52)
                            }
                        VStack(alignment: .leading, spacing: 7) {
                            Text(speaker.name.interfaceGreek)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2, reservesSpace: true)
                                .minimumScaleFactor(0.72)
                                .frame(height: nameHeight, alignment: .topLeading)
                            HStack(spacing: 12) {
                                if !speaker.episodes.isEmpty {
                                    Label("\(speaker.episodes.count)", systemImage: "waveform")
                                }
                                if !speaker.videos.isEmpty {
                                    Text("YouTube · \(speaker.videos.count)")
                                }
                            }
                            .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .padding(.horizontal, 12).padding(.bottom, 14).padding(.top, -10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.white)
                    .background(Color(white: 0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(speaker.name.interfaceGreek), \(speaker.mediaSummary(in: locale))")
            }
        }.padding(.horizontal, 20)
    }
}

struct AthosAudioSpeakerDirectoryView: View {
    @Environment(\.locale) private var locale
    let speakers: [AthosAudioSpeaker]
    let query: String
    let mode: AthosMediaMode
    @State private var selected: AthosAudioSpeaker?

    private var filtered: [AthosAudioSpeaker] {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return speakers }
        return speakers.filter {
            $0.name.localizedStandardContains(value)
                || $0.role.localizedStandardContains(value)
                || locale.orthodox($0.role).localizedStandardContains(value)
                || $0.topics.contains { $0.name.localizedStandardContains(value) }
        }
    }

    var body: some View {
        ScrollView {
            AthosSpeakerGrid(speakers: filtered) { selected = $0 }
                .padding(.top, 12).padding(.bottom, 100)
        }
        .background(AthosPodcastStyle.background.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .overlay {
            if filtered.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationDestination(item: $selected) { AthosAudioSpeakerProfileView(speaker: $0, preferredMode: mode) }
    }
}

struct AthosAudioSpeakerProfileView: View {
    @Environment(\.locale) private var locale
    let speaker: AthosAudioSpeaker
    @State private var mode: AthosMediaMode
    @State private var selectedSeries: AthosTVCollection?
    @State private var selectedVideo: AthosTVVideo?
    @State private var showsTitle = false
    @Namespace private var seriesZoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(speaker: AthosAudioSpeaker, preferredMode: AthosMediaMode = .audio) {
        self.speaker = speaker
        let startsWithVideo = speaker.episodes.isEmpty || (preferredMode == .television && !speaker.videos.isEmpty)
        _mode = State(initialValue: startsWithVideo ? .television : .audio)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                hero
                    .onGeometryChange(for: Bool.self) { geometry in
                        geometry.frame(in: .scrollView).maxY < 100
                    } action: { showsTitle = $0 }
                if !speaker.episodes.isEmpty && !speaker.videos.isEmpty {
                    Picker("Περιεχόμενο", selection: $mode) {
                        ForEach(AthosMediaMode.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 20)
                }
                Group {
                    if mode == .audio {
                        AthosAudioSeriesSection(subjects: speaker.topics, speakers: HomilyStore.shared.audioIndex.speakers,
                                                expanded: true, sourceSpeaker: speaker.name)
                    } else {
                        AthosSeriesLibrary(collections: speaker.videoSeries, zoom: seriesZoom) { selectedSeries = $0 }
                    }
                }
                .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: mode)
            }
            .padding(.bottom, 110)
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(.container, edges: .top)
        .background(AthosPodcastStyle.background.ignoresSafeArea())
        .navigationTitle(showsTitle ? speaker.name.interfaceGreek : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(showsTitle ? .visible : .hidden, for: .navigationBar)
        .navigationDestination(item: $selectedSeries) { collection in
            AthosSeriesDetailView(collection: collection, sourceSpeaker: speaker.name)
                .cardZoom(from: "library-" + collection.id, in: seriesZoom)
        }
        .fullScreenCover(item: $selectedVideo) { video in AthosTVPlayerScreen(video: video) }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            if speaker.portraitAsset != nil {
                portrait
            }
            profileHeading.padding(.top, speaker.portraitAsset == nil ? 100 : -76)
        }
        .frame(maxWidth: 600)
        .background(.black)
    }

    private var portrait: some View {
        Color.clear.aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    AthosAudioSpeakerAvatar(speaker: speaker, size: proxy.size.width, cornerRadius: 0)
                }
            }
            .overlay {
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.17), location: 0),
                    .init(color: .clear, location: 0.29),
                    .init(color: .clear, location: 0.53),
                    .init(color: .black.opacity(0.6), location: 0.8),
                    .init(color: .black, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
    }

    private var profileHeading: some View {
        HStack(alignment: .center, spacing: 15) {
            VStack(alignment: .leading, spacing: 9) {
                Text(speaker.name.interfaceGreek)
                    .font(.largeTitle.bold()).tracking(-0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(speaker.mediaSummary(in: locale))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.8))
            }
            Spacer(minLength: 0)
            Button(action: play) {
                Image(systemName: "play.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.leading, 3)
                    .frame(width: 54, height: 54)
                    .background(.white, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(LocalizedStringKey(mode == .audio ? "Ακρόαση ομιλίας" : "Αναπαραγωγή βίντεο από το YouTube"))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 22).padding(.bottom, 24)
    }

    private func play() {
        if mode == .television {
            selectedVideo = speaker.videos.first
        } else if let first = speaker.episodes.first(where: \.isAudioAvailable) {
            let next = speaker.episodes.drop(while: { $0.id != first.id }).dropFirst()
            HomilyPlayer.shared.present(first, context: speaker.name, upNext: next.filter(\.isAudioAvailable))
        }
    }
}
