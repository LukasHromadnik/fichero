import SwiftData
import XCTest
@testable import Stitky

@MainActor
final class LabelCounterTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private let t1 = Date(timeIntervalSince1970: 1_000)
    private let t2 = Date(timeIntervalSince1970: 2_000)

    override func setUp() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: HistoryLabel.self, LabelRoll.self, RollTally.self, configurations: config)
    }

    private func status(_ key: String = "SN1") throws -> CounterStatus? {
        let rolls = try context.fetch(FetchDescriptor<LabelRoll>())
        let tallies = try context.fetch(FetchDescriptor<RollTally>())
        return LabelCounter.status(rolls: rolls, tallies: tallies, printerKey: key)
    }

    private func print(_ n: Int, device: String = "A", key: String = "SN1") throws {
        for _ in 0..<n { try LabelCounter.recordPrint(printerKey: key, deviceID: device, in: context) }
    }

    func testNoRollMeansNoStatusAndNoWrite() throws {
        XCTAssertNil(try LabelCounter.recordPrint(printerKey: "SN1", deviceID: "A", in: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RollTally>()), 0)
    }

    func testPrintDecrementsRemaining() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 120, in: context)
        try print(33)
        XCTAssertEqual(try status(), CounterStatus(remaining: 87, total: 120))
    }

    func testTalliesFromTwoDevicesAreSummed() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 50, in: context)
        try print(5, device: "A")
        try print(3, device: "B")
        XCTAssertEqual(try status()?.remaining, 42)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RollTally>()), 2)
    }

    func testNewRollResetsUsage() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 120, at: t1, in: context)
        try print(100)
        try LabelCounter.startRoll(printerKey: "SN1", total: 120, at: t2, in: context)
        XCTAssertEqual(try status()?.remaining, 120)
    }

    func testNewestRollWinsAcrossDevices() throws {
        let old = LabelRoll(printerKey: "SN1", total: 80, createdAt: t1)
        let new = LabelRoll(printerKey: "SN1", total: 150, createdAt: t2)
        context.insert(old)
        context.insert(new)
        context.insert(RollTally(rollID: old.id, deviceID: "A", count: 10))
        try context.save()
        XCTAssertEqual(try status(), CounterStatus(remaining: 150, total: 150))
    }

    func testRollsArePerPrinter() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 100, in: context)
        try LabelCounter.startRoll(printerKey: "SN2", total: 50, in: context)
        try print(4, key: "SN1")
        try print(1, key: "SN2")
        XCTAssertEqual(try status("SN1")?.remaining, 96)
        XCTAssertEqual(try status("SN2")?.remaining, 49)
    }

    func testNegativeRemaining() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 2, in: context)
        try print(3)
        XCTAssertEqual(try status()?.remaining, -1)
    }

    func testLevels() {
        XCTAssertEqual(CounterLevel.of(remaining: 87, total: 120), .normal)
        XCTAssertEqual(CounterLevel.of(remaining: 30, total: 120), .low)
        XCTAssertEqual(CounterLevel.of(remaining: 31, total: 120), .normal)
        XCTAssertEqual(CounterLevel.of(remaining: 11, total: 120), .critical)
        XCTAssertEqual(CounterLevel.of(remaining: 12, total: 120), .low)
        XCTAssertEqual(CounterLevel.of(remaining: 9, total: 40), .critical)
        XCTAssertEqual(CounterLevel.of(remaining: 0, total: 120), .critical)
        XCTAssertEqual(CounterLevel.of(remaining: -3, total: 120), .critical)
    }

    func testSettingsText() {
        XCTAssertEqual(CounterText.settings(CounterStatus(remaining: 87, total: 120)), "87 / 120")
        XCTAssertEqual(CounterText.settings(CounterStatus(remaining: -3, total: 120)), "\u{2212}3 / 120")
    }

    func testPillText() {
        let cases: [(Int, String)] = [(0, "0 štítků"), (-3, "0 štítků"), (1, "1 štítek"), (2, "2 štítky"),
                                      (4, "4 štítky"), (5, "5 štítků"), (30, "30 štítků")]
        for (n, text) in cases { XCTAssertEqual(CounterText.pill(remaining: n), text) }
    }

    // MARK: CounterRecorder

    func testRecorderSkipsSimulated() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 10, in: context)
        CounterRecorder.printed(printerKey: "SN1", deviceID: "A", simulated: true, in: context)
        XCTAssertEqual(try status()?.remaining, 10)
    }

    func testRecorderSkipsMissingKey() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 10, in: context)
        CounterRecorder.printed(printerKey: nil, deviceID: "A", simulated: false, in: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RollTally>()), 0)
    }

    func testRecorderCounts() throws {
        try LabelCounter.startRoll(printerKey: "SN1", total: 10, in: context)
        CounterRecorder.printed(printerKey: "SN1", deviceID: "A", simulated: false, in: context)
        XCTAssertEqual(try status()?.remaining, 9)
    }

    func testStartRollWrapperCreatesRoll() throws {
        CounterRecorder.startRoll(printerKey: "SN1", total: 120, in: context)
        XCTAssertEqual(try status(), CounterStatus(remaining: 120, total: 120))
    }
}
