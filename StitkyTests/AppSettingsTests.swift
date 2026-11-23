import XCTest
@testable import Stitky

final class AppSettingsTests: XCTestCase {
    func testSimulatePrintPersists() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let s = AppSettings(defaults: defaults)
        XCTAssertFalse(s.simulatePrint)
        s.simulatePrint = true
        XCTAssertTrue(AppSettings(defaults: defaults).simulatePrint)
    }

    func testSettingsDefaultsAndPersistence() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let s = AppSettings(defaults: defaults)
        XCTAssertEqual(s.density, .medium)
        XCTAssertEqual(s.calibration, Calibration(feedShift: -16, acrossShift: 5))
        XCTAssertEqual(s.spec.lengthMM, 30)
        XCTAssertNil(s.printerID)

        let id = UUID()
        s.density = .thick
        s.calibration = Calibration(feedShift: -12, acrossShift: 3)
        s.printerID = id
        s.printerName = "FICHERO_5836_BLE"
        let reloaded = AppSettings(defaults: defaults)
        XCTAssertEqual(reloaded.density, .thick)
        XCTAssertEqual(reloaded.calibration, Calibration(feedShift: -12, acrossShift: 3))
        XCTAssertEqual(reloaded.printerID, id)
        XCTAssertEqual(reloaded.printerName, "FICHERO_5836_BLE")

        reloaded.resetCalibration()
        XCTAssertEqual(AppSettings(defaults: defaults).calibration, Calibration(feedShift: -16, acrossShift: 5))

        reloaded.printerID = nil
        XCTAssertNil(AppSettings(defaults: defaults).printerID)
    }
}
