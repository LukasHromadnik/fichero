import Foundation
import SwiftData

/// Builds the history store. Never fails: CloudKit → local only → in-memory, so printing always works.
enum HistoryContainer {
    static let cloudKitID = "iCloud.cz.hromadnik.stitky"

    static func make() -> ModelContainer {
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        var configs: [ModelConfiguration] = []
        if !isTesting {
            configs.append(ModelConfiguration(cloudKitDatabase: .private(cloudKitID)))
            configs.append(ModelConfiguration(cloudKitDatabase: .none))
        }
        for config in configs {
            do {
                return try ModelContainer(for: HistoryLabel.self, LabelRoll.self, RollTally.self, configurations: config)
            } catch {
                print("[STITKY] history container: \(error)")
            }
        }
        // In-memory without CloudKit cannot fail for a valid model.
        return try! ModelContainer(for: HistoryLabel.self, LabelRoll.self, RollTally.self,
                                   configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }
}
