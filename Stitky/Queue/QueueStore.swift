import Foundation
import SwiftData

/// The queue of labels to print. Unlike history, identical labels are kept: each one is a label to print.
@MainActor
enum QueueStore {
    /// Throws when the label could not be saved; nothing stays half-added then.
    static func add(_ doc: LabelDoc, lengthMM: Int, at date: Date = .now, in context: ModelContext) throws {
        guard !doc.isEmpty else { return }
        context.insert(QueuedLabel(text: doc.joinedText, layout: doc.historyLayout, lengthMM: lengthMM, createdAt: date))
        try save(context)
    }

    static func all(in context: ModelContext) throws -> [QueuedLabel] {
        sorted(try context.fetch(FetchDescriptor<QueuedLabel>()))
    }

    /// Oldest first; the id breaks ties so that every device shows the same order.
    static func sorted(_ labels: [QueuedLabel]) -> [QueuedLabel] {
        labels.sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }

    static func delete(_ id: UUID, in context: ModelContext) throws {
        try remove(id, in: context)
        try save(context)
    }

    /// Per-object deletes (not batch `delete(model:)`), so CloudKit mirroring sees each one.
    static func deleteAll(in context: ModelContext) throws {
        try context.fetch(FetchDescriptor<QueuedLabel>()).forEach(context.delete)
        try save(context)
    }

    /// The printer confirmed the label: it leaves the queue and enters history in one save.
    /// Takes values, not the model: sync may have deleted the label during the print.
    static func confirm(id: UUID, doc: LabelDoc, lengthMM: Int, at date: Date = .now, in context: ModelContext) throws {
        try remove(id, in: context)
        try HistoryStore.record(doc, lengthMM: lengthMM, at: date, in: context)
    }

    private static func remove(_ id: UUID, in context: ModelContext) throws {
        try context.fetch(FetchDescriptor<QueuedLabel>(predicate: #Predicate { $0.id == id })).forEach(context.delete)
    }

    private static func save(_ context: ModelContext) throws {
        do { try context.save() } catch {
            context.rollback()
            throw error
        }
    }
}
