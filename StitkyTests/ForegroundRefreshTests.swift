import SwiftUI
import XCTest
@testable import Stitky

final class ForegroundRefreshTests: XCTestCase {
    func testRefreshOnlyAfterBackground() {
        var f = ForegroundRefresh()
        XCTAssertFalse(f.shouldRefresh(on: .active), "first activation (launch) does not refresh")
        XCTAssertFalse(f.shouldRefresh(on: .inactive))
        XCTAssertFalse(f.shouldRefresh(on: .active), "Control Center: inactive → active")
        XCTAssertFalse(f.shouldRefresh(on: .inactive))
        XCTAssertFalse(f.shouldRefresh(on: .background))
        XCTAssertFalse(f.shouldRefresh(on: .inactive))
        XCTAssertTrue(f.shouldRefresh(on: .active), "background → inactive → active")
        XCTAssertFalse(f.shouldRefresh(on: .inactive))
        XCTAssertFalse(f.shouldRefresh(on: .active), "flag resets after one refresh")
    }
}
