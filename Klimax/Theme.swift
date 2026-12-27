//
//  Theme.swift
//  Klimax
//
//  Ἡ παλέτα εἶναι τώρα «προσαρμοζόμενη»: κάθε χρῶμα ξέρει καὶ τὴν ἀνοιχτή του
//  ἐκδοχὴ (light mode, τὸ γνωστὸ «χαρτί») καὶ τὴ σκοτεινή του (dark mode,
//  «νύχτα»). Τὸ iOS διαλέγει ἀνάλογα μὲ τὴ ρύθμιση τοῦ τηλεφώνου, ὥστε ὅλη
//  ἡ ἐφαρμογὴ νὰ γίνεται μόνη της ἀνοιχτὴ τὴ μέρα καὶ σκοτεινὴ τὸ βράδυ.
//  Κάθε ὀθόνη ποὺ χρησιμοποιεῖ τὴν Paper προσαρμόζεται αὐτόματα.
//

import SwiftUI
import UIKit

// Quiet accents for the different kinds of reading in Logos. The canvas stays
// white; colour belongs to the content rather than to a whole page.
enum LogosReadingPalette {
    static let scripture = Gild.accentForeground
    static let saints = Color.adaptive(Color(red: 0.25, green: 0.40, blue: 0.33), Color(red: 0.64, green: 0.77, blue: 0.68))
    static let stories = Color.adaptive(Color(red: 0.53, green: 0.34, blue: 0.18), Color(red: 0.82, green: 0.68, blue: 0.47))
    static let journey = Color.adaptive(Color(red: 0.25, green: 0.40, blue: 0.57), Color(red: 0.61, green: 0.75, blue: 0.87))
}

struct LogosReadingSurface: ViewModifier {
    let tint: Color
    var cornerRadius: CGFloat = 24
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                shape.fill(Paper.card)
                    .overlay(shape.fill(LinearGradient(colors: [tint.opacity(0.065), .clear],
                        startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .shadow(color: .black.opacity(0.025), radius: 12, y: 4)
            }
            .overlay(shape.stroke(Paper.hairline.opacity(0.65), lineWidth: 0.7))
    }
}

enum LogosObjectKind {
    case scripture, iconPanel, quotation, manuscript, journey

    var texture: String {
        switch self {
        case .scripture: "LogosMaterialLeather"
        case .iconPanel: "LogosMaterialGesso"
        case .quotation: "LogosMaterialPaper"
        case .manuscript: "LogosMaterialParchment"
        case .journey: "LogosMaterialLinen"
        }
    }
    var radius: CGFloat {
        switch self {
        case .scripture: 12
        case .iconPanel: 18
        case .quotation: 18
        case .manuscript: 12
        case .journey: 16
        }
    }
    static let foil = Color(red: 0.86, green: 0.73, blue: 0.47)
    var ink: Color { self == .scripture ? Color(red: 0.96, green: 0.90, blue: 0.75) : Paper.ink }
    var secondaryInk: Color { self == .scripture ? Self.foil.opacity(0.9) : Paper.inkSoft }
    var accent: Color { self == .scripture ? Self.foil : Gild.accentForeground }
    var base: Color {
        self == .scripture
            ? Color.adaptive(Color(red: 0.29, green: 0.065, blue: 0.105), Color(red: 0.22, green: 0.045, blue: 0.075))
            : Paper.card
    }
}

/// The card itself is the object: cover, icon panel, quotation paper or
/// manuscript leaf. Texture is clipped to its exact bounds and ignores taps.
struct LogosObjectSurface: ViewModifier {
    let kind: LogosObjectKind
    var coverColor: Color? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: kind.radius, style: .continuous)
        let base = coverColor ?? kind.base
        content
            .background {
                GeometryReader { geometry in
                    ZStack {
                        base
                        PreparedCardArtwork(kind.texture) { image in
                            image.resizable().scaledToFill()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped().colorMultiply(base)
                        }
                        edgeDetail
                    }
                    .clipShape(shape)
                }
                .allowsHitTesting(false).accessibilityHidden(true)
            }
            .clipShape(shape)
            .overlay(shape.stroke(kind == .scripture ? Color.black.opacity(0.2) : Paper.hairline.opacity(0.6), lineWidth: 0.7)
                .allowsHitTesting(false))
            .background { shape.fill(base).shadow(color: .black.opacity(0.065), radius: 8, y: 4) }
    }

    @ViewBuilder private var edgeDetail: some View {
        switch kind {
        case .scripture:
            DashboardMaterial.book.edges(accent: kind.accent)
        case .iconPanel:
            RoundedRectangle(cornerRadius: 12).stroke(Paper.gold.opacity(0.25), lineWidth: 2).padding(5)
            RoundedRectangle(cornerRadius: 8).stroke(Paper.gold.opacity(0.16), lineWidth: 0.6).padding(11)
        case .quotation:
            DashboardMaterial.paper.edges(accent: Paper.ink)
        case .manuscript:
            DashboardMaterial.parchment.edges(accent: LogosReadingPalette.stories)
        case .journey:
            HStack(spacing: 5) {
                Rectangle().fill(Paper.ink.opacity(0.09)).frame(width: 1)
                Rectangle().fill(Paper.card.opacity(0.7)).frame(width: 1)
                Spacer(minLength: 0)
            }.padding(.leading, 10)
        }
    }
}

/// Static, cached artwork that occupies the surface rather than affecting the
/// card's layout. Native text remains outside the image and grows with content.
struct LibraryArtworkSurface: ViewModifier {
    let asset: String
    var cornerRadius: CGFloat = 18
    var dimInDark = false
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                GeometryReader { geometry in
                    PreparedCardArtwork(asset) { image in
                        image.resizable().scaledToFill()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                    }
                    .overlay(Color.black.opacity(dimInDark && scheme == .dark ? 0.78 : 0))
                }
                .allowsHitTesting(false).accessibilityHidden(true)
            }
            .clipShape(shape)
            .overlay(shape.stroke(Paper.hairline.opacity(0.55), lineWidth: 0.7).allowsHitTesting(false))
            .background { shape.fill(Paper.card).shadow(color: .black.opacity(0.055), radius: 8, y: 4) }
    }
}

/// Keep the native text layout whenever the longest word fits. Only scale
/// the label when a column is narrower than that word at the chosen font.
struct LibraryCardTitle: View {
    let title: String
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        ViewThatFits(in: .horizontal) {
            WholeWordTitleLayout {
                Text(title)
                ForEach(Array(title.split(whereSeparator: \.isWhitespace).enumerated()), id: \.offset) { _, word in
                    Text(String(word)).fixedSize().hidden().accessibilityHidden(true)
                }
            }
            VStack(alignment: alignment, spacing: 0) {
                ForEach(Array(title.split(whereSeparator: \.isWhitespace).enumerated()), id: \.offset) { _, word in
                    Text(String(word)).lineLimit(1).minimumScaleFactor(0.55)
                }
            }
        }.accessibilityElement(children: .ignore).accessibilityLabel(title)
    }
}

private struct WholeWordTitleLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let label = subviews.first else { return .zero }
        let longestWord = subviews.dropFirst().map { ceil($0.sizeThatFits(.unspecified).width) }.max() ?? 0
        // ViewThatFits asks for ideal width to decide whether this alternative fits.
        let ideal = label.sizeThatFits(.unspecified).width
        let proposed = proposal.width ?? longestWord
        let width = max(longestWord, min(ideal, proposed))
        return CGSize(width: width, height: label.sizeThatFits(.init(width: width, height: nil)).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: .init(bounds.size))
    }
}

extension String {
    private static let interfaceGreekWords = try? NSRegularExpression(pattern: "[\\p{Greek}\\p{M}]+")
    /// Display-only spelling for interface/catalogue labels. Never apply to a
    /// scripture verse, prayer body, quotation, stored identifier or user entry.
    var interfaceGreek: String {
        let unaccented: Set<String> = [
            "το", "του", "τον", "την", "τα", "των", "τους", "τις", "της", "τω", "τη",
            "και", "να", "θα", "με", "σε", "για", "στο", "στον", "στη", "στην", "στις",
            "στα", "στους", "στων", "δε", "δεν", "μη", "μην", "αν", "ως", "πριν", "προ",
            "μου", "σου", "μας", "σας", "τι", "απ", "εκ", "εν"
        ]
        return Self.monotonicInterfaceText(self, unaccented: unaccented)
    }

    private static func monotonicInterfaceText(_ text: String, unaccented: Set<String>) -> String {
        guard let words = interfaceGreekWords else { return text }
        var result = text
        for match in words.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let range = Range(match.range, in: result) else { continue }
            let original = String(result[range])
            var scalars = original.decomposedStringWithCanonicalMapping.unicodeScalars.compactMap { scalar -> Unicode.Scalar? in
                switch scalar.value {
                case 0x0313, 0x0314, 0x0345: return nil
                case 0x0300, 0x0342: return Unicode.Scalar(0x0301)
                default: return scalar
                }
            }
            let plain = String(String.UnicodeScalarView(scalars.filter { $0.value != 0x0301 }))
                .precomposedStringWithCanonicalMapping.lowercased()
            if unaccented.contains(plain) || original.lowercased() == "ποὺ" || original.lowercased() == "πὼς"
                || (original.count > 1 && original == original.uppercased()) {
                scalars.removeAll { $0.value == 0x0301 }
            }
            result.replaceSubrange(range, with: String(String.UnicodeScalarView(scalars)).precomposedStringWithCanonicalMapping)
        }
        return result
    }
}

extension Color {
    /// Ἕνα χρῶμα μὲ δύο ἐκδοχές: light καὶ dark. Τὸ σύστημα διαλέγει μόνο του.
    static func adaptive(_ light: Color, _ dark: Color) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

enum Paper {
    // Ἀνοιχτὴ ἐκδοχή = τὸ σημερινὸ «χαρτί». Σκοτεινὴ = «νύχτα».
    static let bg = Color.adaptive(
        Color(red: 0.985, green: 0.984, blue: 0.980),
        Color(red: 0.071, green: 0.082, blue: 0.110))

    static let card = Color.adaptive(
        Color(red: 1.000, green: 0.996, blue: 0.985),
        Color(red: 0.106, green: 0.122, blue: 0.157))

    static let ink = Color.adaptive(
        Color(red: 0.157, green: 0.129, blue: 0.090),
        Color(red: 0.953, green: 0.925, blue: 0.855))

    static let inkSoft = Color.adaptive(
        Color(red: 0.376, green: 0.333, blue: 0.255),
        Color(red: 0.953, green: 0.925, blue: 0.855).opacity(0.78))

    static let inkMute = Color.adaptive(
        Color(red: 0.557, green: 0.514, blue: 0.435),
        Color(red: 0.953, green: 0.925, blue: 0.855).opacity(0.55))

    static let hairline = Color.adaptive(
        Color(red: 0.157, green: 0.129, blue: 0.090).opacity(0.08),
        Color.white.opacity(0.12))

    static let gold = Gild.gold

    // Κλειδωμένα σκαλιά, ὁρατὰ καθαρὰ καὶ στὶς δύο διαθέσεις.
    static let lockedFill = Color.adaptive(
        Color(red: 0.157, green: 0.129, blue: 0.090).opacity(0.05),
        Color.white.opacity(0.06))

    static let lockedRing = Color.adaptive(
        Color(red: 0.157, green: 0.129, blue: 0.090).opacity(0.12),
        Color.white.opacity(0.12))

    static let lockedIcon = Color.adaptive(
        Color(red: 0.157, green: 0.129, blue: 0.090).opacity(0.35),
        Color.white.opacity(0.35))
}

/// A gentle press-scale for tappable cards.
struct CalmCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.30, dampingFraction: 0.70), value: configuration.isPressed)
    }
}

/// Let the navigation bar group the controls on one glass surface. Each action
/// must remain a separate toolbar item with its own accessibility hit target.
struct ReaderToolbar: ToolbarContent {
    @Binding var fontSize: Double
    let searchLabel: LocalizedStringKey
    let search: (() -> Void)?
    var fontRange: ClosedRange<Double> = 15...30

    var body: some ToolbarContent {
        if let search {
            ToolbarItem(placement: .topBarTrailing) {
                Button(searchLabel, systemImage: "magnifyingglass", action: search)
                    .labelStyle(.iconOnly)
                    .tint(Paper.gold)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            ReaderFontSizeButton(fontSize: $fontSize, direction: .smaller, range: fontRange)
        }
        ToolbarItem(placement: .topBarTrailing) {
            ReaderFontSizeButton(fontSize: $fontSize, direction: .larger, range: fontRange)
        }
    }
}

struct ReaderFontSizeButton: View {
    enum Direction { case smaller, larger }
    @Binding var fontSize: Double
    let direction: Direction
    var standalone = false
    var range: ClosedRange<Double> = 15...30

    var body: some View {
        let smaller = direction == .smaller
        let next = min(range.upperBound, max(range.lowerBound, fontSize + (smaller ? -2 : 2)))
        Button { fontSize = next } label: {
            Image(systemName: smaller ? "textformat.size.smaller" : "textformat.size.larger")
                .foregroundStyle(Paper.inkSoft)
                .frame(width: standalone ? 44 : nil, height: standalone ? 44 : nil)
                .contentShape(Rectangle())
        }
        .disabled(next == fontSize)
        .accessibilityLabel(smaller ? "Μικρότερα γράμματα" : "Μεγαλύτερα γράμματα")
        .accessibilityValue("\(Int(fontSize))")
    }
}

/// A thin gold progress bar on a faint track.
struct ProgressBar: View {
    let fraction: Double
    var tint: Color = Paper.gold

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Paper.ink.opacity(0.08))
                Capsule().fill(tint)
                    .frame(width: geo.size.width * max(0, min(1, fraction)))
            }
        }
    }
}

extension Text {
    func rootTabTitle() -> some View {
        font(.system(size: 25, weight: .heavy))
            .tracking(-0.9)
            .lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(Paper.ink)
    }
}

/// The app's compact "liquid glass" treatment, with a quiet material fallback
/// for systems before the native glass effect became available.
extension View {
    @ViewBuilder
    func glassCircleFallback<S: Shape>(shape: S, interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: shape)
            } else {
                self.glassEffect(.regular, in: shape)
            }
        } else {
            self
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.25), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        }
    }

    @ViewBuilder
    func klimaxLiquidGlass<S: InsettableShape>(
        in shape: S,
        selected: Bool = false,
        interactive: Bool = true
    ) -> some View {
        let blueWash = LinearGradient(
            colors: [
                Color.adaptive(
                    Color(red: 0.82, green: 0.91, blue: 1.0).opacity(selected ? 0.34 : 0.24),
                    Color(red: 0.12, green: 0.19, blue: 0.29).opacity(selected ? 0.40 : 0.28)
                ),
                Color.adaptive(
                    .white.opacity(selected ? 0.08 : 0.045),
                    Color(red: 0.04, green: 0.10, blue: 0.18).opacity(selected ? 0.22 : 0.16)
                ),
                Color.adaptive(
                    Color(red: 0.58, green: 0.77, blue: 1.0).opacity(selected ? 0.18 : 0.12),
                    Color(red: 0.04, green: 0.13, blue: 0.24).opacity(selected ? 0.34 : 0.24)
                )
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        let shine = LinearGradient(
            colors: [
                Color.adaptive(.white.opacity(0.28), Color(red: 0.30, green: 0.48, blue: 0.76).opacity(0.075)),
                Color.adaptive(.white.opacity(0.06), Color(red: 0.08, green: 0.18, blue: 0.32).opacity(0.06)),
                .clear
            ],
            startPoint: .topLeading,
            endPoint: .center
        )

        let stroke = LinearGradient(
            colors: [
                Color.adaptive(
                    .white.opacity(selected ? 0.72 : 0.50),
                    Color(red: 0.48, green: 0.61, blue: 0.80).opacity(selected ? 0.34 : 0.22)
                ),
                Color.adaptive(
                    Color(red: 0.56, green: 0.76, blue: 1.0).opacity(selected ? 0.42 : 0.26),
                    Color(red: 0.22, green: 0.35, blue: 0.56).opacity(selected ? 0.22 : 0.14)
                ),
                Color.adaptive(
                    .white.opacity(0.03),
                    Color(red: 0.07, green: 0.14, blue: 0.25).opacity(0.18)
                )
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        if #available(iOS 26.0, *) {
            if interactive {
                self
                    .glassEffect(.regular.interactive(), in: shape)
                    .background(shape.fill(blueWash))
                    .overlay(shape.fill(shine).blendMode(.plusLighter).allowsHitTesting(false))
                    .overlay(shape.strokeBorder(stroke, lineWidth: selected ? 0.85 : 0.55).allowsHitTesting(false))
                    .shadow(color: Color.adaptive(.black.opacity(0.035), .clear), radius: 8, x: 0, y: 4)
            } else {
                self
                    .glassEffect(.regular, in: shape)
                    .background(shape.fill(blueWash))
                    .overlay(shape.fill(shine).blendMode(.plusLighter).allowsHitTesting(false))
                    .overlay(shape.strokeBorder(stroke, lineWidth: selected ? 0.85 : 0.55).allowsHitTesting(false))
                    .shadow(color: Color.adaptive(.black.opacity(0.025), .clear), radius: 6, x: 0, y: 3)
            }
        } else {
            self
                .background(.ultraThinMaterial, in: shape)
                .background(shape.fill(blueWash))
                .overlay(shape.fill(shine).blendMode(.plusLighter).allowsHitTesting(false))
                .overlay(shape.strokeBorder(stroke, lineWidth: selected ? 0.85 : 0.55).allowsHitTesting(false))
                .shadow(color: Color.adaptive(.black.opacity(0.035), .clear), radius: 8, x: 0, y: 4)
        }
    }
}
