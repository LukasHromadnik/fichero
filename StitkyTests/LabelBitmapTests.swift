import XCTest
@testable import Stitky

final class LabelBitmapTests: XCTestCase {
    func testPrintableRectDefaults() {
        XCTAssertEqual(printableRect(spec: LabelSpec(), cal: Calibration()), CGRect(x: 0, y: 0, width: 224, height: 91))
    }

    func testPrintableRectNegativeAcrossAndPositiveFeed() {
        XCTAssertEqual(printableRect(spec: LabelSpec(), cal: Calibration(feedShift: 8, acrossShift: -3)),
                       CGRect(x: 8, y: 3, width: 232, height: 93))
    }

    func testRotationNoCalibration() {
        var c = Canvas(rows: 240)
        c[239, 0] = true
        let b = LabelBitmap.fromCanvas(c, cal: Calibration(feedShift: 0, acrossShift: 0))
        XCTAssertTrue(b.bits[0])
        XCTAssertEqual(b.bits.filter { $0 }.count, 1)
    }

    func testPackMSBFirst() {
        var b = LabelBitmap(rows: 1, bits: .init(repeating: false, count: 96))
        b.bits[0] = true
        b.bits[9] = true
        XCTAssertEqual(b.packed(), Data([0x80, 0x40] + [UInt8](repeating: 0, count: 10)))
    }

    func testRoundTripInsidePrintableAreaIsLossless() {
        var c = Canvas(rows: 240)
        for x in 0..<224 { for y in 0..<91 where (x + y) % 3 == 0 { c[x, y] = true } }
        XCTAssertEqual(LabelBitmap.fromCanvas(c, cal: Calibration()).toCanvas(cal: Calibration()), c)
    }

    func testRoundTripClipsOutsidePrintableArea() {
        var c = Canvas(rows: 240)
        c[230, 10] = true
        c[10, 94] = true
        let back = LabelBitmap.fromCanvas(c, cal: Calibration()).toCanvas(cal: Calibration())
        XCTAssertFalse(back[230, 10])
        XCTAssertFalse(back[10, 94])
    }

    func testPackedLength() {
        XCTAssertEqual(LabelBitmap.fromCanvas(Canvas(rows: 240), cal: Calibration()).packed().count, 2880)
    }
}
