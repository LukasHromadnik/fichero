import Foundation
import SwiftData

enum CounterLevel: Equatable {
    case normal, low, critical

    static func of(remaining: Int, total: Int) -> CounterLevel {
        if remaining < 10 || remaining * 10 < total { return .critical }
        if remaining * 4 <= total { return .low }
        return .normal
    }
}

struct CounterStatus: Equatable {
    let remaining: Int
    let total: Int
    var level: CounterLevel { CounterLevel.of(remaining: remaining, total: total) }
}

@MainActor
enum LabelCounter {
    static func currentRoll(_ rolls: [LabelRoll], printerKey: String) -> LabelRoll? {
        rolls.filter { $0.printerKey == printerKey }.max {
            if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    static func status(rolls: [LabelRoll], tallies: [RollTally], printerKey: String) -> CounterStatus? {
        guard let roll = currentRoll(rolls, printerKey: printerKey) else { return nil }
        let used = tallies.filter { $0.rollID == roll.id }.reduce(0) { $0 + $1.count }
        return CounterStatus(remaining: roll.total - used, total: roll.total)
    }

    static func startRoll(printerKey: String, total: Int, at: Date = .now, in context: ModelContext) throws {
        context.insert(LabelRoll(printerKey: printerKey, total: total, createdAt: at))
        try context.save()
    }

    @discardableResult
    static func recordPrint(printerKey: String, deviceID: String, in context: ModelContext) throws -> CounterStatus? {
        let rolls = try context.fetch(FetchDescriptor<LabelRoll>())
        guard let roll = currentRoll(rolls, printerKey: printerKey) else { return nil }
        let rollID = roll.id
        let mine = try context.fetch(FetchDescriptor<RollTally>(
            predicate: #Predicate { $0.rollID == rollID && $0.deviceID == deviceID }))
        if let tally = mine.first {
            tally.count += 1
        } else {
            context.insert(RollTally(rollID: rollID, deviceID: deviceID, count: 1))
        }
        try context.save()
        let tallies = try context.fetch(FetchDescriptor<RollTally>())
        return status(rolls: rolls, tallies: tallies, printerKey: printerKey)
    }
}

enum CounterText {
    static func settings(_ s: CounterStatus) -> String {
        let r = s.remaining < 0 ? "\u{2212}\(-s.remaining)" : "\(s.remaining)"
        return "\(r) / \(s.total)"
    }

    static func pill(remaining: Int) -> String {
        let n = max(0, remaining)
        switch n {
        case 1: return "1 štítek"
        case 2...4: return "\(n) štítky"
        default: return "\(n) štítků"
        }
    }
}
