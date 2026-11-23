import XCTest
@testable import Stitky

final class LabelDocEditingTests: XCTestCase {
    let box = printableRect(spec: LabelSpec(), cal: Calibration()).insetBy(dx: 4, dy: 4)

    private func autoDoc() -> LabelDoc {
        LabelDoc(auto: true, blocks: [TextBlock(text: "Kabely", ratio: 1), TextBlock(text: "USB-C", ratio: 0.5)])
    }

    private func manualBlock(_ text: String, cap: Double, h: HAnchor = .leading, v: VAnchor = .top) -> TextBlock {
        var b = TextBlock(text: text)
        b.capMM = cap; b.h = h; b.v = v
        return b
    }

    func testFreezeKeepsRects() {
        var doc = autoDoc()
        let before = BlockLayout.compute(doc, box: box).blocks.map(\.rect)
        doc.freeze(box: box)
        XCTAssertFalse(doc.auto)
        let after = BlockLayout.compute(doc, box: box).blocks.map(\.rect)
        XCTAssertEqual(before, after)
    }

    func testStepSizeSwitchesToManualAndRounds() {
        var doc = autoDoc()
        let id = doc.blocks[0].id
        doc.stepSize(id, by: 1, box: box)
        XCTAssertFalse(doc.auto)
        XCTAssertEqual(doc.blocks[0].capMM.truncatingRemainder(dividingBy: 0.5), 0)
        for _ in 0..<40 { doc.stepSize(id, by: -1, box: box) }
        XCTAssertEqual(doc.blocks[0].capMM, 2)
        for _ in 0..<40 { doc.stepSize(id, by: 1, box: box) }
        XCTAssertEqual(doc.blocks[0].capMM, 10)
    }

    func testSetAnchorResetsOffset() {
        var doc = LabelDoc(auto: false, blocks: [manualBlock("A", cap: 4)])
        let id = doc.blocks[0].id
        doc.nudge(id, dx: 4, dy: 0, box: box)
        XCTAssertEqual(doc.blocks[0].dx, 4)
        doc.setAnchor(id, h: .trailing, v: .bottom, box: box)
        XCTAssertEqual(doc.blocks[0].dx, 0)
        XCTAssertEqual(doc.blocks[0].dy, 0)
        XCTAssertEqual(doc.blocks[0].h, .trailing)
        XCTAssertEqual(doc.blocks[0].v, .bottom)
    }

    func testSetAutoRecomputesRatio() {
        var doc = LabelDoc(auto: false, blocks: [manualBlock("A", cap: 6), manualBlock("B", cap: 3)])
        doc.setAuto(true, box: box)
        XCTAssertTrue(doc.auto)
        XCTAssertEqual(doc.blocks.map(\.ratio), [1, 0.5])
    }

    func testInsertAfterInAuto() {
        var doc = LabelDoc(auto: true, blocks: [TextBlock(text: "A", ratio: 1)])
        let i = doc.insertBlock(after: 0, box: box)
        XCTAssertEqual(i, 1)
        XCTAssertEqual(doc.blocks[1].ratio, 0.5)
    }

    func testInsertAfterInManualStacksBelow() throws {
        var doc = LabelDoc(auto: false, blocks: [manualBlock("A", cap: 5)])
        let rect = try XCTUnwrap(BlockLayout.compute(doc, box: box).blocks.first).rect
        let i = doc.insertBlock(after: 0, box: box)
        XCTAssertEqual(i, 1)
        XCTAssertEqual(doc.blocks[1].capMM, 2.5)
        XCTAssertEqual(doc.blocks[1].h, .leading)
        XCTAssertEqual(doc.blocks[1].v, .top)
        XCTAssertEqual(doc.blocks[1].dy, Int(rect.maxY - box.minY))
    }

    func testRemoveLastBlockOnlyClearsText() {
        var doc = LabelDoc(auto: true, blocks: [TextBlock(text: "A")])
        doc.removeBlock(at: 0)
        XCTAssertEqual(doc.blocks.count, 1)
        XCTAssertEqual(doc.blocks[0].text, "")
    }

    func testClearResetsToAutoEmpty() {
        var doc = LabelDoc(auto: false, blocks: [manualBlock("A", cap: 5), manualBlock("B", cap: 3)])
        doc.clear()
        XCTAssertTrue(doc.auto)
        XCTAssertEqual(doc.blocks.count, 1)
        XCTAssertTrue(doc.isEmpty)
    }

    func testApplyTypedSplitsNewlines() {
        var doc = LabelDoc(auto: true, blocks: [TextBlock(text: "")])
        let last = doc.applyTyped("A\nB\nC", at: 0, box: box)
        XCTAssertEqual(doc.blocks.map(\.text), ["A", "B", "C"])
        XCTAssertEqual(last, 2)
        XCTAssertEqual(doc.blocks.map(\.ratio), [1, 1, 1])
    }

    func testApplyTypedInManualKeepsSizeAndStacks() throws {
        var doc = LabelDoc(auto: false, blocks: [manualBlock("", cap: 4)])
        let last = doc.applyTyped("A\nB", at: 0, box: box)
        XCTAssertEqual(last, 1)
        XCTAssertEqual(doc.blocks[1].capMM, 4)
        XCTAssertEqual(doc.blocks[1].h, .leading)
        let rect = try XCTUnwrap(BlockLayout.compute(doc, box: box).blocks.first).rect
        XCTAssertEqual(doc.blocks[1].dy, Int(rect.maxY - box.minY))
    }

    func testClampedSelection() {
        var doc = LabelDoc(auto: true, blocks: (0..<3).map { TextBlock(text: "\($0)") })
        doc.removeBlock(at: 2)
        doc.removeBlock(at: 1)
        XCTAssertEqual(doc.blocks.count, 1)
        XCTAssertEqual(doc.clampedSelection(2), 0)
        XCTAssertEqual(doc.clampedSelection(-1), 0)
    }

    func testFreezeKeepsBitmapIdentical() {
        let spec = LabelSpec(), cal = Calibration()
        var doc = autoDoc()
        let before = TextRenderer.render(doc, spec: spec, cal: cal).bitmap
        doc.freeze(box: TextRenderer.box(spec: spec, cal: cal))
        XCTAssertFalse(doc.auto)
        XCTAssertEqual(TextRenderer.render(doc, spec: spec, cal: cal).bitmap, before)
    }

    func testApplyTypedNormalizesLineSeparators() {
        for sep in ["\r", "\u{2028}", "\u{2029}", "\u{0085}", "\r\n"] {
            var doc = LabelDoc(auto: true, blocks: [TextBlock(text: "")])
            doc.applyTyped("A\(sep)B", at: 0, box: box)
            XCTAssertEqual(doc.blocks.map(\.text), ["A", "B"], "separator \(sep.unicodeScalars.map { $0.value })")
        }
    }

    func testFreezeStacksEmptyBlockBelowPrevious() throws {
        var doc = LabelDoc(auto: true, blocks: [TextBlock(text: "Kabely", ratio: 1), TextBlock(text: "", ratio: 0.5)])
        let first = try XCTUnwrap(BlockLayout.compute(doc, box: box).blocks.first).rect
        doc.freeze(box: box)
        XCTAssertEqual(doc.blocks[1].v, .top)
        XCTAssertEqual(doc.blocks[1].h, doc.blocks[0].h)
        XCTAssertEqual(doc.blocks[1].dx, doc.blocks[0].dx)
        XCTAssertEqual(doc.blocks[1].dy, Int(first.maxY - box.minY))
    }

    func testFreezeLeadingEmptyBlockStaysAtTop() {
        var doc = LabelDoc(auto: true, blocks: [TextBlock(text: "", ratio: 1), TextBlock(text: "Kabely", ratio: 1)])
        doc.freeze(box: box)
        XCTAssertEqual(doc.blocks[0].v, .top)
        XCTAssertEqual(doc.blocks[0].dy, 0)
    }
}
