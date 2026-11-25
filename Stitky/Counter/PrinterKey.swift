import Foundation

/// Identity under which a printer's roll tally is stored.
enum PrinterKey {
    /// Trimmed non-empty serial wins, else trimmed non-empty name, else nil.
    static func resolve(serial: String?, name: String?) -> String? {
        for candidate in [serial, name] {
            if let t = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { return t }
        }
        return nil
    }
}
