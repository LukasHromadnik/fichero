import XCTest
@testable import Stitky

final class EditorTextTests: XCTestCase {
    private func auto(_ ratios: [Double]) -> LabelDoc {
        LabelDoc(auto: true, blocks: ratios.enumerated().map { TextBlock(text: "T\($0.offset)", ratio: $0.element) })
    }

    func testOverflowAutoMixedRatiosSuggestsEnlarging() {
        XCTAssertEqual(EditorText.overflow(auto([1, 0.25])),
                       "Nevejde se – nejmenší text by měl pod 2 mm. Zvětši ho tlačítkem + (přepne na ruční úpravu).")
    }

    func testOverflowAutoEqualRatiosSuggestsShortening() {
        XCTAssertEqual(EditorText.overflow(auto([1])), "Text se nevejde – zkrať ho nebo rozděl na řádky")
        XCTAssertEqual(EditorText.overflow(auto([0.5, 0.5])), "Text se nevejde – zkrať ho nebo rozděl na řádky")
    }

    func testOverflowAutoIgnoresEmptyBlocks() {
        var d = auto([1, 0.5])
        d.blocks[1].text = " "
        XCTAssertEqual(EditorText.overflow(d), "Text se nevejde – zkrať ho nebo rozděl na řádky")
    }

    func testOverflowManual() {
        var d = auto([1, 0.5])
        d.auto = false
        XCTAssertEqual(EditorText.overflow(d), "Text přesahuje štítek – zmenši ho nebo posuň")
    }

    func testKeyboardNote() {
        XCTAssertEqual(EditorText.keyboardOpen, "Při psaní je ovládání schované – ukáže se po Hotovo")
    }
}
