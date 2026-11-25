import Foundation
import SwiftData

/// Glue between print call sites and `LabelCounter`. Never throws and never
/// blocks a print: errors are only logged.
@MainActor
enum CounterRecorder {
    static func printed(printerKey: String?, deviceID: String, simulated: Bool, in context: ModelContext) {
        guard !simulated, let key = printerKey else { return }
        do {
            if let s = try LabelCounter.recordPrint(printerKey: key, deviceID: deviceID, in: context) {
                print("[STITKY] counter \(key) roll \(s.total) used \(s.total - s.remaining)")
            }
        } catch {
            print("[STITKY] counter: \(error)")
        }
    }

    static func startRoll(printerKey: String, total: Int, in context: ModelContext) {
        do {
            try LabelCounter.startRoll(printerKey: printerKey, total: total, in: context)
            print("[STITKY] counter \(printerKey) new roll \(total)")
        } catch {
            print("[STITKY] counter: \(error)")
        }
    }
}
