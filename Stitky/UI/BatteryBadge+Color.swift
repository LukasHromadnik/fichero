import SwiftUI

extension BatteryBadge {
    /// Shared colour for the pill icon and the Settings battery row.
    var color: Color {
        switch self {
        case .charging: .blue
        case .critical: .red
        case .low: .orange
        }
    }

    /// SF Symbol shown in the status pill.
    var symbol: String {
        switch self {
        case .charging: "battery.100percent.bolt"
        case .critical: "battery.0percent"
        case .low: "battery.25percent"
        }
    }
}
