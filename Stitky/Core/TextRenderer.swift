import UIKit

struct RenderResult {
    /// Exactly what is sent to the printer.
    let bitmap: LabelBitmap
    /// Derived from `bitmap` (never drawn separately), so preview == paper.
    let preview: Canvas
    let fits: Bool
    let isEmpty: Bool
    /// Block rects in canvas points (selection overlay).
    let blockRects: [UUID: CGRect]
    var canPrint: Bool { fits && !isEmpty }
}

enum TextRenderer {
    static let innerMargin = 4
    /// ~2 mm cap height; below this the text is not readable on 203 DPI thermal paper.
    static let minCapHeightDots: CGFloat = 16

    /// The only place defining the area available to text blocks.
    static func box(spec: LabelSpec, cal: Calibration) -> CGRect {
        printableRect(spec: spec, cal: cal)
            .insetBy(dx: CGFloat(innerMargin), dy: CGFloat(innerMargin))
    }

    /// Same answer as `render(…).canPrint`, without drawing.
    static func canPrint(_ doc: LabelDoc, spec: LabelSpec, cal: Calibration) -> Bool {
        !doc.isEmpty && BlockLayout.compute(doc, box: box(spec: spec, cal: cal)).fits
    }

    static func render(_ text: String, spec: LabelSpec, cal: Calibration) -> RenderResult {
        render(LabelDoc.fromLegacy(text), spec: spec, cal: cal)
    }

    static func render(_ doc: LabelDoc, spec: LabelSpec, cal: Calibration) -> RenderResult {
        guard !doc.isEmpty else {
            let bitmap = LabelBitmap.fromCanvas(Canvas(rows: spec.rows), cal: cal)
            return RenderResult(bitmap: bitmap, preview: bitmap.toCanvas(cal: cal), fits: true, isEmpty: true,
                                blockRects: [:])
        }
        let layout = BlockLayout.compute(doc, box: box(spec: spec, cal: cal))
        let para = NSMutableParagraphStyle()
        para.alignment = .left
        para.lineBreakMode = .byClipping
        let canvas = rasterize(rows: spec.rows) { _ in
            for b in layout.blocks {  // b.text is already trimmed (BlockLayout)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: b.fontSize, weight: .bold), .paragraphStyle: para]
                (b.text as NSString).draw(with: b.rect, options: .usesLineFragmentOrigin,
                                          attributes: attrs, context: nil)
            }
        }
        let bitmap = LabelBitmap.fromCanvas(canvas, cal: cal)
        return RenderResult(bitmap: bitmap, preview: bitmap.toCanvas(cal: cal), fits: layout.fits, isEmpty: false,
                            blockRects: Dictionary(layout.blocks.map { ($0.id, $0.rect) }, uniquingKeysWith: { a, _ in a }))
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
