import SwiftData
import SwiftUI

/// Tabs: Print (editor + print button), Queue, History, Settings.
struct RootView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession

    private enum TabID { case print, queue, history, settings }

    @State private var tab = TabID.print
    @State private var picked: LabelDoc?
    /// Lives here, so that a run goes on when the user switches tabs.
    @StateObject private var queue = QueuePrinter()
    @State private var keepAlive = KeepAlive()
    @Query private var queued: [QueuedLabel]
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $tab) {
            MainView(settings: settings, session: session, picked: $picked)
                .tabItem { Label("Print", systemImage: "printer") }
                .tag(TabID.print)
            QueueView(settings: settings, session: session, queue: queue, onPick: pick)
                .tabItem { Label(String(localized: "queue.tab", defaultValue: "Queue"), systemImage: "tray") }
                .badge(queued.count)
                .tag(TabID.queue)
            HistoryView(settings: settings, session: session) { pick($0.doc) }
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                .tag(TabID.history)
            SettingsView(settings: settings, session: session)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(TabID.settings)
        }
        .onChange(of: queue.isRunning) { _, running in
            if running { keepAlive.begin() } else { keepAlive.end() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { queue.stop() }
        }
    }

    private func pick(_ doc: LabelDoc) {
        picked = doc
        tab = .print
    }
}

/// While the queue prints: the display stays on, and after leaving the app
/// the current label gets time to finish.
@MainActor
private final class KeepAlive {
    private var task = UIBackgroundTaskIdentifier.invalid

    func begin() {
        UIApplication.shared.isIdleTimerDisabled = true
        task = UIApplication.shared.beginBackgroundTask { [weak self] in self?.endTask() }
    }

    func end() {
        UIApplication.shared.isIdleTimerDisabled = false
        endTask()
    }

    private func endTask() {
        guard task != .invalid else { return }
        UIApplication.shared.endBackgroundTask(task)
        task = .invalid
    }
}
