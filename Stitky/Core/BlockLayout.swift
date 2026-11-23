import UIKit

struct PlacedBlock: Equatable {
    let id: UUID
    /// Trimmed block text, exactly what is measured and drawn.
    let text: String
    let capMM: Double
    let fontSize: CGFloat
    let rect: CGRect
}

struct BlockLayoutResult: Equatable {
    let blocks: [PlacedBlock]
    let fits: Bool
}

enum BlockLayout {
    private static let capHeightPerPoint = UIFont.systemFont(ofSize: 1, weight: .bold).capHeight

    static func fontSize(capMM: Double) -> CGFloat {
        CGFloat(capMM) * CGFloat(LabelSpec.dotsPerMM) / capHeightPerPoint
    }

    static func size(of text: String, capMM: Double) -> CGSize {
        let font = UIFont.systemFont(ofSize: fontSize(capMM: capMM), weight: .bold)
        let r = (text as NSString).boundingRect(with: CGSize(width: 10_000, height: 10_000),
                                                options: [.usesLineFragmentOrigin],
                                                attributes: [.font: font], context: nil)
        return CGSize(width: ceil(r.width), height: ceil(r.height))
    }

    /// Single source of truth for horizontal placement, shared by auto and manual modes.
    static func originX(h: HAnchor, width: CGFloat, box: CGRect, dx: CGFloat = 0) -> CGFloat {
        let x: CGFloat
        switch h {
        case .leading: x = box.minX
        case .center: x = box.midX - width / 2
        case .trailing: x = box.maxX - width
        }
        return (x + dx).rounded()
    }

    static func originY(v: VAnchor, height: CGFloat, box: CGRect, dy: CGFloat = 0) -> CGFloat {
        let y: CGFloat
        switch v {
        case .top: y = box.minY
        case .middle: y = box.midY - height / 2
        case .bottom: y = box.maxY - height
        }
        return (y + dy).rounded()
    }

    static func compute(_ doc: LabelDoc, box: CGRect) -> BlockLayoutResult {
        let live = doc.liveBlocks
        guard !live.isEmpty else { return BlockLayoutResult(blocks: [], fits: true) }
        return doc.auto ? computeAuto(live, box: box) : computeManual(live, box: box)
    }

    /// Surrounding whitespace is neither measured nor drawn.
    private static func visible(_ b: TextBlock) -> String {
        b.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func placed(_ b: TextBlock, capMM: Double, size: CGSize, x: CGFloat, y: CGFloat) -> PlacedBlock {
        PlacedBlock(id: b.id, text: visible(b), capMM: capMM, fontSize: fontSize(capMM: capMM),
                    rect: CGRect(origin: CGPoint(x: x, y: y), size: size))
    }

    private static func computeAuto(_ live: [TextBlock], box: CGRect) -> BlockLayoutResult {
        func sizes(_ s: Double) -> [CGSize] { live.map { size(of: visible($0), capMM: $0.ratio * s) } }
        func feasible(_ s: Double) -> Bool {
            let z = sizes(s)
            return z.allSatisfy { $0.width <= box.width } && z.reduce(0) { $0 + $1.height } <= box.height
        }
        var lo = 0.1, hi = 30.0
        while hi - lo > 0.01 {
            let mid = (lo + hi) / 2
            if feasible(mid) { lo = mid } else { hi = mid }
        }
        var s = lo
        var fits = true
        let minRatio = live.map(\.ratio).min() ?? 1
        if minRatio * s < 2 {
            s = 2 / minRatio
            fits = false
        }
        let z = sizes(s)
        var y = originY(v: .middle, height: z.reduce(0) { $0 + $1.height }, box: box)
        var out: [PlacedBlock] = []
        for (b, sz) in zip(live, z) {
            let x = originX(h: .center, width: sz.width, box: box)
            out.append(placed(b, capMM: b.ratio * s, size: sz, x: x, y: y))
            y += sz.height
        }
        return BlockLayoutResult(blocks: out, fits: fits)
    }

    private static func computeManual(_ live: [TextBlock], box: CGRect) -> BlockLayoutResult {
        var fits = true
        let tol: CGFloat = 0.5
        let out = live.map { b -> PlacedBlock in
            let sz = size(of: visible(b), capMM: b.capMM)
            let p = placed(b, capMM: b.capMM, size: sz,
                           x: originX(h: b.h, width: sz.width, box: box, dx: CGFloat(b.dx)),
                           y: originY(v: b.v, height: sz.height, box: box, dy: CGFloat(b.dy)))
            if p.rect.minX < box.minX - tol || p.rect.minY < box.minY - tol
                || p.rect.maxX > box.maxX + tol || p.rect.maxY > box.maxY + tol { fits = false }
            return p
        }
        return BlockLayoutResult(blocks: out, fits: fits)
    }
}
