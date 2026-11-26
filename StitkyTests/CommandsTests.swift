import XCTest
@testable import Stitky

final class CommandsTests: XCTestCase {
    func testDensityBytes() {
        XCTAssertEqual(Command.setDensity(.medium), Data([0x10, 0xFF, 0x10, 0x00, 0x01]))
    }

    func testPrintSequenceBytes() {
        XCTAssertEqual(Command.getStatus(), Data([0x10, 0xFF, 0x40]))
        XCTAssertEqual(Command.setPaperGap(), Data([0x10, 0xFF, 0x84, 0x00]))
        XCTAssertEqual(Command.wakeup(), Data(repeating: 0, count: 12))
        XCTAssertEqual(Command.enable(), Data([0x10, 0xFF, 0xFE, 0x01]))
        XCTAssertEqual(Command.formFeed(), Data([0x1D, 0x0C]))
        XCTAssertEqual(Command.stop(), Data([0x10, 0xFF, 0xFE, 0x45]))
        XCTAssertEqual(Command.getBattery(), Data([0x10, 0xFF, 0x50, 0xF1]))
        XCTAssertEqual(Command.getModel(), Data([0x10, 0xFF, 0x20, 0xF0]))
        XCTAssertEqual(Command.getFirmware(), Data([0x10, 0xFF, 0x20, 0xF1]))
        XCTAssertEqual(Command.getSerial(), Data([0x10, 0xFF, 0x20, 0xF2]))
    }

    func testRasterHeader() {
        XCTAssertEqual(Command.raster(rows: 240), Data([0x1D, 0x76, 0x30, 0x00, 0x0C, 0x00, 0xF0, 0x00]))
    }

    func testRasterHeaderLargeRows() {
        XCTAssertEqual(Command.raster(rows: 320).suffix(2), Data([0x40, 0x01]))
    }

    func testStatusParsing() {
        XCTAssertTrue(PrinterStatus(byte: 0x00).canPrint)
        XCTAssertEqual(PrinterStatus(byte: 0x02).problem, "Otevřené víko")
        XCTAssertEqual(PrinterStatus(byte: 0x04).problem, "Došel papír")
        XCTAssertEqual(PrinterStatus(byte: 0x40).problem, "Tiskárna se přehřála")
        XCTAssertEqual(PrinterStatus(byte: 0x10).problem, "Tiskárna se přehřála")
        XCTAssertTrue(PrinterStatus(byte: 0x28).canPrint)
        XCTAssertNil(PrinterStatus(byte: 0x28).problem)
    }

    func testIsOK() {
        XCTAssertTrue(isOK(Data("OK".utf8)))
        XCTAssertTrue(isOK(Data("OK\r\n".utf8)))
        XCTAssertTrue(isOK(Data([0xAA])))
        XCTAssertFalse(isOK(Data([0x00])))
        XCTAssertFalse(isOK(Data()))
    }

    func testAutoOffBytes() {
        XCTAssertEqual(Command.getAutoOff(), Data([0x10, 0xFF, 0x13]))
        XCTAssertEqual(Command.setAutoOff(minutes: 0), Data([0x10, 0xFF, 0x12, 0x00, 0x00]))
        XCTAssertEqual(Command.setAutoOff(minutes: 10), Data([0x10, 0xFF, 0x12, 0x00, 0x0A]))
        XCTAssertEqual(Command.setAutoOff(minutes: 300), Data([0x10, 0xFF, 0x12, 0x01, 0x2C]))
    }
}
