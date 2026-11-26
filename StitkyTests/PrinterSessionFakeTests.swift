#if DEBUG
import XCTest
@testable import Stitky

/// Drives the real `PrinterSession` against `FakePrinter` (spec section 3 and later 4).
@MainActor
final class PrinterSessionFakeTests: XCTestCase {
    /// Settings of the session made last by `makeSession`.
    private var settings: AppSettings!
    private var suites: [String] = []

    override func tearDown() {
        for suite in suites { UserDefaults().removePersistentDomain(forName: suite) }
        suites = []
        super.tearDown()
    }

    /// Fresh settings, fake printer with `connectDelay=0`, `printTime=0`, then `query` applied.
    private func makeSession(query: String = "", connectTimeout: Duration = .milliseconds(300),
                             configure: (inout FakePrinterState) -> Void = { _ in }) -> (PrinterSession, FakePrinter) {
        var state = FakePrinterState()
        state.connectDelay = .zero
        state.printTime = .zero
        configure(&state)
        let fake = FakePrinter(state: state, log: { _ in })
        if !query.isEmpty { fake.apply(query: query) }
        let suite = UUID().uuidString
        suites.append(suite)
        let settings = AppSettings(defaults: UserDefaults(suiteName: suite)!)
        self.settings = settings
        let session = PrinterSession(settings: settings, link: fake, connectTimeout: connectTimeout, retryDelay: .zero)
        return (session, fake)
    }

    private struct WaitTimeout: Error {}

    /// Polls `cond` every 10 ms; fails the test and throws if it does not hold within `timeout`.
    func waitUntil(_ timeout: Duration = .seconds(2), file: StaticString = #filePath, line: UInt = #line,
                   _ cond: @MainActor () -> Bool) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !cond() {
            guard clock.now < deadline else {
                XCTFail("condition not met within \(timeout)", file: file, line: line)
                throw WaitTimeout()
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private let ready = PrinterSession.State.ready(name: "FICHERO_FAKE")

    // 3.1
    func testConnectsAndReadsInfo() async throws {
        let (session, _) = makeSession()
        session.start()
        try await waitUntil { session.state == self.ready }
        try await waitUntil { session.battery != nil }
        XCTAssertEqual(session.model, "D11s")
        XCTAssertEqual(session.firmware, "2.4.9")
        XCTAssertEqual(session.battery, 80)
        XCTAssertEqual(session.counterKey, "FAKE00000001")
    }

    // 3.2
    func testNotFoundAfterTimeout() async throws {
        let (session, _) = makeSession(query: "link=off")
        session.start()
        XCTAssertEqual(session.state, .searching)
        try await waitUntil { session.state == .notFound }
    }

    // 3.3
    func testTurnsOnAfterNotFound() async throws {
        let (session, fake) = makeSession(query: "link=off")
        session.start()
        try await waitUntil { session.state == .notFound }
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }
    }

    // 3.4
    func testPrinterOffReconnectsWhenBack() async throws {
        let (session, fake) = makeSession(connectTimeout: .seconds(5))
        session.start()
        try await waitUntil { session.state == self.ready }
        fake.apply(query: "link=off")
        XCTAssertEqual(session.state, .connecting)  // remembered printer: pending connect, like CoreBluetooth
        XCTAssertNil(session.battery)
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }
        XCTAssertEqual(fake.readyCount, 2)
    }

    // 3.4 on first launch (nothing remembered yet would scan) – covered by 3.3; here a printer
    // switched off during search and back on.
    func testPrinterOffDuringSearchThenOn() async throws {
        let (session, fake) = makeSession(query: "link=off", connectTimeout: .seconds(5))
        session.start()
        XCTAssertEqual(session.state, .searching)
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }
    }

    // 3.5
    func testBluetoothOffAndUnauthorized() async throws {
        let (session, fake) = makeSession(connectTimeout: .seconds(5))
        session.start()
        try await waitUntil { session.state == self.ready }

        fake.apply(query: "link=bluetoothOff")
        XCTAssertEqual(fake.power, .poweredOff)
        XCTAssertEqual(session.state, .bluetoothOff)
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }

        fake.apply(query: "link=unauthorized")
        XCTAssertEqual(fake.power, .unauthorized)
        XCTAssertEqual(session.state, .unauthorized)
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }
    }

    func testStartWhileBluetoothOff() async throws {
        let (session, fake) = makeSession(query: "link=bluetoothOff")
        session.start()
        XCTAssertEqual(session.state, .bluetoothOff)
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }
    }

    // 3.6
    func testNoReplyConnectsWithoutInfo() async throws {
        let (session, fake) = makeSession(query: "reply=none")
        session.start()
        try await waitUntil { session.state == self.ready }
        // readInfo gives up after 3 model queries (2 s timeout each), then the serial is asked.
        try await waitUntil(.seconds(20)) { fake.received.contains(.serial) }
        XCTAssertEqual(fake.received.filter { $0 == .model }.count, 3)
        XCTAssertEqual(session.state, ready)
        XCTAssertNil(session.model)
        XCTAssertNil(session.firmware)
        // Auto-off, battery and status are queried 3 times each, all unanswered.
        try await waitUntil(.seconds(30)) {
            fake.received.filter { $0 == .battery }.count >= 3 && fake.received.filter { $0 == .status }.count >= 3
        }
        XCTAssertNil(session.battery)
        XCTAssertFalse(session.charging)
        XCTAssertNil(session.lastError)
        XCTAssertNil(session.model)
        XCTAssertNil(session.autoOff)
    }

    // Review focus 5
    func testRepeatedStartConnectsOnce() async throws {
        let (session, fake) = makeSession(connectTimeout: .seconds(5))
        session.start()
        session.start()
        session.start()
        try await waitUntil { session.state == self.ready }
        try await Task.sleep(for: .milliseconds(100))
        session.start()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(fake.readyCount, 1)
    }

    // Review focus 3
    func testStaleDiscoveryDoesNotFireAfterOff() async throws {
        let (session, fake) = makeSession(connectTimeout: .seconds(5)) { $0.connectDelay = .milliseconds(100) }
        session.start()
        XCTAssertEqual(session.state, .searching)
        fake.apply(query: "link=off")
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.state, .searching)
        XCTAssertEqual(fake.readyCount, 0)
    }

    func testStaleConnectDoesNotFireAfterOff() async throws {
        let (session, fake) = makeSession(connectTimeout: .seconds(5)) { $0.connectDelay = .milliseconds(100) }
        session.start()
        try await waitUntil { session.state == .connecting }
        fake.apply(query: "link=off")
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.state, .connecting)
        XCTAssertEqual(fake.readyCount, 0)
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }
        XCTAssertEqual(fake.readyCount, 1)
    }

    func testReceivedSurvivesReconnect() async throws {
        let (session, fake) = makeSession(connectTimeout: .seconds(5))
        session.start()
        try await waitUntil { session.state == self.ready }
        try await waitUntil { session.battery != nil }
        let before = fake.received
        XCTAssertTrue(before.contains(.model))
        fake.apply(query: "link=off")
        fake.apply(query: "link=on")
        try await waitUntil { session.state == self.ready }
        try await waitUntil { session.battery != nil }
        XCTAssertEqual(Array(fake.received.prefix(before.count)), before)
        XCTAssertEqual(fake.received.filter { $0 == .model }.count, 2)
    }

    // MARK: - Printing (spec section 4)

    private func connected(query: String = "", configure: (inout FakePrinterState) -> Void = { _ in }) async throws
        -> (PrinterSession, FakePrinter) {
        let (session, fake) = makeSession(query: query, connectTimeout: .seconds(5), configure: configure)
        session.start()
        try await waitUntil { session.state == self.ready }
        if query.contains("reply=none") { return (session, fake) }
        try await waitUntil { session.battery != nil }
        return (session, fake)
    }

    // 4.1
    func testPrintSucceeds() async throws {
        let (session, fake) = try await connected()
        let before = fake.received.count
        let ok = await session.print(.blank240)
        XCTAssertTrue(ok)
        XCTAssertNil(session.lastError)
        let during = Array(fake.received.dropFirst(before))
        guard case .density = during.first else { return XCTFail("first command \(during)") }
        XCTAssertEqual(Array(during.dropFirst().prefix(4)), [.status, .paperGap, .wakeup, .enable])
        let i = try XCTUnwrap(during.firstIndex(of: .raster(rows: 240)))
        XCTAssertEqual(Array(during[i...].prefix(3)), [.raster(rows: 240), .formFeed, .stop])
    }

    // 4.2
    func testPrinterProblemBlocksRaster() async throws {
        for (query, text) in [("cover=1", "Otevřené víko"), ("nopaper=1", "Došel papír"), ("overheat=1", "Tiskárna se přehřála")] {
            let (session, fake) = try await connected(query: query)
            let ok = await session.print(.blank240)
            XCTAssertFalse(ok, query)
            XCTAssertEqual(session.lastError, text, query)
            XCTAssertFalse(fake.received.contains { if case .raster = $0 { return true } else { return false } }, query)
        }
    }

    // 4.3
    func testRejected() async throws {
        let (session, fake) = try await connected()
        fake.apply(query: "reply=reject")
        let ok = await session.print(.blank240)
        XCTAssertFalse(ok)
        XCTAssertEqual(session.lastError, "Tiskárna tisk odmítla")
    }

    // 4.4
    func testNoReply() async throws {
        let (session, fake) = try await connected()
        fake.apply(query: "reply=none")
        let ok = await session.print(.blank240)
        XCTAssertFalse(ok)
        XCTAssertEqual(session.lastError, "Tisk nedokončen (vypršel čas)")
    }

    // 4.5
    func testDropDuringPrintThenReconnects() async throws {
        let (session, fake) = try await connected(query: "drop=print")
        fake.apply(query: "connectDelay=0.1")
        let ok = await session.print(.blank240)
        XCTAssertFalse(ok)
        XCTAssertEqual(session.lastError, "Tiskárna se odpojila")
        XCTAssertEqual(session.state, .connecting)
        try await waitUntil { fake.readyCount == 2 && session.state == self.ready }
        let again = await session.print(.blank240)
        XCTAssertTrue(again)
        XCTAssertNil(session.lastError)
    }

    // 4.6
    func testSimulatedPrintSendsNoRaster() async throws {
        let (session, fake) = try await connected()
        settings.simulatePrint = true
        let before = fake.received.count
        let ok = await session.print(.blank240)
        XCTAssertTrue(ok)
        let during = Array(fake.received.dropFirst(before))
        guard case .density = during.first else { return XCTFail("first command \(during)") }
        XCTAssertEqual(Array(during.dropFirst().prefix(2)), [.status, .paperGap])
        for c in during {
            switch c {
            case .raster, .wakeup, .enable, .formFeed, .stop: XCTFail("unexpected \(c)")
            default: break
            }
        }
    }

    // Review focus 2
    func testPrinterOffDuringPrint() async throws {
        let (session, fake) = try await connected { $0.printTime = .seconds(3) }
        let task = Task { await session.print(.blank240) }
        try await waitUntil { fake.received.contains { if case .raster = $0 { return true } else { return false } } }
        fake.apply(query: "link=off")
        let ok = await task.value
        XCTAssertFalse(ok)
        XCTAssertEqual(session.lastError, "Tiskárna se odpojila")
    }

    // MARK: - Auto-off

    // 3.1
    func testConnectReadsAutoOff() async throws {
        let (session, _) = makeSession(query: "autoOff=15")
        session.start()
        try await waitUntil { session.autoOff == 15 }
    }

    // 4.1, 4.6
    func testSetAutoOff() async throws {
        let (session, fake) = makeSession()
        session.start()
        try await waitUntil { session.autoOff == 5 }
        let ok = await session.setAutoOff(10)
        XCTAssertTrue(ok)
        XCTAssertEqual(session.autoOff, 10)
        XCTAssertFalse(session.savingAutoOff)
        XCTAssertEqual(fake.state.autoOff, 10)
    }

    // 4.4
    func testSetAutoOffNoReplyReverts() async throws {
        let (session, fake) = makeSession()
        session.start()
        try await waitUntil { session.autoOff == 5 }
        fake.apply(query: "reply=none")
        let ok = await session.setAutoOff(10)
        XCTAssertFalse(ok)
        XCTAssertEqual(session.autoOff, 5)
        XCTAssertFalse(session.savingAutoOff)
        XCTAssertNil(session.lastError)
    }

    // Write must not overlap the connect-time read (or follow a failed one).
    func testSetAutoOffBeforeReadIsRefused() async throws {
        let (session, fake) = makeSession(query: "reply=none")
        session.start()
        try await waitUntil { session.state == self.ready }
        let ok = await session.setAutoOff(10)
        XCTAssertFalse(ok)
        XCTAssertNil(session.autoOff)
        XCTAssertFalse(fake.received.contains(.setAutoOff(10)))
    }

    // Review Focus 1
    func testSetAutoOffDisconnectedMidWrite() async throws {
        let (session, fake) = makeSession()
        session.start()
        try await waitUntil { session.autoOff == 5 }
        fake.apply(query: "reply=none")
        let task = Task { await session.setAutoOff(10) }
        try await waitUntil { session.savingAutoOff }
        fake.apply(query: "link=off")
        let result = await task.value
        XCTAssertFalse(result)
        XCTAssertNil(session.autoOff)  // teardown happened
    }

    // Review Focus 4
    func testForgetClearsAutoOff() async throws {
        let (session, _) = makeSession()
        session.start()
        try await waitUntil { session.autoOff == 5 }
        session.forget()
        XCTAssertNil(session.autoOff)
    }

    // 3.3: no further reads
    func testAutoOffReadOnlyOnConnect() async throws {
        let (session, fake) = makeSession()
        session.start()
        try await waitUntil { session.autoOff == 5 }
        session.refreshBattery()
        _ = await session.print(.blank240)
        try await Task.sleep(for: .milliseconds(200))  // let the refresh's status query land
        XCTAssertEqual(fake.received.filter { $0 == .autoOff }.count, 1)
    }

    func testApplyLogsLines() {
        var lines: [String] = []
        let fake = FakePrinter(log: { lines.append($0) })
        fake.apply(query: "cover=1&foo=1")
        XCTAssertEqual(lines, ["fake cover=1", "fake ignored foo=1"])
        XCTAssertTrue(fake.state.cover)
        XCTAssertTrue(fake.knows(FakePrinter.id))
        XCTAssertFalse(fake.knows(UUID()))
        XCTAssertNil(fake.connectedPrinter())
    }
}
#endif
