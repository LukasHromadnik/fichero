import Foundation

/// Byte pipe to the printer. BLE in the app, a fake in tests.
protocol PrinterTransport: AnyObject {
    /// Largest single write the link accepts.
    var maxChunk: Int { get }
    func write(_ data: Data) async throws
    /// Drop any bytes received so far (stale replies from earlier commands).
    func clearReplies() async
    /// Wait for the first reply bytes, then collect trailing fragments for ~50 ms.
    func awaitReply(timeout: Duration) async throws -> Data
}

enum PrintError: Error, Equatable {
    case notReady(String), timeout, disconnected, rejected

    var message: String {
        switch self {
        case .notReady(let problem): return problem
        case .timeout: return "Tisk nedokončen (vypršel čas)"
        case .disconnected: return "Tiskárna se odpojila"
        case .rejected: return "Tiskárna tisk odmítla"
        }
    }
}

enum PrintStep: Equatable {
    case send(Data)
    case sendExpectingOK(Data, timeout: Duration)
    case checkStatus
    case sendChunked(Data)
    case pause(Duration)
}

/// AiYin D11s print sequence, timings as verified by the spike.
func printSteps(bitmap: LabelBitmap, density: Density) -> [PrintStep] {
    var raster = Command.raster(rows: bitmap.rows)
    raster.append(bitmap.packed())
    return [
        .sendExpectingOK(Command.setDensity(density), timeout: .seconds(2)),
        .pause(.milliseconds(100)),
        .checkStatus,
        .sendExpectingOK(Command.setPaperGap(), timeout: .seconds(2)),
        .pause(.milliseconds(50)),
        .send(Command.wakeup()),
        .pause(.milliseconds(50)),
        .send(Command.enable()),
        .pause(.milliseconds(50)),
        .sendChunked(raster),
        .pause(.milliseconds(500)),
        .send(Command.formFeed()),
        .pause(.milliseconds(300)),
        .sendExpectingOK(Command.stop(), timeout: .seconds(60)),
    ]
}
