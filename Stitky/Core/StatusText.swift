import Foundation

/// User-facing Czech texts derived from printer state.
/// Battery icon shown in the status pill; nil means no icon.
enum BatteryBadge: Equatable {
    case charging, low, critical

    static func of(percent: Int?, charging: Bool) -> BatteryBadge? {
        if charging { return .charging }
        guard let percent else { return nil }
        if percent <= 10 { return .critical }
        if percent <= 20 { return .low }
        return nil
    }
}

/// User-facing Czech texts derived from printer state.
enum StatusText {
    /// Settings "Baterie" row: `"87 %"` or `"nabíjí se"`, with the colour band; nil hides the row.
    static func settingsBattery(percent: Int?, charging: Bool) -> (text: String, badge: BatteryBadge?)? {
        if charging { return ("nabíjí se", .charging) }
        guard let percent else { return nil }
        return ("\(percent) %", BatteryBadge.of(percent: percent, charging: false))
    }

    /// VoiceOver label of the connected status pill, e.g. "FICHERO_5836, slabá baterie 12 %".
    static func pillAccessibility(name: String, percent: Int?, battery: BatteryBadge?, labels: CounterStatus?) -> String {
        var parts = [name]
        switch battery {
        case .low?, .critical?:
            if let percent { parts.append("slabá baterie \(percent) %") } else { parts.append("slabá baterie") }
        case .charging?:
            parts.append("nabíjí se")
            if let percent { parts.append("\(percent) %") }
        case nil:
            break
        }
        if let labels, labels.level != .normal {
            parts.append("docházejí štítky, zbývá \(max(0, labels.remaining))")
        }
        return parts.joined(separator: ", ")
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

/// Czech texts and choices for the printer auto-off setting (minutes; 0 = never).
enum AutoOffText {
    static let presets = [0, 5, 10, 20, 30, 60]

    /// `–` for unknown, `Nikdy` for 0, else `"N min"`.
    static func label(_ minutes: Int?) -> String {
        guard let minutes else { return "–" }
        return minutes == 0 ? "Nikdy" : "\(minutes) min"
    }

    /// Presets plus the printer's current value (if unusual), sorted, without duplicates.
    static func options(current: Int?) -> [Int] {
        Set(presets + [current].compactMap { $0 }).sorted()
    }
}
