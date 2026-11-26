#if DEBUG
import XCTest
@testable import Stitky

@MainActor
final class FakePrinterTransportTests: XCTestCase {
    private func make(_ configure: (inout FakePrinterState) -> Void = { _ in },
                      log: @escaping (String) -> Void = { _ in }) -> (FakePrinterTransport, JobRunner) {
        var s = FakePrinterState()
        s.printTime = .zero
        configure(&s)
        let state = s
        let t = FakePrinterTransport(state: { state }, log: log)
        return (t, JobRunner(transport: t, chunkGap: .zero))
    }

    private func print(_ runner: JobRunner, _ bitmap: LabelBitmap = .blank240) async throws {
        try await runner.run(printSteps(bitmap: bitmap, density: .medium))
    }

    func testFullPrintSequenceRecorded() async throws {
        let (t, r) = make()
        try await print(r)
        XCTAssertEqual(t.received, [.density(1), .status, .paperGap, .wakeup, .enable, .raster(rows: 240), .formFeed, .stop])
    }

    func testRasterPixelsThatLookLikeCommandsAreNotParsed() async throws {
        let (t, r) = make()
        // 96 bits/row = 12 bytes; 10 FF 40 repeated = 24 bits -> 4 repeats per row
        let pattern: [UInt8] = [0x10, 0xFF, 0x40]
        var bits: [Bool] = []
        for i in 0..<(12 * 240) {
            let byte = pattern[i % 3]
            for b in (0..<8).reversed() { bits.append(byte >> UInt8(b) & 1 == 1) }
        }
        let bitmap = LabelBitmap(rows: 240, bits: bits)
        XCTAssertTrue(bitmap.packed().starts(with: pattern))
        try await print(r, bitmap)
        XCTAssertEqual(t.received.filter { if case .raster = $0 { return true } else { return false } }.count, 1)
        XCTAssertEqual(t.received.filter { $0 == .status }.count, 1)
        XCTAssertEqual(t.received.count, 8)
    }

    func testQueries() async throws {
        let (_, r) = make()
        let info = try await r.readInfo()
        XCTAssertEqual(info.model, "D11s")
        XCTAssertEqual(info.firmware, "2.4.9")
        let serial = try await r.readSerial()
        XCTAssertEqual(serial.text, "FAKE00000001")
        let battery = try await r.readBattery()
        XCTAssertEqual(battery, 80)
    }

    func testCoverOpenStopsBeforeRaster() async {
        let (t, r) = make { $0.cover = true }
        do { try await print(r); XCTFail("expected throw") } catch {
            XCTAssertEqual(error as? PrintError, .notReady("Otevřené víko"))
        }
        XCTAssertEqual(t.received, [.density(1), .status])
    }

    func testNoPaperAndOverheat() async {
        let (_, r1) = make { $0.noPaper = true }
        do { try await print(r1); XCTFail("expected throw") } catch {
            XCTAssertEqual(error as? PrintError, .notReady("Došel papír"))
        }
        let (_, r2) = make { $0.overheat = true }
        do { try await print(r2); XCTFail("expected throw") } catch {
            XCTAssertEqual(error as? PrintError, .notReady("Tiskárna se přehřála"))
        }
    }

    func testReplyNoneTimesOut() async {
        let (_, r) = make { $0.reply = .none }
        do { try await print(r); XCTFail("expected throw") } catch {
            XCTAssertEqual(error as? PrintError, .timeout)
        }
    }

    func testReplyRejectRejected() async {
        let (_, r) = make { $0.reply = .reject }
        do { try await print(r); XCTFail("expected throw") } catch {
            XCTAssertEqual(error as? PrintError, .rejected)
        }
    }

    func testDisconnectedThrows() async {
        let (t, _) = make()
        t.markDisconnected()
        do { try await t.write(Command.getStatus()); XCTFail("expected throw") } catch {
            XCTAssertEqual(error as? PrintError, .disconnected)
        }
    }

    func testDropOnPrintCallsHookAndDisconnects() async {
        let (t, r) = make { $0.dropOnPrint = true }
        var hooked = false
        t.onDropDuringPrint = { hooked = true }
        do { try await print(r); XCTFail("expected throw") } catch {
            XCTAssertEqual(error as? PrintError, .disconnected)
        }
        XCTAssertTrue(hooked)
    }

    func testRxLog() async throws {
        var lines: [String] = []
        let (_, r) = make(log: { lines.append($0) })
        try await print(r)
        XCTAssertTrue(lines.contains("fake rx 10 FF 40"))
        XCTAssertTrue(lines.contains("fake rx 1D 76 30 00 … (raster 240 rows)"))
    }

    func testAutoOffRead() async throws {
        let (t, r) = make { $0.autoOff = 15 }
        let v = try await r.readAutoOff()
        XCTAssertEqual(v, 15)
        XCTAssertEqual(t.received, [.autoOff])
    }

    func testAutoOffWriteCallsHook() async throws {
        let (t, r) = make()
        var stored: Int?
        t.onSetAutoOff = { stored = $0 }
        try await r.writeAutoOff(300)
        XCTAssertEqual(t.received, [.setAutoOff(300)])
        XCTAssertEqual(stored, 300)
    }

    func testAutoOffWriteRejectedKeepsValue() async {
        let (t, r) = make { $0.reply = .reject }
        var stored: Int?
        t.onSetAutoOff = { stored = $0 }
        await XCTAssertThrowsErrorAsync(try await r.writeAutoOff(10), .rejected)
        XCTAssertNil(stored)
    }
}
#endif
