import Foundation

/// User-facing texts of the label editor.
enum EditorText {
    /// Shown when the label doesn't fit. In auto mode the "enlarge with +" advice only makes
    /// sense when some block is smaller than another; with equal sizes the text is just too long.
    static func overflow(_ doc: LabelDoc) -> String {
        guard doc.auto else { return String(localized: "Text runs off the label – make it smaller or move it") }
        return doc.hasMixedRatios
            ? String(localized: "Doesn’t fit – the smallest text would be under 2 mm. Enlarge it with + (switches to manual layout).")
            : String(localized: "Text doesn’t fit – shorten it or split it into lines")
    }
}
