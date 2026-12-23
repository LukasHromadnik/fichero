import XCTest
@testable import Stitky

final class StatusTextTests: XCTestCase {
    func testBatteryBadge() {
        XCTAssertNil(BatteryBadge.of(percent: 80, charging: false))
        XCTAssertNil(BatteryBadge.of(percent: 21, charging: false))
        XCTAssertEqual(BatteryBadge.of(percent: 20, charging: false), .low)
        XCTAssertEqual(BatteryBadge.of(percent: 11, charging: false), .low)
        XCTAssertEqual(BatteryBadge.of(percent: 10, charging: false), .critical)
        XCTAssertEqual(BatteryBadge.of(percent: 0, charging: false), .critical)
        XCTAssertNil(BatteryBadge.of(percent: nil, charging: false))
        XCTAssertEqual(BatteryBadge.of(percent: 5, charging: true), .charging)
        XCTAssertEqual(BatteryBadge.of(percent: 80, charging: true), .charging)
        XCTAssertEqual(BatteryBadge.of(percent: nil, charging: true), .charging)
    }

    func testSettingsBattery() {
        func check(_ p: Int?, _ c: Bool, _ text: String, _ badge: BatteryBadge?, line: UInt = #line) {
            let v = StatusText.settingsBattery(percent: p, charging: c)
            XCTAssertEqual(v?.text, text, line: line)
            XCTAssertEqual(v?.badge, badge, line: line)
        }
        check(87, false, "87\u{a0}%", nil)
        check(20, false, "20\u{a0}%", .low)
        check(10, false, "10\u{a0}%", .critical)
        check(80, true, "nabíjí se", .charging)
        check(nil, true, "nabíjí se", .charging)
        XCTAssertNil(StatusText.settingsBattery(percent: nil, charging: false))
    }

    func testPillAccessibility() {
        let n = "FICHERO_5836"
        XCTAssertEqual(StatusText.pillAccessibility(name: n, percent: 80, battery: nil,
                                                    labels: CounterStatus(remaining: 87, total: 120)), n)
        XCTAssertEqual(StatusText.pillAccessibility(name: n, percent: 12, battery: .low,
                                                    labels: CounterStatus(remaining: 30, total: 120)),
                       "FICHERO_5836, slabá baterie 12\u{a0}%, docházejí štítky, zbývá 30")
        XCTAssertEqual(StatusText.pillAccessibility(name: n, percent: 8, battery: .critical, labels: nil),
                       "FICHERO_5836, slabá baterie 8\u{a0}%")
        XCTAssertEqual(StatusText.pillAccessibility(name: n, percent: 80, battery: .charging, labels: nil),
                       "FICHERO_5836, nabíjí se, 80\u{a0}%")
        XCTAssertEqual(StatusText.pillAccessibility(name: n, percent: nil, battery: .charging, labels: nil),
                       "FICHERO_5836, nabíjí se")
        XCTAssertEqual(StatusText.pillAccessibility(name: n, percent: 80, battery: nil,
                                                    labels: CounterStatus(remaining: -3, total: 120)),
                       "FICHERO_5836, docházejí štítky, zbývá 0")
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

    func testAutoOffLabel() {
        XCTAssertEqual(AutoOffText.label(nil), "–")
        XCTAssertEqual(AutoOffText.label(0), "Nikdy")
        XCTAssertEqual(AutoOffText.label(5), "5 min")
        XCTAssertEqual(AutoOffText.label(120), "120 min")
    }

    func testOptionsInsertSorted() {
        XCTAssertEqual(AutoOffText.options(current: nil), [0, 5, 10, 20, 30, 60])
        XCTAssertEqual(AutoOffText.options(current: 5), [0, 5, 10, 20, 30, 60])
        XCTAssertEqual(AutoOffText.options(current: 15), [0, 5, 10, 15, 20, 30, 60])
        XCTAssertEqual(AutoOffText.options(current: 120), [0, 5, 10, 20, 30, 60, 120])
    }
}
