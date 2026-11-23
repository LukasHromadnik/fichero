import Foundation

extension LabelDoc {
    private static let capRange: ClosedRange<Double> = 2...10

    private func index(of id: UUID) -> Int? { blocks.firstIndex { $0.id == id } }

    /// Converts the auto layout to equivalent manual values (rects stay identical).
    mutating func freeze(box: CGRect) {
        guard auto else { return }
        let placed = Dictionary(uniqueKeysWithValues:
            BlockLayout.compute(self, box: box).blocks.map { ($0.id, $0) })
        // Scale factor s of the auto layout (capMM = ratio * s), for empty blocks.
        let s: Double = blocks.lazy.compactMap { b in placed[b.id].map { $0.capMM / b.ratio } }.first ?? 4
        for i in blocks.indices {
            blocks[i].v = .top
            if let p = placed[blocks[i].id] {
                blocks[i].h = .center
                blocks[i].dx = 0
                blocks[i].capMM = p.capMM
                blocks[i].dy = Int(p.rect.minY - box.minY)
            } else {
                // Empty block: stacked right below the previous one, like `insert`.
                blocks[i].capMM = max(2, blocks[i].ratio * s)
                if i > 0 {
                    let prev = blocks[i - 1]
                    blocks[i].h = prev.h
                    blocks[i].dx = prev.dx
                    blocks[i].dy = placed[prev.id].map { Int($0.rect.maxY - box.minY) } ?? prev.dy
                } else {
                    blocks[i].h = .center
                    blocks[i].dx = 0
                    blocks[i].dy = 0
                }
            }
        }
        auto = false
    }

    mutating func setAuto(_ on: Bool, box: CGRect) {
        guard on else { freeze(box: box); return }
        if !auto {
            let ref = liveBlocks.first?.capMM ?? blocks.first?.capMM ?? 0
            if ref > 0 {
                for i in blocks.indices { blocks[i].ratio = blocks[i].capMM / ref }
            }
        }
        auto = true
    }

    mutating func stepSize(_ id: UUID, by steps: Int, box: CGRect) {
        freeze(box: box)
        guard let i = index(of: id) else { return }
        let halves = (blocks[i].capMM * 2).rounded() + Double(steps)
        blocks[i].capMM = min(max(halves / 2, Self.capRange.lowerBound), Self.capRange.upperBound)
    }

    mutating func setAnchor(_ id: UUID, h: HAnchor, v: VAnchor, box: CGRect) {
        freeze(box: box)
        guard let i = index(of: id) else { return }
        blocks[i].h = h
        blocks[i].v = v
        blocks[i].dx = 0
        blocks[i].dy = 0
    }

    mutating func nudge(_ id: UUID, dx: Int, dy: Int, box: CGRect) {
        freeze(box: box)
        guard let i = index(of: id) else { return }
        blocks[i].dx += dx
        blocks[i].dy += dy
    }

    /// New block below `index`, half the size of the previous one.
    @discardableResult
    mutating func insertBlock(after index: Int, box: CGRect) -> Int {
        insert(after: index, box: box, halve: true)
    }

    private mutating func insert(after index: Int, box: CGRect, halve: Bool) -> Int {
        let prev = blocks[clampedSelection(index)]
        var new = TextBlock(text: "", ratio: halve ? prev.ratio / 2 : prev.ratio)
        if !auto {
            new.capMM = halve ? max(2, prev.capMM / 2) : prev.capMM
            new.h = prev.h
            new.v = .top
            new.dx = prev.dx
            if let r = BlockLayout.compute(self, box: box).blocks.first(where: { $0.id == prev.id })?.rect {
                new.dy = Int(r.maxY - box.minY)
            } else {
                new.dy = prev.dy
            }
        }
        let at = clampedSelection(index) + 1
        blocks.insert(new, at: at)
        return at
    }

    mutating func removeBlock(at index: Int) {
        guard blocks.indices.contains(index) else { return }
        if blocks.count == 1 { blocks[0].text = "" } else { blocks.remove(at: index) }
    }

    mutating func clear() { self = .empty() }

    @discardableResult
    mutating func applyTyped(_ text: String, at index: Int, box: CGRect) -> Int {
        guard blocks.indices.contains(index) else { return clampedSelection(index) }
        let parts = Self.normalizingLineBreaks(text).components(separatedBy: "\n")
        blocks[index].text = parts[0]
        var last = index
        for part in parts.dropFirst() {
            last = insert(after: last, box: box, halve: false)
            blocks[last].text = part
        }
        return last
    }

    /// CRLF, CR, NEL, LINE and PARAGRAPH SEPARATOR (e.g. pasted from Notes) all become "\n".
    static func normalizingLineBreaks(_ text: String) -> String {
        var t = text.replacingOccurrences(of: "\r\n", with: "\n")
        for sep in ["\r", "\u{2028}", "\u{2029}", "\u{0085}"] {
            t = t.replacingOccurrences(of: sep, with: "\n")
        }
        return t
    }

    func clampedSelection(_ index: Int) -> Int {
        min(max(0, index), blocks.count - 1)
    }
}
