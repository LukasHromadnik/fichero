/// Czech copy for the queue screen.
enum QueueText {
    static func printAll(count: Int) -> String {
        count > 0 ? "Vytisknout vše (\(count))" : "Vytisknout vše"
    }

    static func progress(n: Int, total: Int) -> String { "Tisknu \(n) z \(total)…" }
}
