import SwiftUI

/// Open the regular prayer reader. Only its explicit check-in records a prayer.
struct PlannerPrayerShortcuts: View {
    @Environment(\.locale) private var locale
    let store: PrayerStore
    let allowedIDs: Set<String>
    let completedIDs: Set<String>
    let style: PlannerShortcutStyle
    let open: (Set<String>) -> Void

    var body: some View {
        if allowedIDs.isEmpty {
            readButton("Επίλεξε προσευχή")
        } else {
            let selected = store.categories.flatMap(\.prayers).filter { allowedIDs.contains($0.id) }
            if selected.isEmpty {
                if store.categories.isEmpty && store.loadError == nil {
                    ProgressView().tint(style.tint).frame(minHeight: 44)
                } else {
                    Text(allowedIDs.count == 1 ? "Η προσευχή δεν είναι διαθέσιμη." : "Οι επιλεγμένες προσευχές δεν είναι διαθέσιμες.")
                        .font(.subheadline).foregroundStyle(Paper.inkSoft)
                }
            } else if allowedIDs.count == 1, let prayer = selected.first {
                let action = completedIDs.contains(prayer.id) ? "Διάβασε ξανά" : "Διάβασε"
                readButton(action)
                    .accessibilityLabel("\(locale.orthodox(action)), \(name(prayer))")
            } else {
                // Keep small sets in library order. For larger sets, surface
                // the next unread prayers and keep the full selection nearby.
                let choices = selected.count > 3
                    ? selected.sorted { !completedIDs.contains($0.id) && completedIDs.contains($1.id) }
                    : selected
                PrayerChipLayout {
                    ForEach(choices.prefix(3)) { prayer in
                        let done = completedIDs.contains(prayer.id)
                        Button { open([prayer.id]) } label: {
                            chip(name(prayer), symbol: done ? "checkmark.circle.fill" : "book", done: done)
                        }
                        .accessibilityValue(done ? "Διαβάστηκε" : "Δεν διαβάστηκε")
                        .accessibilityIdentifier("today.planner.prayer.\(prayer.id)")
                    }
                    if choices.count > 3 {
                        Button { open(allowedIDs) } label: {
                            chip(locale.orthodox("Όλες"), symbol: "list.bullet", done: false)
                        }
                        .accessibilityLabel("Επιλεγμένες προσευχές")
                        .accessibilityIdentifier("today.planner.prayer.all")
                    }
                }
            }
        }
    }

    private func name(_ prayer: Prayer) -> String {
        locale.orthodox(prayer.titleGreek).interfaceGreek
    }

    private func readButton(_ title: String) -> some View {
        Button { open(allowedIDs) } label: {
            Label(locale.orthodox(title), systemImage: "book.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(style.foreground)
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(style.fill, in: Capsule())
        }
        .accessibilityIdentifier("today.planner.activity.prayer")
    }

    private func chip(_ title: String, symbol: String, done: Bool) -> some View {
        let tint = done ? Color.adaptive(Color(red: 0.12, green: 0.43, blue: 0.29),
                                         Color(red: 0.40, green: 0.80, blue: 0.58)) : style.tint
        return Label(title, systemImage: symbol)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(tint)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .frame(minHeight: 44)
            .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// Short titles share a row. A long prayer can wrap across the full card width.
private struct PrayerChipLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = frames(for: subviews, width: proposal.width)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (chip, frame) in zip(subviews, frames(for: subviews, width: bounds.width)) {
            chip.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                       anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(for subviews: Subviews, width: CGFloat?) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, bottom: CGFloat = 0
        return subviews.map { chip in
            let ideal = chip.sizeThatFits(.unspecified)
            let limit = width ?? .infinity
            let size = ideal.width > limit ? chip.sizeThatFits(.init(width: limit, height: nil)) : ideal
            if x > 0 && x + size.width > limit {
                x = 0
                y = bottom + 7
            }
            let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
            x = frame.maxX + 7
            bottom = max(bottom, frame.maxY)
            return frame
        }
    }
}
