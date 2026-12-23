#if DEBUG
import SwiftData
import XCTest
@testable import Stitky

/// Printing the queue against the real `PrinterSession` and `FakePrinter` (spec 2026-12-23, section 3).
@MainActor
final class QueuePrinterTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private var suite = ""
    private var settings: AppSettings!
    private var fake: FakePrinter!
    private var session: PrinterSession!
    private var queue: QueuePrinter!

    override func setUp() async throws {
        container = try ModelContainer(for: HistoryLabel.self, LabelRoll.self, RollTally.self, QueuedLabel.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        suite = UUID().uuidString
        settings = AppSettings(defaults: UserDefaults(suiteName: suite)!)
        var state = FakePrinterState()
        state.connectDelay = .zero
        state.printTime = .milliseconds(50)
        fake = FakePrinter(state: state, log: { _ in })
        session = PrinterSession(settings: settings, link: fake, connectTimeout: .seconds(5), retryDelay: .zero)
        session.start()
        queue = QueuePrinter(hold: .milliseconds(300))
        try await waitUntil { self.session.canPrint && self.session.autoOff != nil }
    }

    override func tearDown() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    // MARK: Helpers

    private struct WaitTimeout: Error {}

    private func waitUntil(line: UInt = #line, _ cond: @MainActor () throws -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while try !cond() {
            guard ContinuousClock.now < deadline else { XCTFail("timeout", line: line); throw WaitTimeout() }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private var nextDate = Date(timeIntervalSince1970: 1_000)

    @discardableResult
    private func add(_ text: String) throws -> UUID {
        nextDate += 1
        try QueueStore.add(.fromLegacy(text), lengthMM: 30, at: nextDate, in: context)
        return try XCTUnwrap(QueueStore.all(in: context).last).id
    }

    private func waiting() throws -> [String] { try QueueStore.all(in: context).map(\.text) }
    private func history() throws -> [String] {
        try context.fetch(FetchDescriptor<HistoryLabel>(sortBy: [SortDescriptor(\.lastPrinted)])).map(\.text)
    }
    private var rasterCount: Int {
        fake.received.filter { if case .raster = $0 { return true } else { return false } }.count
    }
    private func printAll() async { await queue.printAll(session: session, settings: settings, in: context) }

    // MARK: Whole queue

    // 3.2, 3.13
    func testPrintsAllInOrder() async throws {
        try add("A"); try add("B"); try add("C")
        await printAll()
        XCTAssertEqual(rasterCount, 3)
        XCTAssertEqual(try waiting(), [])
        XCTAssertEqual(try history(), ["A", "B", "C"])
        XCTAssertEqual(queue.printedCount, 1)
        XCTAssertFalse(queue.isRunning)
    }

    // 3.2, 3.10
    func testConfirmedLabelLeavesTheStoreWhileItsCheckMarkIsShown() async throws {
        let a = try add("A"), b = try add("B")
        let run = Task { await printAll() }
        try await waitUntil { queue.phase(of: a) == .printing }
        XCTAssertNil(queue.phase(of: b))
        try await waitUntil { queue.phase(of: b) == .printing }
        XCTAssertEqual(try waiting(), ["B"])
        XCTAssertEqual(try history(), ["A"])
        XCTAssertEqual(queue.phase(of: a), .done)
        XCTAssertEqual(queue.rows(try QueueStore.all(in: context)).map(\.text), ["A", "B"])
        await run.value
        try await waitUntil { queue.done.isEmpty }
        XCTAssertEqual(queue.rows(try QueueStore.all(in: context)), [])
    }

    // 3.4
    func testStopFinishesCurrentLabel() async throws {
        let a = try add("A"); try add("B")
        let run = Task { await printAll() }
        try await waitUntil { queue.phase(of: a) == .printing }
        queue.stop()
        XCTAssertTrue(queue.stopping)
        await run.value
        XCTAssertFalse(queue.stopping)
        XCTAssertEqual(rasterCount, 1)
        XCTAssertEqual(try waiting(), ["B"])
        XCTAssertEqual(queue.printedCount, 0)
    }

    // 3.5
    func testOverheatKeepsRestAndContinues() async throws {
        try add("A"); try add("B")
        let run = Task { await printAll() }
        try await waitUntil { rasterCount == 1 }
        fake.apply(query: "overheat=1")
        await run.value
        XCTAssertEqual(session.lastError, "Tiskárna se přehřála")
        XCTAssertEqual(try waiting(), ["B"])

        await printAll()
        XCTAssertEqual(session.lastError, "Tiskárna se přehřála")
        XCTAssertEqual(rasterCount, 1)

        fake.apply(query: "overheat=0")
        await printAll()
        XCTAssertNil(session.lastError)
        XCTAssertEqual(try waiting(), [])
    }

    // 3.5
    func testNoPaperKeepsRestAndContinues() async throws {
        try add("A"); try add("B")
        let run = Task { await printAll() }
        try await waitUntil { rasterCount == 1 }
        fake.apply(query: "nopaper=1")
        await run.value
        XCTAssertNotNil(session.lastError)
        XCTAssertEqual(rasterCount, 1)
        XCTAssertEqual(try waiting(), ["B"])

        fake.apply(query: "nopaper=0")
        await printAll()
        XCTAssertNil(session.lastError)
        XCTAssertEqual(rasterCount, 2)
        XCTAssertEqual(try waiting(), [])
    }

    // 3.6
    func testDropKeepsErrorAndLabel() async throws {
        try add("A"); try add("B")
        fake.apply(query: "drop=print")
        await printAll()
        XCTAssertEqual(session.lastError, "Tiskárna se odpojila")
        XCTAssertEqual(try waiting(), ["A", "B"])
        XCTAssertEqual(try history(), [])
        // Reconnecting must not resume the run.
        try await waitUntil { session.canPrint }
        XCTAssertFalse(queue.isRunning)
        XCTAssertEqual(try waiting(), ["A", "B"])
    }

    func testDisconnectedBetweenLabelsStops() async throws {
        XCTAssertTrue(session.beginBatch())
        fake.apply(query: "link=off")
        let bitmap = TextRenderer.render("A", spec: LabelSpec(lengthMM: 30), cal: settings.calibration).bitmap
        let printed = await session.printInBatch(bitmap, simulate: false)
        XCTAssertFalse(printed)
        await session.endBatch()
        XCTAssertEqual(session.lastError, "Tiskárna se odpojila")
        XCTAssertFalse(session.busy)
    }

    // 3.7
    func testOthersCantPrintDuringRun() async throws {
        try add("A"); try add("B")
        let run = Task { await printAll() }
        try await waitUntil { queue.isRunning }
        while queue.isRunning {
            XCTAssertFalse(session.canPrint)
            XCTAssertTrue(session.batchActive)
            try await Task.sleep(for: .milliseconds(1))
        }
        await run.value
        XCTAssertTrue(session.canPrint)
        XCTAssertFalse(session.batchActive)
    }

    func testSecondRunIsIgnored() async throws {
        try add("A"); try add("B")
        let run = Task { await printAll() }
        try await waitUntil { queue.isRunning }
        await printAll()
        await run.value
        XCTAssertEqual(rasterCount, 2)
    }

    // 3.8
    func testAddedDuringLastLabelIsPrinted() async throws {
        let a = try add("A")
        let run = Task { await printAll() }
        try await waitUntil { queue.phase(of: a) == .printing }
        XCTAssertTrue(queue.progress(printable: [a]) == (1, 1))
        let b = try add("B")
        XCTAssertTrue(queue.progress(printable: [a, b]) == (1, 2))
        try await waitUntil { queue.phase(of: b) == .printing }
        XCTAssertTrue(queue.progress(printable: [b]) == (2, 2))
        await run.value
        XCTAssertEqual(rasterCount, 2)
        XCTAssertEqual(try waiting(), [])
    }

    // 4.4
    func testDeletedWaitingLabelIsSkipped() async throws {
        let a = try add("A"), b = try add("B"); try add("C")
        let run = Task { await printAll() }
        try await waitUntil { queue.phase(of: a) == .printing }
        try QueueStore.delete(b, in: context)
        await run.value
        XCTAssertEqual(try history(), ["A", "C"])
        XCTAssertEqual(rasterCount, 2)
    }

    // 1.4
    func testIdenticalLabelsPrintTwice() async throws {
        try add("A"); try add("A")
        await printAll()
        XCTAssertEqual(rasterCount, 2)
        XCTAssertEqual(try waiting(), [])
        XCTAssertEqual(try history(), ["A"])
    }

    // 3.11
    func testOverflowingLabelIsSkipped() async throws {
        let long = String(repeating: "W", count: 60)
        try add(long); try add("B")
        await printAll()
        XCTAssertEqual(rasterCount, 1)
        XCTAssertEqual(try waiting(), [long])
        XCTAssertFalse(TextRenderer.canPrint(.fromLegacy(long), spec: LabelSpec(lengthMM: 30), cal: settings.calibration))
        XCTAssertTrue(TextRenderer.canPrint(.fromLegacy("B"), spec: LabelSpec(lengthMM: 30), cal: settings.calibration))
        XCTAssertFalse(TextRenderer.canPrint(.empty(), spec: LabelSpec(lengthMM: 30), cal: settings.calibration))
    }

    // 3.12, 3.2
    func testRollIsCountedUnlessSimulated() async throws {
        let key = try XCTUnwrap(session.counterKey)
        try LabelCounter.startRoll(printerKey: key, total: 100, in: context)
        try add("A"); try add("B")
        settings.simulatePrint = true
        await printAll()
        XCTAssertEqual(rasterCount, 0)
        XCTAssertEqual(try waiting(), ["A", "B"])
        XCTAssertEqual(try history(), [])
        XCTAssertEqual(try remaining(key), 100)
        XCTAssertFalse(queue.isRunning)
        settings.simulatePrint = false
        await printAll()
        XCTAssertEqual(try remaining(key), 98)
    }

    // 3.12: the run keeps the mode it started with, otherwise labels would leave the queue unprinted.
    func testTurningSimulationOnDuringRunStillPrintsTheRest() async throws {
        let a = try add("A"); try add("B")
        let run = Task { await printAll() }
        try await waitUntil { queue.phase(of: a) == .printing }
        settings.simulatePrint = true
        await run.value
        XCTAssertEqual(rasterCount, 2)
        XCTAssertEqual(try waiting(), [])
    }

    func testTurningSimulationOffDuringRunPrintsNothing() async throws {
        let a = try add("A"); try add("B")
        settings.simulatePrint = true
        let run = Task { await printAll() }
        try await waitUntil { queue.phase(of: a) == .printing }
        settings.simulatePrint = false
        await run.value
        XCTAssertEqual(rasterCount, 0)
        XCTAssertEqual(try waiting(), ["A", "B"])
    }

    private func remaining(_ key: String) throws -> Int? {
        LabelCounter.status(rolls: try context.fetch(FetchDescriptor<LabelRoll>()),
                            tallies: try context.fetch(FetchDescriptor<RollTally>()), printerKey: key)?.remaining
    }

    // MARK: One label

    // 2.7
    func testPrintOne() async throws {
        try add("A"); let b = try add("B"); try add("C")
        let run = Task { await queue.printOne(b, session: session, settings: settings, in: context) }
        try await waitUntil { queue.phase(of: b) == .printing }
        XCTAssertTrue(queue.progress(printable: [b]) == (1, 1))
        await run.value
        XCTAssertEqual(rasterCount, 1)
        XCTAssertEqual(try waiting(), ["A", "C"])
        XCTAssertEqual(try history(), ["B"])
    }
}
#endif
