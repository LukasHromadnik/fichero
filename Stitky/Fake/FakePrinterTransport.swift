#if DEBUG
import Foundation

/// What the fake printer recognised in the byte stream (for tests).
enum FakeCommand: Equatable {
    case density(UInt8), status, paperGap, wakeup, enable, raster(rows: Int), formFeed, stop
    case model, firmware, serial, battery, autoOff, setAutoOff(Int), unknown(Data)
}

/// `PrinterTransport` that parses the real protocol and answers like a D11s, per `FakePrinterState`.
final class FakePrinterTransport: ConnectedTransport, @unchecked Sendable {
    private let state: @MainActor () -> FakePrinterState
    private let log: (String) -> Void
    @MainActor private var buffer = Data()
    @MainActor private var connected = true
    /// Raster data bytes still expected; while > 0 every incoming byte is pixel data.
    @MainActor private var rasterRemaining = 0
    @MainActor private(set) var received: [FakeCommand] = []

    /// Called on the first raster chunk when `dropOnPrint` is set; the flag lives in the owner's state, so the hook is where it gets cleared.
    var onDropDuringPrint: (@MainActor () -> Void)?

    /// Called when a `10 FF 12` write is accepted (`reply == .normal`); the value lives in the owner's state.
    var onSetAutoOff: (@MainActor (Int) -> Void)?

    var maxChunk: Int { 200 }

    init(state: @escaping @MainActor () -> FakePrinterState, log: @escaping (String) -> Void = { _ in }) {
        self.state = state
        self.log = log
    }

    @MainActor func markDisconnected() { connected = false }

    func write(_ data: Data) async throws {
        try await MainActor.run { try handle(data) }
    }

    func clearReplies() async {
        await MainActor.run { buffer.removeAll() }
    }

    func awaitReply(timeout: Duration) async throws -> Data {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            let snapshot: (Bool, Bool) = await MainActor.run { (!buffer.isEmpty, connected) }
            if !snapshot.1 { throw PrintError.disconnected }
            if snapshot.0 {
                try await Task.sleep(for: .milliseconds(50))
                return await MainActor.run { let d = buffer; buffer.removeAll(); return d }
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw PrintError.timeout
    }

    // MARK: - Parsing

    @MainActor private func handle(_ data: Data) throws {
        guard connected else { throw PrintError.disconnected }
        var bytes = Array(data)
        while !bytes.isEmpty {
            if rasterRemaining > 0 {
                let n = min(rasterRemaining, bytes.count)
                rasterRemaining -= n
                bytes.removeFirst(n)
                continue
            }
            if bytes.starts(with: [0x1D, 0x76, 0x30, 0x00, 0x0C, 0x00]), bytes.count >= 8 {
                let rows = Int(bytes[6]) | Int(bytes[7]) << 8
                bytes.removeFirst(8)
                rasterRemaining = 12 * rows
                received.append(.raster(rows: rows))
                log("fake rx 1D 76 30 00 … (raster \(rows) rows)")
                if state().dropOnPrint {
                    onDropDuringPrint?()
                    markDisconnected()
                    throw PrintError.disconnected
                }
                continue
            }
            if bytes.count >= 12, bytes[..<12].allSatisfy({ $0 == 0 }) {
                bytes.removeFirst(12)
                record(.wakeup, logBytes: Array(repeating: 0, count: 12))
                continue
            }
            let (command, length) = match(bytes)
            let consumed = Array(bytes.prefix(length))
            bytes.removeFirst(length)
            record(command, logBytes: consumed)
        }
    }

    /// Recognises one command at the start of `bytes`; unknown input is swallowed whole.
    private func match(_ bytes: [UInt8]) -> (FakeCommand, Int) {
        let table: [([UInt8], FakeCommand)] = [
            ([0x10, 0xFF, 0x40], .status),
            ([0x10, 0xFF, 0x84, 0x00], .paperGap),
            ([0x10, 0xFF, 0xFE, 0x01], .enable),
            ([0x10, 0xFF, 0xFE, 0x45], .stop),
            ([0x10, 0xFF, 0x20, 0xF0], .model),
            ([0x10, 0xFF, 0x20, 0xF1], .firmware),
            ([0x10, 0xFF, 0x20, 0xF2], .serial),
            ([0x10, 0xFF, 0x50, 0xF1], .battery),
            ([0x10, 0xFF, 0x13], .autoOff),
            ([0x1D, 0x0C], .formFeed),
        ]
        for (prefix, command) in table where bytes.starts(with: prefix) { return (command, prefix.count) }
        if bytes.count >= 5, bytes.starts(with: [0x10, 0xFF, 0x10, 0x00]) { return (.density(bytes[4]), 5) }
        if bytes.count >= 5, bytes.starts(with: [0x10, 0xFF, 0x12]) {
            return (.setAutoOff(Int(bytes[3]) << 8 | Int(bytes[4])), 5)
        }
        return (.unknown(Data(bytes)), bytes.count)
    }

    @MainActor private func record(_ command: FakeCommand, logBytes: [UInt8]) {
        received.append(command)
        log("fake rx " + logBytes.map { String(format: "%02X", $0) }.joined(separator: " "))
        let current = state()
        guard current.reply != .none else { return }
        let ok = Data((current.reply == .reject ? "ERR" : "OK").utf8)
        switch command {
        case .density, .paperGap: buffer.append(ok)
        case .status: buffer.append(current.statusByte)
        case .battery: buffer.append(contentsOf: [0x00, UInt8(current.battery)])
        case .autoOff: buffer.append(contentsOf: [UInt8(current.autoOff >> 8), UInt8(current.autoOff & 0xFF)])
        case .setAutoOff(let minutes):
            buffer.append(ok)
            if current.reply == .normal { onSetAutoOff?(minutes) }
        case .model: buffer.append(Data(current.model.utf8))
        case .firmware: buffer.append(Data(current.firmware.utf8))
        case .serial: buffer.append(Data(current.serial.utf8))
        case .stop:
            let delay = current.printTime
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: delay)
                guard let self, self.connected else { return }
                self.buffer.append(ok)
            }
        case .wakeup, .enable, .raster, .formFeed, .unknown: break
        }
    }
}
#endif
