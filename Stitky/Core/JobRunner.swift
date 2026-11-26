import Foundation

/// Executes print steps and queries over a `PrinterTransport`. Callers serialize access.
struct JobRunner {
    let transport: PrinterTransport
    var chunkGap: Duration = .milliseconds(20)

    static let chunkSize = 200

    func run(_ steps: [PrintStep]) async throws {
        for step in steps {
            switch step {
            case .send(let data):
                try await transport.write(data)
            case .sendExpectingOK(let data, let timeout):
                let reply = try await request(data, timeout: timeout)
                guard isOK(reply) else { throw PrintError.rejected }
            case .checkStatus:
                let status = try await readStatus()
                if let problem = status.problem { throw PrintError.notReady(problem) }
            case .sendChunked(let data):
                let size = min(JobRunner.chunkSize, transport.maxChunk)
                var i = data.startIndex
                while i < data.endIndex {
                    let end = min(i + size, data.endIndex)
                    try await transport.write(data.subdata(in: i..<end))
                    i = end
                    if chunkGap > .zero { try await Task.sleep(for: chunkGap) }
                }
            case .pause(let d):
                try await Task.sleep(for: d)
            }
        }
    }

    func readStatus() async throws -> PrinterStatus {
        let reply = try await request(Command.getStatus(), timeout: .seconds(2))
        guard let byte = reply.last else { throw PrintError.rejected }
        return PrinterStatus(byte: byte)
    }

    /// Battery percent (last byte of the 2-byte reply).
    func readBattery() async throws -> Int {
        let reply = try await request(Command.getBattery(), timeout: .seconds(2))
        guard let byte = reply.last else { throw PrintError.rejected }
        return Int(byte)
    }

    func readInfo() async throws -> (model: String, firmware: String) {
        let model = try await request(Command.getModel(), timeout: .seconds(2))
        let firmware = try await request(Command.getFirmware(), timeout: .seconds(2))
        return (text(model), text(firmware))
    }

    /// Serial number (trimmed text) plus the raw reply as hex, for diagnostics.
    func readSerial() async throws -> (text: String, hex: String) {
        let reply = try await request(Command.getSerial(), timeout: .seconds(2))
        return (text(reply), reply.map { String(format: "%02X", $0) }.joined(separator: " "))
    }

    /// Auto power-off time in minutes (last two bytes of the reply, big-endian).
    func readAutoOff() async throws -> Int {
        let reply = try await request(Command.getAutoOff(), timeout: .seconds(2))
        guard reply.count >= 2 else { throw PrintError.rejected }
        let minutes = Int(reply[reply.endIndex - 2]) << 8 | Int(reply[reply.endIndex - 1])
        guard minutes <= 1440 else { throw PrintError.rejected }  // implausible (e.g. an "OK" reply)
        return minutes
    }

    func writeAutoOff(_ minutes: Int) async throws {
        let reply = try await request(Command.setAutoOff(minutes: minutes), timeout: .seconds(2))
        guard isOK(reply) else { throw PrintError.rejected }
    }

    private func request(_ data: Data, timeout: Duration) async throws -> Data {
        await transport.clearReplies()
        try await transport.write(data)
        return try await transport.awaitReply(timeout: timeout)
    }

    private func text(_ d: Data) -> String {
        String(decoding: d, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
    }
}
