import CoreGraphics

enum WidgetReorder {
    /// Native long-press drops provide a destination widget, not the lifted
    /// card's center. Only span a row when a wider card crosses a small one.
    static func dropIndex(from: Int, over target: Int, frames: [CGRect]) -> Int {
        guard frames.indices.contains(from), frames.indices.contains(target) else { return from }
        let row = frames[target]
        guard frames[from].width > row.width else { return target }
        if target < from {
            return frames.firstIndex { $0.minY == row.minY } ?? target
        }
        return frames.lastIndex { $0.minY == row.minY } ?? target
    }

    // The range contains the possible insertion indices at the same height.
    private struct Row {
        let centerY: CGFloat
        let first: Int
        var last: Int
    }

    /// The final index after removing the dragged widget. Both the visual
    /// center and the current layout frames must be in board coordinates.
    static func destination(from: Int, center: CGPoint, frames: [CGRect]) -> Int {
        guard frames.count > 1, frames.indices.contains(from),
              center.x.isFinite, center.y.isFinite,
              frames.allSatisfy({ !$0.isEmpty && !$0.isInfinite }) else { return from }

        let dragged = frames[from]
        let left = frames.map(\.minX).min()!
        let right = frames.map(\.maxX).max()!
        let middle = (left + right) / 2
        let spacing = zip(frames, frames.dropFirst()).first { $1.minY >= $0.maxY }
            .map { $1.minY - $0.maxY } ?? 0
        func small(_ frame: CGRect) -> Bool { frame.width < (right - left) * 0.75 }
        let twoColumns = small(dragged)

        // Lay out the remaining widgets once. Inserting before each of them
        // (and at the end) gives the resting centers independently of where
        // the moving widget happens to be in the current animation.
        var others = frames
        others.remove(at: from)
        var rows: [Row] = []
        var y = frames[0].minY
        var openHeight: CGFloat = 0
        for index in 0...others.count {
            let splitsPair = index > 0 && index < others.count && others[index - 1].minY == others[index].minY
            if twoColumns || !splitsPair {
                let slotY = y + (twoColumns ? 0 : openHeight) + dragged.height / 2
                if rows.last?.centerY == slotY {
                    rows[rows.count - 1].last = index
                } else {
                    rows.append(Row(centerY: slotY, first: index, last: index))
                }
            }
            guard index < others.count else { break }
            let frame = others[index]
            if small(frame) && openHeight == 0 {
                openHeight = frame.height + spacing
            } else {
                // A wide widget first closes a lone small widget's row.
                if !small(frame) { y += openHeight }
                y += frame.height + spacing
                openHeight = 0
            }
        }

        // Require a little travel beyond a midpoint before changing sides.
        // This keeps adjacent slots stable under finger jitter and reflow.
        let slop = min(18, (right - left) * 0.05)
        let dy = center.y - dragged.midY
        let probe = center.y - min(slop, max(-slop, dy))
        guard let row = rows.min(by: { abs($0.centerY - probe) < abs($1.centerY - probe) }) else { return from }
        guard row.first != row.last else { return row.first }

        if twoColumns {
            if abs(center.x - middle) <= slop {
                return dragged.midX < middle ? row.first : row.last
            }
            return center.x < middle ? row.first : row.last
        }

        // Joining two formerly separate small rows can leave the same
        // vertical slot on both sides of an orphan. Keep the original slot
        // until there is clear intent to move past it.
        if (row.first...row.last).contains(from),
           abs(dy) <= (others[row.first].height + spacing) / 2 { return from }
        return dy < 0 ? row.first : row.last
    }
}
