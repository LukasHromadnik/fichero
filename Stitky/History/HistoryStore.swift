import Foundation
import SwiftData

/// History rules. A label is identified by its trimmed text + length; CloudKit can't enforce
/// uniqueness, so duplicates (e.g. from two devices printing offline) are merged here.
@MainActor
enum HistoryStore {
    static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func record(_ doc: LabelDoc, lengthMM: Int, at date: Date = .now, in context: ModelContext) throws {
        guard !doc.isEmpty else { return }
        let text = doc.joinedText
        let layout = doc.historyLayout
        let existing = try matching(text: text, layout: layout, lengthMM: lengthMM, in: context)
        if let first = existing.first {
            first.lastPrinted = date
            existing.dropFirst().forEach(context.delete)
        } else {
            context.insert(HistoryLabel(text: text, layout: layout, lengthMM: lengthMM, lastPrinted: date))
        }
        try context.save()
    }

    /// Deletes the label and any synced duplicates hidden behind it in `forDisplay`.
    static func delete(_ label: HistoryLabel, in context: ModelContext) throws {
        try matching(text: label.text, layout: label.layout, lengthMM: label.lengthMM, in: context).forEach(context.delete)
        try context.save()
    }

    /// Per-object deletes (not batch `delete(model:)`), so CloudKit mirroring sees each one.
    static func deleteAll(in context: ModelContext) throws {
        try context.fetch(FetchDescriptor<HistoryLabel>()).forEach(context.delete)
        try context.save()
    }

    private static func matching(text: String, layout: String, lengthMM: Int, in context: ModelContext) throws -> [HistoryLabel] {
        try context.fetch(FetchDescriptor<HistoryLabel>(
            predicate: #Predicate { $0.text == text && $0.layout == layout && $0.lengthMM == lengthMM }))
    }

    /// Input sorted newest first; keeps the first occurrence of each key.
    static func forDisplay(_ labels: [HistoryLabel]) -> [HistoryLabel] {
        var seen = Set<String>()
        return labels.filter { seen.insert("\($0.lengthMM)|\($0.layout)|\($0.text)").inserted }
    }
}
