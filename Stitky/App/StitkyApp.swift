import SwiftData
import SwiftUI

@main
struct StitkyApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var session: PrinterSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var foreground = ForegroundRefresh()
    private let history: ModelContainer

    init() {
        let s = AppSettings()
        _settings = StateObject(wrappedValue: s)
        _session = StateObject(wrappedValue: PrinterSession(settings: s))
        history = HistoryContainer.make()
    }

    var body: some Scene {
        WindowGroup {
            MainView(settings: settings, session: session)
        }
        .modelContainer(history)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.start() }
            if foreground.shouldRefresh(on: phase) { session.refreshBattery() }
        }
    }
}
