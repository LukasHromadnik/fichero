import Foundation
import SwiftData

/// History rules. A label is identified by its trimmed text + length; CloudKit can't enforce
/// uniqueness, so duplicates (e.g. from two devices printing offline) are merged here.
@MainActor
enum HistoryStore {
    static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func record(text: String, lengthMM: Int, at date: Date = .now, in context: ModelContext) throws {
        let key = normalize(text)
        guard !key.isEmpty else { return }
        let len = lengthMM
        let existing = try context.fetch(FetchDescriptor<HistoryLabel>(
            predicate: #Predicate { $0.text == key && $0.lengthMM == len }))
        if let first = existing.first {
            first.lastPrinted = date
            existing.dropFirst().forEach(context.delete)
        } else {
            context.insert(HistoryLabel(text: key, lengthMM: lengthMM, lastPrinted: date))
        }
        try context.save()
    }

    static func delete(_ label: HistoryLabel, in context: ModelContext) throws {
        context.delete(label)
        try context.save()
    }

    static func deleteAll(in context: ModelContext) throws {
        try context.delete(model: HistoryLabel.self)
        try context.save()
    }

    /// Input sorted newest first; keeps the first occurrence of each key.
    static func forDisplay(_ labels: [HistoryLabel]) -> [HistoryLabel] {
        var seen = Set<String>()
        return labels.filter { seen.insert("\($0.lengthMM)|\($0.text)").inserted }
    }
}
