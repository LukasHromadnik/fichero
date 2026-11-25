import XCTest
@testable import Stitky

final class RollInputTests: XCTestCase {
    func testSanitize() {
        XCTAssertEqual(RollInput.sanitize("12a3"), "123")
        XCTAssertEqual(RollInput.sanitize("12345"), "1234")
        XCTAssertEqual(RollInput.sanitize(" 9 "), "9")
        XCTAssertEqual(RollInput.sanitize("\u{2212}5"), "5")
        XCTAssertEqual(RollInput.sanitize("1\u{FE0F}\u{20E3}2"), "2")
    }

    func testValue() {
        XCTAssertNil(RollInput.value(""))
        XCTAssertNil(RollInput.value("0"))
        XCTAssertEqual(RollInput.value("0120"), 120)
        XCTAssertEqual(RollInput.value("9999"), 9999)
        XCTAssertNil(RollInput.value("abc"))
    }
}
