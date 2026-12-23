import Foundation

/// Copy for the history screen.
enum HistoryText {
    /// Plural forms are in the string catalog.
    static func deleteAllMessage(count n: Int) -> String {
        String(localized: "This deletes all \(n) labels on all devices using this iCloud account. This can’t be undone.")
    }
}
