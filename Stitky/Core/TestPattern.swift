import UIKit

/// Calibration ruler: border, 1 mm ticks along the length (numbers every 5 mm),
/// 1 mm ticks across, centre cross and a START marker at the left edge.
enum TestPattern {
    static func render(spec: LabelSpec, cal: Calibration) -> LabelBitmap {
        let canvas = rasterize(rows: spec.rows) { c in
            let W = spec.rows, H = LabelSpec.headPx, mm = LabelSpec.dotsPerMM
            func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int) { c.fill(CGRect(x: x, y: y, width: w, height: h)) }
            rect(0, 0, W, 1); rect(0, H - 1, W, 1); rect(0, 0, 1, H); rect(W - 1, 0, 1, H)
            let font = UIFont.systemFont(ofSize: 10, weight: .bold)
            for i in stride(from: 0, to: W, by: mm) {
                let n = i / mm
                rect(i, 0, 1, n % 5 == 0 ? 12 : 5)
                if n % 5 == 0 && n > 0 {
                    ("\(n)" as NSString).draw(at: CGPoint(x: i + 2, y: 10), withAttributes: [.font: font])
                }
            }
            for j in stride(from: 0, to: H, by: mm) { rect(0, j, (j / mm) % 5 == 0 ? 10 : 5, 1) }
            rect(W / 2 - 6, H / 2, 13, 1); rect(W / 2, H / 2 - 6, 1, 13)
            ("START▶" as NSString).draw(at: CGPoint(x: 4, y: H - 18),
                                         withAttributes: [.font: UIFont.systemFont(ofSize: 12, weight: .heavy)])
        }
        return LabelBitmap.fromCanvas(canvas, cal: cal)
    }
}
