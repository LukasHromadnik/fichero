import XCTest
@testable import Stitky

final class PrinterKeyTests: XCTestCase {
    func testSerialWins() {
        XCTAssertEqual(PrinterKey.resolve(serial: "D263W172621686", name: "FICHERO_5836_BLE"), "D263W172621686")
    }
    func testBlankSerialFallsBackToName() {
        XCTAssertEqual(PrinterKey.resolve(serial: "  ", name: "FICHERO_5836_BLE"), "FICHERO_5836_BLE")
    }
    func testNilWhenNothing() {
        XCTAssertNil(PrinterKey.resolve(serial: nil, name: nil))
        XCTAssertNil(PrinterKey.resolve(serial: nil, name: ""))
    }
}
