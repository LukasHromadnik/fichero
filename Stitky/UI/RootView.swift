import SwiftUI

/// Tabs: Tisk (editor + print button), Historie, Nastavení.
struct RootView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var session: PrinterSession

    private enum TabID { case print, history, settings }

    @State private var tab = TabID.print
    @State private var picked: LabelDoc?

    var body: some View {
        TabView(selection: $tab) {
            MainView(settings: settings, session: session, picked: $picked)
                .tabItem { Label("Tisk", systemImage: "printer") }
                .tag(TabID.print)
            HistoryView(settings: settings, session: session) { label in
                picked = label.doc
                tab = .print
            }
            .tabItem { Label("Historie", systemImage: "clock.arrow.circlepath") }
            .tag(TabID.history)
            SettingsView(settings: settings, session: session)
                .tabItem { Label("Nastavení", systemImage: "gearshape") }
                .tag(TabID.settings)
        }
    }
}
