import SwiftUI

struct ScriptureStudyView: View {
    let study: ScriptureStudy
    let fontSize: Double
    @Binding var target: Int?
    let completion: ChapterReadButton
    let isVisiblePage: Bool
    let readVerse: (Int) -> Void
    @ScaledMetric(relativeTo: .body) private var baseSize = 17.0

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Κεφάλαιο \(study.chapter)")
                        .font(.subheadline.bold())
                        .foregroundStyle(LogosReadingPalette.scripture)
                        .padding(.top, 18).padding(.bottom, 8)
                        .id(0)
                    Text(study.title)
                        .font(.system(.title, design: .serif).bold())
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 20)
                    HStack(spacing: 12) {
                        Text("Σύνοψη").font(.subheadline.bold())
                            .foregroundStyle(Paper.inkSoft)
                        Rectangle().fill(Paper.hairline).frame(height: 1)
                    }
                    ForEach(study.passages) { passage in
                        StudyPassageView(passage: passage, fontSize: max(15, baseSize * fontSize / 21),
                                         readVerse: readVerse, scroll: proxy)
                            .padding(.vertical, 18)
                            .id(passage.start)
                        if passage.start != study.passages.last?.start {
                            Divider()
                        }
                    }
                    Divider()
                    Text("Οι ερμηνείες αποδίδουν σε σύγχρονα ελληνικά το νόημα των πατερικών σχολίων.")
                        .font(.footnote).foregroundStyle(Paper.inkSoft)
                        .padding(.top, 18)
                    completion
                }
                .frame(maxWidth: 620, alignment: .leading)
                .padding(.horizontal, 22).padding(.bottom, 40)
                .foregroundStyle(Paper.ink)
                .background {
                    if #available(iOS 26.0, *) {
                        ChapterScrollSource(active: isVisiblePage)
                    }
                }
            }
            .onChange(of: target) { _, verse in
                guard let verse else { return }
                proxy.scrollTo(verse, anchor: .top)
                target = nil
            }
        }
    }
}

private struct StudyPassageView: View {
    let passage: ScriptureStudy.Passage
    let fontSize: Double
    let readVerse: (Int) -> Void
    let scroll: ScrollViewProxy
    @Environment(\.scriptureGuide) private var guide
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let accent = LogosReadingPalette.scripture

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { readVerse(passage.start) } label: {
                HStack(spacing: 10) {
                    Text(passage.rangeLabel)
                        .font(.subheadline.bold().monospacedDigit())
                        .fixedSize()
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(accent.opacity(0.085), in: Capsule())
                    Text(passage.title)
                        .font(.system(.title3, design: .serif).bold())
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "book").font(.footnote.weight(.medium))
                }
                .frame(minHeight: 44)
                .foregroundStyle(accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(passage.start == passage.end
                ? "Στίχος \(passage.start). \(passage.title)"
                : "Στίχοι \(passage.rangeLabel). \(passage.title)")
            .accessibilityHint("Επιστροφή στο πρωτότυπο κείμενο")
            .accessibilityIdentifier("scripture.study.verses.\(passage.start)")
            .allowsHitTesting(guide == nil).accessibilityHidden(guide != nil)
            Text(passage.summary)
                .font(.system(size: fontSize, design: .serif)).lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    if let guide {
                        if guide.wrappedValue == .interpretation { guide.wrappedValue = .read }
                        else if guide.wrappedValue == .read { guide.wrappedValue = .done }
                        return
                    }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                        expanded.toggle()
                    }
                } label: {
                    HStack {
                        Text("Ερμηνεία").font(.subheadline.bold())
                        Spacer()
                        Image(systemName: "chevron.down").font(.footnote.bold())
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .foregroundStyle(accent)
                    .padding(.vertical, 10)
                    .frame(minHeight: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(passage.start == passage.end
                    ? "Ερμηνεία, στίχος \(passage.start)"
                    : "Ερμηνεία, στίχοι \(passage.rangeLabel)")
                .accessibilityValue(expanded ? "Ανοιχτή" : "Κλειστή")
                .accessibilityIdentifier("scripture.study.interpretation.\(passage.start)")
                if expanded {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(passage.question).font(.system(size: fontSize, weight: .semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text(passage.interpretation)
                            .font(.system(size: fontSize, design: .serif)).lineSpacing(5)
                        Divider()
                        ForEach(passage.sources, id: \.label) { source in
                            Text(verbatim: source.label)
                                .font(.footnote)
                                .foregroundStyle(Paper.inkSoft)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 15)
            .background(accent.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
            .id("interpretation-\(passage.start)")
            .guideFocus(passage.start == 1 && (guide?.wrappedValue == .interpretation || guide?.wrappedValue == .read), radius: 16)
            .onChange(of: guide?.wrappedValue, initial: true) { _, step in
                guard let step, passage.start == 1 else { return }
                expanded = step == .read
                if step == .interpretation || step == .read {
                    scroll.scrollTo("interpretation-1", anchor: .center)
                }
            }
            .onChange(of: expanded) { _, isOpen in
                guard isOpen else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.26)) {
                    scroll.scrollTo("interpretation-\(passage.start)")
                }
            }
        }
    }
}
