import SwiftData
import SwiftUI

/// Labels waiting to be printed, oldest first. "Vytisknout vše" prints them one by one; tap loads a copy
/// into the editor, swipe right prints one, swipe left deletes it.
struct QueueView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession
    @ObservedObject var queue: QueuePrinter
    let onPick: (LabelDoc) -> Void

    @Query private var labels: [QueuedLabel]
    @Environment(\.modelContext) private var context
    @Environment(\.displayScale) private var displayScale
    @State private var confirmDeleteAll = false
    /// Print swipes that couldn't print; triggers the haptic.
    @State private var refusedCount = 0

    var body: some View {
        let sorted = QueueStore.sorted(labels)
        let rows = queue.rows(sorted)
        Group {
            if rows.isEmpty {
                ContentUnavailableView("Fronta je prázdná", systemImage: "tray",
                                       description: Text("Tlačítkem Do fronty na záložce Tisk sem přidáš štítky, které vytiskneš později."))
            } else {
                List(rows) { row in
                    self.row(row)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .animation(.default, value: rows.map(\.id))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Pinned, so that "Zastavit" is at hand also in a long queue.
        .safeAreaInset(edge: .top, spacing: 0) { header(sorted) }
        .safeAreaInset(edge: .bottom, spacing: 0) { StatusBar(settings: settings, session: session) }
        .background(Color(.systemGroupedBackground))
        .sensoryFeedback(.success, trigger: queue.printedCount)
        .sensoryFeedback(.warning, trigger: refusedCount)
        .alert("Smazat celou frontu?", isPresented: $confirmDeleteAll) {
            Button("Zrušit", role: .cancel) {}
            Button("Smazat vše", role: .destructive) {
                run { try QueueStore.deleteAll(in: context) }
            }
        } message: {
            Text(HistoryText.deleteAllMessage(count: labels.count))
        }
    }

    // MARK: Header

    private func header(_ labels: [QueuedLabel]) -> some View {
        let printable = labels.filter(canPrint).map(\.id)
        return HStack {
            if queue.isRunning {
                Button(queue.stopping ? "Zastavuji…" : "Zastavit") { queue.stop() }
                    .tint(.red)
                    .disabled(queue.stopping)
            } else {
                Button("Smazat vše") { confirmDeleteAll = true }
                    .tint(.red)
                    .disabled(labels.isEmpty)
            }
            Spacer()
            printAllButton(printable)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
    }

    private func printAllButton(_ printable: [UUID]) -> some View {
        let enabled = session.canPrint && !printable.isEmpty
        return Button {
            Task { await queue.printAll(session: session, settings: settings, in: context) }
        } label: {
            ActionCapsule(style: queue.isRunning || enabled ? .primary : .disabled) {
                if queue.isRunning {
                    let progress = queue.progress(printable: printable)
                    ProgressView().controlSize(.small).tint(.white)
                    Text(QueueText.progress(n: progress.n, total: progress.total)).monospacedDigit()
                } else {
                    Image(systemName: "printer")
                    Text(QueueText.printAll(count: printable.count))
                }
            }
        }
        .disabled(!enabled)
    }

    private func canPrint(_ label: QueuedLabel) -> Bool {
        TextRenderer.canPrint(label.doc, spec: LabelSpec(lengthMM: label.lengthMM), cal: settings.calibration)
    }

    // MARK: Row

    private func row(_ row: QueueRow) -> some View {
        let r = TextRenderer.render(row.doc, spec: LabelSpec(lengthMM: row.lengthMM), cal: settings.calibration)
        let mm = CGFloat(PhysicalScale.pointsPerMM(model: PhysicalScale.currentModel, screenScale: Double(displayScale)))
        let phase = queue.phase(of: row.id)
        let canPrint = session.canPrint && r.canPrint
        return Button { onPick(row.doc) } label: {
            VStack(spacing: 6) {
                LabelPreview(canvas: r.preview, lengthMM: row.lengthMM, pointsPerMM: mm, overflow: !r.fits)
                    .overlay {
                        if let phase {
                            PrintOverlay(phase: phase, cornerRadius: 1.5 * mm).transition(.opacity)
                        }
                    }
                    .animation(.easeInOut(duration: 0.35), value: phase == nil)
                if !r.fits {
                    Text("Nevejde se, uprav ho").font(.footnote.weight(.semibold)).foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(row.text)
        .accessibilityValue(phase == .printing ? "Tisknu" : phase == .done ? "Vytištěno" : r.fits ? "" : "Nevejde se, uprav ho")
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if phase == nil {
                // Never disabled, so it swipes just like delete; grey only says it can't print now.
                Button {
                    guard canPrint else { return refusePrint() }
                    Task { await queue.printOne(row.id, session: session, settings: settings, in: context) }
                } label: {
                    Label("Tisk", systemImage: "printer")
                }
                .tint(canPrint ? Color.accentColor : Color.gray)
            }
        }
        .swipeActions(edge: .trailing) {
            if phase == nil {
                Button(role: .destructive) {
                    run { try QueueStore.delete(row.id, in: context) }
                } label: {
                    Label("Smazat", systemImage: "trash")
                }
            }
        }
    }

    /// The status bar below the list says why; a printer that wasn't found is searched for again.
    private func refusePrint() {
        refusedCount += 1
        if case .notFound = session.state { session.retry() }
    }

    private func run(_ op: () throws -> Void) {
        do { try op() } catch { print("[STITKY] queue: \(error)") }
    }
}
