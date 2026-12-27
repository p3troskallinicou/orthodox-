//
//  WelcomeView.swift
//  Klimax
//

import SwiftUI

/// A draft survives a trip back from the guide. Only entering the app commits it.
struct WelcomeProfile {
    private static let completedKey = "welcome.completed.v1"
    var name = ""
    var saint: SaintEntry?

    static func shouldPresent(defaults: UserDefaults = .standard) -> Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--welcome-navigation-check") { return true }
        if arguments.contains(where: {
            $0.hasSuffix("-navigation-check") || $0.hasPrefix("--prayer-invitation=") || $0.hasPrefix("-UITest")
        }) { return false }
        #endif
        if let completed = defaults.object(forKey: completedKey) as? Bool { return !completed }
        // Existing installations predate the welcome flag. In particular,
        // someone may already have goals or bookmarks without visiting You.
        let previousUse = ["profile.joinedAt", "profile.displayName", "profile.nickname",
                           "klimax.saints.favoriteIDs", "klimax.streaks.v1", "today.dayPlan.v1",
                           "today.widgetLayout.v3", "klimax.prayer.invitation.v1", ReadingState.lastBookKey]
        let returning = previousUse.contains { defaults.object(forKey: $0) != nil }
        // Decide once, before a first widget link can create reading history.
        // An interrupted welcome is still pending on the next ordinary launch.
        defaults.set(returning, forKey: completedKey)
        return !returning
    }

    @MainActor
    func finish(defaults: UserDefaults = .standard) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { defaults.set(name, forKey: "profile.displayName") }
        if defaults.double(forKey: "profile.joinedAt") <= 0 {
            defaults.set(Date().timeIntervalSince1970, forKey: "profile.joinedAt")
        }
        if let saint { SaintFavoritesStore.shared.add(saint) }
        defaults.set(true, forKey: Self.completedKey)
    }
}

struct WelcomeView: View {
    let enter: () -> Void
    @State private var draft = WelcomeProfile()
    @State private var pickingSaint = false
    @State private var touring = false
    @FocusState private var nameFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            YouAtmosphere().ignoresSafeArea()
            if touring {
                ApplicationGuide(backToSetup: { showGuide(false) }, finish: finish)
                    .transition(.opacity)
            } else {
                setup
                    .transition(.opacity)
            }
        }
        .tint(Gild.accentForeground)
        .sheet(isPresented: $pickingSaint) {
            WelcomeSaintPicker(selection: $draft.saint)
        }
    }

    private func showGuide(_ visible: Bool) {
        nameFocused = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { touring = visible }
    }

    private func finish() {
        nameFocused = false
        draft.finish()
        enter()
    }

    private var wordmark: some View {
        Image("OrthodoxWordmark")
            .resizable().renderingMode(.template).scaledToFit()
            .foregroundStyle(Paper.ink).frame(width: 156, height: 40)
            .accessibilityLabel("Orthodox Plus")
    }

    private var setup: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    #if GREEK_ONLY
                    wordmark
                    #else
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            wordmark
                            Spacer(minLength: 0)
                            AppLanguageMenu().fixedSize()
                        }
                        VStack(spacing: 12) {
                            wordmark
                            AppLanguageMenu()
                        }
                    }
                    #endif
                    Spacer(minLength: 22)
                    WelcomeLandscape()
                    Text("Καλώς ήρθες")
                        .font(.system(.largeTitle, design: .serif, weight: .bold))
                        .foregroundStyle(Paper.ink)
                        .padding(.top, 20).accessibilityAddTraits(.isHeader)
                    Text("Συμπλήρωσε όσα θέλεις για το προφίλ σου.")
                        .font(.subheadline).foregroundStyle(Paper.inkSoft)
                        .multilineTextAlignment(.center).padding(.top, 7)
                    #if !GREEK_ONLY
                    if locale.isOrthodoxEnglish {
                        Text("The Psalter and selected services are available offline in English. The Bible reader and saints’ lives are in Greek.")
                            .font(.footnote).foregroundStyle(Paper.inkSoft)
                            .multilineTextAlignment(.center).padding(.top, 6)
                    }
                    #endif
                    Spacer(minLength: 24)
                    profileFields
                    Text("Ο Άγιος που θα επιλέξεις θα προστεθεί στους αγαπημένους σου στον Λόγο.")
                        .font(.footnote).foregroundStyle(Paper.inkSoft)
                        .multilineTextAlignment(.center).padding(.horizontal, 12).padding(.top, 14)
                    Spacer(minLength: 24)
                    Text("Ακολούθησε τα φωτισμένα βήματα. Ο στόχος και η σημείωση που θα αποθηκεύσεις θα μείνουν στην εφαρμογή.")
                        .font(.footnote).foregroundStyle(Paper.inkSoft)
                        .multilineTextAlignment(.center).padding(.bottom, 12)
                    GuideButton(title: "Διαδραστική ξενάγηση") { showGuide(true) }
                        .accessibilityIdentifier("welcome.tour")
                    Button(action: finish) {
                        Text("Συνέχεια χωρίς ξενάγηση")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Gild.accentForeground)
                            .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("welcome.skip")
                }
                .padding(.horizontal, 22).padding(.top, 16).padding(.bottom, 8)
                .frame(maxWidth: 520, minHeight: proxy.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var profileFields: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                symbol("person")
                TextField("Το όνομά σου", text: $draft.name, prompt: Text("Το όνομά σου").foregroundStyle(Paper.inkSoft))
                    .textContentType(.givenName).textInputAutocapitalization(.words)
                    .submitLabel(.done).focused($nameFocused)
                    .onSubmit { nameFocused = false }
                    .accessibilityIdentifier("welcome.name")
            }.frame(minHeight: 62)
            Divider()
            Button {
                nameFocused = false
                pickingSaint = true
            } label: {
                HStack(spacing: 14) {
                    if let saint = draft.saint {
                        WelcomeSaintIcon(saint: saint, size: 36)
                        Text(locale.saintName(saint).interfaceGreek)
                            .multilineTextAlignment(.leading)
                    } else {
                        symbol("star")
                        Text("Αγαπημένος Άγιος")
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Paper.inkSoft)
                }
                .padding(.vertical, 10).frame(minHeight: 62).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("welcome.saint")
        }
        .font(.body).foregroundStyle(Paper.ink)
        .padding(.horizontal, 18)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Paper.hairline))
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.body.weight(.medium))
            .foregroundStyle(Gild.accentForeground).frame(width: 24).accessibilityHidden(true)
    }
}

/// A chapel window cut from the same day/night scene as the Today planner.
struct WelcomeLandscape: View {
    var body: some View {
        let window = UnevenRoundedRectangle(topLeadingRadius: 80, bottomLeadingRadius: 14,
                                             bottomTrailingRadius: 14, topTrailingRadius: 80)
        LinearGradient(colors: [
            Color.adaptive(Color(red: 1, green: 0.965, blue: 0.9), Color(red: 0.125, green: 0.15, blue: 0.23)),
            Color.adaptive(Color(red: 1, green: 0.84, blue: 0.69), Color(red: 0.27, green: 0.28, blue: 0.39))
        ], startPoint: .top, endPoint: .bottom)
        .frame(width: 160, height: 172)
        .overlay(alignment: .bottomTrailing) {
            PlannerHorizon(progress: 0.45).frame(width: 338, height: 172).offset(x: 10)
        }
        .clipShape(window)
        .overlay(window.strokeBorder(Paper.hairline))
        .accessibilityHidden(true)
    }
}

private struct WelcomeSaintIcon: View {
    let saint: SaintEntry
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(Gild.accentForeground.opacity(0.06))
            Image(systemName: "star").foregroundStyle(Gild.accentForeground)
            if let icon = saint.icon, !icon.isEmpty {
                PreparedCardArtwork(icon) { $0.resizable().scaledToFill() }
            }
        }
        .frame(width: size, height: size).clipShape(Circle()).accessibilityHidden(true)
    }
}

private struct WelcomeSaintPicker: View {
    @Binding var selection: SaintEntry?
    @State private var store = SaintsStore.shared
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            List {
                if selection != nil {
                    Button("Αφαίρεση επιλογής") { selection = nil; dismiss() }
                }
                if store.ranks.isEmpty {
                    if store.loadError != nil {
                        ContentUnavailableView("Δεν φορτώθηκαν οι Άγιοι", systemImage: "book.closed")
                        Button("Δοκίμασε ξανά") { Task { await store.load() } }
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                } else if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ForEach(store.ranks) { rank in
                        Section(locale.saintRank(rank)) {
                            ForEach(rank.saints) { saint in row(saint) }
                        }
                    }
                } else {
                    let results = SaintSearchResult.find(query, in: store.ranks)
                    if results.isEmpty {
                        ContentUnavailableView("Δεν βρέθηκε Άγιος", systemImage: "magnifyingglass",
                                               description: Text("Δοκίμασε μόνο το όνομα."))
                    }
                    ForEach(results) { result in row(result.saint) }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Αγαπημένος Άγιος").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Αναζήτηση ονόματος")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Άκυρο") { dismiss() } } }
            .task { await store.load() }
        }
        .tint(Gild.accentForeground)
    }

    private func row(_ saint: SaintEntry) -> some View {
        Button {
            selection = saint
            dismiss()
        } label: {
            HStack(spacing: 13) {
                WelcomeSaintIcon(saint: saint, size: 46)
                VStack(alignment: .leading, spacing: 4) {
                    Text(locale.saintName(saint).interfaceGreek)
                        .font(.system(.body, design: .serif, weight: .semibold))
                    if let feast = saint.feast, !feast.isEmpty {
                        Text(locale.saintFeast(feast).interfaceGreek).font(.caption).foregroundStyle(Paper.inkSoft)
                    }
                }
                Spacer(minLength: 0)
                if selection?.id == saint.id { Image(systemName: "checkmark").foregroundStyle(Gild.accentForeground) }
            }
            .multilineTextAlignment(.leading).foregroundStyle(Paper.ink)
            .padding(.vertical, 4).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("welcome.saint.\(saint.id)")
    }
}

struct GuideButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                Image(systemName: "arrow.right").font(.subheadline.bold()).accessibilityHidden(true)
            }
            .font(.headline).foregroundStyle(.white)
            .padding(.horizontal, 22).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Gild.gold, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
