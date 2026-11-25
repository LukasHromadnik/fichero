#if DEBUG
import XCTest
@testable import Stitky

final class FakePrinterStateTests: XCTestCase {
    func testDefaults() {
        let s = FakePrinterState()
        XCTAssertEqual(s.battery, 80)
        XCTAssertEqual(s.link, .on)
        XCTAssertEqual(s.statusByte, 0)
    }

    func testStatusBits() {
        var s = FakePrinterState()
        s.apply(query: "cover=1&nopaper=1&overheat=1&charging=1")
        XCTAssertEqual(PrinterStatus(byte: s.statusByte), PrinterStatus(byte: 0x02 | 0x04 | 0x10 | 0x20))
    }

    func testOnIsNoChange() {
        var s = FakePrinterState()
        let log = s.apply(query: "on")
        XCTAssertEqual(s, FakePrinterState())
        XCTAssertEqual(log, [])
    }

    func testAllParameters() {
        var s = FakePrinterState()
        s.apply(query: "link=bluetoothOff&battery=15&reply=reject&drop=print&connectDelay=0&printTime=0.25")
        XCTAssertEqual(s.link, .bluetoothOff)
        XCTAssertEqual(s.battery, 15)
        XCTAssertEqual(s.reply, .reject)
        XCTAssertTrue(s.dropOnPrint)
        XCTAssertEqual(s.connectDelay, .zero)
        XCTAssertEqual(s.printTime, .milliseconds(250))
    }

    func testInvalidIgnored() {
        var s = FakePrinterState()
        let log = s.apply(query: "foo=1&battery=abc&battery=101&cover=2&link=maybe")
        XCTAssertEqual(s, FakePrinterState())
        XCTAssertEqual(log, ["fake ignored foo=1", "fake ignored battery=abc", "fake ignored battery=101",
                             "fake ignored cover=2", "fake ignored link=maybe"])
    }

    func testResetAppliedFirstRegardlessOfOrder() {
        var s = FakePrinterState()
        s.apply(query: "battery=10&cover=1")
        s.apply(query: "nopaper=1&reset=1")
        XCTAssertFalse(s.cover)
        XCTAssertTrue(s.noPaper)
        XCTAssertEqual(s.battery, 80)
    }

    func testLogLines() {
        var s = FakePrinterState()
        XCTAssertEqual(s.apply(query: "cover=1"), ["fake cover=1"])
        XCTAssertEqual(s.apply(query: "reset=1"), ["fake reset=1"])
    }
}
#endif
