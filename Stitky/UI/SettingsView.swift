import SwiftUI
import SwiftData

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession
    @Environment(\.dismiss) private var dismiss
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
                Section("Sytost") {
                    Picker("Sytost", selection: $settings.density) {
                        Text("Light").tag(Density.light)
                        Text("Medium").tag(Density.medium)
                        Text("Thick").tag(Density.thick)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Section("Štítek") {
                    LabeledContent("Rozměr", value: "\(settings.spec.lengthMM) × 14 mm")
                }

                Section {
                    Stepper(value: $settings.calibration.feedShift, in: -40...40) {
                        Text("Posun délky ") + Text("\(signed(settings.calibration.feedShift)) bodů").foregroundStyle(.secondary)
                    }
                    Stepper(value: $settings.calibration.acrossShift, in: -16...16) {
                        Text("Posun napříč ") + Text("\(signed(settings.calibration.acrossShift)) px").foregroundStyle(.secondary)
                    }
                    Button("Vytisknout testovací vzor") {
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
                    Button("Obnovit výchozí kalibraci") { settings.resetCalibration() }
                } header: {
                    Text("Kalibrace")
                } footer: {
                    Text(connected
                         ? "Když text na papíře nesedí s náhledem, vytiskni vzor a dolaď posuny. 8 bodů = 1 mm."
                         : "Testovací vzor jde vytisknout jen s připojenou tiskárnou.")
                }

                Section {
                    if let name = session.knownPrinterName {
                        LabeledContent(name) {
                            if connected {
                                Text([session.model, session.firmware.map { "fw \($0)" }]
                                    .compactMap { $0 }.joined(separator: " · "))
                            } else {
                                Text("Nepřipojeno").foregroundStyle(.orange)
                            }
                        }
                        if connected,
                           let b = StatusText.settingsBattery(percent: session.battery, charging: session.charging) {
                            LabeledContent("Baterie") {
                                Text(b.text)
                                    .monospacedDigit()
                                    .foregroundStyle(b.badge?.color ?? .primary)
                            }
                        }
                        if connected {
                            autoOffRow
                        }
                        if let serial = settings.printerSerial {
                            LabeledContent("ID zařízení") {
                                Text(serial)
                                    .font(.body.monospaced())
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                        }
                        if let key = session.counterKey {
                            let status = LabelCounter.status(rolls: rolls, tallies: tallies, printerKey: key)
                            if let status {
                                LabeledContent("Štítky") {
                                    Text(CounterText.settings(status))
                                        .monospacedDigit()
                                        .foregroundStyle(color(status.level))
                                }
                            }
                            Button(status == nil ? "Nastavit roli…" : "Nová role…") {
                                draft = status.map { String($0.total) } ?? ""
                                showNewRoll = true
                            }
                            .disabled(!connected)
                        }
                        Button("Zapomenout tiskárnu", role: .destructive) { session.forget() }
                    } else {
                        Text("Žádná tiskárna").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Tiskárna")
                } footer: {
                    if !connected, session.knownPrinterName != nil, session.counterKey != nil {
                        Text("Novou roli jde nastavit jen s připojenou tiskárnou.")
                    }
                }

                Section {
                    Toggle("Simulovat tisk", isOn: $settings.simulatePrint)
                        .tint(.orange)
                } header: {
                    Text("Vývojář")
                } footer: {
                    Text("Tiskárna se připojí a zkontroluje stav (víko, papír), ale štítek se nevytiskne. Tisk skončí úspěchem a zapíše se do historie. Platí i pro testovací vzor.")
                }
            }
            .alert("Nová role", isPresented: $showNewRoll) {
                TextField("Počet štítků", text: $draft)
                    .keyboardType(.numberPad)
                Button("Zrušit", role: .cancel) {}
                Button("Uložit") {
                    if let key = session.counterKey, let total = RollInput.value(draft) {
                        CounterRecorder.startRoll(printerKey: key, total: total, in: modelContext)
                    }
                }
                .disabled(RollInput.value(draft) == nil)
            } message: {
                Text("Kolik štítků je v nové roli?")
            }
            .alert("Automatické vypnutí se nepodařilo nastavit", isPresented: $showAutoOffError) {
                Button("OK") {}
            }
            .onChange(of: draft) { _, new in
                let clean = RollInput.sanitize(new)
                if clean != new { draft = clean }
            }
            .navigationTitle("Nastavení")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hotovo") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .onAppear { session.refreshBattery() }
    }

    private var autoOffRow: some View {
        let disabled = session.autoOff == nil || session.savingAutoOff || session.busy
        return LabeledContent("Automatické vypnutí") {
            Menu {
                Picker("Automatické vypnutí", selection: Binding(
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
