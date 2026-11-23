import SwiftData
import SwiftUI

/// Printed labels, newest first. Tap loads a label into the editor; swipe deletes one;
/// "Smazat vše" deletes everything after confirmation (no undo, synced via iCloud).
struct HistoryView: View {
    let calibration: Calibration
    let onPick: (HistoryLabel) -> Void

    @Query(sort: \HistoryLabel.lastPrinted, order: .reverse) private var labels: [HistoryLabel]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @State private var confirmDeleteAll = false

    var body: some View {
        let shown = HistoryStore.forDisplay(labels)
        NavigationStack {
            Group {
                if shown.isEmpty {
                    ContentUnavailableView("Zatím nic", systemImage: "clock.arrow.circlepath",
                                           description: Text("Každý vytištěný štítek se tu objeví. Ťuknutím ho pak vrátíš do editoru."))
                } else {
                    List(shown) { label in
                        row(label)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Historie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Smazat vše") { confirmDeleteAll = true }
                        .tint(.red)
                        .disabled(shown.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Hotovo") { dismiss() }.fontWeight(.semibold)
                }
            }
            .alert("Smazat celou historii?", isPresented: $confirmDeleteAll) {
                Button("Zrušit", role: .cancel) {}
                Button("Smazat vše", role: .destructive) {
                    run { try HistoryStore.deleteAll(in: context) }
                }
            } message: {
                Text(HistoryText.deleteAllMessage(count: shown.count))
            }
        }
    }

    private func row(_ label: HistoryLabel) -> some View {
        let r = TextRenderer.render(label.text, spec: LabelSpec(lengthMM: label.lengthMM), cal: calibration)
        let mm = CGFloat(PhysicalScale.pointsPerMM(model: PhysicalScale.currentModel, screenScale: Double(displayScale)))
        return Button { onPick(label) } label: {
            LabelPreview(canvas: r.preview, lengthMM: label.lengthMM, pointsPerMM: mm)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label.text)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                run { try HistoryStore.delete(label, in: context) }
            } label: {
                Label("Smazat", systemImage: "trash")
            }
        }
    }

    private func run(_ op: () throws -> Void) {
        do { try op() } catch { print("[STITKY] history: \(error)") }
    }
}
