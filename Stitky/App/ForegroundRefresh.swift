import SwiftUI

/// Decides when returning to the app should re-read the battery: only after a real trip to the
/// background, not after Control Center or a system alert (inactive → active).
struct ForegroundRefresh {
    private var wasInBackground = false

    mutating func shouldRefresh(on phase: ScenePhase) -> Bool {
        switch phase {
        case .background:
            wasInBackground = true
            return false
        case .active:
            defer { wasInBackground = false }
            return wasInBackground
        default:
            return false
        }
    }
}
