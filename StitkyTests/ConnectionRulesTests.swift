import CoreBluetooth
import XCTest
@testable import Stitky

final class ConnectionRulesTests: XCTestCase {
    func testPrinterNameFilter() {
        XCTAssertTrue(ConnectionRules.isPrinterName("FICHERO_5836_BLE"))
        XCTAssertTrue(ConnectionRules.isPrinterName("fichero_1234"))
        XCTAssertTrue(ConnectionRules.isPrinterName("D11s_1234"))
        XCTAssertFalse(ConnectionRules.isPrinterName("D110-ABCD"))   // Niimbot, different protocol
        XCTAssertFalse(ConnectionRules.isPrinterName("D11-XYZ"))
        XCTAssertFalse(ConnectionRules.isPrinterName("Lukáš – AirPody"))
    }

    func testCentralStateReactions() {
        XCTAssertEqual(ConnectionRules.reaction(to: .poweredOn), .resume)
        XCTAssertEqual(ConnectionRules.reaction(to: .poweredOff), .off)
        XCTAssertEqual(ConnectionRules.reaction(to: .unsupported), .off)
        XCTAssertEqual(ConnectionRules.reaction(to: .unauthorized), .unauthorized)
        XCTAssertEqual(ConnectionRules.reaction(to: .resetting), .lost)   // must tear down, not stay "ready"
        XCTAssertEqual(ConnectionRules.reaction(to: .unknown), .lost)
    }

    func testTimeoutOnlyRelabelsAndKeepsTrying() {
        let r = ConnectionRules.onConnectTimeout
        XCTAssertFalse(r.cancelPendingConnect)   // pending connect completes when the printer comes on
        XCTAssertFalse(r.stopScan)               // keep scanning while in foreground
    }

    func testCanConnectFromNotFound() {
        XCTAssertTrue(ConnectionRules.acceptsDiscovery(in: .searching))
        XCTAssertTrue(ConnectionRules.acceptsDiscovery(in: .notFound))
        XCTAssertFalse(ConnectionRules.acceptsDiscovery(in: .connecting))
        XCTAssertFalse(ConnectionRules.acceptsDiscovery(in: .ready(name: "x")))
    }
}
