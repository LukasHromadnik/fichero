import CoreGraphics

/// Per-printer calibration measured by the spike (2026-11-22, FICHERO_5836).
struct Calibration: Equatable {
    /// Move content this many rows later in print order (negative = earlier).
    var feedShift: Int = -16
    /// Move content this many pixels toward higher head x (landscape: down).
    var acrossShift: Int = 5
}

struct LabelSpec: Equatable {
    var lengthMM: Int = 30
    static let headPx = 96
    static let dotsPerMM = 8
    var rows: Int { lengthMM * LabelSpec.dotsPerMM }
}

/// Landscape drawing surface as the label is read: `rows` wide, 96 tall. true = black.
struct Canvas: Equatable {
    let rows: Int
    var pixels: [Bool]

    init(rows: Int) {
        self.rows = rows
        pixels = Array(repeating: false, count: rows * LabelSpec.headPx)
    }

    var width: Int { rows }
    var height: Int { LabelSpec.headPx }

    subscript(x: Int, y: Int) -> Bool {
        get { pixels[y * rows + x] }
        set { pixels[y * rows + x] = newValue }
    }
}

/// Part of the landscape canvas that survives calibration and reaches paper.
func printableRect(spec: LabelSpec, cal: Calibration) -> CGRect {
    let left = max(0, cal.feedShift), right = max(0, -cal.feedShift)
    let top = max(0, -cal.acrossShift), bottom = max(0, cal.acrossShift)
    return CGRect(x: left, y: top,
                  width: spec.rows - left - right,
                  height: LabelSpec.headPx - top - bottom)
}
