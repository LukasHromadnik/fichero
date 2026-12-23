import SwiftData
import UIKit
import SwiftUI

struct MainView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession
    /// A label picked in the History tab, waiting to be loaded into the editor.
    @Binding var picked: LabelDoc?

    @AppStorage("labelDoc") private var docJSON = ""
    /// Pre-blocks plain text; read once to migrate into `docJSON`, then cleared.
    @AppStorage("text") private var legacyText = ""
    @State private var doc = LabelDoc.empty()
    @State private var loaded = false
    @State private var selection = 0
    @State private var editing = false
    @Environment(\.modelContext) private var modelContext
    @State private var printedFlash = false
    @State private var printedCount = 0
    /// Labels added to the queue; triggers the haptic.
    @State private var queuedCount = 0
    @State private var queueFailed = false
    @Environment(\.displayScale) private var displayScale

    private var box: CGRect { TextRenderer.box(spec: settings.spec, cal: settings.calibration) }

    private var result: RenderResult {
        TextRenderer.render(doc, spec: settings.spec, cal: settings.calibration)
    }

    /// This tab's own kind of print. While the queue prints, the editor stays usable.
    private var printing: Bool { session.busy && !session.batchActive }

    var body: some View {
        let r = result
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(r)
                    infoCard
                    previewCard(r)
                    editor
                    note(r)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            // Typing keeps the block controls open; keep them above the print button (spec 1.4).
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                revealSelected(proxy)
            }
            .onChange(of: selection) { revealSelected(proxy) }
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Like the tab bar, the status hides behind the keyboard; above it, it would push the print button off screen.
            StatusBar(settings: settings, session: session, showsStatus: !editing)
        }
        .sensoryFeedback(.success, trigger: printedCount)
        .sensoryFeedback(.success, trigger: queuedCount)
        .alert("Couldn’t add the label to the queue", isPresented: $queueFailed) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: picked) {
            guard let new = picked else { return }
            setDoc(new)
            selection = 0
            editing = false
            picked = nil
        }
        // Leaving the tab closes the keyboard; it shouldn't pop up again on return.
        .onDisappear { editing = false }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            setDoc(LabelDoc.restore(json: docJSON, legacyText: legacyText))
            save()
            editing = true
        }
        .onChange(of: doc) {
            selection = doc.clampedSelection(selection)
            save()
        }
    }

    /// Scrolls the selected block row with its controls into view while the keyboard is open,
    /// only as far as needed (`anchor: nil`; spec 1.4). Deferred: a block inserted in this
    /// update isn't laid out yet.
    private func revealSelected(_ proxy: ScrollViewProxy) {
        guard editing else { return }
        DispatchQueue.main.async {
            guard editing, doc.blocks.indices.contains(selection) else { return }
            withAnimation { proxy.scrollTo(doc.blocks[selection].id, anchor: nil) }
        }
    }

    /// Once the doc is stored, the legacy text is dropped so a later decode failure can't bring it back.
    private func save() {
        docJSON = doc.json
        if !docJSON.isEmpty && !legacyText.isEmpty { legacyText = "" }
    }

    /// Editing ops need at least one block; a stored doc with `blocks: []` starts empty.
    private func setDoc(_ new: LabelDoc) {
        doc = new.blocks.isEmpty ? .empty() : new
        selection = doc.clampedSelection(selection)
    }

    // MARK: Header

    private func header(_ r: RenderResult) -> some View {
        HStack(spacing: 10) {
            Spacer()
            queueButton(r)
            printButton(r)
        }
    }

    @ViewBuilder private var infoCard: some View {
        switch session.state {
        case .bluetoothOff:
            InfoCard(icon: "antenna.radiowaves.left.and.right.slash", tint: .red,
                     title: "Turn on Bluetooth",
                     detail: "Control Center → Bluetooth icon. Once it’s on, the app connects to the printer by itself.")
        case .unauthorized:
            InfoCard(icon: "lock", tint: .red,
                     title: "Allow Bluetooth access",
                     detail: "The app can’t connect to the printer without it. Settings → Fichero Labels → Bluetooth.",
                     action: ("Open Settings", {
                         if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                     }))
        case .searching where session.isFirstLaunch:
            InfoCard(icon: "printer", tint: .accentColor,
                     title: "Turn on your Fichero printer",
                     detail: "Hold the button on the printer until it lights up. The app finds it and connects by itself, next time too.")
        default:
            EmptyView()
        }
    }

    // MARK: Preview + editor

    private func previewCard(_ r: RenderResult) -> some View {
        VStack(spacing: 10) {
            LabelPreview(canvas: r.preview,
                         lengthMM: settings.spec.lengthMM,
                         pointsPerMM: CGFloat(PhysicalScale.pointsPerMM(model: PhysicalScale.currentModel,
                                                                        screenScale: Double(displayScale))),
                         overflow: !r.fits && !r.isEmpty,
                         placeholder: r.isEmpty ? String(localized: "Empty label") : nil,
                         highlight: printing ? nil : r.blockRects[doc.blocks[doc.clampedSelection(selection)].id])
                .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    private var editor: some View {
        BlockEditorCard(doc: $doc, selection: $selection, editing: $editing,
                        layout: Dictionary(BlockLayout.compute(doc, box: box).blocks.map { ($0.id, $0.capMM) },
                                           uniquingKeysWith: { a, _ in a }),
                        box: box,
                        onClear: clearText)
            .disabled(printing)
            .opacity(printing ? 0.55 : 1)
    }

    /// Single place deciding what clearing does (spec: may change later).
    private func clearText() {
        doc.clear()
        selection = 0
        editing = true
    }

    @ViewBuilder private func note(_ r: RenderResult) -> some View {
        if !r.fits && !r.isEmpty {
            Text(EditorText.overflow(doc))
                .font(.subheadline).foregroundStyle(.red).padding(.horizontal, 4)
        } else if printing {
            footnote("Text and settings can’t be changed while printing")
        } else if printedFlash {
            footnote("Your text stays – print again, or clear it with the trash button")
        } else if case .notFound = session.state {
            footnote("Turn on the printer – the app connects by itself. Tap the status below to retry now.")
        } else if r.isEmpty {
            footnote("Return = new, smaller text below this one")
        } else if !doc.auto {
            footnote("Manual layout. Turn on Automatic to fit sizes to the label again.")
        }
    }

    private func footnote(_ s: LocalizedStringKey) -> some View {
        Text(s).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
    }

    // MARK: Buttons

    /// Works without a printer and also while something prints.
    private func queueButton(_ r: RenderResult) -> some View {
        Button {
            editing = false
            do {
                try QueueStore.add(doc, lengthMM: settings.spec.lengthMM, in: modelContext)
                queuedCount += 1
            } catch {
                print("[STITKY] queue add: \(error)")
                queueFailed = true
            }
        } label: {
            ActionCapsule(style: r.canPrint ? .secondary : .disabled) {
                Image(systemName: "tray")
                Text(String(localized: "queue.add", defaultValue: "Queue"))
            }
        }
        .disabled(!r.canPrint)
    }

    @ViewBuilder private func printButton(_ r: RenderResult) -> some View {
        let enabled = session.canPrint && r.canPrint && !printedFlash
        Button {
            editing = false
            Task {
                let simulated = settings.simulatePrint
                let key = session.counterKey
                if await session.print(r.bitmap) {
                    do {
                        try HistoryStore.record(doc, lengthMM: settings.spec.lengthMM, in: modelContext)
                    } catch {
                        print("[STITKY] history record: \(error)")
                    }
                    CounterRecorder.printed(printerKey: key, deviceID: settings.deviceID,
                                            simulated: simulated, in: modelContext)
                    printedCount += 1
                    printedFlash = true
                    try? await Task.sleep(for: .seconds(1.5))
                    printedFlash = false
                }
            }
        } label: {
            ActionCapsule(style: printedFlash ? .success : enabled || printing ? .primary : .disabled) {
                if printing {
                    ProgressView().controlSize(.small).tint(.white)
                    Text("Printing…")
                } else if printedFlash {
                    Image(systemName: "checkmark")
                    Text("Printed")
                } else {
                    Image(systemName: "printer")
                    Text("Print")
                }
            }
        }
        .disabled(!enabled)
    }
}

// MARK: - Pieces

struct StatusPill: View {
    @ObservedObject var session: PrinterSession
    @Query private var rolls: [LabelRoll]
    @Query private var tallies: [RollTally]

    var body: some View {
        Group {
            switch session.state {
            case .searching:
                pill { ProgressView().controlSize(.mini); Text("Looking for printer…").fontWeight(.semibold) }
            case .connecting:
                pill {
                    ProgressView().controlSize(.mini)
                    Text(session.knownPrinterName.map { "Connecting to \($0)…" } ?? "Connecting to printer…").fontWeight(.semibold)
                }
            case .ready(let name):
                let displayName = StatusText.displayName(name)
                let battery = BatteryBadge.of(percent: session.battery, charging: session.charging)
                let labels = session.counterKey.flatMap {
                    LabelCounter.status(rolls: rolls, tallies: tallies, printerKey: $0)
                }
                pill {
                    ReadyPillContent(name: displayName, battery: battery, labels: labels?.level)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(StatusText.pillAccessibility(
                    name: displayName, percent: session.battery, battery: battery, labels: labels))
            case .notFound:
                Button { session.retry() } label: {
                    pill {
                        dot(.orange)
                        Text("Printer not found").fontWeight(.semibold).foregroundStyle(.primary)
                        Image(systemName: "arrow.clockwise")
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Printer not found, try again")
                .accessibilityAddTraits(.isButton)
            case .bluetoothOff:
                pill { dot(.red); Text("Bluetooth is off").fontWeight(.semibold) }
            case .unauthorized:
                pill { dot(.red); Text("No Bluetooth access").fontWeight(.semibold) }
            }
        }
        .lineLimit(1)
    }

    private func dot(_ c: Color) -> some View { Circle().fill(c).frame(width: 8, height: 8) }

    private func pill<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 8, content: content)
            .font(.subheadline)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .floatingCapsule()
    }
}

/// Connected-state pill content: green dot, name and warning icons (battery first, then labels).
struct ReadyPillContent: View {
    let name: String
    let battery: BatteryBadge?
    let labels: CounterLevel?

    var body: some View {
        Circle().fill(Color.green).frame(width: 8, height: 8)
        Text(name).fontWeight(.semibold)
        if let battery {
            Image(systemName: battery.symbol).foregroundStyle(battery.color)
        }
        if let labels, labels != .normal {
            Image(systemName: "tag.fill").foregroundStyle(labels == .critical ? Color.red : Color.orange)
        }
    }
}

#Preview("Pill – connected") {
    let cases: [(BatteryBadge?, CounterLevel?)] = [
        (nil, nil), (.low, nil), (.critical, nil), (.charging, nil),
        (nil, .low), (nil, .critical), (.low, .critical), (.charging, .low),
    ]
    VStack(spacing: 12) {
        ForEach(cases.indices, id: \.self) { i in
            HStack(spacing: 8) { ReadyPillContent(name: "FICHERO_5836", battery: cases[i].0, labels: cases[i].1) }
                .lineLimit(1)
                .font(.subheadline)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Color(.secondarySystemGroupedBackground), in: Capsule())
        }
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}

struct InfoCard: View {
    let icon: String
    let tint: Color
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var action: (LocalizedStringKey, () -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 44, height: 44)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let action {
                Button(action.0, action: action.1)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(.white)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

/// Floats above the tabs on every screen: print notices (where printing happens) and the printer status.
/// No background of its own, so the content scrolls behind it.
struct StatusBar: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession
    var showsNotices = true
    var showsStatus = true

    var body: some View {
        VStack(spacing: 0) {
            if showsNotices { PrintNotices(settings: settings, session: session) }
            if showsStatus {
                StatusPill(session: session)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private extension View {
    /// Same look as the floating tab bar: glass where the system has it, blur elsewhere.
    @ViewBuilder func floatingCapsule() -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular, in: Capsule())
        } else {
            background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
        }
    }
}

/// The last print error and the test-mode notice; empty when there is neither.
struct PrintNotices: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession

    var body: some View {
        let error = session.busy ? nil : session.lastError
        if error != nil || settings.simulatePrint {
            VStack(spacing: 10) {
                if let e = error {
                    ErrorBanner(message: e)
                }
                if settings.simulatePrint {
                    Label("Test mode · no label will be printed", systemImage: "flask")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
                            ? .systemOrange
                            : UIColor(red: 0.54, green: 0.29, blue: 0, alpha: 1) }))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color.orange.opacity(0.15), in: Capsule())
                        .background(Color(.systemGroupedBackground), in: Capsule())
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }
}

struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle").foregroundStyle(.red)
            (Text(message).bold() + Text(verbatim: StatusText.hint(for: message).map { " – \($0)" } ?? ""))
                .font(.subheadline)
                .foregroundStyle(Color(red: 0.56, green: 0.12, blue: 0.08))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        // Opaque under the tint: content scrolls behind the banner.
        .background(Color(.systemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
