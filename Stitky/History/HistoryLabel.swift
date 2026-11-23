import Foundation
import SwiftData

/// One successfully printed label. CloudKit-compatible: every attribute has a default, no unique constraints.
@Model
final class HistoryLabel {
    var text: String = ""
    var lengthMM: Int = 30
    var lastPrinted: Date = Date.distantPast

    init(text: String, lengthMM: Int, lastPrinted: Date) {
        self.text = text
        self.lengthMM = lengthMM
        self.lastPrinted = lastPrinted
    }
}
