import SwiftData
import SwiftUI

/// Printed labels, newest first. Tap loads a label into the editor; swipe right prints it
/// straight away, swipe left deletes it;
/// "Delete all" deletes everything after confirmation (no undo, synced via iCloud).
struct HistoryView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession
    let onPick: (HistoryLabel) -> Void

    @Query(sort: \HistoryLabel.lastPrinted, order: .reverse) private var labels: [HistoryLabel]
    @Environment(\.modelContext) private var context
    @Environment(\.displayScale) private var displayScale
    @State private var confirmDeleteAll = false
    /// Print swipes that couldn't print; triggers the haptic.
    @State private var refusedCount = 0
    @StateObject private var quickPrint = QuickPrint()

    var body: some View {
        let shown = HistoryStore.forDisplay(labels)
        NavigationStack {
            Group {
                if shown.isEmpty {
                    ContentUnavailableView("Nothing yet", systemImage: "clock.arrow.circlepath",
                                           description: Text("Every label you print shows up here. Tap one to load it back into the editor."))
                } else {
                    List(shown) { label in
                        row(label)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .animation(.default, value: shown.map(\.persistentModelID))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) { StatusBar(settings: settings, session: session) }
            .background(Color(.systemGroupedBackground))
            .sensoryFeedback(.success, trigger: quickPrint.printedCount)
            .sensoryFeedback(.warning, trigger: refusedCount)
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Delete all") { confirmDeleteAll = true }
                        .tint(.red)
                        .disabled(shown.isEmpty)
                }
            }
            .alert("Delete all history?", isPresented: $confirmDeleteAll) {
                Button("Cancel", role: .cancel) {}
                Button("Delete all", role: .destructive) {
                    run { try HistoryStore.deleteAll(in: context) }
                }
            } message: {
                Text(HistoryText.deleteAllMessage(count: shown.count))
            }
        }
    }

    private func row(_ label: HistoryLabel) -> some View {
        let r = TextRenderer.render(label.doc, spec: LabelSpec(lengthMM: label.lengthMM), cal: settings.calibration)
        let mm = CGFloat(PhysicalScale.pointsPerMM(model: PhysicalScale.currentModel, screenScale: Double(displayScale)))
        let phase = quickPrint.phase(of: label)
        let canPrint = session.canPrint && !quickPrint.isActive && r.canPrint
        return Button { onPick(label) } label: {
            LabelPreview(canvas: r.preview, lengthMM: label.lengthMM, pointsPerMM: mm)
                .overlay {
                    if let phase {
                        PrintOverlay(phase: phase, cornerRadius: 1.5 * mm).transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.35), value: phase == nil)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label.text)
        .accessibilityValue(phase == .printing ? "Printing" : phase == .done ? "Printed" : "")
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            // Never disabled, so it swipes just like delete; grey only says it can't print now.
            Button {
                guard canPrint else { return refusePrint() }
                Task { await quickPrint.print(label, session: session, settings: settings, in: context) }
            } label: {
                Label("Print", systemImage: "printer")
            }
            .tint(canPrint ? Color.accentColor : Color.gray)
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                run { try HistoryStore.delete(label, in: context) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    /// The status bar below the list says why; a printer that wasn't found is searched for again.
    private func refusePrint() {
        refusedCount += 1
        if case .notFound = session.state { session.retry() }
    }

    private func run(_ op: () throws -> Void) {
        do { try op() } catch { print("[STITKY] history: \(error)") }
    }
}
