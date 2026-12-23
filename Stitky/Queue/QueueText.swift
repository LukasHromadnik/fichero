import Foundation

/// Copy for the queue screen.
enum QueueText {
    static func printAll(count: Int) -> String {
        count > 0 ? String(localized: "Print all (\(count))") : String(localized: "Print all")
    }

    static func progress(n: Int, total: Int) -> String { String(localized: "Printing \(n) of \(total)…") }
}
