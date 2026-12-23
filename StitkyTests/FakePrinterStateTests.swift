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

    func testName() {
        var s = FakePrinterState()
        XCTAssertEqual(s.name, "FICHERO_FAKE")
        XCTAssertEqual(s.apply(query: "name=FICHERO_5836"), ["fake name=FICHERO_5836"])
        XCTAssertEqual(s.name, "FICHERO_5836")
        s.apply(query: "name=")
        XCTAssertEqual(s.name, "FICHERO_FAKE")
    }

    func testSerial() {
        var s = FakePrinterState()
        s.apply(query: "serial=D263W0000001")
        XCTAssertEqual(s.serial, "D263W0000001")
        s.apply(query: "serial=")
        XCTAssertEqual(s.serial, "FAKE00000001")
    }

    func testInvalidIgnored() {
        var s = FakePrinterState()
        let log = s.apply(query: "foo=1&battery=abc&battery=101&cover=2&link=maybe")
        XCTAssertEqual(s, FakePrinterState())
        XCTAssertEqual(log, ["fake ignored foo=1", "fake ignored battery=abc", "fake ignored battery=101",
                             "fake ignored cover=2", "fake ignored link=maybe"])
    }

    func testOutOfRangeDurationIgnored() {
        var s = FakePrinterState()
        let log = s.apply(query: "printTime=1e300&connectDelay=3601&printTime=-1")
        XCTAssertEqual(s, FakePrinterState())
        XCTAssertEqual(log, ["fake ignored printTime=1e300", "fake ignored connectDelay=3601", "fake ignored printTime=-1"])
        s.apply(query: "printTime=3600")
        XCTAssertEqual(s.printTime, .seconds(3600))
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

    func testAutoOff() {
        var s = FakePrinterState()
        XCTAssertEqual(s.autoOff, 5)
        XCTAssertEqual(s.apply(query: "autoOff=15"), ["fake autoOff=15"])
        XCTAssertEqual(s.autoOff, 15)
        XCTAssertEqual(s.apply(query: "autoOff=-1&autoOff=x&autoOff=70000"),
                       ["fake ignored autoOff=-1", "fake ignored autoOff=x", "fake ignored autoOff=70000"])
        XCTAssertEqual(s.autoOff, 15)
    }
}
#endif
