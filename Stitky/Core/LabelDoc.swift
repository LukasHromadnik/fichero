import Foundation

enum HAnchor: String, Codable, CaseIterable { case leading, center, trailing }
enum VAnchor: String, Codable, CaseIterable { case top, middle, bottom }

struct TextBlock: Codable, Equatable, Identifiable {
    var id: UUID
    var text: String
    var ratio: Double
    var capMM: Double
    var h: HAnchor
    var v: VAnchor
    var dx: Int
    var dy: Int

    init(text: String = "", ratio: Double = 1) {
        self.id = UUID()
        self.text = text
        self.ratio = ratio
        self.capMM = 4
        self.h = .center
        self.v = .middle
        self.dx = 0
        self.dy = 0
    }
}

struct LabelDoc: Codable, Equatable {
    var auto: Bool = true
    var blocks: [TextBlock]

    static func empty() -> LabelDoc {
        LabelDoc(auto: true, blocks: [TextBlock()])
    }

    static func fromLegacy(_ text: String) -> LabelDoc {
        let lines = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { return .empty() }
        return LabelDoc(auto: true, blocks: lines.map { TextBlock(text: $0, ratio: 1) })
    }

    static func restore(json: String, legacyText: String) -> LabelDoc {
        guard let data = json.data(using: .utf8), !json.isEmpty,
              let doc = try? JSONDecoder().decode(LabelDoc.self, from: data)
        else { return fromLegacy(legacyText) }
        return doc
    }

    var json: String {
        guard let data = try? JSONEncoder().encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    var liveBlocks: [TextBlock] {
        blocks.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var isEmpty: Bool { liveBlocks.isEmpty }

    var joinedText: String {
        liveBlocks.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.joined(separator: "\n")
    }

    /// Live block ratios relative to the first one, rounded to 1e-6; the auto layout depends only on these.
    var normalizedRatios: [Double] {
        let live = liveBlocks
        guard let first = live.first?.ratio, first > 0 else { return live.map(\.ratio) }
        return live.map { ($0.ratio / first * 1e6).rounded() / 1e6 }
    }

    /// Auto layout with blocks of different relative sizes.
    var hasMixedRatios: Bool { normalizedRatios.contains { $0 != 1 } }

    // MARK: History

    /// Normalized layout key without text and ids; "" means "same as plain legacy text".
    var historyLayout: String {
        let live = liveBlocks
        let ratios = normalizedRatios
        if auto && ratios.allSatisfy({ $0 == 1 }) { return "" }
        let key = LayoutKey(
            auto: auto,
            blocks: zip(live, ratios).map { b, ratio in
                auto
                    ? LayoutKey.Block(ratio: ratio)
                    : LayoutKey.Block(capMM: b.capMM, h: b.h, v: b.v, dx: b.dx, dy: b.dy)
            })
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(key) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    static func fromHistory(text: String, layout: String) -> LabelDoc {
        if layout.isEmpty { return fromLegacy(text) }
        let lines = text.components(separatedBy: "\n")
        guard let data = layout.data(using: .utf8),
              let key = try? JSONDecoder().decode(LayoutKey.self, from: data),
              key.blocks.count == lines.count
        else { return fromLegacy(text) }
        let blocks = zip(lines, key.blocks).map { line, k -> TextBlock in
            var b = TextBlock(text: line, ratio: k.ratio ?? 1)
            if !key.auto {
                b.capMM = k.capMM ?? b.capMM
                b.h = k.h ?? b.h
                b.v = k.v ?? b.v
                b.dx = k.dx ?? b.dx
                b.dy = k.dy ?? b.dy
            }
            return b
        }
        return LabelDoc(auto: key.auto, blocks: blocks)
    }

    private struct LayoutKey: Codable {
        struct Block: Codable {
            var ratio: Double?
            var capMM: Double?
            var h: HAnchor?
            var v: VAnchor?
            var dx: Int?
            var dy: Int?
        }
        var auto: Bool
        var blocks: [Block]
    }
}
