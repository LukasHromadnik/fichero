import Foundation

enum RollInput {
    /// Keeps ASCII digits only, at most 4 of them.
    static func sanitize(_ s: String) -> String {
        String(s.filter { $0.isASCII && $0.isNumber }.prefix(4))
    }

    /// Roll size in 1...9999, otherwise nil.
    static func value(_ s: String) -> Int? {
        guard let n = Int(s), (1...9999).contains(n) else { return nil }
        return n
    }
}
