import SwiftUI

@main
struct StitkyApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var session: PrinterSession

    init() {
        let s = AppSettings()
        _settings = StateObject(wrappedValue: s)
        _session = StateObject(wrappedValue: PrinterSession(settings: s))
    }

    var body: some Scene {
        WindowGroup {
            // TEMP (Task 5 device check) — replaced by MainView in Task 6.
            VStack(spacing: 16) {
                Text("\(String(describing: session.state))")
                Text("battery \(session.battery ?? -1) · \(session.model ?? "?") \(session.firmware ?? "?")")
                if let e = session.lastError { Text(e).foregroundStyle(.red) }
                Button("Tisk testovacího vzoru") {
                    Task { await session.print(TestPattern.render(spec: settings.spec, cal: settings.calibration)) }
                }
                .disabled(!session.canPrint)
            }
            .onAppear { session.start() }
        }
    }
}
