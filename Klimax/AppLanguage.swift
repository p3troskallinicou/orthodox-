import SwiftUI

/// Selects interface copy and available reading editions. IDs and saved progress stay the same.
enum AppLanguage: String, CaseIterable {
    case greek = "el"
    #if !GREEK_ONLY
    case english = "en"
    #endif

    static let key = "orthodox.interface.language"
    static var current: AppLanguage {
        UserDefaults.standard.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .greek
    }

    #if GREEK_ONLY
    var locale: Locale { Locale(identifier: "el_GR") }
    #else
    var title: String { self == .english ? "English" : "Ελληνικά" }
    var locale: Locale { Locale(identifier: self == .english ? "en_GB" : "el_GR") }
    #endif
}

extension Locale {
    #if GREEK_ONLY
    // Widget intents and sheets may receive the device's locale before app preferences load.
    var isOrthodoxEnglish: Bool { false }
    #else
    var isOrthodoxEnglish: Bool { language.languageCode?.identifier == "en" }
    #endif

    /// String-valued UI models bypass SwiftUI's LocalizedStringKey lookup.
    /// Never look up user-entered text, readings, or persistent identifiers.
    func orthodox(_ source: String) -> String {
        #if GREEK_ONLY
        // A few older controls, including widget titles, still use English keys.
        return Bundle.main.localizedString(forKey: source, value: source, table: "Localizable")
        #else
        guard isOrthodoxEnglish, let bundle = InterfaceStrings.english else { return source }
        return bundle.localizedString(forKey: source, value: source, table: "Localizable")
        #endif
    }
}

#if !GREEK_ONLY
private enum InterfaceStrings {
    static let english = Bundle.main.url(forResource: "en", withExtension: "lproj").flatMap(Bundle.init(url:))
}
#endif

#if !WIDGET_EXTENSION
extension Locale {
    // The curated title is shared by the library, Today and the widget. Bundled
    // English metadata is a fallback for new catalogue entries.
    func catalogueTitle(_ greek: String, english: String?) -> String {
        guard isOrthodoxEnglish else { return greek.interfaceGreek }
        let reviewed = orthodox(greek)
        if reviewed != greek { return reviewed }
        guard let english, !english.isEmpty else { return greek.interfaceGreek }
        return english
    }

    func bibleBookName(_ book: Book) -> String {
        catalogueTitle(book.titleGreek, english: book.titleEnglish)
    }
}

#if !GREEK_ONLY
struct AppLanguageMenu: View {
    @AppStorage(AppLanguage.key) private var language = AppLanguage.greek
    @Environment(\.locale) private var locale
    var inSettings = false

    var body: some View {
        Menu {
            Picker("Γλώσσα", selection: $language) {
                ForEach(AppLanguage.allCases, id: \.self) { option in
                    Text(verbatim: option.title).tag(option)
                }
            }
        } label: {
            if inSettings {
                HStack(spacing: 12) {
                    Image(systemName: "globe").foregroundStyle(Gild.accentForeground).frame(width: 24)
                    Text("Γλώσσα").font(.subheadline.weight(.medium))
                    Spacer(minLength: 4)
                    Text(verbatim: language.title).font(.subheadline).foregroundStyle(Paper.inkSoft)
                    Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(Paper.inkMute)
                }
                .frame(minHeight: 50).contentShape(Rectangle())
            } else {
                HStack(spacing: 5) {
                    Image(systemName: "globe")
                    Text(verbatim: language.title)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Gild.accentForeground)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Paper.card, in: Capsule())
                .frame(minHeight: 44)
            }
        }
        .accessibilityLabel(locale.orthodox("Γλώσσα"))
        .accessibilityValue(language.title)
        .accessibilityIdentifier("app.language")
    }
}
#endif
#endif
