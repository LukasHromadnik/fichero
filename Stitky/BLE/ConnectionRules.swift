import CoreBluetooth

/// Pure connection decisions used by `PrinterSession`, kept separate so they are unit-testable.
enum ConnectionRules {
    enum CentralReaction: Equatable {
        /// Bluetooth usable: (re)start connecting.
        case resume
        /// Powered off or unsupported: show "Bluetooth je vypnutý".
        case off
        /// Permission denied: show "Bez přístupu k Bluetooth".
        case unauthorized
        /// Stack resetting / unknown: existing connections are invalid; tear down and wait.
        case lost
    }

    struct TimeoutReaction: Equatable {
        let cancelPendingConnect: Bool
        let stopScan: Bool
    }

    /// Fichero rebrands advertise `FICHERO_xxxx[_BLE]`, the OEM model `D11s_xxxx`.
    /// Niimbot D11/D110 ("D110-…") use a different protocol and must not match.
    static func isPrinterName(_ name: String) -> Bool {
        let n = name.uppercased()
        return n.hasPrefix("FICHERO") || n.hasPrefix("D11S")
    }

    static func reaction(to state: CBManagerState) -> CentralReaction {
        switch state {
        case .poweredOn: return .resume
        case .poweredOff, .unsupported: return .off
        case .unauthorized: return .unauthorized
        default: return .lost
        }
    }

    /// After the connect timeout only the label changes to "Tiskárna nenalezena"; the pending
    /// connect (which never expires in CoreBluetooth) and the scan keep running, so the app
    /// connects by itself as soon as the printer is switched on.
    static let onConnectTimeout = TimeoutReaction(cancelPendingConnect: false, stopScan: false)

    static func acceptsDiscovery(in state: PrinterSession.State) -> Bool {
        switch state {
        case .searching, .notFound: return true
        default: return false
        }
    }
}
