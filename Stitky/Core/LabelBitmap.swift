import Foundation

/// 1-bit bitmap in printer orientation: x 0..<96 across the head, y = print order. true = black.
struct LabelBitmap: Equatable {
    let rows: Int
    var bits: [Bool]

    private static let w = LabelSpec.headPx

    /// Rotate the landscape canvas CCW into printer orientation, then apply calibration.
    /// Printer (x, y) ← landscape (rows-1-y, x), shifted by (acrossShift, feedShift); overflow is clipped.
    static func fromCanvas(_ c: Canvas, cal: Calibration) -> LabelBitmap {
        let rows = c.rows
        var bits = [Bool](repeating: false, count: w * rows)
        for y in 0..<rows {
            let y0 = y - cal.feedShift
            guard y0 >= 0 && y0 < rows else { continue }
            for x in 0..<w {
                let x0 = x - cal.acrossShift
                guard x0 >= 0 && x0 < w else { continue }
                bits[y * w + x] = c[rows - 1 - y0, x0]
            }
        }
        return LabelBitmap(rows: rows, bits: bits)
    }

    /// Exact inverse of `fromCanvas`: what the label will look like, for the preview.
    func toCanvas(cal: Calibration) -> Canvas {
        var c = Canvas(rows: rows)
        let w = LabelBitmap.w
        for lx in 0..<rows {
            let y = rows - 1 - lx + cal.feedShift
            guard y >= 0 && y < rows else { continue }
            for ly in 0..<w {
                let x = ly + cal.acrossShift
                guard x >= 0 && x < w else { continue }
                c[lx, ly] = bits[y * w + x]
            }
        }
        return c
    }

    /// MSB first, 1 = black, 12 bytes per row.
    func packed() -> Data {
        let bpr = LabelBitmap.w / 8
        var out = Data(count: bpr * rows)
        for y in 0..<rows {
            for x in 0..<LabelBitmap.w where bits[y * LabelBitmap.w + x] {
                out[y * bpr + x / 8] |= UInt8(0x80 >> (x % 8))
            }
        }
        return out
    }
}
