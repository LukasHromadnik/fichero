import Foundation
import SwiftData

/// Values of a queued label, still valid after the label itself is deleted.
struct QueueRow: Identifiable, Equatable {
    let id: UUID
    let doc: LabelDoc
    let text: String
    let lengthMM: Int
    let createdAt: Date

    init(_ label: QueuedLabel) {
        id = label.id
        doc = label.doc
        text = label.text
        lengthMM = label.lengthMM
        createdAt = label.createdAt
    }

    // `doc` is rebuilt with new block ids each time, so it can't take part.
    static func == (a: QueueRow, b: QueueRow) -> Bool {
        a.id == b.id && a.text == b.text && a.lengthMM == b.lengthMM && a.createdAt == b.createdAt
    }
}

/// Prints the queue label by label. A confirmed label leaves the store at once (so a crash or a sync
/// can't print it again) and stays only in `done` until its check mark has been shown.
@MainActor
final class QueuePrinter: ObservableObject {
    @Published private(set) var isRunning = false
    /// Stop was requested; the current label still finishes.
    @Published private(set) var stopping = false
    @Published private(set) var active: UUID?
    @Published private(set) var done: [QueueRow] = []
    /// Runs that printed everything they were asked to; triggers the haptic.
    @Published private(set) var printedCount = 0

    /// Labels started in this run; none is started twice, even if it stays in the queue.
    private var started: Set<UUID> = []
    private var single = false
    private let hold: Duration

    /// `hold`: how long the check mark stays.
    init(hold: Duration = .milliseconds(1300)) {
        self.hold = hold
    }

    func phase(of id: UUID) -> QuickPrint.Phase? {
        if active == id { return .printing }
        return done.contains { $0.id == id } ? .done : nil
    }

    /// "n of total" for the running print; `printable` = printable labels now in the queue.
    func progress(printable: [UUID]) -> (n: Int, total: Int) {
        if single { return (1, 1) }
        return (started.count, started.count + printable.filter { !started.contains($0) }.count)
    }

    /// The queue plus printed labels whose check mark is still shown, in queue order.
    func rows(_ labels: [QueuedLabel]) -> [QueueRow] {
        let queued = labels.map(QueueRow.init)
        let ids = Set(queued.map(\.id))
        return (queued + done.filter { !ids.contains($0.id) })
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }

    func stop() {
        if isRunning { stopping = true }
    }

    /// Prints everything in the queue, including labels added while it runs.
    func printAll(session: PrinterSession, settings: AppSettings, in context: ModelContext) async {
        await run(session: session, settings: settings, in: context) { _ in true }
    }

    func printOne(_ id: UUID, session: PrinterSession, settings: AppSettings, in context: ModelContext) async {
        await run(single: true, session: session, settings: settings, in: context) { $0 == id }
    }

    /// Does nothing when the printer can't print. Failures land in `session.lastError`.
    private func run(single: Bool = false, session: PrinterSession, settings: AppSettings, in context: ModelContext,
                     where included: (UUID) -> Bool) async {
        guard !isRunning, session.beginBatch() else { return }
        isRunning = true
        stopping = false
        started = []
        self.single = single
        let simulated = settings.simulatePrint
        let key = session.counterKey
        var failed = false

        while !stopping {
            // Read again before every label: some may have been added or deleted meanwhile, also by sync.
            guard let row = next(where: included, settings: settings, in: context) else { break }
            started.insert(row.id)
            active = row.id
            let bitmap = TextRenderer.render(row.doc, spec: LabelSpec(lengthMM: row.lengthMM), cal: settings.calibration).bitmap
            guard await session.printInBatch(bitmap, simulate: simulated) else {
                failed = true
                break
            }
            if !simulated {
                do {
                    try QueueStore.confirm(id: row.id, doc: row.doc, lengthMM: row.lengthMM, in: context)
                } catch {
                    print("[STITKY] queue confirm: \(error)")
                }
                CounterRecorder.printed(printerKey: key, deviceID: settings.deviceID, simulated: false, in: context)
            }
            active = nil
            showDone(row)
        }

        print("[STITKY] queue printed \(started.count - (failed ? 1 : 0))\(failed ? " failed" : stopping ? " stopped" : "")")
        if !failed, !stopping, !started.isEmpty { printedCount += 1 }
        active = nil
        isRunning = false
        stopping = false
        await session.endBatch()
    }

    private func next(where included: (UUID) -> Bool, settings: AppSettings, in context: ModelContext) -> QueueRow? {
        do {
            return try QueueStore.all(in: context)
                .first {
                    included($0.id) && !started.contains($0.id)
                        && TextRenderer.canPrint($0.doc, spec: LabelSpec(lengthMM: $0.lengthMM), cal: settings.calibration)
                }
                .map(QueueRow.init)
        } catch {
            print("[STITKY] queue: \(error)")
            return nil
        }
    }

    private func showDone(_ row: QueueRow) {
        done.append(row)
        Task {
            try? await Task.sleep(for: hold)
            done.removeAll { $0.id == row.id }
        }
    }
}
