/// Czech copy for the history screen.
enum HistoryText {
    static func deleteAllMessage(count n: Int) -> String {
        let what: String
        switch n {
        case 1: what = "Smaže se 1 štítek"
        case 2...4: what = "Smažou se všechny \(n) štítky"
        default: what = "Smaže se všech \(n) štítků"
        }
        return "\(what) na všech zařízeních s tímto iCloudem. Nejde to vrátit."
    }
}
