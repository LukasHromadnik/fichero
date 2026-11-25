#if DEBUG
import XCTest
@testable import Stitky

@MainActor
final class FakeLaunchTests: XCTestCase {
    private func defaults(_ value: String?) -> UserDefaults {
        let name = "FakeLaunchTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        if let value { d.set(value, forKey: "fakePrinter") }
        return d
    }

    func testAbsentArgumentGivesNoPrinter() {
        XCTAssertNil(FakeLaunch.printer(arguments: defaults(nil)))
    }

    func testOnGivesDefaultState() {
        XCTAssertEqual(FakeLaunch.printer(arguments: defaults("on"))?.state, FakePrinterState())
    }

    func testInitialQueryIsApplied() throws {
        let printer = try XCTUnwrap(FakeLaunch.printer(arguments: defaults("nopaper=1&battery=15")))
        XCTAssertTrue(printer.state.noPaper)
        XCTAssertEqual(printer.state.battery, 15)
    }

    func testFakeURLChangesState() throws {
        let printer = try XCTUnwrap(FakeLaunch.printer(arguments: defaults("on")))
        FakeLaunch.handle(URL(string: "stitky://fake?cover=1&battery=15")!, printer: printer)
        XCTAssertTrue(printer.state.cover)
        XCTAssertEqual(printer.state.battery, 15)
    }

    func testOtherURLIsIgnored() throws {
        let printer = try XCTUnwrap(FakeLaunch.printer(arguments: defaults("on")))
        FakeLaunch.handle(URL(string: "stitky://other?cover=1")!, printer: printer)
        FakeLaunch.handle(URL(string: "https://fake?cover=1")!, printer: printer)
        XCTAssertEqual(printer.state, FakePrinterState())
    }

    func testNoPrinterIsNoOp() {
        FakeLaunch.handle(URL(string: "stitky://fake?cover=1")!, printer: nil)
    }
}
#endif
