import Foundation

/// User settings persisted immediately to `UserDefaults`.
final class AppSettings: ObservableObject {
    private let defaults: UserDefaults

    @Published var density: Density { didSet { defaults.set(Int(density.rawValue), forKey: Keys.density) } }
    @Published var calibration: Calibration {
        didSet {
            defaults.set(calibration.feedShift, forKey: Keys.feedShift)
            defaults.set(calibration.acrossShift, forKey: Keys.acrossShift)
        }
    }
    @Published var spec: LabelSpec { didSet { defaults.set(spec.lengthMM, forKey: Keys.lengthMM) } }
    @Published var printerID: UUID? { didSet { defaults.set(printerID?.uuidString, forKey: Keys.printerID) } }
    @Published var printerName: String? { didSet { defaults.set(printerName, forKey: Keys.printerName) } }
    /// Serial read from the connected printer; identifies it for the label counter.
    @Published var printerSerial: String? { didSet { defaults.set(printerSerial, forKey: Keys.printerSerial) } }
    /// Stable per-install id (never synced); generated on first use.
    let deviceID: String
    /// Developer mode: printing checks the printer but never feeds a label.
    @Published var simulatePrint: Bool { didSet { defaults.set(simulatePrint, forKey: Keys.simulatePrint) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let d = Calibration()
        density = (defaults.object(forKey: Keys.density) as? Int).flatMap { Density(rawValue: UInt8($0)) } ?? .medium
        calibration = Calibration(
            feedShift: defaults.object(forKey: Keys.feedShift) as? Int ?? d.feedShift,
            acrossShift: defaults.object(forKey: Keys.acrossShift) as? Int ?? d.acrossShift)
        spec = LabelSpec(lengthMM: defaults.object(forKey: Keys.lengthMM) as? Int ?? LabelSpec().lengthMM)
        printerID = defaults.string(forKey: Keys.printerID).flatMap(UUID.init(uuidString:))
        printerName = defaults.string(forKey: Keys.printerName)
        simulatePrint = defaults.bool(forKey: Keys.simulatePrint)
        printerSerial = defaults.string(forKey: Keys.printerSerial)
        if let id = defaults.string(forKey: Keys.deviceID), !id.isEmpty {
            deviceID = id
        } else {
            deviceID = UUID().uuidString
            defaults.set(deviceID, forKey: Keys.deviceID)
        }
    }

    func resetCalibration() { calibration = Calibration() }

    private enum Keys {
        static let density = "density", feedShift = "feedShift", acrossShift = "acrossShift"
        static let lengthMM = "lengthMM", printerID = "printerID", printerName = "printerName"
        static let simulatePrint = "simulatePrint"
        static let printerSerial = "printerSerial", deviceID = "deviceID"
    }
}
