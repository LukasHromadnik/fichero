#if DEBUG
import SwiftData
import XCTest
@testable import Stitky

/// Printing straight from History, against the real `PrinterSession` and `FakePrinter`.
@MainActor
final class QuickPrintTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private var suite = ""
    private var settings: AppSettings!
    private var fake: FakePrinter!
    private var session: PrinterSession!

    private let t1 = Date(timeIntervalSince1970: 1_000)
    private let t2 = Date(timeIntervalSince1970: 2_000)

    override func setUp() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: HistoryLabel.self, LabelRoll.self, RollTally.self, configurations: config)
        suite = UUID().uuidString
        settings = AppSettings(defaults: UserDefaults(suiteName: suite)!)
        var state = FakePrinterState()
        state.connectDelay = .zero
        state.printTime = .milliseconds(100)
        fake = FakePrinter(state: state, log: { _ in })
        session = PrinterSession(settings: settings, link: fake, connectTimeout: .seconds(5), retryDelay: .zero)
        session.start()
        try await waitUntil { self.session.canPrint && self.session.battery != nil }
    }

    override func tearDown() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    private struct WaitTimeout: Error {}

    private func waitUntil(_ cond: @MainActor () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(3)
        while !cond() {
            guard ContinuousClock.now < deadline else { XCTFail("timeout"); throw WaitTimeout() }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private func insert(_ text: String, lengthMM: Int = 30, at date: Date) throws -> HistoryLabel {
        let label = HistoryLabel(text: text, lengthMM: lengthMM, lastPrinted: date)
        context.insert(label)
        try context.save()
        return label
    }

    private func texts() throws -> [String] {
        try context.fetch(FetchDescriptor<HistoryLabel>(sortBy: [SortDescriptor(\.lastPrinted, order: .reverse)])).map(\.text)
    }

    private var rasters: [FakeCommand] {
        fake.received.filter { if case .raster = $0 { return true } else { return false } }
    }

    private func makeQuickPrint(hold: Duration = .milliseconds(100)) -> QuickPrint {
        QuickPrint(hold: hold, fade: .milliseconds(20))
    }

    func testSuccessShowsPrintingThenDoneThenMovesToTop() async throws {
        let a = try insert("A", at: t1)
        _ = try insert("B", at: t2)
        let quick = makeQuickPrint()
        let task = Task { await quick.print(a, session: session, settings: settings, in: context) }
        try await waitUntil { quick.phase(of: a) == .printing }
        try await waitUntil { quick.phase(of: a) == .done }
        XCTAssertEqual(try texts(), ["B", "A"], "must not move while the check mark is shown")
        await task.value
        XCTAssertNil(quick.phase(of: a))
        XCTAssertEqual(try texts(), ["A", "B"])
        XCTAssertEqual(quick.printedCount, 1)
    }

    func testFailureKeepsHistoryAndShowsNoCheckMark() async throws {
        let a = try insert("A", at: t1)
        fake.apply(query: "cover=1")
        let quick = makeQuickPrint()
        await quick.print(a, session: session, settings: settings, in: context)
        XCTAssertNil(quick.phase(of: a))
        XCTAssertEqual(quick.printedCount, 0)
        XCTAssertEqual(a.lastPrinted, t1)
        XCTAssertEqual(session.lastError, "Otevřené víko")
    }

    func testPrintsAtTheLabelsOwnLength() async throws {
        let a = try insert("A", lengthMM: 40, at: t1)
        await makeQuickPrint().print(a, session: session, settings: settings, in: context)
        XCTAssertEqual(rasters, [.raster(rows: 320)])
    }

    func testSecondPrintWhileBusyIsIgnored() async throws {
        let a = try insert("A", at: t1)
        let b = try insert("B", at: t2)
        let quick = makeQuickPrint()
        let task = Task { await quick.print(a, session: session, settings: settings, in: context) }
        try await waitUntil { quick.phase(of: a) == .printing }
        await quick.print(b, session: session, settings: settings, in: context)
        XCTAssertNil(quick.phase(of: b))
        await task.value
        XCTAssertEqual(rasters.count, 1)
    }

    func testLabelDeletedDuringPrintStaysDeleted() async throws {
        let a = try insert("A", at: t1)
        let quick = makeQuickPrint()
        let task = Task { await quick.print(a, session: session, settings: settings, in: context) }
        try await waitUntil { quick.phase(of: a) == .printing }
        try HistoryStore.delete(a, in: context)
        await task.value
        XCTAssertEqual(try texts(), [])
    }

    func testCountsLabelUnlessSimulated() async throws {
        let key = try XCTUnwrap(session.counterKey)
        try LabelCounter.startRoll(printerKey: key, total: 100, in: context)
        let a = try insert("A", at: t1)
        let quick = makeQuickPrint()
        await quick.print(a, session: session, settings: settings, in: context)
        XCTAssertEqual(try remaining(key), 99)
        settings.simulatePrint = true
        await quick.print(a, session: session, settings: settings, in: context)
        XCTAssertEqual(quick.printedCount, 2)
        XCTAssertEqual(try remaining(key), 99)
    }

    private func remaining(_ key: String) throws -> Int? {
        LabelCounter.status(rolls: try context.fetch(FetchDescriptor<LabelRoll>()),
                            tallies: try context.fetch(FetchDescriptor<RollTally>()), printerKey: key)?.remaining
    }
}
#endif
