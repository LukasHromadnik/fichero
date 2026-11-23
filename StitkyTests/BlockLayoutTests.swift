import XCTest
@testable import Stitky

final class BlockLayoutTests: XCTestCase {
    let box = printableRect(spec: LabelSpec(), cal: Calibration()).insetBy(dx: 4, dy: 4)

    private func doc(_ items: [(String, Double)]) -> LabelDoc {
        LabelDoc(auto: true, blocks: items.map { TextBlock(text: $0.0, ratio: $0.1) })
    }

    private func manual(_ text: String, cap: Double = 3, h: HAnchor, v: VAnchor, dx: Int = 0, dy: Int = 0) -> LabelDoc {
        var b = TextBlock(text: text)
        b.capMM = cap; b.h = h; b.v = v; b.dx = dx; b.dy = dy
        return LabelDoc(auto: false, blocks: [b])
    }

    func testAutoSingleBlockFillsBox() throws {
        let r = BlockLayout.compute(.fromLegacy("KABELY"), box: box)
        XCTAssertTrue(r.fits)
        let p = try XCTUnwrap(r.blocks.first)
        XCTAssertTrue(box.contains(p.rect), "\(p.rect)")
        XCTAssertGreaterThan(p.capMM, 4)
    }

    func testAutoKeepsRatio() {
        let r = BlockLayout.compute(doc([("Kabely", 1), ("USB-C", 0.5)]), box: box)
        XCTAssertTrue(r.fits)
        XCTAssertEqual(r.blocks[1].capMM, r.blocks[0].capMM / 2, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(r.blocks[1].rect.minY, r.blocks[0].rect.maxY)
    }

    func testAutoBelowMinimumDoesNotFit() {
        let r = BlockLayout.compute(doc([("Marmeláda", 1), ("2026-11", 0.25)]), box: box)
        XCTAssertFalse(r.fits)
        XCTAssertEqual(r.blocks.map(\.capMM).min()!, 2, accuracy: 0.01)
    }

    func testAutoLongWordTerminates() {
        let r = BlockLayout.compute(.fromLegacy(String(repeating: "W", count: 80)), box: box)
        XCTAssertFalse(r.fits)
    }

    func testManualAnchors() {
        let tl = BlockLayout.compute(manual("A", h: .leading, v: .top), box: box).blocks[0].rect
        XCTAssertEqual(tl.origin.x, box.origin.x, accuracy: 1)
        XCTAssertEqual(tl.origin.y, box.origin.y, accuracy: 1)
        let br = BlockLayout.compute(manual("A", h: .trailing, v: .bottom), box: box).blocks[0].rect
        XCTAssertEqual(br.maxX, box.maxX, accuracy: 1)
        XCTAssertEqual(br.maxY, box.maxY, accuracy: 1)
    }

    func testManualOffsetAndOverflow() {
        let r = BlockLayout.compute(manual("A", h: .leading, v: .top, dx: 4), box: box)
        XCTAssertEqual(r.blocks[0].rect.minX, box.minX + 4, accuracy: 0.01)
        XCTAssertTrue(r.fits)
        XCTAssertFalse(BlockLayout.compute(manual("A", h: .leading, v: .top, dy: -8), box: box).fits)
    }

    func testEmptyBlocksIgnored() {
        let r = BlockLayout.compute(doc([("A", 1), ("  ", 1)]), box: box)
        XCTAssertEqual(r.blocks.count, 1)
    }

    func testAutoIgnoresSurroundingWhitespace() {
        let plain = BlockLayout.compute(doc([("A", 1)]), box: box).blocks[0]
        let padded = BlockLayout.compute(doc([(" A ", 1)]), box: box).blocks[0]
        XCTAssertEqual(padded.rect, plain.rect)
        XCTAssertEqual(padded.text, "A")
    }

    func testManualTrailingIgnoresSurroundingWhitespace() {
        let plain = BlockLayout.compute(manual("A", h: .trailing, v: .top), box: box).blocks[0]
        let padded = BlockLayout.compute(manual("A ", h: .trailing, v: .top), box: box).blocks[0]
        XCTAssertEqual(padded.rect, plain.rect)
        XCTAssertEqual(padded.text, "A")
    }

    func testRendererIgnoresSurroundingWhitespace() {
        let spec = LabelSpec(), cal = Calibration()
        let plain = TextRenderer.render(manual("A", h: .trailing, v: .top), spec: spec, cal: cal).bitmap
        let padded = TextRenderer.render(manual("A ", h: .trailing, v: .top), spec: spec, cal: cal).bitmap
        XCTAssertEqual(padded, plain)
    }
}
