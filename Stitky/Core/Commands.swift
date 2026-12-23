import Foundation

/// Print density supported by the AiYin D11s (`10 FF 10 00 nn`).
enum Density: UInt8, CaseIterable {
    case light = 0, medium = 1, thick = 2
}

/// Byte encodings of the Fichero / AiYin D11s commands.
/// Source: github.com/0xMH/fichero-printer docs/PROTOCOL.md, verified by spike on fw 2.4.9.
enum Command {
    static func setDensity(_ d: Density) -> Data { Data([0x10, 0xFF, 0x10, 0x00, d.rawValue]) }
    static func getStatus() -> Data { Data([0x10, 0xFF, 0x40]) }
    static func setPaperGap() -> Data { Data([0x10, 0xFF, 0x84, 0x00]) }
    static func wakeup() -> Data { Data(repeating: 0, count: 12) }
    /// AiYin-specific enable (Lujiang uses `10 FF F1 03`; wrong pair prints nothing).
    static func enable() -> Data { Data([0x10, 0xFF, 0xFE, 0x01]) }
    /// `GS v 0` raster header: 12 bytes per row, row count little-endian.
    static func raster(rows: Int) -> Data {
        Data([0x1D, 0x76, 0x30, 0x00, 0x0C, 0x00, UInt8(rows & 0xFF), UInt8((rows >> 8) & 0xFF)])
    }
    static func formFeed() -> Data { Data([0x1D, 0x0C]) }
    static func stop() -> Data { Data([0x10, 0xFF, 0xFE, 0x45]) }
    static func getModel() -> Data { Data([0x10, 0xFF, 0x20, 0xF0]) }
    static func getFirmware() -> Data { Data([0x10, 0xFF, 0x20, 0xF1]) }
    /// Serial number as ASCII (official SDK `BaseNormalDevice.printerSNLuck`).
    static func getSerial() -> Data { Data([0x10, 0xFF, 0x20, 0xF2]) }
    static func getBattery() -> Data { Data([0x10, 0xFF, 0x50, 0xF1]) }
    static func getAutoOff() -> Data { Data([0x10, 0xFF, 0x13]) }
    /// Auto power-off time in minutes, big-endian (0 = never).
    static func setAutoOff(minutes: Int) -> Data {
        Data([0x10, 0xFF, 0x12, UInt8(minutes / 256), UInt8(minutes % 256)])
    }
}

/// Status byte returned by `10 FF 40`.
struct PrinterStatus: Equatable {
    let printing, coverOpen, noPaper, lowBattery, overheated, charging: Bool

    init(byte: UInt8) {
        printing = byte & 0x01 != 0
        coverOpen = byte & 0x02 != 0
        noPaper = byte & 0x04 != 0
        lowBattery = byte & 0x08 != 0
        overheated = byte & 0x10 != 0 || byte & 0x40 != 0
        charging = byte & 0x20 != 0
    }

    static let coverOpenText = String(localized: "Cover open")
    static let noPaperText = String(localized: "Out of paper")
    static let overheatedText = String(localized: "Printer overheated")

    var canPrint: Bool { problem == nil }

    /// User-facing reason printing is blocked, or nil.
    var problem: String? {
        if coverOpen { return Self.coverOpenText }
        if noPaper { return Self.noPaperText }
        if overheated { return Self.overheatedText }
        return nil
    }
}

/// True for an `OK` reply (optionally padded) or a `0xAA` acknowledgement.
func isOK(_ reply: Data) -> Bool {
    if reply.first == 0xAA { return true }
    let text = String(decoding: reply, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    return text == "OK"
}
