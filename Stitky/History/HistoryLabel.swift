import Foundation
import SwiftData

/// One successfully printed label. CloudKit-compatible: every attribute has a default, no unique constraints.
@Model
final class HistoryLabel {
    var text: String = ""
    /// `LabelDoc.historyLayout`; "" means plain legacy text.
    var layout: String = ""
    var lengthMM: Int = 30
    var lastPrinted: Date = Date.distantPast

    init(text: String, layout: String = "", lengthMM: Int, lastPrinted: Date) {
        self.text = text
        self.layout = layout
        self.lengthMM = lengthMM
        self.lastPrinted = lastPrinted
    }

    var doc: LabelDoc { .fromHistory(text: text, layout: layout) }
}
