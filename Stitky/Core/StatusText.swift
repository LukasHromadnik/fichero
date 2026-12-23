import Foundation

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

/// User-facing texts derived from printer state.
enum StatusText {
    /// Settings "Battery" row: `"87%"` or `"charging"`, with the colour band; nil hides the row.
    static func settingsBattery(percent: Int?, charging: Bool) -> (text: String, badge: BatteryBadge?)? {
        if charging { return (String(localized: "charging"), .charging) }
        guard let percent else { return nil }
        return (percent.formatted(.percent), BatteryBadge.of(percent: percent, charging: false))
    }

    /// VoiceOver label of the connected status pill, e.g. "FICHERO_5836, low battery 12%".
    static func pillAccessibility(name: String, percent: Int?, battery: BatteryBadge?, labels: CounterStatus?) -> String {
        var parts = [name]
        switch battery {
        case .low?, .critical?:
            if let percent { parts.append(String(localized: "low battery \(percent.formatted(.percent))")) } else { parts.append(String(localized: "low battery")) }
        case .charging?:
            parts.append(String(localized: "charging"))
            if let percent { parts.append(percent.formatted(.percent)) }
        case nil:
            break
        }
        if let labels, labels.level != .normal {
            parts.append(String(localized: "labels running low, \(max(0, labels.remaining)) left"))
        }
        return parts.joined(separator: ", ")
    }

    /// Short advice shown after an error title, e.g. "Out of paper – load a new roll of labels."
    static func hint(for message: String) -> String? {
        switch message {
        case PrinterStatus.coverOpenText: return String(localized: "close it and try again.")
        case PrinterStatus.noPaperText: return String(localized: "load a new roll of labels.")
        case PrinterStatus.overheatedText: return String(localized: "wait a moment.")
        case PrintError.disconnected.message: return String(localized: "reconnecting…")
        case PrintError.timeout.message: return String(localized: "try again.")
        case PrintError.rejected.message: return String(localized: "turn it off and on.")
        default: return nil
        }
    }

    /// The printer advertises e.g. `FICHERO_5836_BLE`; show `FICHERO_5836`.
    static func displayName(_ name: String) -> String {
        name.hasSuffix("_BLE") ? String(name.dropLast(4)) : name
    }
}

/// Texts and choices for the printer auto-off setting (minutes; 0 = never).
enum AutoOffText {
    static let presets = [0, 5, 10, 20, 30, 60]

    /// `–` for unknown, `Never` for 0, else `"N min"`.
    static func label(_ minutes: Int?) -> String {
        guard let minutes else { return "–" }
        return minutes == 0 ? String(localized: "Never") : String(localized: "\(minutes) min")
    }

    /// Presets plus the printer's current value (if unusual), sorted, without duplicates.
    static func options(current: Int?) -> [Int] {
        Set(presets + [current].compactMap { $0 }).sorted()
    }
}
