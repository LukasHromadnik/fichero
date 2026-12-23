import Foundation
import SwiftData

/// Prints a label straight from History and drives the overlay on its row:
/// blue while printing, green with a check mark, then gone. Only after that does the label
/// move to the top, so the confirmation stays where the user is looking.
@MainActor
final class QuickPrint: ObservableObject {
    enum Phase: Equatable { case printing, done }

    @Published private var active: (id: PersistentIdentifier, phase: Phase)?
    /// Successful prints; triggers the haptic.
    @Published private(set) var printedCount = 0

    private let hold: Duration
    private let fade: Duration

    /// `hold`: how long the check mark stays. `fade`: time for the overlay to disappear.
    init(hold: Duration = .milliseconds(1300), fade: Duration = .milliseconds(350)) {
        self.hold = hold
        self.fade = fade
    }

    var isActive: Bool { active != nil }

    func phase(of label: HistoryLabel) -> Phase? {
        active?.id == label.persistentModelID ? active?.phase : nil
    }

    /// Does nothing while another print runs. Failures land in `session.lastError`.
    func print(_ label: HistoryLabel, session: PrinterSession, settings: AppSettings, in context: ModelContext) async {
        guard active == nil, session.canPrint else { return }
        // Read everything up front: the label can be deleted (also by sync) during the print.
        let id = label.persistentModelID
        let doc = label.doc
        let lengthMM = label.lengthMM
        let result = TextRenderer.render(doc, spec: LabelSpec(lengthMM: lengthMM), cal: settings.calibration)
        guard result.canPrint else { return }
        let simulated = settings.simulatePrint
        let key = session.counterKey

        active = (id, .printing)
        guard await session.print(result.bitmap) else {
            active = nil
            return
        }
        let printedAt = Date.now
        CounterRecorder.printed(printerKey: key, deviceID: settings.deviceID, simulated: simulated, in: context)
        printedCount += 1
        active = (id, .done)
        try? await Task.sleep(for: hold)
        active = nil
        try? await Task.sleep(for: fade)

        guard label.modelContext != nil, !label.isDeleted else { return }
        do {
            try HistoryStore.record(doc, lengthMM: lengthMM, at: printedAt, in: context)
        } catch {
            Swift.print("[STITKY] history record: \(error)")
        }
    }
}
