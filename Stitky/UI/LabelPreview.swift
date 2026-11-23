import SwiftUI

/// Real-size label preview. Draws the canvas derived from the print bitmap (pixel-exact)
/// onto a white label of the physical size; the 12 mm head area sits centred on the 14 mm label.
struct LabelPreview: View {
    let canvas: Canvas
    let lengthMM: Int
    let pointsPerMM: CGFloat
    var overflow = false
    var placeholder: String?
    /// Selected block in canvas points (dots); drawn as a dashed frame, never printed.
    var highlight: CGRect?

    static let labelHeightMM: CGFloat = 14

    var body: some View {
        let mm = pointsPerMM
        let w = CGFloat(lengthMM) * mm
        let h = LabelPreview.labelHeightMM * mm
        let headH = CGFloat(canvas.height) / CGFloat(LabelSpec.dotsPerMM) * mm
        ZStack {
            RoundedRectangle(cornerRadius: 1.5 * mm).fill(Color.white)
            if let image = makeImage() {
                Image(decorative: image, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: w, height: headH)
            }
            if let placeholder {
                Text(placeholder).font(.caption2).foregroundStyle(Color(.systemGray2))
            }
            if let highlight {
                let s = mm / CGFloat(LabelSpec.dotsPerMM)
                let r = CGRect(x: highlight.minX * s, y: highlight.minY * s + (h - headH) / 2,
                               width: highlight.width * s, height: highlight.height * s)
                    .insetBy(dx: -1.5, dy: -1.5)
                Rectangle()
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .frame(width: r.width, height: r.height)
                    .position(x: r.midX, y: r.midY)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: 1.5 * mm))
        .overlay(RoundedRectangle(cornerRadius: 1.5 * mm)
            .strokeBorder(overflow ? Color.red : Color(.systemGray3), lineWidth: overflow ? 2 : 0.5))
        .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
        .accessibilityLabel("Náhled štítku ve skutečné velikosti")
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
