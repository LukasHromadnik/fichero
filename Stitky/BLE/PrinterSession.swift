import CoreBluetooth
import Foundation

/// Owns the connection to the printer: auto-connect, state, and a serial command queue.
/// The radio itself sits behind `PrinterLink` (`BLELink` for the real printer).
@MainActor
final class PrinterSession: ObservableObject {
    enum State: Equatable {
        case bluetoothOff, unauthorized, searching, connecting, ready(name: String), notFound
    }

    @Published private(set) var state: State = .searching { didSet { log("state \(state)") } }
    @Published private(set) var battery: Int?
    @Published private(set) var model: String?
    @Published private(set) var firmware: String?
    @Published private(set) var busy = false
    /// A run of several labels is on; `busy` stays true between its labels, so nothing else can print.
    @Published private(set) var batchActive = false
    @Published private(set) var charging = false
    /// Printer auto-off time in minutes; nil = not read yet or not connected.
    @Published private(set) var autoOff: Int?
    @Published private(set) var savingAutoOff = false
    @Published var lastError: String? { didSet { if let e = lastError { log("error \(e)") } } }

    /// No printer remembered yet (first launch or after "Forget printer").
    var isFirstLaunch: Bool { settings.printerID == nil }

    /// Name for "Connecting to …" while connecting to the remembered printer.
    var knownPrinterName: String? { settings.printerName.map(StatusText.displayName) }

    /// Key for the label counter: remembered serial, else printer name.
    var counterKey: String? { PrinterKey.resolve(serial: settings.printerSerial, name: settings.printerName) }

    var canPrint: Bool {
        if case .ready = state { return !busy }
        return false
    }

    private let settings: AppSettings
    private let link: PrinterLink
    private let connectTimeout: Duration
    /// Pause between attempts of a printer info/status read.
    private let retryDelay: Duration
    private var peripheralID: UUID?
    private var transport: ConnectedTransport?
    /// Devices that matched the name but lacked the printer service; skipped until retry().
    private var failedIDs: Set<UUID> = []
    private var names: [UUID: String] = [:]
    private var timeoutTask: Task<Void, Never>?
    private var tail: Task<Void, Never> = Task {}
    private var wantsConnection = false

    init(settings: AppSettings, link: PrinterLink? = nil, connectTimeout: Duration = .seconds(10),
         retryDelay: Duration = .seconds(1)) {
        self.settings = settings
        self.link = link ?? BLELink()
        self.connectTimeout = connectTimeout
        self.retryDelay = retryDelay
        self.link.delegate = self
    }

    private func log(_ s: String) { Swift.print("[STITKY] \(s)") }

    // MARK: Connection

    /// Called at launch and whenever the app becomes active.
    func start() {
        wantsConnection = true
        guard link.power == .poweredOn else {
            apply(ConnectionRules.reaction(to: link.power))
            return  // linkPowerChanged calls start() again
        }
        switch state {
        case .ready, .connecting: return
        case .notFound: return  // still trying in the background (pending connect / scan)
        default: break
        }

        if let id = settings.printerID, !failedIDs.contains(id), link.knows(id) {
            connect(id)
        } else if let id = link.connectedPrinter() {
            connect(id)
        } else {
            state = .searching
            link.scan()
            armTimeout()
        }
    }

    /// Explicit retry from the "Printer not found" pill: drop whatever is pending and start over.
    func retry() {
        link.stopScan()
        if let id = peripheralID { link.cancel(id) }
        teardown()
        failedIDs.removeAll()
        state = .searching
        start()
    }

    func forget() {
        if let id = peripheralID { link.cancel(id) }
        settings.printerID = nil
        settings.printerName = nil
        settings.printerSerial = nil
        teardown()
        state = .searching
        start()
    }

    private func connect(_ id: UUID) {
        link.stopScan()
        peripheralID = id
        state = .connecting
        link.connect(id)
        armTimeout()
    }

    private func armTimeout() {
        timeoutTask?.cancel()
        let timeout = connectTimeout
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled, let self else { return }
            switch self.state {
            case .searching, .connecting:
                let r = ConnectionRules.onConnectTimeout
                if r.stopScan { self.link.stopScan() }
                if r.cancelPendingConnect, let id = self.peripheralID { self.link.cancel(id) }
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
        peripheralID = nil
        battery = nil
        charging = false
        autoOff = nil
        savingAutoOff = false
    }

    private func didBecomeReady(_ id: UUID, name advertised: String?, transport t: ConnectedTransport) {
        timeoutTask?.cancel()
        link.stopScan()
        transport?.markDisconnected()
        transport = t
        let name = names[id] ?? advertised ?? settings.printerName ?? String(localized: "Printer")
        if id != settings.printerID { settings.printerSerial = nil }
        settings.printerID = id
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
           let info = try? await retrying(times: 3, delay: retryDelay, { try await self.serial { try await r.readInfo() } }) {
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
        // Last: a printer that doesn't answer 10 FF 13 must not delay battery/status.
        if let r = try? runner(),
           let v = try? await retrying(times: 3, delay: retryDelay, { try await self.serial { try await r.readAutoOff() } }) {
            autoOff = v
            log("autoOff \(v)")
        }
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
        if let b = try? await retrying(times: 3, delay: retryDelay, { try await self.serial { try await r.readBattery() } }) {
            battery = b
            gotReply = true
        }
        if let s = try? await retrying(times: 3, delay: retryDelay, { try await self.serial { try await r.readStatus() } }) {
            if updatingError { lastError = s.problem }
            charging = s.charging
            gotReply = true
        }
        guard gotReply else { return }
        log("battery \(battery.map(String.init) ?? "-") charging \(charging)")
    }

    /// Writes the printer's auto-off time. Shows the new value right away and reverts it on failure.
    /// Returns true when the printer confirmed. Failures are not put in `lastError`; the UI alerts.
    func setAutoOff(_ minutes: Int) async -> Bool {
        guard case .ready = state, !busy, !savingAutoOff, autoOff != nil else { return false }
        let old = autoOff
        autoOff = minutes
        savingAutoOff = true
        defer { savingAutoOff = false }
        do {
            let r = try runner()
            try await serial { try await r.writeAutoOff(minutes) }
            log("autoOff set \(minutes)")
            return true
        } catch {
            if transport != nil { autoOff = old }  // after teardown it stays nil
            return false
        }
    }

    /// Prints the bitmap. Returns true on success; failures land in `lastError`.
    @discardableResult
    func print(_ bitmap: LabelBitmap) async -> Bool {
        guard canPrint else { return false }
        busy = true
        lastError = nil
        defer { busy = false }
        guard await send(bitmap, simulate: settings.simulatePrint) else { return false }
        await refreshStatus()
        return true
    }

    // MARK: Batch

    /// Reserves the printer for several `printInBatch` calls. False when it can't print now.
    func beginBatch() -> Bool {
        guard canPrint else { return false }
        busy = true
        batchActive = true
        lastError = nil
        return true
    }

    /// Prints one label of the batch. Returns as soon as the printer confirms it, so the caller
    /// can record it at once; status and battery are read only in `endBatch`.
    /// `simulate` comes from the caller, who records by the same value: the setting may change during the run.
    func printInBatch(_ bitmap: LabelBitmap, simulate: Bool) async -> Bool {
        guard batchActive else { return false }
        return await send(bitmap, simulate: simulate)
    }

    /// Releases the printer, then refreshes status without hiding the error that ended the batch.
    func endBatch() async {
        guard batchActive else { return }
        batchActive = false
        busy = false
        await refreshStatus(updatingError: lastError == nil)
    }

    private func send(_ bitmap: LabelBitmap, simulate: Bool) async -> Bool {
        do {
            let r = try runner()
            let steps = printSteps(bitmap: bitmap, density: settings.density, simulate: simulate)
            try await serial { try await r.run(steps) }
            return true
        } catch let e as PrintError {
            lastError = e.message
        } catch {
            lastError = error.localizedDescription
        }
        return false
    }
}

extension PrinterSession: PrinterLinkDelegate {
    func linkPowerChanged(_ state: CBManagerState) {
        apply(ConnectionRules.reaction(to: state))
    }

    func linkDiscovered(_ id: UUID, name: String) {
        guard ConnectionRules.isPrinterName(name), !failedIDs.contains(id) else { return }
        names[id] = name
        guard peripheralID == nil, ConnectionRules.acceptsDiscovery(in: state) else { return }
        connect(id)
    }

    func linkReady(_ id: UUID, name: String?, transport: ConnectedTransport) {
        didBecomeReady(id, name: name, transport: transport)
    }

    func linkFailedToConnect(_ id: UUID) {
        guard id == peripheralID else { return }
        teardown()
        state = .searching
        if wantsConnection { start() }
    }

    func linkDisconnected(_ id: UUID) {
        guard id == peripheralID else { return }
        teardown()
        state = .searching
        if wantsConnection { start() }
    }

    func linkRejected(_ id: UUID) {
        failedIDs.insert(id)
        link.cancel(id)
    }
}
