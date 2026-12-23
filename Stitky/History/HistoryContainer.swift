import Foundation
import SwiftData

/// Builds the history store. Never fails: CloudKit → local only → in-memory, so printing always works.
enum HistoryContainer {
    static let cloudKitID = "iCloud.cz.hromadnik.stitky"

    /// `localStoreName` non-nil: only a separate local, non-iCloud store file (fake-printer mode).
    static func make(localStoreName: String? = nil) -> ModelContainer {
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        var configs: [ModelConfiguration] = []
        if let name = localStoreName {
            let dir = URL.applicationSupportDirectory
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            configs.append(ModelConfiguration(name, url: dir.appending(path: "\(name).store"), cloudKitDatabase: .none))
        } else if !isTesting {
            configs.append(ModelConfiguration(cloudKitDatabase: .private(cloudKitID)))
            configs.append(ModelConfiguration(cloudKitDatabase: .none))
        }
        for config in configs {
            do {
                return try ModelContainer(for: HistoryLabel.self, LabelRoll.self, RollTally.self, QueuedLabel.self, configurations: config)
            } catch {
                print("[STITKY] history container: \(error)")
            }
        }
        // In-memory without CloudKit cannot fail for a valid model.
        return try! ModelContainer(for: HistoryLabel.self, LabelRoll.self, RollTally.self, QueuedLabel.self,
                                   configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }
}
