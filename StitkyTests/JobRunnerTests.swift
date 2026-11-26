import XCTest
@testable import Stitky

final class FakeTransport: PrinterTransport {
    var maxChunk: Int
    private var replies: [Data]
    private var pending: Data?
    private let failWriteAt: Int?
    private(set) var writes: [Data] = []
    private(set) var clearCount = 0

    init(replies: [String], maxChunk: Int, failWriteAt: Int? = nil) {
        self.replies = replies.map { Data($0.utf8) }
        self.maxChunk = maxChunk
        self.failWriteAt = failWriteAt
    }

    func injectStale(_ d: Data) { pending = d }

    func write(_ data: Data) async throws {
        if let f = failWriteAt, writes.count == f { throw PrintError.disconnected }
        writes.append(data)
    }

    func clearReplies() { clearCount += 1; pending = nil }

    func awaitReply(timeout: Duration) async throws -> Data {
        if let p = pending { pending = nil; return p }
        guard !replies.isEmpty else { throw PrintError.timeout }
        return replies.removeFirst()
    }
}

extension LabelBitmap {
    static var blank240: LabelBitmap { LabelBitmap(rows: 240, bits: .init(repeating: false, count: 96 * 240)) }
}

func XCTAssertThrowsErrorAsync(_ expr: @autoclosure () async throws -> Void, _ expected: PrintError,
                               file: StaticString = #filePath, line: UInt = #line) async {
    do {
        try await expr()
        XCTFail("expected \(expected)", file: file, line: line)
    } catch let e as PrintError {
        XCTAssertEqual(e, expected, file: file, line: line)
    } catch {
        XCTFail("unexpected \(error)", file: file, line: line)
    }
}

final class JobRunnerTests: XCTestCase {
    func testStepsOrder() throws {
        let s = printSteps(bitmap: .blank240, density: .medium)
        XCTAssertEqual(s.first, .sendExpectingOK(Command.setDensity(.medium), timeout: .seconds(2)))
        XCTAssertEqual(s.last, .sendExpectingOK(Command.stop(), timeout: .seconds(60)))
        let chunked = s.compactMap { step -> Data? in if case .sendChunked(let d) = step { return d } else { return nil } }
        XCTAssertEqual(chunked.count, 1)
        XCTAssertEqual(chunked[0].count, 8 + 2880)
        XCTAssertEqual(chunked[0].prefix(8), Command.raster(rows: 240))
        let checkIdx = try XCTUnwrap(s.firstIndex(of: .checkStatus))
        let enableIdx = try XCTUnwrap(s.firstIndex(of: .send(Command.enable())))
        XCTAssertLessThan(checkIdx, enableIdx)
    }

    func testHappyPathWritesChunks() async throws {
        let t = FakeTransport(replies: ["OK", "\u{0}", "OK", "OK"], maxChunk: 237)
        try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium))
        XCTAssertTrue(t.writes.allSatisfy { $0.count <= 200 })
        XCTAssertEqual(t.writes.last, Command.stop())
        XCTAssertEqual(t.writes.filter { $0.count == 200 }.count, 14)
    }

    func testChunkRespectsSmallMTU() async throws {
        let t = FakeTransport(replies: [], maxChunk: 20)
        try await JobRunner(transport: t, chunkGap: .zero).run([.sendChunked(Data(repeating: 1, count: 50))])
        XCTAssertEqual(t.writes.map(\.count), [20, 20, 10])
    }

    func testSimulatedStepsStopBeforePrinting() {
        let s = printSteps(bitmap: .blank240, density: .medium, simulate: true)
        XCTAssertEqual(s, Array(printSteps(bitmap: .blank240, density: .medium).prefix(5)) + [.pause(.milliseconds(1500))])
        XCTAssertTrue(s.contains(.checkStatus))
    }

    func testSimulatedRunWritesNoPrintData() async throws {
        let t = FakeTransport(replies: ["OK", "\u{0}", "OK"], maxChunk: 237)
        try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium, simulate: true))
        XCTAssertEqual(t.writes, [Command.setDensity(.medium), Command.getStatus(), Command.setPaperGap()])
    }

    func testSimulatedCoverOpenAborts() async {
        let t = FakeTransport(replies: ["OK", "\u{2}"], maxChunk: 237)
        await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium, simulate: true)),
                                        .notReady("Otevřené víko"))
    }

    func testNonSimulatedStepsUnchanged() {
        XCTAssertEqual(printSteps(bitmap: .blank240, density: .medium, simulate: false),
                       printSteps(bitmap: .blank240, density: .medium))
    }

    func testCoverOpenAborts() async {
        let t = FakeTransport(replies: ["OK", "\u{2}"], maxChunk: 237)
        await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium)),
                                        .notReady("Otevřené víko"))
        XCTAssertFalse(t.writes.contains(Command.enable()))
    }

    func testDisconnectMidJob() async {
        let t = FakeTransport(replies: ["OK", "\u{0}", "OK"], maxChunk: 237, failWriteAt: 6)
        await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium)),
                                        .disconnected)
    }

    func testStaleReplyClearedBeforeCommand() async throws {
        let t = FakeTransport(replies: ["OK"], maxChunk: 237)
        t.injectStale(Data([0x04]))
        try await JobRunner(transport: t, chunkGap: .zero).run([.sendExpectingOK(Command.setPaperGap(), timeout: .seconds(1))])
        XCTAssertEqual(t.clearCount, 1)
    }

    func testRejectedReply() async {
        let t = FakeTransport(replies: ["NO"], maxChunk: 237)
        await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run([.sendExpectingOK(Command.setPaperGap(), timeout: .seconds(1))]),
                                        .rejected)
    }

    func testTimeout() async {
        let t = FakeTransport(replies: [], maxChunk: 237)
        await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run([.sendExpectingOK(Command.stop(), timeout: .milliseconds(50))]),
                                        .timeout)
    }

    func testReadStatusBatteryInfo() async throws {
        let t = FakeTransport(replies: ["\u{4}", "\u{1}d", "D11s\r\n", "2.4.9"], maxChunk: 237)
        let r = JobRunner(transport: t, chunkGap: .zero)
        let status = try await r.readStatus()
        XCTAssertEqual(status.problem, "Došel papír")
        let battery = try await r.readBattery()
        XCTAssertEqual(battery, 100)
        let info = try await r.readInfo()
        XCTAssertEqual(info.model, "D11s")
        XCTAssertEqual(info.firmware, "2.4.9")
    }

    func testReadAutoOff() async throws {
        let r = JobRunner(transport: FakeTransport(replies: ["\u{0}\u{5}"], maxChunk: 237), chunkGap: .zero)
        let v = try await r.readAutoOff()
        XCTAssertEqual(v, 5)
    }

    func testReadAutoOffTwoBytes() async throws {
        let r = JobRunner(transport: FakeTransport(replies: ["\u{1}\u{0}"], maxChunk: 237), chunkGap: .zero)
        let v = try await r.readAutoOff()
        XCTAssertEqual(v, 256)
    }

    func testReadAutoOffShortReplyRejected() async {
        let r = JobRunner(transport: FakeTransport(replies: ["\u{5}"], maxChunk: 237), chunkGap: .zero)
        await XCTAssertThrowsErrorAsync(_ = try await r.readAutoOff(), .rejected)
    }

    func testReadAutoOffImplausibleRejected() async {
        let r = JobRunner(transport: FakeTransport(replies: ["OK"], maxChunk: 237), chunkGap: .zero)
        await XCTAssertThrowsErrorAsync(_ = try await r.readAutoOff(), .rejected)
    }

    func testWriteAutoOff() async throws {
        let t = FakeTransport(replies: ["OK"], maxChunk: 237)
        try await JobRunner(transport: t, chunkGap: .zero).writeAutoOff(10)
        XCTAssertEqual(t.writes, [Command.setAutoOff(minutes: 10)])
    }

    func testWriteAutoOffRejected() async {
        let r = JobRunner(transport: FakeTransport(replies: ["ERR"], maxChunk: 237), chunkGap: .zero)
        await XCTAssertThrowsErrorAsync(try await r.writeAutoOff(10), .rejected)
    }

    func testErrorMessages() {
        XCTAssertEqual(PrintError.notReady("Došel papír").message, "Došel papír")
        XCTAssertEqual(PrintError.timeout.message, "Tisk nedokončen (vypršel čas)")
        XCTAssertEqual(PrintError.disconnected.message, "Tiskárna se odpojila")
        XCTAssertEqual(PrintError.rejected.message, "Tiskárna tisk odmítla")
    }
}
