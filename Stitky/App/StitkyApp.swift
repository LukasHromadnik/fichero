import SwiftUI

@main
struct StitkyApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var session: PrinterSession
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let s = AppSettings()
        _settings = StateObject(wrappedValue: s)
        _session = StateObject(wrappedValue: PrinterSession(settings: s))
    }

    var body: some Scene {
        WindowGroup {
            MainView(settings: settings, session: session)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.start() }
        }
    }
}
