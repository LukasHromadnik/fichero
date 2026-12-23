import SwiftUI
import SwiftData

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession
    @Environment(\.modelContext) private var modelContext
    @Query private var rolls: [LabelRoll]
    @Query private var tallies: [RollTally]
    @State private var showNewRoll = false
    @State private var draft = ""
    @State private var showAutoOffError = false

    private var connected: Bool {
        if case .ready = session.state { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Density") {
                    Picker("Density", selection: $settings.density) {
                        Text("Light").tag(Density.light)
                        Text("Medium").tag(Density.medium)
                        Text("Thick").tag(Density.thick)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Section("Label") {
                    LabeledContent(String(localized: "size.label", defaultValue: "Size"), value: "\(settings.spec.lengthMM) × 14 mm")
                }

                Section {
                    Stepper(value: $settings.calibration.feedShift, in: -40...40) {
                        Text("Lengthwise shift ") + Text("\(signed(settings.calibration.feedShift)) dots").foregroundStyle(.secondary)
                    }
                    Stepper(value: $settings.calibration.acrossShift, in: -16...16) {
                        Text("Crosswise shift ") + Text("\(signed(settings.calibration.acrossShift)) px").foregroundStyle(.secondary)
                    }
                    Button("Print test pattern") {
                        Task {
                            let simulated = settings.simulatePrint
                            let key = session.counterKey
                            if await session.print(TestPattern.render(spec: settings.spec, cal: settings.calibration)) {
                                CounterRecorder.printed(printerKey: key, deviceID: settings.deviceID,
                                                        simulated: simulated, in: modelContext)
                            }
                        }
                    }
                    .disabled(!session.canPrint)
                    Button("Reset calibration") { settings.resetCalibration() }
                } header: {
                    Text("Calibration")
                } footer: {
                    Text(connected
                         ? "If the print doesn’t match the preview, print the pattern and adjust the shifts. 8 dots = 1 mm."
                         : "Connect the printer to print the test pattern.")
                }

                Section {
                    if let name = session.knownPrinterName {
                        LabeledContent(name) {
                            if connected {
                                Text([session.model, session.firmware.map { "fw \($0)" }]
                                    .compactMap { $0 }.joined(separator: " · "))
                            } else {
                                Text("Not connected").foregroundStyle(.orange)
                            }
                        }
                        if connected,
                           let b = StatusText.settingsBattery(percent: session.battery, charging: session.charging) {
                            LabeledContent("Battery") {
                                Text(b.text)
                                    .monospacedDigit()
                                    .foregroundStyle(b.badge?.color ?? .primary)
                            }
                        }
                        if connected {
                            autoOffRow
                        }
                        if let serial = settings.printerSerial {
                            LabeledContent("Device ID") {
                                Text(serial)
                                    .font(.body.monospaced())
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                        }
                        if let key = session.counterKey {
                            let status = LabelCounter.status(rolls: rolls, tallies: tallies, printerKey: key)
                            if let status {
                                LabeledContent("Labels") {
                                    Text(CounterText.settings(status))
                                        .monospacedDigit()
                                        .foregroundStyle(color(status.level))
                                }
                            }
                            Button(status == nil ? "Set up roll…" : "New roll…") {
                                draft = status.map { String($0.total) } ?? ""
                                showNewRoll = true
                            }
                            .disabled(!connected)
                        }
                        Button("Forget printer", role: .destructive) { session.forget() }
                    } else {
                        Text("No printer").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Printer")
                } footer: {
                    if !connected, session.knownPrinterName != nil, session.counterKey != nil {
                        Text("Connect the printer to set up a new roll.")
                    }
                }

                Section {
                    Toggle("Simulate printing", isOn: $settings.simulatePrint)
                        .tint(.orange)
                } header: {
                    Text("Developer")
                } footer: {
                    Text("The printer connects and checks its status (cover, paper), but no label is printed. The job succeeds and is saved to history. Also applies to the test pattern.")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                StatusBar(settings: settings, session: session, showsNotices: false)
            }
            .alert("New roll", isPresented: $showNewRoll) {
                TextField("Number of labels", text: $draft)
                    .keyboardType(.numberPad)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    if let key = session.counterKey, let total = RollInput.value(draft) {
                        CounterRecorder.startRoll(printerKey: key, total: total, in: modelContext)
                    }
                }
                .disabled(RollInput.value(draft) == nil)
            } message: {
                Text("How many labels are on the new roll?")
            }
            .alert("Couldn’t set auto power-off", isPresented: $showAutoOffError) {
                Button("OK") {}
            }
            .onChange(of: draft) { _, new in
                let clean = RollInput.sanitize(new)
                if clean != new { draft = clean }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { session.refreshBattery() }
    }

    private var autoOffRow: some View {
        let disabled = session.autoOff == nil || session.savingAutoOff || session.busy
        return LabeledContent("Auto power-off") {
            Menu {
                Picker("Auto power-off", selection: Binding(
                    get: { session.autoOff ?? -1 },
                    set: { minutes in
                        guard minutes != session.autoOff else { return }
                        Task { if !(await session.setAutoOff(minutes)) { showAutoOffError = true } }
                    }
                )) {
                    ForEach(AutoOffText.options(current: session.autoOff), id: \.self) { minutes in
                        Text(AutoOffText.label(minutes)).tag(minutes)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: 6) {
                    if session.savingAutoOff { ProgressView().controlSize(.mini) }
                    Text(AutoOffText.label(session.autoOff))
                        .foregroundStyle(disabled ? .tertiary : .secondary)
                    if !disabled {
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .tint(.secondary)
            .disabled(disabled)
        }
    }

    private func color(_ level: CounterLevel) -> Color {
        switch level {
        case .normal: return .primary
        case .low: return .orange
        case .critical: return .red
        }
    }

    private func signed(_ v: Int) -> String { v > 0 ? "+\(v)" : v < 0 ? "−\(-v)" : "0" }
}
