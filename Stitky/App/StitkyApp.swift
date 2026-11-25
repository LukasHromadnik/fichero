import SwiftData
import SwiftUI

@main
struct StitkyApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var session: PrinterSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var foreground = ForegroundRefresh()
    private let history: ModelContainer
    #if DEBUG
    private let fake: FakePrinter?
    #endif

    init() {
        #if DEBUG
        let fake = FakeLaunch.printer()
        self.fake = fake
        let s = AppSettings(persistsPrinter: fake == nil)
        _settings = StateObject(wrappedValue: s)
        _session = StateObject(wrappedValue: PrinterSession(settings: s, link: fake))
        history = HistoryContainer.make(localStoreName: fake == nil ? nil : "Fake")
        #else
        let s = AppSettings()
        _settings = StateObject(wrappedValue: s)
        _session = StateObject(wrappedValue: PrinterSession(settings: s))
        history = HistoryContainer.make()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            MainView(settings: settings, session: session)
                .onOpenURL { FakeLaunch.handle($0, printer: fake) }
            #else
            MainView(settings: settings, session: session)
            #endif
        }
        .modelContainer(history)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.start() }
            if foreground.shouldRefresh(on: phase) { session.refreshBattery() }
        }
    }
}
