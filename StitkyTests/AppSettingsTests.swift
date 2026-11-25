import XCTest
import SwiftData
@testable import Stitky

final class AppSettingsTests: XCTestCase {
    func testPrinterSerialPersists() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let s = AppSettings(defaults: defaults)
        XCTAssertNil(s.printerSerial)
        s.printerSerial = "D263W172621686"
        XCTAssertEqual(AppSettings(defaults: defaults).printerSerial, "D263W172621686")
        s.printerSerial = nil
        XCTAssertNil(AppSettings(defaults: defaults).printerSerial)
    }

    func testFakeModeDoesNotPersistPrinter() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let id = UUID()
        let real = AppSettings(defaults: defaults)
        real.printerID = id
        real.printerName = "Real"
        real.printerSerial = "REAL1"

        let fake = AppSettings(defaults: defaults, persistsPrinter: false)
        XCTAssertNil(fake.printerID)
        XCTAssertNil(fake.printerName)
        XCTAssertNil(fake.printerSerial)
        fake.printerID = UUID()
        fake.printerName = "Fake"
        fake.printerSerial = "FAKE1"
        fake.density = .thick

        let after = AppSettings(defaults: defaults)
        XCTAssertEqual(after.printerID, id)
        XCTAssertEqual(after.printerName, "Real")
        XCTAssertEqual(after.printerSerial, "REAL1")
        XCTAssertEqual(after.density, .thick)
    }

    func testFakeHistoryStoreUsesOwnFile() throws {
        let name = "Test-\(UUID().uuidString)"
        let container = HistoryContainer.make(localStoreName: name)
        let url = try XCTUnwrap(container.configurations.first?.url)
        defer {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent().appending(path: "\(name).store\(suffix)"))
            }
        }
        XCTAssertEqual(url.lastPathComponent, "\(name).store")
        XCTAssertNotEqual(url.lastPathComponent, "default.store")
    }

    func testDeviceIDIsStable() {
        let a = "test.\(UUID().uuidString)", b = "test.\(UUID().uuidString)"
        let da = UserDefaults(suiteName: a)!, db = UserDefaults(suiteName: b)!
        defer { da.removePersistentDomain(forName: a); db.removePersistentDomain(forName: b) }
        let id = AppSettings(defaults: da).deviceID
        XCTAssertFalse(id.isEmpty)
        XCTAssertEqual(AppSettings(defaults: da).deviceID, id)
        XCTAssertNotEqual(AppSettings(defaults: db).deviceID, id)
    }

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
