import CoreBluetooth
import Foundation

/// A transport the session can invalidate when the link drops.
protocol ConnectedTransport: PrinterTransport {
    @MainActor func markDisconnected()
}

/// Events from a `PrinterLink`, delivered on the main actor.
@MainActor protocol PrinterLinkDelegate: AnyObject {
    func linkPowerChanged(_ state: CBManagerState)
    func linkDiscovered(_ id: UUID, name: String)
    func linkReady(_ id: UUID, name: String?, transport: ConnectedTransport)
    func linkFailedToConnect(_ id: UUID)
    func linkDisconnected(_ id: UUID)
    /// Connected device lacks service 18F0 / characteristics 2AF1+2AF0.
    func linkRejected(_ id: UUID)
}

/// The radio side of `PrinterSession`: scanning, connecting and setting up the printer link.
/// All decisions (which device, when, state) stay in the session.
@MainActor protocol PrinterLink: AnyObject {
    var delegate: PrinterLinkDelegate? { get set }   // weak in implementations
    var power: CBManagerState { get }
    /// `retrievePeripherals(withIdentifiers:)` hit.
    func knows(_ id: UUID) -> Bool
    /// First peripheral already connected with service 18F0 (`retrieveConnectedPeripherals`).
    func connectedPrinter() -> UUID?
    func scan()
    func stopScan()
    func connect(_ id: UUID)
    func cancel(_ id: UUID)
}
