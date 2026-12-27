import SwiftUI

struct DashboardLiturgyMark: View {
    var body: some View {
        LogosOrthodoxCross()
            .stroke(Color(red: 0.98, green: 0.85, blue: 0.56), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .frame(width: 21, height: 28)
            .frame(width: 42, height: 48)
            .background(Color(red: 0.17, green: 0.26, blue: 0.22))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 21, bottomLeadingRadius: 6,
                                              bottomTrailingRadius: 6, topTrailingRadius: 21))
            .accessibilityHidden(true)
    }
}

struct LogosOrthodoxCross: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
            path.move(to: CGPoint(x: rect.minX + rect.width * x1, y: rect.minY + rect.height * y1))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * x2, y: rect.minY + rect.height * y2))
        }
        line(0.5, 0.04, 0.5, 0.96)
        line(0.31, 0.22, 0.69, 0.22)
        line(0.12, 0.40, 0.88, 0.40)
        line(0.30, 0.69, 0.70, 0.82)
        return path
    }
}

/// Keep the colour in the paper, with the rule itself in neutral ink.
struct DashboardFastingWash: View {
    let tint: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let pigment = tint.mix(with: .gray, by: 0.20)
        let strength = scheme == .dark ? 0.18 : 0.16
        LinearGradient(stops: [
            .init(color: pigment.opacity(strength), location: 0),
            .init(color: pigment.opacity(strength * 0.5), location: 0.35),
            .init(color: .clear, location: 0.78)
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct DashboardFastingFood: View {
    let symbol: String
    let tint: Color
    let width: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let drawing = FastingIllustration(symbol: symbol)
        let ink = tint.mix(with: scheme == .dark ? .white : .black, by: scheme == .dark ? 0.5 : 0.30)
        let weight: CGFloat = width < 40 ? 2 : 1.45
        ZStack {
            drawing.wash.fill(tint.opacity(scheme == .dark ? 0.30 : 0.16))
            drawing.accent.fill(ink)
            drawing.wine.fill(Color(red: 0.55, green: 0.18, blue: 0.24))
            drawing.contour.stroke(ink, style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            if width >= 40 {
                drawing.detail.stroke(ink.opacity(0.78), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            }
        }
        .frame(width: 72, height: 60)
        .scaleEffect(width / 72)
        .frame(width: width, height: width * 60 / 72)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A single 72 × 60 drawing grid keeps the artwork aligned when the date changes.
/// Separate fine strokes so the smallest widgets can omit them.
private struct FastingIllustration {
    var contour = Path()
    var detail = Path()
    var wash = Path()
    var accent = Path()
    var wine = Path()

    init(symbol: String) {
        switch symbol {
        case "wineglass": oilAndWine()
        case "fish": fish()
        case "leaf": wheat()
        case "carrot": cheeseAndEgg()
        default: placeSetting()
        }
    }

    private mutating func oilAndWine() {
        contour.addRoundedRect(in: CGRect(x: 17, y: 4, width: 12, height: 4), cornerSize: CGSize(width: 1, height: 1))
        contour.start(19, 8)
        contour.line(19, 18)
        contour.curve(19, 23, 10, 22, 10, 31)
        contour.line(10, 52)
        contour.curve(10, 57, 36, 57, 36, 52)
        contour.line(36, 31)
        contour.curve(36, 22, 27, 23, 27, 18)
        contour.line(27, 8)
        wash.start(10, 31)
        wash.line(36, 31)
        wash.line(36, 52)
        wash.curve(36, 57, 10, 57, 10, 52)
        detail.start(14, 32)
        detail.line(14, 48)
        detail.start(22, 11)
        detail.line(22, 18)
        detail.start(10, 31)
        detail.line(36, 31)
        detail.start(12, 51)
        detail.curve(18, 53, 28, 53, 34, 51)
        accent.addEllipse(in: CGRect(x: 20, y: 41, width: 5, height: 7))
        accent.start(23, 41)
        accent.curve(24, 36, 28, 35, 31, 35)
        accent.curve(29, 39, 26, 41, 23, 41)

        contour.start(44, 19)
        contour.line(62, 19)
        contour.curve(64, 27, 70, 39, 53, 41)
        contour.curve(36, 39, 42, 27, 44, 19)
        contour.start(53, 41)
        contour.line(53, 52)
        contour.start(44, 55)
        contour.curve(51, 52, 55, 52, 62, 55)
        contour.line(44, 55)
        wine.start(43, 29)
        wine.line(63, 29)
        wine.curve(66, 43, 40, 43, 43, 29)
        detail.start(47, 22)
        detail.line(46, 26)
    }

    private mutating func fish() {
        contour.start(4, 17)
        contour.curve(10, 19, 14, 24, 18, 26)
        contour.curve(35, 8, 55, 14, 68, 28)
        contour.curve(55, 42, 35, 48, 18, 31)
        contour.curve(13, 33, 9, 39, 4, 40)
        contour.curve(9, 31, 9, 26, 4, 17)
        wash = contour
        contour.start(29, 18)
        contour.curve(32, 13, 42, 9, 50, 10)
        contour.line(46, 15)
        contour.start(51, 17)
        contour.curve(46, 24, 46, 32, 52, 38)
        contour.start(46, 28)
        contour.curve(41, 28, 36, 31, 33, 34)
        contour.curve(39, 34, 43, 33, 46, 28)
        accent.addEllipse(in: CGRect(x: 55, y: 22, width: 3.5, height: 3.5))
        detail.start(62, 29)
        detail.line(67, 28)
        detail.start(18, 26)
        detail.curve(27, 25, 37, 20, 47, 22)
        for x in stride(from: CGFloat(25), through: 41, by: 4) {
            detail.start(x, 25)
            detail.curve(x - 3, 26, x - 3, 28, x, 29)
        }
        for y in [22, 26, 30, 34] {
            detail.start(9, CGFloat(y))
            detail.line(15, 28)
        }
        detail.start(13, 46)
        detail.line(47, 46)
        detail.start(33, 50)
        detail.line(57, 50)
    }

    private mutating func wheat() {
        // Two ears of wheat at different inclinations, joined at the stem.
        for angle in [-0.38, 0.60] {
            let transform = CGAffineTransform(translationX: 31, y: 56).rotated(by: angle)
            var stem = Path()
            var grains = Path()
            var awns = Path()
            stem.start(0, 0)
            stem.line(0, -42)
            for side: CGFloat in [-1, 1] {
                for i in 0..<4 {
                    let y = -15 - CGFloat(i * 7) - (side > 0 ? 2 : 0)
                    grains.start(0, y)
                    grains.curve(5 * side, y - 1, 6 * side, y - 5, 6 * side, y - 9)
                    grains.curve(2 * side, y - 7, 0, y - 5, 0, y)
                    awns.start(6 * side, y - 9)
                    awns.line(8 * side, y - 14)
                }
            }
            grains.start(0, -42)
            grains.curve(-4, -46, -1, -51, 0, -53)
            grains.curve(1, -51, 4, -46, 0, -42)
            contour.addPath(stem, transform: transform)
            contour.addPath(grains, transform: transform)
            wash.addPath(grains, transform: transform)
            detail.addPath(awns, transform: transform)
        }
        contour.start(31, 56)
        contour.curve(37, 48, 52, 45, 64, 45)
        contour.curve(56, 50, 39, 51, 31, 56)
    }

    private mutating func cheeseAndEgg() {
        contour.start(18, 30)
        contour.curve(16, 21, 22, 7, 30, 7)
        contour.curve(38, 7, 43, 17, 43, 24)
        contour.start(6, 35)
        contour.line(49, 22)
        contour.curve(57, 23, 63, 29, 65, 35)
        contour.line(65, 51)
        contour.line(6, 51)
        contour.closeSubpath()
        wash.addRect(CGRect(x: 6, y: 35, width: 59, height: 16))
        contour.start(6, 35)
        contour.line(65, 35)
        contour.addEllipse(in: CGRect(x: 44, y: 39, width: 7, height: 7))
        contour.addEllipse(in: CGRect(x: 24, y: 42, width: 4, height: 4))
        detail.addEllipse(in: CGRect(x: 39, y: 29, width: 7, height: 2))
        detail.start(22, 23)
        detail.curve(23, 18, 25, 14, 28, 12)
        detail.start(61, 38)
        detail.line(61, 48)
    }

    private mutating func placeSetting() {
        contour.addEllipse(in: CGRect(x: 14, y: 9, width: 42, height: 42))
        wash.addEllipse(in: CGRect(x: 19, y: 14, width: 32, height: 32))
        detail.addPath(wash)
        contour.start(3, 10)
        contour.line(3, 22)
        contour.curve(3, 27, 11, 27, 11, 22)
        contour.line(11, 10)
        contour.start(7, 10)
        contour.line(7, 21)
        contour.start(7, 26)
        contour.line(7, 51)
        contour.start(65, 51)
        contour.line(65, 10)
        contour.curve(61, 13, 60, 23, 60, 31)
        contour.line(65, 31)
        contour.start(28, 39)
        contour.line(39, 26)
        accent.start(35, 31)
        accent.curve(34, 25, 40, 21, 44, 20)
        accent.curve(43, 26, 41, 29, 35, 31)
        accent.start(31, 35)
        accent.curve(33, 32, 39, 31, 43, 33)
        accent.curve(40, 36, 35, 36, 31, 35)
    }
}

private extension Path {
    mutating func start(_ x: CGFloat, _ y: CGFloat) { move(to: CGPoint(x: x, y: y)) }
    mutating func line(_ x: CGFloat, _ y: CGFloat) { addLine(to: CGPoint(x: x, y: y)) }
    mutating func curve(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
    }
}

struct DashboardFastingDay: View {
    @Environment(\.locale) private var locale
    let date: Date
    let selected: Bool
    let weekday: Bool
    let height: CGFloat
    let tint: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let ink = tint.mix(with: dark ? .white : .black, by: dark ? 0.64 : 0.48)
        let selection = dark ? Color(red: 0.60, green: 0.218, blue: 0.191) : Color(red: 0.52, green: 0.157, blue: 0.138)
        let side = min(32, height - (weekday ? 14 : 0))
        let tile = RoundedRectangle(cornerRadius: side * 0.26, style: .continuous)
        VStack(spacing: 2) {
            if weekday {
                Text(date.formatted(.dateTime.weekday(.narrow).locale(locale)))
                    .font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                    .frame(height: 12)
            }
            Text(date.formatted(.dateTime.day()))
                .font(.system(size: min(15, side * 0.56), weight: selected ? .bold : .medium, design: .serif))
                .monospacedDigit()
                .foregroundStyle(selected ? .white : ink)
                .frame(width: side, height: side)
                .background(selected ? selection : tint.opacity(dark ? 0.22 : 0.115), in: tile)
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .contentShape(Rectangle())
    }
}

enum DashboardMaterial: String {
    case book = "LogosMaterialLeather", paper = "LogosMaterialPaper", parchment = "LogosMaterialParchment"

    @ViewBuilder func edges(accent: Color) -> some View {
        let foil = Color(red: 0.86, green: 0.73, blue: 0.47)
        switch self {
        case .book:
            HStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.32), .clear, .white.opacity(0.08), .black.opacity(0.16)],
                    startPoint: .leading, endPoint: .trailing).frame(width: 15)
                Rectangle().fill(foil.opacity(0.26)).frame(width: 0.7)
                Spacer(minLength: 0)
            }
            RoundedRectangle(cornerRadius: 5).stroke(foil.opacity(0.32), lineWidth: 0.7)
                .padding(11).padding(.leading, 8)
            VStack(spacing: 1.5) {
                Rectangle().fill(foil.opacity(0.20)).frame(height: 0.5)
                Rectangle().fill(foil.opacity(0.13)).frame(height: 0.5)
            }.padding(.horizontal, 18).padding(.bottom, 4).frame(maxHeight: .infinity, alignment: .bottom)
        case .paper:
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0)); path.addLine(to: CGPoint(x: 22, y: 22))
                path.addLine(to: CGPoint(x: 0, y: 22)); path.closeSubpath()
            }
            .fill(accent.opacity(0.045)).frame(width: 22, height: 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        case .parchment:
            VStack {
                Rectangle().fill(accent.opacity(0.23)).frame(height: 0.7)
                Spacer(minLength: 0)
                Rectangle().fill(accent.opacity(0.13)).frame(height: 0.7)
            }.padding(.horizontal, 17).padding(.vertical, 10)
        }
    }
}

// MARK: - Λόγοι Αγίων

/// Keep all of the original photograph visible, even for standing figures and
/// landscape scenes. Only the blurred continuation behind it is cropped.
private struct SayingWidgetComposition {
    private let ratio: CGFloat
    var portrait: Bool { ratio < 0.90 }

    init(_ image: UIImage?) {
        guard let image, image.size.height > 0, image.size.width > 0 else { ratio = 1; return }
        ratio = image.size.width / image.size.height
    }

    func photograph(in size: CGSize) -> CGSize {
        let width = size.width * (portrait ? 0.56 : 1)
        let height = size.height * (portrait ? 0.92 : 0.56)
        let fittedWidth = min(width, height * ratio)
        return CGSize(width: fittedWidth, height: fittedWidth / ratio)
    }
}

struct DashboardSayingBackground: View {
    let image: UIImage?
    let large: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let composition = SayingWidgetComposition(image)
            let dark = large || scheme == .dark
            ZStack(alignment: .top) {
                dark ? Color(red: 0.078, green: 0.091, blue: 0.103) : Color(red: 1, green: 0.996, blue: 0.985)
                if let image {
                    // Extend the colour field beyond the mask so that blur
                    // cannot leave a pale rim at the edges of the widget.
                    let radius = max(20, min(size.width, size.height) * (large ? 0.07 : 0.19))
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: size.width + 4 * radius, height: size.height + 4 * radius)
                        .clipped().blur(radius: radius).saturation(large ? 1 : 1.3)
                        .opacity(large ? 0.85 : dark ? 0.27 : 0.35)
                        .position(x: size.width / 2, y: size.height / 2)
                    if large {
                        let fit = composition.photograph(in: size)
                        Image(uiImage: image).resizable().interpolation(.high).scaledToFit()
                            .frame(width: fit.width, height: fit.height)
                            .mask {
                                LinearGradient(stops: [
                                    .init(color: fit.width < size.width - 1 ? .clear : .black, location: 0),
                                    .init(color: .black, location: 0.12),
                                    .init(color: .black, location: 0.88),
                                    .init(color: composition.portrait || fit.width >= size.width - 1 ? .black : .clear, location: 1)
                                ], startPoint: .leading, endPoint: .trailing)
                            }
                            .mask {
                                LinearGradient(stops: [
                                    .init(color: .black, location: 0.87),
                                    .init(color: .clear, location: 1)
                                ], startPoint: .top, endPoint: .bottom)
                            }
                            .frame(width: size.width, alignment: composition.portrait ? .trailing : .center)
                    }
                }
                if large {
                    if composition.portrait {
                        LinearGradient(stops: [
                            .init(color: .black.opacity(0.76), location: 0),
                            .init(color: .black.opacity(0.66), location: 0.44),
                            .init(color: .clear, location: 0.59)
                        ], startPoint: .leading, endPoint: .trailing)
                    }
                    LinearGradient(stops: [
                        .init(color: .clear, location: composition.portrait ? 0.75 : 0.40),
                        .init(color: .black.opacity(0.64), location: composition.portrait ? 0.92 : 0.56),
                        .init(color: .black.opacity(0.82), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The native Today button and WidgetKit's URL share this typesetting. Each
/// host supplies its own interactive pager outside the quotation.
struct DashboardSayingContent: View {
    @Environment(\.locale) private var locale
    let image: UIImage?
    let quote: String
    let saint: String
    let category: String?
    let small: Bool
    let large: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if large {
                if SayingWidgetComposition(image).portrait {
                    VStack(alignment: .leading, spacing: 11) {
                        heading
                        Spacer(minLength: 0)
                        quotation(size: min(22, max(18, size.width * 0.064)), lines: size.height > 275 ? 7 : 6)
                        VStack(alignment: .leading, spacing: 3) {
                            attribution
                            if let category, size.height > 265 {
                                Text(locale.orthodox(category)).font(.system(size: 11)).lineLimit(2).opacity(0.8)
                            }
                        }.layoutPriority(1)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(.white)
                    .frame(width: size.width * 0.422, height: size.height, alignment: .leading)
                } else {
                    VStack(alignment: .leading, spacing: 7) {
                        quotation(size: min(23, max(18, size.height * 0.073)), lines: 3)
                        HStack(spacing: 6) {
                            Image(systemName: "quote.opening").font(.system(size: 11, weight: .semibold))
                            attribution
                            if let category {
                                ViewThatFits(in: .horizontal) {
                                    Text("·  " + locale.orthodox(category)).font(.system(size: 12)).fixedSize().opacity(0.8)
                                    Color.clear.frame(width: 0, height: 0)
                                }
                            }
                        }.layoutPriority(1)
                    }
                    .foregroundStyle(.white)
                    .frame(width: size.width, height: size.height * 0.36, alignment: .bottomLeading)
                    .frame(height: size.height, alignment: .bottom)
                }
            } else {
                VStack(alignment: .leading, spacing: size.height < 92 ? 3 : 5) {
                    heading
                    quotation(size: small ? 15 : 17, lines: 3)
                    Spacer(minLength: 0)
                    attribution
                }
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .foregroundStyle(scheme == .dark ? Color.white : Color(red: 0.10, green: 0.09, blue: 0.07))
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var heading: some View {
        Label("Λόγοι Αγίων", systemImage: "quote.opening")
            .font(.system(size: 11, weight: .semibold))
            .lineLimit(1).minimumScaleFactor(0.83)
            .opacity(0.9).layoutPriority(1)
    }

    private func quotation(size: CGFloat, lines: Int) -> some View {
        Text(quote)
            .font(.system(size: size, weight: large ? .medium : .regular, design: .serif))
            .multilineTextAlignment(.leading)
            .lineLimit(lines).lineSpacing(large ? 2 : 1)
            .minimumScaleFactor(0.88)
    }

    private var attribution: some View {
        Text(saint)
            .font(.system(size: small ? 11 : 13, weight: .semibold))
            .lineLimit(1).minimumScaleFactor(0.82)
            .layoutPriority(1)
    }
}

// The same face fits the Today card and the smaller WidgetKit content area.
// Its hosts provide a local button or an App Intent for the ring.
struct DashboardGoalFace<Control: View>: View {
    let item: PhoneWidgetItem
    let accent: Color
    @ViewBuilder let control: (DashboardGoalRing) -> Control

    var body: some View {
        GeometryReader { proxy in
            let tight = proxy.size.height < 125
            let diameter = max(44, min(80, proxy.size.width - 52, proxy.size.height * 0.53))
            VStack(spacing: tight ? 4 : 6) {
                Label(LocalizedStringKey(item.isWeekly == true ? "Εβδομάδα" : "Σήμερα"), systemImage: item.symbol)
                    .font(.system(size: tight ? 10 : 11, weight: .semibold))
                    .lineLimit(1).foregroundStyle(accent)
                control(DashboardGoalRing(item: item, accent: accent, diameter: diameter))
                Text(item.title)
                    .font(.system(size: tight ? 14 : 16, weight: .semibold, design: .serif))
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.78)
                    .allowsTightening(true)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

struct DashboardGoalRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var dimmed
    let item: PhoneWidgetItem
    let accent: Color
    let diameter: CGFloat

    static let green = Color(red: 0.085, green: 0.46, blue: 0.295)
    static let sweepDuration = 0.42

    var body: some View {
        let fraction = item.goalFraction
        let done = fraction == 1
        let line = diameter * 0.082
        let animate = !reduceMotion && !dimmed
        let delay = done ? Self.sweepDuration : 0
        let fill: Animation? = animate ? .easeOut(duration: 0.16).delay(delay) : nil
        let pop: Animation? = animate ? .spring(duration: 0.36, bounce: done ? 0.48 : 0).delay(delay) : nil
        let buttonInk = Color(uiColor: .systemBackground)
        ZStack {
            Circle().fill(accent.opacity(0.045))
            Circle().strokeBorder(accent.opacity(0.15), lineWidth: line)
            // Keep the path mounted at both extremes. WidgetKit interpolates
            // the two entries without an onAppear, timers or extra timelines.
            Circle().inset(by: line / 2).trim(from: 0, to: fraction)
                .stroke(accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(animate ? .easeInOut(duration: Self.sweepDuration) : nil, value: fraction)
            Circle().fill(Self.green).opacity(done ? 1 : 0)
                .animation(fill, value: done)
            Text(item.goalCount)
                .font(.system(size: diameter * 0.285, weight: .bold, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                .foregroundStyle(done ? Color.white : accent)
                .animation(fill, value: done)
                .contentTransition(.numericText(value: Double(item.planProgress ?? 0)))
                .animation(animate ? .easeOut(duration: 0.22) : nil, value: item.planProgress)
                .frame(width: diameter * 0.69)
        }
        .frame(width: diameter, height: diameter)
        .overlay(alignment: .bottomTrailing) {
            if item.canCheckIn == true || done {
                let side = max(21, diameter * 0.355)
                Image(systemName: done ? "checkmark" : "plus")
                    .font(.system(size: side * 0.51, weight: .bold))
                    .foregroundStyle(done ? Self.green : buttonInk)
                    .frame(width: side, height: side)
                    .background(done ? Color.white : accent, in: Circle())
                    .overlay(Circle().strokeBorder(buttonInk, lineWidth: 1.6))
                    .contentTransition(.identity)
                    .transition(.scale.combined(with: .opacity))
                    .id(done)
                    .animation(pop, value: done)
            }
        }
        .scaleEffect(done ? 1.025 : 0.955)
        .animation(pop, value: done)
        .contentShape(Rectangle())
    }
}

struct DashboardGoalArrow: View {
    let direction: Int
    var body: some View {
        Image(systemName: direction < 0 ? "chevron.left" : "chevron.right")
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 32, height: 50)
            .contentShape(Rectangle())
    }
}
