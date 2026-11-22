import CoreBluetooth

/// `PrinterTransport` over a connected BLE peripheral (service 18F0, write 2AF1, notify 2AF0).
/// All CoreBluetooth access happens on the main actor; `PrinterSession` feeds notifications in.
final class BLETransport: PrinterTransport, @unchecked Sendable {
    private let peripheral: CBPeripheral
    private let characteristic: CBCharacteristic
    @MainActor private var buffer = Data()
    @MainActor private var connected = true

    let maxChunk: Int

    @MainActor
    init(peripheral: CBPeripheral, write characteristic: CBCharacteristic) {
        self.peripheral = peripheral
        self.characteristic = characteristic
        maxChunk = peripheral.maximumWriteValueLength(for: .withoutResponse)
    }

    @MainActor func receive(_ data: Data) { buffer.append(data) }
    @MainActor func markDisconnected() { connected = false }

    func write(_ data: Data) async throws {
        while true {
            let ready: Bool = try await MainActor.run {
                guard connected, peripheral.state == .connected else { throw PrintError.disconnected }
                guard peripheral.canSendWriteWithoutResponse else { return false }
                peripheral.writeValue(data, for: characteristic, type: .withoutResponse)
                return true
            }
            if ready { return }
            try await Task.sleep(for: .milliseconds(2))
        }
    }

    func clearReplies() async {
        await MainActor.run { buffer.removeAll() }
    }

    func awaitReply(timeout: Duration) async throws -> Data {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            let state: (Bool, Bool) = await MainActor.run { (!buffer.isEmpty, connected) }
            if !state.1 { throw PrintError.disconnected }
            if state.0 {
                try await Task.sleep(for: .milliseconds(50))
                return await MainActor.run { let d = buffer; buffer.removeAll(); return d }
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw PrintError.timeout
    }
}
