import Foundation

/// User-facing Czech texts derived from printer state.
enum StatusText {
    static let lowBatteryThreshold = 15

    static func battery(percent: Int, charging: Bool) -> (text: String, isLow: Bool) {
        if charging { return ("nabíjí se", false) }
        if percent <= lowBatteryThreshold { return ("\(percent) % – nabij", true) }
        return ("\(percent) %", false)
    }

    /// Short advice shown after an error title, e.g. "Došel papír – vlož novou roli štítků."
    static func hint(for message: String) -> String? {
        switch message {
        case "Otevřené víko": return "zavři ho a zkus to znovu."
        case "Došel papír": return "vlož novou roli štítků."
        case "Tiskárna se přehřála": return "chvíli počkej."
        case PrintError.disconnected.message: return "připojuji znovu…"
        case PrintError.timeout.message: return "zkus to znovu."
        case PrintError.rejected.message: return "vypni a zapni ji."
        default: return nil
        }
    }

    /// The printer advertises e.g. `FICHERO_5836_BLE`; show `FICHERO_5836`.
    static func displayName(_ name: String) -> String {
        name.hasSuffix("_BLE") ? String(name.dropLast(4)) : name
    }
}
