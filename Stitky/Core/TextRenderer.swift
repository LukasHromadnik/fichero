import UIKit

struct RenderResult {
    /// Exactly what is sent to the printer.
    let bitmap: LabelBitmap
    /// Derived from `bitmap` (never drawn separately), so preview == paper.
    let preview: Canvas
    let fits: Bool
    let isEmpty: Bool
    var canPrint: Bool { fits && !isEmpty }
}

enum TextRenderer {
    static let innerMargin = 4
    /// ~2 mm cap height; below this the text is not readable on 203 DPI thermal paper.
    static let minCapHeightDots: CGFloat = 16

    static func render(_ text: String, spec: LabelSpec, cal: Calibration) -> RenderResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            let bitmap = LabelBitmap.fromCanvas(Canvas(rows: spec.rows), cal: cal)
            return RenderResult(bitmap: bitmap, preview: bitmap.toCanvas(cal: cal), fits: true, isEmpty: true)
        }

        let box = printableRect(spec: spec, cal: cal)
            .insetBy(dx: CGFloat(innerMargin), dy: CGFloat(innerMargin))
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        para.lineBreakMode = .byClipping
        func attrs(_ size: CGFloat) -> [NSAttributedString.Key: Any] {
            [.font: UIFont.systemFont(ofSize: size, weight: .bold), .paragraphStyle: para]
        }
        func measure(_ size: CGFloat) -> CGRect {
            (trimmed as NSString).boundingRect(with: CGSize(width: 10_000, height: 10_000),
                                               options: [.usesLineFragmentOrigin],
                                               attributes: attrs(size), context: nil)
        }

        var lo: CGFloat = 1, hi: CGFloat = 200
        while hi - lo > 0.25 {
            let mid = (lo + hi) / 2
            let r = measure(mid)
            if r.width <= box.width && r.height <= box.height { lo = mid } else { hi = mid }
        }
        let minSize = minCapHeightDots / UIFont.systemFont(ofSize: 1, weight: .bold).capHeight
        let fits = lo >= minSize
        let size = fits ? lo : minSize
        let r = measure(size)

        let canvas = rasterize(rows: spec.rows) { _ in
            let rect = CGRect(x: box.minX, y: box.minY + (box.height - r.height) / 2,
                              width: box.width, height: r.height)
            (trimmed as NSString).draw(with: rect, options: [.usesLineFragmentOrigin],
                                       attributes: attrs(size), context: nil)
        }
        let bitmap = LabelBitmap.fromCanvas(canvas, cal: cal)
        return RenderResult(bitmap: bitmap, preview: bitmap.toCanvas(cal: cal), fits: fits, isEmpty: false)
    }
}

/// Draw with UIKit (top-left origin, 1 px = 1 dot, no antialiasing) and threshold at 128.
func rasterize(rows: Int, draw: (CGContext) -> Void) -> Canvas {
    let size = CGSize(width: rows, height: LabelSpec.headPx)
    let fmt = UIGraphicsImageRendererFormat()
    fmt.scale = 1
    fmt.opaque = true
    let image = UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
        UIColor.white.setFill()
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.cgContext.setShouldAntialias(false)
        ctx.cgContext.setAllowsFontSmoothing(false)
        UIColor.black.setFill()
        draw(ctx.cgContext)
    }
    let w = rows, h = LabelSpec.headPx
    var gray = [UInt8](repeating: 255, count: w * h)
    gray.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        ctx.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    var canvas = Canvas(rows: rows)
    canvas.pixels = gray.map { $0 < 128 }
    return canvas
}

extension Canvas {
    /// Smallest rectangle containing all black pixels (landscape coords), nil when blank.
    var inkBounds: CGRect? {
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where self[x, y] {
                minX = Swift.min(minX, x); maxX = Swift.max(maxX, x)
                minY = Swift.min(minY, y); maxY = Swift.max(maxY, y)
            }
        }
        guard maxX >= 0 else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }
}
