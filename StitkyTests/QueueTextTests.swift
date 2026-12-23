import XCTest
@testable import Stitky

final class QueueTextTests: XCTestCase {
    func testPrintAll() {
        XCTAssertEqual(QueueText.printAll(count: 5), "Vytisknout vše (5)")
        XCTAssertEqual(QueueText.printAll(count: 0), "Vytisknout vše")
    }

    func testProgress() {
        XCTAssertEqual(QueueText.progress(n: 2, total: 6), "Tisknu 2 z 6…")
    }
}
