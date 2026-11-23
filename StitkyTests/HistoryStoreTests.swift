import SwiftData
import XCTest
@testable import Stitky

@MainActor
final class HistoryStoreTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    private let t1 = Date(timeIntervalSince1970: 1_000)
    private let t2 = Date(timeIntervalSince1970: 2_000)
    private let t3 = Date(timeIntervalSince1970: 3_000)

    override func setUp() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: HistoryLabel.self, configurations: config)
    }

    private func fetchAll() throws -> [HistoryLabel] {
        try context.fetch(FetchDescriptor<HistoryLabel>(sortBy: [SortDescriptor(\.lastPrinted, order: .reverse)]))
    }

    func testRecordInsertsNewLabel() throws {
        try HistoryStore.record(text: "Koření", lengthMM: 30, at: t1, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].text, "Koření")
        XCTAssertEqual(all[0].lengthMM, 30)
        XCTAssertEqual(all[0].lastPrinted, t1)
    }

    func testRecordSameTextMovesToTop() throws {
        try HistoryStore.record(text: "A", lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(text: "B", lengthMM: 30, at: t2, in: context)
        try HistoryStore.record(text: "A", lengthMM: 30, at: t3, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.map(\.text), ["A", "B"])
        XCTAssertEqual(all[0].lastPrinted, t3)
    }

    func testRecordNormalizesWhitespace() throws {
        try HistoryStore.record(text: "Koření\n", lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(text: "  Koření", lengthMM: 30, at: t2, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].text, "Koření")
    }

    func testRecordKeepsInnerNewlines() throws {
        try HistoryStore.record(text: "Kabely\nUSB-C", lengthMM: 30, at: t1, in: context)
        XCTAssertEqual(try fetchAll().map(\.text), ["Kabely\nUSB-C"])
    }

    func testDifferentLengthIsSeparate() throws {
        try HistoryStore.record(text: "A", lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(text: "A", lengthMM: 40, at: t2, in: context)
        XCTAssertEqual(try fetchAll().count, 2)
    }

    func testRecordIgnoresBlank() throws {
        try HistoryStore.record(text: " \n ", lengthMM: 30, at: t1, in: context)
        XCTAssertEqual(try fetchAll().count, 0)
    }

    func testRecordMergesExistingDuplicates() throws {
        context.insert(HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t1))
        context.insert(HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t2))
        try context.save()
        try HistoryStore.record(text: "A", lengthMM: 30, at: t3, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].lastPrinted, t3)
    }

    func testDeleteOne() throws {
        try HistoryStore.record(text: "A", lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(text: "B", lengthMM: 30, at: t2, in: context)
        try HistoryStore.delete(try fetchAll()[0], in: context)
        XCTAssertEqual(try fetchAll().map(\.text), ["A"])
    }

    func testDeleteRemovesHiddenDuplicates() throws {
        context.insert(HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t1))
        context.insert(HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t2))
        context.insert(HistoryLabel(text: "A", lengthMM: 40, lastPrinted: t3))
        try context.save()
        let shown = try XCTUnwrap(HistoryStore.forDisplay(try fetchAll()).first { $0.lengthMM == 30 })
        try HistoryStore.delete(shown, in: context)
        let left = try fetchAll()
        XCTAssertEqual(left.count, 1)
        XCTAssertEqual(left[0].lengthMM, 40)
    }

    func testDeleteAll() throws {
        for (i, t) in ["A", "B", "C"].enumerated() {
            try HistoryStore.record(text: t, lengthMM: 30, at: Date(timeIntervalSince1970: Double(i)), in: context)
        }
        try HistoryStore.deleteAll(in: context)
        XCTAssertEqual(try fetchAll().count, 0)
    }

    func testForDisplayDedupes() {
        let a3 = HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t3)
        let b2 = HistoryLabel(text: "B", lengthMM: 30, lastPrinted: t2)
        let a1 = HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t1)
        let shown = HistoryStore.forDisplay([a3, b2, a1])
        XCTAssertEqual(shown.map(\.text), ["A", "B"])
        XCTAssertTrue(shown[0] === a3)
    }
}
