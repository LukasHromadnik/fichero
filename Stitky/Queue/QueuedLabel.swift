import Foundation
import SwiftData

/// One label waiting to be printed. CloudKit-compatible: every attribute has a default, no unique constraints.
@Model
final class QueuedLabel {
    /// Tells identical labels apart; the same on every device.
    var id: UUID = UUID()
    var text: String = ""
    /// `LabelDoc.historyLayout`; "" means plain text.
    var layout: String = ""
    var lengthMM: Int = 30
    var createdAt: Date = Date.distantPast

    init(text: String, layout: String, lengthMM: Int, createdAt: Date) {
        self.id = UUID()
        self.text = text
        self.layout = layout
        self.lengthMM = lengthMM
        self.createdAt = createdAt
    }

    var doc: LabelDoc { .fromHistory(text: text, layout: layout) }
}
