import XCTest
@testable import Stitky

final class PhysicalScaleTests: XCTestCase {
    func testIPhone15ProPointsPerMM() {
        XCTAssertEqual(PhysicalScale.pointsPerMM(model: "iPhone16,1", screenScale: 3), 460 / 3 / 25.4, accuracy: 0.0001)
    }

    func testUnknownModelFallsBackTo460ppi() {
        XCTAssertEqual(PhysicalScale.pointsPerMM(model: "iPhone99,9", screenScale: 3),
                       PhysicalScale.pointsPerMM(model: "iPhone16,1", screenScale: 3), accuracy: 0.0001)
    }

    func testKnownDifferentDensity() {
        // iPhone 12 mini: 476 ppi @3x
        XCTAssertEqual(PhysicalScale.pointsPerMM(model: "iPhone13,1", screenScale: 3), 476 / 3 / 25.4, accuracy: 0.0001)
    }

    func testLabelSizeOnIPhone15Pro() {
        let ppm = PhysicalScale.pointsPerMM(model: "iPhone16,1", screenScale: 3)
        XCTAssertEqual(30 * ppm, 181.1, accuracy: 0.1)
        XCTAssertEqual(14 * ppm, 84.5, accuracy: 0.1)
    }
}
