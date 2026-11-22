import SwiftUI

/// Pixel-exact label preview: draws the canvas derived from the print bitmap and hatches
/// the regions the printer cannot reach.
struct LabelPreview: View {
    let canvas: Canvas
    let printable: CGRect
    var overflow = false
    var placeholder: String?

    var body: some View {
        let aspect = CGFloat(canvas.width) / CGFloat(canvas.height)
        ZStack {
            Color.white
            if let image = makeImage() {
                Image(decorative: image, scale: 1)
                    .interpolation(.none)
                    .resizable()
            }
            GeometryReader { geo in
                let sx = geo.size.width / CGFloat(canvas.width)
                let sy = geo.size.height / CGFloat(canvas.height)
                ForEach(Array(unprintableRects().enumerated()), id: \.offset) { _, r in
                    Hatch()
                        .frame(width: r.width * sx, height: r.height * sy)
                        .position(x: r.midX * sx, y: r.midY * sy)
                }
            }
            if let placeholder {
                Text(placeholder).font(.subheadline).foregroundStyle(.tertiary)
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8)
            .strokeBorder(overflow ? Color.red : Color(.systemGray3), lineWidth: overflow ? 2 : 1))
        .accessibilityLabel("Náhled štítku")
    }

    private func unprintableRects() -> [CGRect] {
        let full = CGRect(x: 0, y: 0, width: canvas.width, height: canvas.height)
        let p = printable
        return [
            CGRect(x: full.minX, y: full.minY, width: p.minX - full.minX, height: full.height),
            CGRect(x: p.maxX, y: full.minY, width: full.maxX - p.maxX, height: full.height),
            CGRect(x: p.minX, y: full.minY, width: p.width, height: p.minY - full.minY),
            CGRect(x: p.minX, y: p.maxY, width: p.width, height: full.maxY - p.maxY),
        ].filter { $0.width > 0 && $0.height > 0 }
    }

    private func makeImage() -> CGImage? {
        var px = canvas.pixels.map { $0 ? UInt8(0) : UInt8(255) }
        let w = canvas.width, h = canvas.height
        return px.withUnsafeMutableBytes { buf in
            CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)?.makeImage()
        }
    }
}

private struct Hatch: View {
    var body: some View {
        SwiftUI.Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.96)))
            var x: CGFloat = -size.height
            while x < size.width {
                var p = Path()
                p.move(to: CGPoint(x: x, y: size.height))
                p.addLine(to: CGPoint(x: x + size.height, y: 0))
                ctx.stroke(p, with: .color(Color(white: 0.83)), lineWidth: 2.5)
                x += 7
            }
        }
    }
}
