import CoreBluetooth
import Foundation

/// `PrinterLink` over CoreBluetooth: owns the central, the peripherals it has seen, and the
/// service/characteristic setup that turns a connected peripheral into a `BLETransport`.
@MainActor
final class BLELink: NSObject, PrinterLink {
    static let serviceUUID = CBUUID(string: "18F0")
    static let writeUUID = CBUUID(string: "2AF1")
    static let notifyUUID = CBUUID(string: "2AF0")

    weak var delegate: PrinterLinkDelegate?

    private var central: CBCentralManager!
    /// Peripherals seen via discovery or retrieval, so the session can refer to them by UUID.
    private var peripherals: [UUID: CBPeripheral] = [:]
    /// Ids we called `connect` on and have not yet seen fail, disconnect or cancel; their peripherals must stay retained.
    private var connecting: Set<UUID> = []
    /// Write characteristic waiting for the notify subscription to be confirmed.
    private var pendingWrites: [UUID: CBCharacteristic] = [:]
    /// The most recently created transport; receives notifications from its peripheral.
    private var transport: (id: UUID, transport: BLETransport)?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    var power: CBManagerState { central.state }

    func knows(_ id: UUID) -> Bool {
        guard let p = central.retrievePeripherals(withIdentifiers: [id]).first else { return false }
        peripherals[p.identifier] = p
        return true
    }

    func connectedPrinter() -> UUID? {
        guard let p = central.retrieveConnectedPeripherals(withServices: [Self.serviceUUID]).first else { return nil }
        peripherals[p.identifier] = p
        return p.identifier
    }

    func scan() { central.scanForPeripherals(withServices: nil) }

    /// Stops scanning and forgets peripherals seen only while scanning (`knows`/`connect` re-retrieve by id).
    func stopScan() {
        central.stopScan()
        peripherals = peripherals.filter { connecting.contains($0.key) }
    }

    func connect(_ id: UUID) {
        guard let p = peripherals[id] ?? central.retrievePeripherals(withIdentifiers: [id]).first else { return }
        peripherals[id] = p
        connecting.insert(id)
        p.delegate = self
        central.connect(p)
    }

    func cancel(_ id: UUID) {
        drop(id)
        let p = peripherals[id]
        forget(id)
        if let p { central.cancelPeripheralConnection(p) }
    }

    private func forget(_ id: UUID) {
        connecting.remove(id)
        peripherals[id] = nil
    }

    /// Forget per-connection state of `id`; its transport (if any) stops accepting work.
    private func drop(_ id: UUID) {
        pendingWrites[id] = nil
        if let t = transport, t.id == id {
            t.transport.markDisconnected()
            transport = nil
        }
    }

    private func reject(_ p: CBPeripheral) {
        pendingWrites[p.identifier] = nil
        delegate?.linkRejected(p.identifier)
    }
}

extension BLELink: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            if central.state != .poweredOn {
                pendingWrites.removeAll()
                transport?.transport.markDisconnected()
                transport = nil
            }
            delegate?.linkPowerChanged(central.state)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral,
                                    advertisementData: [String: Any], rssi: NSNumber) {
        MainActor.assumeIsolated {
            guard let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? p.name else { return }
            peripherals[p.identifier] = p
            delegate?.linkDiscovered(p.identifier, name: name)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        MainActor.assumeIsolated { p.discoverServices([Self.serviceUUID]) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            drop(p.identifier)
            forget(p.identifier)
            delegate?.linkFailedToConnect(p.identifier)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            drop(p.identifier)
            forget(p.identifier)
            delegate?.linkDisconnected(p.identifier)
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            guard let service = p.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
                reject(p)
                return
            }
            p.discoverCharacteristics([Self.writeUUID, Self.notifyUUID], for: service)
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        MainActor.assumeIsolated {
            let chars = s.characteristics ?? []
            guard let write = chars.first(where: { $0.uuid == Self.writeUUID }),
                  let notify = chars.first(where: { $0.uuid == Self.notifyUUID }) else {
                reject(p)
                return
            }
            pendingWrites[p.identifier] = write
            p.setNotifyValue(true, for: notify)
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            guard c.uuid == Self.notifyUUID, c.isNotifying, let write = pendingWrites[p.identifier] else {
                if error != nil { central.cancelPeripheralConnection(p) }
                return
            }
            pendingWrites[p.identifier] = nil
            transport?.transport.markDisconnected()
            let t = BLETransport(peripheral: p, write: write)
            transport = (p.identifier, t)
            delegate?.linkReady(p.identifier, name: p.name, transport: t)
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            if let v = c.value { transport?.transport.receive(v) }
        }
    }
}
