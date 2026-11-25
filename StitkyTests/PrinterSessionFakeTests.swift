#if DEBUG
import XCTest
@testable import Stitky

/// Drives the real `PrinterSession` against `FakePrinter` (spec section 3 and later 4).
@MainActor
final class PrinterSessionFakeTests: XCTestCase {
    /// Fresh settings, fake printer with `connectDelay=0`, `printTime=0`, then `query` applied.
    private func makeSession(query: String = "", connectTimeout: Duration = .milliseconds(300),
                             configure: (inout FakePrinterState) -> Void = { _ in }) -> (PrinterSession, FakePrinter) {
        var state = FakePrinterState()
        state.connectDelay = .zero
        state.printTime = .zero
        configure(&state)
        let fake = FakePrinter(state: state, log: { _ in })
        if !query.isEmpty { fake.apply(query: query) }
        let settings = AppSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let session = PrinterSession(settings: settings, link: fake, connectTimeout: connectTimeout, retryDelay: .zero)
        return (session, fake)
    }

    /// Polls `cond` every 10 ms; fails the test if it does not hold within `timeout`.
    func waitUntil(_ timeout: Duration = .seconds(2), file: StaticString = #filePath, line: UInt = #line,
                   _ cond: @MainActor () -> Bool) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !cond() {
            guard clock.now < deadline else {
                XCTFail("condition not met within \(timeout)", file: file, line: line)
                return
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
        try await waitUntil(.seconds(10)) { fake.received.contains(.serial) }
        XCTAssertEqual(fake.received.filter { $0 == .model }.count, 3)
        XCTAssertEqual(session.state, ready)
        XCTAssertNil(session.model)
        XCTAssertNil(session.firmware)
        XCTAssertNil(session.battery)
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
