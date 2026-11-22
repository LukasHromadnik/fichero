import Foundation

/// Converts millimetres to screen points so the preview matches the real label size.
/// iOS exposes no physical DPI, so pixel density is a per-model table (hardware identifier → ppi).
enum PhysicalScale {
    static let fallbackPPI = 460.0

    static let ppiByModel: [String: Double] = [
        "iPhone13,1": 476, "iPhone13,2": 460, "iPhone13,3": 460, "iPhone13,4": 458,   // 12 mini, 12, 12 Pro, 12 Pro Max
        "iPhone14,4": 476, "iPhone14,5": 460, "iPhone14,2": 460, "iPhone14,3": 458,   // 13 mini, 13, 13 Pro, 13 Pro Max
        "iPhone14,7": 460, "iPhone14,8": 458, "iPhone15,2": 460, "iPhone15,3": 460,   // 14, 14 Plus, 14 Pro, 14 Pro Max
        "iPhone15,4": 460, "iPhone15,5": 460, "iPhone16,1": 460, "iPhone16,2": 460,   // 15, 15 Plus, 15 Pro, 15 Pro Max
        "iPhone17,3": 460, "iPhone17,4": 460, "iPhone17,1": 460, "iPhone17,2": 460,   // 16, 16 Plus, 16 Pro, 16 Pro Max
    ]

    static func pointsPerMM(model: String, screenScale: Double) -> Double {
        (ppiByModel[model] ?? fallbackPPI) / screenScale / 25.4
    }

    /// Hardware identifier, e.g. "iPhone16,1" (the simulated model on the simulator).
    static var currentModel: String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return sim }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
