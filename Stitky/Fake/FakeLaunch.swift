#if DEBUG
import Foundation

/// Turns the fake printer on from the `-fakePrinter <query>` launch argument
/// and drives it at runtime via `stitky://fake?<query>`.
@MainActor
enum FakeLaunch {
    /// `nil` without the `fakePrinter` argument; otherwise a fake printer with the query applied.
    static func printer(arguments: UserDefaults = .standard) -> FakePrinter? {
        guard let query = arguments.string(forKey: "fakePrinter") else { return nil }
        let printer = FakePrinter()
        print("[STITKY] fake printer on")
        printer.apply(query: query)
        return printer
    }

    /// Applies `stitky://fake?…` to the printer; any other URL, or no printer, does nothing.
    static func handle(_ url: URL, printer: FakePrinter?) {
        guard let printer, url.scheme == "stitky", url.host == "fake" else { return }
        printer.apply(query: url.query ?? "")
    }
}
#endif
