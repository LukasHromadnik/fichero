import SwiftData
import XCTest
@testable import Stitky

@MainActor
final class QueueStoreTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    private let t1 = Date(timeIntervalSince1970: 1_000)
    private let t2 = Date(timeIntervalSince1970: 2_000)

    override func setUp() async throws {
        container = try ModelContainer(for: QueuedLabel.self, HistoryLabel.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private func add(_ text: String, at date: Date) throws {
        try QueueStore.add(.fromLegacy(text), lengthMM: 30, at: date, in: context)
    }

    private func texts() throws -> [String] { try QueueStore.all(in: context).map(\.text) }
    private func history() throws -> [HistoryLabel] { try context.fetch(FetchDescriptor<HistoryLabel>()) }

    // 1.2, 4.1
    func testAddKeepsOrderAndLayout() throws {
        try add("B", at: t2)
        var block = TextBlock(text: "A")
        block.capMM = 5
        block.h = .leading
        try QueueStore.add(LabelDoc(auto: false, blocks: [block]), lengthMM: 40, at: t1, in: context)
        let all = try QueueStore.all(in: context)
        XCTAssertEqual(all.map(\.text), ["A", "B"])
        XCTAssertEqual(all[0].lengthMM, 40)
        XCTAssertFalse(all[0].doc.auto)
        XCTAssertEqual(all[0].doc.blocks[0].capMM, 5)
        XCTAssertEqual(all[0].doc.blocks[0].h, .leading)
    }

    // 1.4
    func testIdenticalLabelsAreKept() throws {
        try add("A", at: t1)
        try add("A", at: t2)
        XCTAssertEqual(try texts(), ["A", "A"])
    }

    // 1.5
    func testEmptyIsNotAdded() throws {
        try QueueStore.add(.empty(), lengthMM: 30, in: context)
        XCTAssertEqual(try texts(), [])
    }

    // 4.1
    func testSameTimeHasStableOrder() {
        let a = QueuedLabel(text: "A", layout: "", lengthMM: 30, createdAt: t1)
        let b = QueuedLabel(text: "B", layout: "", lengthMM: 30, createdAt: t1)
        XCTAssertEqual(QueueStore.sorted([a, b]).map(\.id), QueueStore.sorted([b, a]).map(\.id))
    }

    // 2.4
    func testDeleteRemovesOnlyThatOne() throws {
        try add("A", at: t1)
        try add("A", at: t2)
        let first = try XCTUnwrap(QueueStore.all(in: context).first)
        try QueueStore.delete(first.id, in: context)
        XCTAssertEqual(try QueueStore.all(in: context).map(\.createdAt), [t2])
        XCTAssertEqual(try history().count, 0)
    }

    // 2.5
    func testDeleteAll() throws {
        try add("A", at: t1)
        try add("B", at: t2)
        try QueueStore.deleteAll(in: context)
        XCTAssertEqual(try texts(), [])
    }

    // 3.2
    func testConfirmMovesOneToHistory() throws {
        try add("A", at: t1)
        try add("A", at: t2)
        let first = try XCTUnwrap(QueueStore.all(in: context).first)
        let printed = Date(timeIntervalSince1970: 3_000)
        try QueueStore.confirm(id: first.id, doc: first.doc, lengthMM: first.lengthMM, at: printed, in: context)
        XCTAssertEqual(try QueueStore.all(in: context).map(\.createdAt), [t2])
        XCTAssertEqual(try history().map(\.text), ["A"])
        XCTAssertEqual(try history().map(\.lastPrinted), [printed])
    }

    // 2.8
    func testSurvivesReopen() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        func open() throws -> ModelContainer {
            try ModelContainer(for: QueuedLabel.self, HistoryLabel.self,
                               configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
        }
        do {
            let first = try open()
            try QueueStore.add(.fromLegacy("A"), lengthMM: 30, at: t1, in: first.mainContext)
        }
        let second = try open()
        XCTAssertEqual(try QueueStore.all(in: second.mainContext).map(\.text), ["A"])
    }
}
