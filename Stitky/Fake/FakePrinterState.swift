#if DEBUG
import Foundation

/// State of the fake printer, driven by a query string (`cover=1&battery=15`)
/// shared by the launch argument, the URL scheme and tests.
struct FakePrinterState: Equatable {
    enum Link: String { case on, off, bluetoothOff, unauthorized }
    enum Reply: String { case normal, none, reject }

    var link = Link.on
    var cover = false, noPaper = false, overheat = false, charging = false
    var battery = 80
    var autoOff = 5
    var reply = Reply.normal
    var dropOnPrint = false
    var connectDelay: Duration = .milliseconds(500)
    var printTime: Duration = .milliseconds(1500)
    static let defaultName = "FICHERO_FAKE"
    var name = defaultName
    static let defaultSerial = "FAKE00000001"
    var serial = defaultSerial
    let model = "D11s", firmware = "2.4.9"

    /// Status byte for `10 FF 40` (bits as `PrinterStatus`).
    var statusByte: UInt8 {
        var byte: UInt8 = 0
        if cover { byte |= 0x02 }
        if noPaper { byte |= 0x04 }
        if overheat { byte |= 0x10 }
        if charging { byte |= 0x20 }
        return byte
    }

    /// Applies `a=1&b=2` (or `on` = no change). `reset=1` first. Returns log lines
    /// (`fake cover=1` / `fake ignored foo=1`) in query order.
    @discardableResult
    mutating func apply(query: String) -> [String] {
        guard query != "on" else { return [] }
        guard let items = URLComponents(string: "x:?" + query)?.queryItems else { return ["fake ignored \(query)"] }
        var log: [String] = []
        if items.contains(where: { $0.name == "reset" && $0.value == "1" }) {
            self = FakePrinterState()
            log.append("fake reset=1")
        }
        for item in items where !(item.name == "reset" && item.value == "1") {
            let value = item.value ?? ""
            log.append(set(item.name, value) ? "fake \(item.name)=\(value)" : "fake ignored \(item.name)=\(value)")
        }
        return log
    }

    private mutating func set(_ key: String, _ value: String) -> Bool {
        func flag() -> Bool? { value == "1" ? true : value == "0" ? false : nil }
        func duration() -> Duration? {
            guard let seconds = Double(value), (0...3600).contains(seconds) else { return nil }
            return .seconds(seconds)
        }
        switch key {
        case "link":
            guard let v = Link(rawValue: value) else { return false }
            link = v
        case "reply":
            guard let v = Reply(rawValue: value) else { return false }
            reply = v
        case "cover": guard let v = flag() else { return false }; cover = v
        case "nopaper": guard let v = flag() else { return false }; noPaper = v
        case "overheat": guard let v = flag() else { return false }; overheat = v
        case "charging": guard let v = flag() else { return false }; charging = v
        case "name": name = value.isEmpty ? Self.defaultName : value
        case "serial": serial = value.isEmpty ? Self.defaultSerial : value
        case "battery":
            guard let v = Int(value), (0...100).contains(v) else { return false }
            battery = v
        case "autoOff":
            guard let v = Int(value), (0...65535).contains(v) else { return false }
            autoOff = v
        case "drop":
            guard value == "print" else { return false }
            dropOnPrint = true
        case "connectDelay": guard let v = duration() else { return false }; connectDelay = v
        case "printTime": guard let v = duration() else { return false }; printTime = v
        default: return false
        }
        return true
    }
}
#endif
