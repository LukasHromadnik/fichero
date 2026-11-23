import Foundation

/// User-facing Czech texts of the label editor.
enum EditorText {
    static let keyboardOpen = "Při psaní je ovládání schované – ukáže se po Hotovo"

    /// Shown when the label doesn't fit. In auto mode the "enlarge with +" advice only makes
    /// sense when some block is smaller than another; with equal sizes the text is just too long.
    static func overflow(_ doc: LabelDoc) -> String {
        guard doc.auto else { return "Text přesahuje štítek – zmenši ho nebo posuň" }
        return doc.hasMixedRatios
            ? "Nevejde se – nejmenší text by měl pod 2 mm. Zvětši ho tlačítkem + (přepne na ruční úpravu)."
            : "Text se nevejde – zkrať ho nebo rozděl na řádky"
    }
}
