#if DEBUG
import CoreBluetooth
import Foundation

/// `PrinterLink` without a radio: one simulated printer whose state is changed by `apply(query:)`.
/// Mirrors `BLELink` event semantics: a pending connect never expires, a dropped connection
/// reports `linkDisconnected`, Bluetooth off/unauthorized drops everything and reports power.
@MainActor
final class FakePrinter: PrinterLink {
    static let id = UUID(uuidString: "FA4E0000-0000-0000-0000-000000000001")!

    weak var delegate: PrinterLinkDelegate?
    private(set) var state: FakePrinterState
    /// How many times `linkReady` was delivered (for tests).
    private(set) var readyCount = 0

    private let log: (String) -> Void
    private var transport: FakePrinterTransport?
    /// Commands received by transports of earlier connections.
    private var history: [FakeCommand] = []
    private var connected = false
    private var scanning = false
    private var pendingConnect = false
    private var discoveryTimer: Task<Void, Never>?
    private var connectTimer: Task<Void, Never>?

    init(state: FakePrinterState = .init(), log: @escaping (String) -> Void = { Swift.print("[STITKY] \($0)") }) {
        self.state = state
        self.log = log
    }

    /// Everything the printer recognised, across reconnects.
    var received: [FakeCommand] { history + (transport?.received ?? []) }

    var power: CBManagerState { Self.power(for: state.link) }

    private static func power(for link: FakePrinterState.Link) -> CBManagerState {
        switch link {
        case .bluetoothOff: return .poweredOff
        case .unauthorized: return .unauthorized
        case .on, .off: return .poweredOn
        }
    }

    func knows(_ id: UUID) -> Bool { id == Self.id }

    func connectedPrinter() -> UUID? { nil }

    func scan() {
        guard power == .poweredOn else { return }
        scanning = true
        if state.link == .on { scheduleDiscovery() }
    }

    func stopScan() {
        scanning = false
        discoveryTimer?.cancel()
        discoveryTimer = nil
    }

    func connect(_ id: UUID) {
        guard id == Self.id, power == .poweredOn, !connected else { return }
        pendingConnect = true
        if state.link == .on { scheduleConnect() }
    }

    /// Unlike CoreBluetooth this does not emit `linkDisconnected` for an established connection:
    /// the session only cancels a live connection in `forget()`, after which it ignores the event anyway.
    func cancel(_ id: UUID) {
        guard id == Self.id else { return }
        pendingConnect = false
        connectTimer?.cancel()
        connectTimer = nil
        dropConnection()
    }

    /// Applies a query (see `FakePrinterState.apply`), logs it and reacts like a real printer would.
    func apply(query: String) {
        let old = state
        for line in state.apply(query: query) { log(line) }
        guard state.link != old.link else { return }

        if state.link != .on {
            discoveryTimer?.cancel()
            discoveryTimer = nil
            connectTimer?.cancel()
            connectTimer = nil
        }
        let oldPower = Self.power(for: old.link)
        if power != oldPower {
            if power != .poweredOn {
                // Like CoreBluetooth: scan and pending connects end, the connection is gone.
                scanning = false
                pendingConnect = false
                dropConnection()
            }
            delegate?.linkPowerChanged(power)
        }
        if state.link == .off, connected {
            dropConnection()
            log("fake disconnected")
            delegate?.linkDisconnected(Self.id)
        }
        if state.link == .on {
            if pendingConnect { scheduleConnect() }
            if scanning { scheduleDiscovery() }
        }
    }

    // MARK: - Private

    private func dropConnection() {
        guard connected else { return }
        connected = false
        transport?.markDisconnected()
    }

    private func scheduleDiscovery() {
        discoveryTimer?.cancel()
        let delay = state.connectDelay
        discoveryTimer = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, self.scanning, self.state.link == .on else { return }
            self.discoveryTimer = nil
            self.delegate?.linkDiscovered(Self.id, name: self.state.name)
        }
    }

    private func scheduleConnect() {
        connectTimer?.cancel()
        let delay = state.connectDelay
        connectTimer = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, self.pendingConnect, self.state.link == .on else { return }
            self.connectTimer = nil
            self.completeConnect()
        }
    }

    private func completeConnect() {
        pendingConnect = false
        if let old = transport {
            old.markDisconnected()
            history += old.received
        }
        let t = FakePrinterTransport(state: { [weak self] in self?.state ?? FakePrinterState() }, log: log)
        t.onDropDuringPrint = { [weak self, weak t] in
            guard let self, let t, self.transport === t else { return }
            self.state.dropOnPrint = false
            self.connected = false
            self.log("fake disconnected")
            self.delegate?.linkDisconnected(Self.id)
        }
        t.onSetAutoOff = { [weak self, weak t] m in
            guard let self, let t, self.transport === t else { return }
            self.state.autoOff = m
        }
        transport = t
        connected = true
        readyCount += 1
        log("fake connected")
        delegate?.linkReady(Self.id, name: state.name, transport: t)
    }
}
#endif
