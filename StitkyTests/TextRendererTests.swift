import XCTest
@testable import Stitky

final class TextRendererTests: XCTestCase {
    let spec = LabelSpec(), cal = Calibration()

    func testEmptyAndWhitespace() {
        XCTAssertFalse(TextRenderer.render("", spec: spec, cal: cal).canPrint)
        XCTAssertTrue(TextRenderer.render("  \n \n", spec: spec, cal: cal).isEmpty)
        XCTAssertNil(TextRenderer.render("  \n \n", spec: spec, cal: cal).preview.inkBounds)
    }

    func testShortWordFitsInsidePrintableArea() throws {
        let r = TextRenderer.render("KABELY", spec: spec, cal: cal)
        XCTAssertTrue(r.canPrint)
        let ink = try XCTUnwrap(r.preview.inkBounds)
        XCTAssertTrue(printableRect(spec: spec, cal: cal).insetBy(dx: 4, dy: 4).contains(ink), "\(ink)")
        XCTAssertGreaterThan(ink.height, 40)
    }

    func testDiacriticsNotClipped() throws {
        let r = TextRenderer.render("ŠŘŮČ", spec: spec, cal: cal)
        let ink = try XCTUnwrap(r.preview.inkBounds)
        XCTAssertGreaterThanOrEqual(ink.minY, 4)
        XCTAssertTrue(printableRect(spec: spec, cal: cal).contains(ink), "\(ink)")
    }

    func testTwoLinesSmallerThanOne() throws {
        let one = try XCTUnwrap(TextRenderer.render("KABELY", spec: spec, cal: cal).preview.inkBounds)
        let r2 = TextRenderer.render("KABELY\nUSB-C", spec: spec, cal: cal)
        let two = try XCTUnwrap(r2.preview.inkBounds)
        XCTAssertTrue(r2.fits)
        XCTAssertLessThanOrEqual(two.height, 91)
        XCTAssertLessThan(two.width, one.width)
    }

    func testTrailingBlankLinesIgnored() {
        XCTAssertEqual(TextRenderer.render("KABELY\n\n", spec: spec, cal: cal).bitmap,
                       TextRenderer.render("KABELY", spec: spec, cal: cal).bitmap)
        XCTAssertEqual(TextRenderer.render("\n KABELY ", spec: spec, cal: cal).bitmap,
                       TextRenderer.render("KABELY", spec: spec, cal: cal).bitmap)
    }

    func testTooLongDoesNotFit() {
        XCTAssertFalse(TextRenderer.render(String(repeating: "W", count: 60), spec: spec, cal: cal).canPrint)
        XCTAssertFalse(TextRenderer.render((1...8).map { "Řádek \($0)" }.joined(separator: "\n"), spec: spec, cal: cal).fits)
    }

    func testPreviewIsDerivedFromBitmap() {
        let r = TextRenderer.render("KABELY", spec: spec, cal: cal)
        XCTAssertEqual(r.preview, r.bitmap.toCanvas(cal: cal))
    }

    func testTestPatternHasInk() {
        XCTAssertTrue(TestPattern.render(spec: spec, cal: cal).bits.contains(true))
    }

    private func manual(_ text: String, cap: Double, dy: Int = 0) -> TextBlock {
        var b = TextBlock(text: text)
        b.capMM = cap; b.h = .leading; b.v = .top; b.dy = dy
        return b
    }

    func testDocTopAnchoredDiacriticsNotClipped() throws {
        let doc = LabelDoc(auto: false, blocks: [manual("ŠŮ", cap: 4)])
        let box = TextRenderer.box(spec: spec, cal: cal)
        let r = TextRenderer.render(doc, spec: spec, cal: cal)
        let ink = try XCTUnwrap(r.preview.inkBounds)
        XCTAssertGreaterThanOrEqual(ink.minY, box.minY)
        XCTAssertTrue(printableRect(spec: spec, cal: cal).contains(ink), "\(ink)")
    }

    func testDocSmallSecondLine() {
        let doc = LabelDoc(auto: true, blocks: [TextBlock(text: "KABELY", ratio: 1), TextBlock(text: "USB-C", ratio: 0.5)])
        let r = TextRenderer.render(doc, spec: spec, cal: cal)
        XCTAssertTrue(r.canPrint)
        let rects = doc.blocks.compactMap { r.blockRects[$0.id] }
        XCTAssertEqual(rects.count, 2)
        XCTAssertLessThan(rects[1].height, rects[0].height)
    }

    func testDocOverflowCannotPrint() {
        let doc = LabelDoc(auto: false, blocks: [manual("ABC", cap: 4, dy: -40)])
        XCTAssertFalse(TextRenderer.render(doc, spec: spec, cal: cal).canPrint)
    }

    func testEmptyDocHasNoBlockRects() {
        XCTAssertTrue(TextRenderer.render(LabelDoc.empty(), spec: spec, cal: cal).blockRects.isEmpty)
    }
}
