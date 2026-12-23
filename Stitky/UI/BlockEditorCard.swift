import SwiftUI
import UIKit

/// Text blocks of the label: "Automatic" switch, one row per block, controls of the selected
/// block (also while typing), "Add text" and "Clear all". Every edit goes through `LabelDoc` ops.
struct BlockEditorCard: View {
    @Binding var doc: LabelDoc
    @Binding var selection: Int
    /// Keyboard is open: some block field has focus (always the selected one).
    @Binding var editing: Bool
    /// Displayed cap height per block id (computed by the auto layout).
    let layout: [UUID: Double]
    let box: CGRect
    let onClear: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    private static let nudgeStep = 4

    var body: some View {
        VStack(spacing: 0) {
            autoRow
            Divider()
            ForEach(Array(doc.blocks.enumerated()), id: \.element.id) { i, block in
                blockRow(i, block)
                Divider().padding(.leading, 16)
            }
            footer
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: Auto switch

    private var autoRow: some View {
        Toggle(isOn: Binding(get: { doc.auto }, set: { doc.setAuto($0, box: box) })) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Automatic").font(.body.weight(.semibold))
                Text(doc.auto ? "Text sizes adapt to the label" : "Off – you set size and position")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .tint(.green)
        .padding(.vertical, 10).padding(.leading, 16).padding(.trailing, 12)
    }

    // MARK: Block row

    private func blockRow(_ i: Int, _ block: TextBlock) -> some View {
        let selected = i == selection
        let cap = displayedCap(block)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                BlockTextField(
                    text: block.text,
                    placeholder: i == 0 ? String(localized: "Type label text…") : String(localized: "More text…"),
                    font: Self.font(first: i == 0),
                    isFocused: editing && selected,
                    onChange: { typed(block.id, $0) },
                    onReturn: { insert(after: block.id) },
                    onDeleteWhenEmpty: { deleteEmpty(block.id) },
                    onFocus: { focused(block.id) },
                    onBlur: { blurred(block.id) },
                    onDone: { editing = false })
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .accessibilityLabel("Text \(i + 1)")
                Text(cap.map(Self.format) ?? "–")
                    .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
            }
            .padding(.vertical, 8).padding(.leading, 16).padding(.trailing, 12)
            // Behind the field, so taps on the field itself stay with UIKit (caret, selection)
            // and select the block through onFocus.
            .background(Color.clear.contentShape(Rectangle()).onTapGesture { selection = i })
            if selected && isEnabled {
                controls(block, cap: cap)
            }
        }
        .background(selected ? Color.accentColor.opacity(0.04) : Color.clear)
        .id(block.id)  // scroll target for MainView.revealSelected (row incl. controls)
    }

    private func controls(_ block: TextBlock, cap: Double?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                label(String(localized: "size.text", defaultValue: "Size"))
                HStack(spacing: 0) {
                    stepButton("minus", "Smaller", disabled: (cap ?? 0) <= 2) { doc.stepSize(block.id, by: -1, box: box) }
                    Text(cap.map(Self.format) ?? "–")
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .frame(width: 64)
                    stepButton("plus", "Larger", disabled: (cap ?? 0) >= 10) { doc.stepSize(block.id, by: 1, box: box) }
                }
                .background(Color(.systemGroupedBackground), in: RoundedRectangle(cornerRadius: 9))
                Spacer(minLength: 0)
                Button { remove(block.id) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 34, height: 34)
                        .background(Color.red.opacity(0.12), in: Circle())
                }
                .tint(.red)
                .accessibilityLabel("Delete this text")
            }
            HStack(spacing: 12) {
                label(String(localized: "Position"))
                AnchorGrid(current: doc.auto ? nil : (block.h, block.v)) { h, v in
                    doc.setAnchor(block.id, h: h, v: v, box: box)
                }
                Arrows { dx, dy in
                    doc.nudge(block.id, dx: dx * Self.nudgeStep, dy: dy * Self.nudgeStep, box: box)
                }
            }
        }
        .padding(.top, 4).padding(.horizontal, 16).padding(.bottom, 14)
    }

    private func label(_ s: String) -> some View {
        Text(s).font(.subheadline).foregroundStyle(.secondary).frame(width: 64, alignment: .leading)
    }

    private func stepButton(_ icon: String, _ a11y: LocalizedStringKey, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 44, height: 34)
        }
        .disabled(disabled)
        .accessibilityLabel(a11y)
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Button {
                selection = doc.insertBlock(after: doc.blocks.count - 1, box: box)
                editing = true
            } label: {
                Label("Add text", systemImage: "plus")
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
                    .padding(.horizontal, 8)
            }
            Spacer()
            Button(action: onClear) {
                Label("Clear all", systemImage: "trash")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(Color.red.opacity(0.12), in: Capsule())
            }
            .tint(.red)
            .accessibilityLabel("Clear the whole label")
        }
        .padding(.vertical, 4).padding(.horizontal, 8)
    }

    // MARK: Actions (blocks are addressed by id; indices shift as blocks come and go)

    private func index(_ id: UUID) -> Int? { doc.blocks.firstIndex { $0.id == id } }

    private func typed(_ id: UUID, _ text: String) {
        guard let i = index(id) else { return }
        let last = doc.applyTyped(text, at: i, box: box)
        if last != i { selection = last }
    }

    private func insert(after id: UUID) {
        guard let i = index(id) else { return }
        selection = doc.insertBlock(after: i, box: box)
        editing = true
    }

    private func deleteEmpty(_ id: UUID) {
        guard let i = index(id), doc.blocks.count > 1 else { return }
        doc.removeBlock(at: i)
        selection = doc.clampedSelection(i - 1)
        editing = true
    }

    private func remove(_ id: UUID) {
        guard let i = index(id) else { return }
        doc.removeBlock(at: i)
        selection = doc.clampedSelection(i - 1)
    }

    private func focused(_ id: UUID) {
        guard let i = index(id) else { return }
        selection = i
        editing = true
    }

    private func blurred(_ id: UUID) {
        guard doc.blocks.indices.contains(selection), doc.blocks[selection].id == id else { return }
        editing = false
    }

    // MARK: Helpers

    private func displayedCap(_ block: TextBlock) -> Double? {
        if let cap = layout[block.id] { return cap }
        return doc.auto ? nil : block.capMM
    }

    /// "4 mm", "4.5 mm"; number format as set in the system.
    static func format(_ mm: Double) -> String {
        Measurement(value: mm, unit: UnitLength.millimeters).formatted(
            .measurement(width: .abbreviated, usage: .asProvided,
                         numberFormatStyle: .number.precision(.fractionLength(0...1))))
    }

    private static func font(first: Bool) -> UIFont {
        // Default-size points of .title3 / .body, scaled with Dynamic Type.
        let style: UIFont.TextStyle = first ? .title3 : .body
        let font = UIFont.systemFont(ofSize: first ? 20 : 17, weight: first ? .semibold : .medium)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
    }
}

/// 3 × 3 anchor picker; `current` nil (auto) highlights nothing.
private struct AnchorGrid: View {
    let current: (HAnchor, VAnchor)?
    let pick: (HAnchor, VAnchor) -> Void

    private static let hName: [HAnchor: String] = [
        .leading: String(localized: "left"), .center: String(localized: "center"), .trailing: String(localized: "right"),
    ]
    private static let vName: [VAnchor: String] = [
        .top: String(localized: "top"), .middle: String(localized: "middle"), .bottom: String(localized: "bottom"),
    ]

    var body: some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            ForEach(VAnchor.allCases, id: \.self) { v in
                GridRow {
                    ForEach(HAnchor.allCases, id: \.self) { h in
                        cell(h, v)
                    }
                }
            }
        }
        .padding(3)
        .frame(width: 96)
        .background(Color(.systemGroupedBackground), in: RoundedRectangle(cornerRadius: 9))
    }

    private func cell(_ h: HAnchor, _ v: VAnchor) -> some View {
        let on = current.map { $0 == h && $1 == v } ?? false
        return Button { pick(h, v) } label: {
            RoundedRectangle(cornerRadius: 2)
                .fill(on ? Color.white : Color(.systemGray3))
                .frame(width: 8, height: 8)
                .frame(maxWidth: .infinity, minHeight: 28)
                .background(on ? Color.accentColor : Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Anchor \(Self.vName[v]!) \(Self.hName[h]!)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// ▲◀▶▼ nudge pad; the callback gets the direction (-1/0/1 per axis).
private struct Arrows: View {
    let nudge: (Int, Int) -> Void

    var body: some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                arrow("chevron.up", "Move up") { nudge(0, -1) }
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
            }
            GridRow {
                arrow("chevron.left", "Move left") { nudge(-1, 0) }
                Text(0.5.formatted()).font(.system(size: 10)).foregroundStyle(.secondary)
                arrow("chevron.right", "Move right") { nudge(1, 0) }
            }
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                arrow("chevron.down", "Move down") { nudge(0, 1) }
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
            }
        }
        .frame(width: 108)
    }

    private func arrow(_ icon: String, _ a11y: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(Color(.systemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .accessibilityLabel(a11y)
    }
}
