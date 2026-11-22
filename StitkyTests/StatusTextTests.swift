import XCTest
@testable import Stitky

final class StatusTextTests: XCTestCase {
    func testBatteryText() {
        XCTAssertEqual(StatusText.battery(percent: 100, charging: false).text, "100 %")
        XCTAssertFalse(StatusText.battery(percent: 100, charging: false).isLow)
        XCTAssertEqual(StatusText.battery(percent: 12, charging: false).text, "12 % – nabij")
        XCTAssertTrue(StatusText.battery(percent: 12, charging: false).isLow)
        XCTAssertTrue(StatusText.battery(percent: 15, charging: false).isLow)
        XCTAssertFalse(StatusText.battery(percent: 16, charging: false).isLow)
        XCTAssertEqual(StatusText.battery(percent: 12, charging: true).text, "nabíjí se")
        XCTAssertFalse(StatusText.battery(percent: 12, charging: true).isLow)
    }

    func testErrorHints() {
        XCTAssertEqual(StatusText.hint(for: "Otevřené víko"), "zavři ho a zkus to znovu.")
        XCTAssertEqual(StatusText.hint(for: "Došel papír"), "vlož novou roli štítků.")
        XCTAssertEqual(StatusText.hint(for: "Tiskárna se přehřála"), "chvíli počkej.")
        XCTAssertEqual(StatusText.hint(for: PrintError.disconnected.message), "připojuji znovu…")
        XCTAssertEqual(StatusText.hint(for: PrintError.timeout.message), "zkus to znovu.")
        XCTAssertEqual(StatusText.hint(for: PrintError.rejected.message), "vypni a zapni ji.")
        XCTAssertNil(StatusText.hint(for: "něco jiného"))
    }

    func testDisplayName() {
        XCTAssertEqual(StatusText.displayName("FICHERO_5836_BLE"), "FICHERO_5836")
        XCTAssertEqual(StatusText.displayName("D11s_1234"), "D11s_1234")
    }
}
