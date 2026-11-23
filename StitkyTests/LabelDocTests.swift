import XCTest
@testable import Stitky

final class LabelDocTests: XCTestCase {
    private func manualDoc() -> LabelDoc {
        var a = TextBlock(text: "Kabely", ratio: 1)
        a.capMM = 5; a.h = .leading; a.v = .top; a.dx = 4; a.dy = -8
        var b = TextBlock(text: "USB-C", ratio: 1)
        b.capMM = 3; b.h = .trailing; b.v = .bottom; b.dx = -4; b.dy = 12
        return LabelDoc(auto: false, blocks: [a, b])
    }

    func testFromLegacySplitsLines() {
        let doc = LabelDoc.fromLegacy(" Kabely\n\nUSB-C \n")
        XCTAssertEqual(doc.blocks.map(\.text), ["Kabely", "USB-C"])
        XCTAssertTrue(doc.blocks.allSatisfy { $0.ratio == 1 })
        XCTAssertTrue(doc.auto)
    }

    func testFromLegacyEmpty() {
        let doc = LabelDoc.fromLegacy("  \n")
        XCTAssertEqual(doc.blocks.count, 1)
        XCTAssertTrue(doc.isEmpty)
    }

    func testRestoreFallsBackOnGarbage() {
        XCTAssertEqual(LabelDoc.restore(json: "{nonsense", legacyText: "A\nB").joinedText, "A\nB")
        XCTAssertTrue(LabelDoc.restore(json: "", legacyText: "").isEmpty)
    }

    func testJsonRoundTrip() {
        let doc = manualDoc()
        XCTAssertEqual(LabelDoc.restore(json: doc.json, legacyText: ""), doc)
    }

    func testHistoryLayoutLegacyEquivalentIsEmptyString() {
        XCTAssertEqual(LabelDoc.fromLegacy("A\nB").historyLayout, "")
    }

    func testHistoryLayoutEqualRatiosIsEmptyString() {
        let d = LabelDoc(auto: true, blocks: [TextBlock(text: "A", ratio: 0.5), TextBlock(text: "B", ratio: 0.5)])
        XCTAssertEqual(d.historyLayout, "")
    }

    func testHistoryLayoutNormalizesRatios() {
        let a = LabelDoc(auto: true, blocks: [TextBlock(text: "A", ratio: 1), TextBlock(text: "B", ratio: 0.4999999999)])
        let b = LabelDoc(auto: true, blocks: [TextBlock(text: "A", ratio: 1), TextBlock(text: "B", ratio: 0.5)])
        let c = LabelDoc(auto: true, blocks: [TextBlock(text: "A", ratio: 2), TextBlock(text: "B", ratio: 1)])
        XCTAssertEqual(a.historyLayout, b.historyLayout)
        XCTAssertEqual(c.historyLayout, b.historyLayout)
        XCTAssertNotEqual(b.historyLayout, "")
    }

    func testHistoryLayoutIgnoresIdsAndUnusedValues() {
        var a = LabelDoc(auto: true, blocks: [TextBlock(text: "A", ratio: 1), TextBlock(text: "B", ratio: 0.5)])
        var b = LabelDoc(auto: true, blocks: [TextBlock(text: "A", ratio: 1), TextBlock(text: "B", ratio: 0.5)])
        b.blocks[0].capMM = 7
        b.blocks[1].capMM = 9
        a.blocks[0].id = UUID()
        XCTAssertNotEqual(a.blocks[0].id, b.blocks[0].id)
        XCTAssertEqual(a.historyLayout, b.historyLayout)
        XCTAssertNotEqual(a.historyLayout, "")
    }

    func testFromHistoryRoundTrip() {
        let d = manualDoc()
        let r = LabelDoc.fromHistory(text: d.joinedText, layout: d.historyLayout)
        XCTAssertEqual(r.auto, d.auto)
        XCTAssertEqual(r.blocks.map(\.text), d.blocks.map(\.text))
        XCTAssertEqual(r.blocks.map(\.capMM), d.blocks.map(\.capMM))
        XCTAssertEqual(r.blocks.map(\.h), d.blocks.map(\.h))
        XCTAssertEqual(r.blocks.map(\.v), d.blocks.map(\.v))
        XCTAssertEqual(r.blocks.map(\.dx), d.blocks.map(\.dx))
        XCTAssertEqual(r.blocks.map(\.dy), d.blocks.map(\.dy))
        XCTAssertEqual(LabelDoc.fromHistory(text: "A\nB", layout: "{bad").blocks.count, 2)
    }
}
