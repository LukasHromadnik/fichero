import Foundation
import SwiftData

/// A roll of labels loaded into a printer. CloudKit-compatible: every attribute has a default, no unique constraints.
@Model
final class LabelRoll {
    var id: UUID = UUID()
    var printerKey: String = ""
    var total: Int = 0
    var createdAt: Date = Date.distantPast

    init(printerKey: String, total: Int, createdAt: Date) {
        self.printerKey = printerKey
        self.total = total
        self.createdAt = createdAt
    }
}

/// Labels printed from one roll by one device. Per-device rows avoid sync write conflicts.
@Model
final class RollTally {
    var rollID: UUID = UUID()
    var deviceID: String = ""
    var count: Int = 0

    init(rollID: UUID, deviceID: String, count: Int) {
        self.rollID = rollID
        self.deviceID = deviceID
        self.count = count
    }
}
