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
        try HistoryStore.record(.fromLegacy("Koření"), lengthMM: 30, at: t1, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].text, "Koření")
        XCTAssertEqual(all[0].lengthMM, 30)
        XCTAssertEqual(all[0].lastPrinted, t1)
    }

    func testRecordSameTextMovesToTop() throws {
        try HistoryStore.record(.fromLegacy("A"), lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(.fromLegacy("B"), lengthMM: 30, at: t2, in: context)
        try HistoryStore.record(.fromLegacy("A"), lengthMM: 30, at: t3, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.map(\.text), ["A", "B"])
        XCTAssertEqual(all[0].lastPrinted, t3)
    }

    func testRecordNormalizesWhitespace() throws {
        try HistoryStore.record(.fromLegacy("Koření\n"), lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(.fromLegacy("  Koření"), lengthMM: 30, at: t2, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].text, "Koření")
    }

    func testRecordKeepsInnerNewlines() throws {
        try HistoryStore.record(.fromLegacy("Kabely\nUSB-C"), lengthMM: 30, at: t1, in: context)
        XCTAssertEqual(try fetchAll().map(\.text), ["Kabely\nUSB-C"])
    }

    func testDifferentLengthIsSeparate() throws {
        try HistoryStore.record(.fromLegacy("A"), lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(.fromLegacy("A"), lengthMM: 40, at: t2, in: context)
        XCTAssertEqual(try fetchAll().count, 2)
    }

    func testRecordIgnoresBlank() throws {
        try HistoryStore.record(.fromLegacy(" \n "), lengthMM: 30, at: t1, in: context)
        XCTAssertEqual(try fetchAll().count, 0)
    }

    func testRecordMergesExistingDuplicates() throws {
        context.insert(HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t1))
        context.insert(HistoryLabel(text: "A", lengthMM: 30, lastPrinted: t2))
        try context.save()
        try HistoryStore.record(.fromLegacy("A"), lengthMM: 30, at: t3, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].lastPrinted, t3)
    }

    func testSameTextDifferentLayoutAreTwoEntries() throws {
        var other = LabelDoc.fromLegacy("A\nB")
        other.blocks[1].ratio = 0.5
        other.blocks[0].ratio = 1
        try HistoryStore.record(.fromLegacy("A\nB"), lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(other, lengthMM: 30, at: t2, in: context)
        XCTAssertEqual(try fetchAll().count, 2)
    }

    func testLegacyRecordMatchesUnchangedReprint() throws {
        context.insert(HistoryLabel(text: "A\nB", layout: "", lengthMM: 30, lastPrinted: t1))
        try context.save()
        try HistoryStore.record(.fromLegacy("A\nB"), lengthMM: 30, at: t2, in: context)
        let all = try fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].lastPrinted, t2)
    }

    func testRecordedDocRestores() throws {
        var doc = LabelDoc(auto: false, blocks: [TextBlock(text: "Ahoj"), TextBlock(text: "Svět")])
        doc.blocks[0].capMM = 6
        doc.blocks[0].h = .leading
        doc.blocks[0].v = .top
        doc.blocks[0].dx = 8
        doc.blocks[1].capMM = 3
        doc.blocks[1].h = .trailing
        doc.blocks[1].v = .bottom
        doc.blocks[1].dy = -4
        try HistoryStore.record(doc, lengthMM: 30, at: t1, in: context)
        let restored = try fetchAll()[0].doc
        XCTAssertEqual(restored.auto, false)
        XCTAssertEqual(restored.blocks.map(\.text), ["Ahoj", "Svět"])
        XCTAssertEqual(restored.blocks.map(\.capMM), [6, 3])
        XCTAssertEqual(restored.blocks.map(\.h), [.leading, .trailing])
        XCTAssertEqual(restored.blocks.map(\.v), [.top, .bottom])
        XCTAssertEqual(restored.blocks.map(\.dx), [8, 0])
        XCTAssertEqual(restored.blocks.map(\.dy), [0, -4])
    }

    func testDeleteOne() throws {
        try HistoryStore.record(.fromLegacy("A"), lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(.fromLegacy("B"), lengthMM: 30, at: t2, in: context)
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
            try HistoryStore.record(.fromLegacy(t), lengthMM: 30, at: Date(timeIntervalSince1970: Double(i)), in: context)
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

    func testForDisplayKeepsSameTextWithDifferentLayouts() throws {
        var halved = LabelDoc.fromLegacy("A\nB")
        halved.blocks[1].ratio = 0.5
        try HistoryStore.record(.fromLegacy("A\nB"), lengthMM: 30, at: t1, in: context)
        try HistoryStore.record(halved, lengthMM: 30, at: t2, in: context)
        let shown = HistoryStore.forDisplay(try fetchAll())
        XCTAssertEqual(shown.count, 2)
        try HistoryStore.delete(shown[0], in: context)
        let left = try fetchAll()
        XCTAssertEqual(left.count, 1)
        XCTAssertEqual(left[0].layout, "")
        XCTAssertEqual(left[0].lastPrinted, t1)
    }
}
