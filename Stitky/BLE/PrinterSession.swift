import CoreBluetooth
import Foundation

/// Owns the BLE connection to the printer: auto-connect, state, and a serial command queue.
@MainActor
final class PrinterSession: NSObject, ObservableObject {
    enum State: Equatable {
        case bluetoothOff, unauthorized, searching, connecting, ready(name: String), notFound
    }

    static let serviceUUID = CBUUID(string: "18F0")
    static let writeUUID = CBUUID(string: "2AF1")
    static let notifyUUID = CBUUID(string: "2AF0")
    static let connectTimeout: Duration = .seconds(10)

    @Published private(set) var state: State = .searching { didSet { log("state \(state)") } }
    @Published private(set) var battery: Int?
    @Published private(set) var model: String?
    @Published private(set) var firmware: String?
    @Published private(set) var busy = false
    @Published private(set) var charging = false
    @Published var lastError: String? { didSet { if let e = lastError { log("error \(e)") } } }

    /// No printer remembered yet (first launch or after "Zapomenout tiskárnu").
    var isFirstLaunch: Bool { settings.printerID == nil }

    /// Name for "Připojuji k …" while connecting to the remembered printer.
    var knownPrinterName: String? { settings.printerName.map(StatusText.displayName) }

    /// Key for the label counter: remembered serial, else printer name.
    var counterKey: String? { PrinterKey.resolve(serial: settings.printerSerial, name: settings.printerName) }

    var canPrint: Bool {
        if case .ready = state { return !busy }
        return false
    }

    private let settings: AppSettings
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var transport: BLETransport?
    private var pendingWrite: CBCharacteristic?
    /// Devices that matched the name but lacked the printer service; skipped until retry().
    private var failedIDs: Set<UUID> = []
    private var names: [UUID: String] = [:]
    private var timeoutTask: Task<Void, Never>?
    private var tail: Task<Void, Never> = Task {}
    private var wantsConnection = false

    init(settings: AppSettings) {
        self.settings = settings
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    private func log(_ s: String) { Swift.print("[STITKY] \(s)") }

    // MARK: Connection

    /// Called at launch and whenever the app becomes active.
    func start() {
        wantsConnection = true
        guard central.state == .poweredOn else {
            apply(ConnectionRules.reaction(to: central.state))
            return  // centralManagerDidUpdateState calls start() again
        }
        switch state {
        case .ready, .connecting: return
        case .notFound: return  // still trying in the background (pending connect / scan)
        default: break
        }

        if let id = settings.printerID, !failedIDs.contains(id),
           let p = central.retrievePeripherals(withIdentifiers: [id]).first {
            connect(p)
        } else if let p = central.retrieveConnectedPeripherals(withServices: [Self.serviceUUID]).first {
            connect(p)
        } else {
            state = .searching
            central.scanForPeripherals(withServices: nil)
            armTimeout()
        }
    }

    /// Explicit retry from the "Tiskárna nenalezena" pill: drop whatever is pending and start over.
    func retry() {
        central.stopScan()
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        teardown()
        failedIDs.removeAll()
        state = .searching
        start()
    }

    func forget() {
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        settings.printerID = nil
        settings.printerName = nil
        settings.printerSerial = nil
        teardown()
        state = .searching
        start()
    }

    private func connect(_ p: CBPeripheral) {
        central.stopScan()
        peripheral = p
        p.delegate = self
        state = .connecting
        central.connect(p)
        armTimeout()
    }

    private func armTimeout() {
        timeoutTask?.cancel()
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: Self.connectTimeout)
            guard !Task.isCancelled, let self else { return }
            switch self.state {
            case .searching, .connecting:
                let r = ConnectionRules.onConnectTimeout
                if r.stopScan { self.central.stopScan() }
                if r.cancelPendingConnect, let p = self.peripheral { self.central.cancelPeripheralConnection(p) }
                self.state = .notFound
            default: break
            }
        }
    }

    private func apply(_ reaction: ConnectionRules.CentralReaction) {
        switch reaction {
        case .resume:
            switch state {
            case .bluetoothOff, .unauthorized: state = .searching
            default: break
            }
            if wantsConnection { start() }
        case .off:
            teardown()
            state = .bluetoothOff
        case .unauthorized:
            teardown()
            state = .unauthorized
        case .lost:
            teardown()
            state = .searching
        }
    }

    private func teardown() {
        timeoutTask?.cancel()
        transport?.markDisconnected()
        transport = nil
        peripheral = nil
        pendingWrite = nil
        battery = nil
        charging = false
    }

    private func didBecomeReady(_ p: CBPeripheral, write: CBCharacteristic) {
        timeoutTask?.cancel()
        central.stopScan()
        transport?.markDisconnected()
        let t = BLETransport(peripheral: p, write: write)
        transport = t
        let name = names[p.identifier] ?? p.name ?? settings.printerName ?? "Tiskárna"
        if p.identifier != settings.printerID { settings.printerSerial = nil }
        settings.printerID = p.identifier
        settings.printerName = name
        state = .ready(name: name)
        Task { await refreshInfo() }
    }

    // MARK: Commands (serialized)

    /// Run `op` after every previously queued operation finished.
    private func serial<T>(_ op: @escaping () async throws -> T) async throws -> T {
        let previous = tail
        let task = Task { () async throws -> T in
            _ = await previous.value
            return try await op()
        }
        tail = Task { _ = try? await task.value }
        return try await task.value
    }

    private func runner() throws -> JobRunner {
        guard let t = transport else { throw PrintError.disconnected }
        return JobRunner(transport: t)
    }

    /// Model/firmware, then battery and status. A freshly powered-on printer may not answer
    /// the first requests, so each read is retried; status is read even if info fails.
    private func refreshInfo() async {
        if let r = try? runner(),
           let info = try? await retrying(times: 3, delay: .seconds(1), { try await self.serial { try await r.readInfo() } }) {
            model = info.model
            firmware = info.firmware
            log("info \(info.model) \(info.firmware)")
        }
        // Serial number is logged and remembered as the printer's label-counter identity.
        if let r = try? runner(),
           let sn = try? await serial({ try await r.readSerial() }) {
            log("serial \"\(sn.text)\" [\(sn.hex)]")
            let trimmed = sn.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                settings.printerSerial = trimmed
            }
        }
        await refreshStatus()
    }

    /// Re-reads battery and status on a user event (return to app, opening Settings).
    /// Never call this on a timer: every query resets the printer's auto-off countdown.
    func refreshBattery() {
        guard case .ready = state, !refreshingBattery else { return }
        refreshingBattery = true
        Task {
            await refreshStatus(updatingError: false)
            refreshingBattery = false
        }
    }

    /// True while an event refresh is queued or running; further events are dropped meanwhile.
    private var refreshingBattery = false

    private func refreshStatus(updatingError: Bool = true) async {
        guard let r = try? runner() else { return }
        var gotReply = false
        if let b = try? await retrying(times: 3, delay: .seconds(1), { try await self.serial { try await r.readBattery() } }) {
            battery = b
            gotReply = true
        }
        if let s = try? await retrying(times: 3, delay: .seconds(1), { try await self.serial { try await r.readStatus() } }) {
            if updatingError { lastError = s.problem }
            charging = s.charging
            gotReply = true
        }
        guard gotReply else { return }
        log("battery \(battery.map(String.init) ?? "-") charging \(charging)")
    }

    /// Prints the bitmap. Returns true on success; failures land in `lastError`.
    @discardableResult
    func print(_ bitmap: LabelBitmap) async -> Bool {
        guard canPrint else { return false }
        busy = true
        lastError = nil
        defer { busy = false }
        do {
            let r = try runner()
            let steps = printSteps(bitmap: bitmap, density: settings.density, simulate: settings.simulatePrint)
            try await serial { try await r.run(steps) }
            await refreshStatus()
            return true
        } catch let e as PrintError {
            lastError = e.message
        } catch {
            lastError = error.localizedDescription
        }
        return false
    }
}

extension PrinterSession: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated { apply(ConnectionRules.reaction(to: central.state)) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral,
                                    advertisementData: [String: Any], rssi: NSNumber) {
        MainActor.assumeIsolated {
            guard let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? p.name,
                  ConnectionRules.isPrinterName(name), !failedIDs.contains(p.identifier) else { return }
            names[p.identifier] = name
            guard peripheral == nil, ConnectionRules.acceptsDiscovery(in: state) else { return }
            connect(p)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        MainActor.assumeIsolated { p.discoverServices([Self.serviceUUID]) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            guard p.identifier == peripheral?.identifier else { return }
            teardown()
            state = .searching
            if wantsConnection { start() }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            guard p.identifier == peripheral?.identifier else { return }
            teardown()
            state = .searching
            if wantsConnection { start() }
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            guard let service = p.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
                failedIDs.insert(p.identifier)
                central.cancelPeripheralConnection(p)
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
                failedIDs.insert(p.identifier)
                central.cancelPeripheralConnection(p)
                return
            }
            pendingWrite = write
            p.setNotifyValue(true, for: notify)
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            guard c.uuid == Self.notifyUUID, c.isNotifying, let write = pendingWrite else {
                if error != nil { central.cancelPeripheralConnection(p) }
                return
            }
            pendingWrite = nil
            didBecomeReady(p, write: write)
        }
    }

    nonisolated func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            if let v = c.value { transport?.receive(v) }
        }
    }
}
