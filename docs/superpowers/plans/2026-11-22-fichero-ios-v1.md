# Fichero iOS v1 – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cíl:** nativní iOS aplikace „Fichero Štítky“, která vytiskne víceřádkový text na štítek 30×14 mm tiskárnou Fichero (AiYin D11s) přes BLE a ukáže náhled 1:1 z tiskové bitmapy.

**Architektura:** Čisté jádro (`Stitky/Core`) neobsahuje BLE. Patří do něj kódování příkazů, bitmapa a kalibrace, vykreslení textu, sestavení tiskové úlohy a její spuštění přes protokol `PrinterTransport`. Celé jádro jde unit testovat s falešným transportem. Vrstva `Stitky/BLE` implementuje transport přes CoreBluetooth a `PrinterSession` (připojování, stav, fronta). SwiftUI obrazovky jsou v `Stitky/UI`.

**Tech stack:** Swift 5 mode, SwiftUI, CoreBluetooth, UIKit (vykreslení textu), XCTest, XcodeGen. iOS 17+. Bez závislostí třetích stran.

**Spec:** `docs/superpowers/specs/2026-11-22-fichero-ios-design.md`. Protokol, časování a kalibrace jsou ověřené ve spiku `spike/Sources/*.swift`, který slouží jako reference. Kód z něj lze přebírat.

## Globální omezení

- Team `M8U76WWE65`, automatické podepisování, bundle ID `cz.hromadnik.stitky`, název na ploše „Fichero Štítky“, iOS 17.0, jen iPhone na výšku.
- `NSBluetoothAlwaysUsageDescription`: „Připojení k tiskárně štítků.“
- Jen Apple frameworky.
- Štítek 30 mm = 240 řádků, hlava 96 px = 12 B na řádek, 8 bodů/mm.
- Výchozí hodnoty: sytost Medium (1), posun délky −16, posun napříč +5, délka 30 mm.
- BLE: služba `18F0`, zápis `2AF1` (bez odpovědi), notifikace `2AF0`. Jméno z `CBAdvertisementDataLocalNameKey`, prefix `FICHERO` nebo `D11`.
- Chunk 200 B (nejvýš `maximumWriteValueLength`), pauza 20 ms, flow control přes `canSendWriteWithoutResponse`.
- Texty v UI česky.
- Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 17' -quiet`.

## Hlavní body pro review

1. **Prázdný text nebo jen mezery a Enter** → TISK neaktivní, nic se netiskne (test v Task 3).
2. **Diakritika nad versálkami (Š, Ř, Ů, Č)** → háčky se neořežou a celý inkoust zůstane v potisknutelné ploše (test v Task 3).
3. **Odpojení tiskárny uprostřed tisku** → úloha skončí chybou, `busy` se vrátí na false, TISK je zase dostupný až po novém připojení (test v Task 4).
4. **Odpověď tiskárny rozdělená do víc notifikací nebo zbytek z minulého příkazu** → před každým příkazem s odpovědí se buffer vyprázdní a odpověď se sbírá ještě 50 ms (test v Task 4).
5. **Prázdné řádky na konci nebo začátku textu** → ořežou se, aby neposouvaly centrování (test v Task 3).

---

### Task 1: Projekt a příkazy protokolu

**Soubory:**
- Vytvořit: `project.yml`, `Stitky/App/StitkyApp.swift` (prázdné `WindowGroup { Text("Štítky") }`), `Stitky/Core/Commands.swift`
- Test: `StitkyTests/CommandsTests.swift`

**Rozhraní:**
- Produkuje:
  - `enum Density: UInt8, CaseIterable { case light = 0, medium = 1, thick = 2 }`
  - `enum Command` se statickými funkcemi vracejícími `Data`: `setDensity(_ d: Density)`, `getStatus()`, `setPaperGap()`, `wakeup()`, `enable()`, `raster(rows: Int)` (jen 8bajtová hlavička), `formFeed()`, `stop()`, `getModel()`, `getBattery()`.
  - `struct PrinterStatus: Equatable { init(byte: UInt8); var printing, coverOpen, noPaper, lowBattery, overheated, charging: Bool; var canPrint: Bool; var problem: String? }`. `problem` vrací česky „Otevřené víko“, „Došel papír“ nebo „Tiskárna se přehřála“, jinak nil.
  - `func isOK(_ reply: Data) -> Bool`: true pro `"OK"` (případně s whitespace) nebo když první bajt je `0xAA`.

- [ ] **Krok 1:** `project.yml` podle `spike/project.yml`. Target `Stitky` (sources `Stitky`), unit test target `StitkyTests` (bundle.unit-test, hostovaný v `Stitky`), scheme `Stitky` s testy. Spustit `xcodegen generate`. Projekt `Stitky.xcodeproj` dát do `.gitignore` (generuje se).
- [ ] **Krok 2: Failing testy**

```swift
func testDensityBytes() { XCTAssertEqual(Command.setDensity(.medium), Data([0x10,0xFF,0x10,0x00,0x01])) }
func testPrintSequenceBytes() {
    XCTAssertEqual(Command.getStatus(), Data([0x10,0xFF,0x40]))
    XCTAssertEqual(Command.setPaperGap(), Data([0x10,0xFF,0x84,0x00]))
    XCTAssertEqual(Command.wakeup(), Data(repeating: 0, count: 12))
    XCTAssertEqual(Command.enable(), Data([0x10,0xFF,0xFE,0x01]))
    XCTAssertEqual(Command.formFeed(), Data([0x1D,0x0C]))
    XCTAssertEqual(Command.stop(), Data([0x10,0xFF,0xFE,0x45]))
    XCTAssertEqual(Command.getBattery(), Data([0x10,0xFF,0x50,0xF1]))
}
func testRasterHeader() { XCTAssertEqual(Command.raster(rows: 240), Data([0x1D,0x76,0x30,0x00,0x0C,0x00,0xF0,0x00])) }
func testRasterHeaderLargeRows() { XCTAssertEqual(Command.raster(rows: 320).suffix(2), Data([0x40,0x01])) }
func testStatusParsing() {
    XCTAssertTrue(PrinterStatus(byte: 0x00).canPrint)
    XCTAssertEqual(PrinterStatus(byte: 0x02).problem, "Otevřené víko")
    XCTAssertEqual(PrinterStatus(byte: 0x04).problem, "Došel papír")
    XCTAssertEqual(PrinterStatus(byte: 0x40).problem, "Tiskárna se přehřála")
    XCTAssertEqual(PrinterStatus(byte: 0x10).problem, "Tiskárna se přehřála")
    XCTAssertTrue(PrinterStatus(byte: 0x28).canPrint)   // nabíjí + slabá baterie: lze tisknout
}
func testIsOK() { XCTAssertTrue(isOK(Data("OK".utf8))); XCTAssertTrue(isOK(Data([0xAA]))); XCTAssertFalse(isOK(Data([0x00]))); XCTAssertFalse(isOK(Data())) }
```

- [ ] **Krok 3:** spustit testy → FAIL (nedefinované typy).
- [ ] **Krok 4:** implementovat `Commands.swift`.
- [ ] **Krok 5:** testy → PASS.
- [ ] **Krok 6:** commit `feat: project scaffold and printer commands`.

---

### Task 2: Bitmapa a kalibrace

**Soubory:**
- Vytvořit: `Stitky/Core/LabelBitmap.swift`, `Stitky/Core/LabelGeometry.swift`
- Test: `StitkyTests/LabelBitmapTests.swift`

**Rozhraní:**
- Konzumuje: nic.
- Produkuje:
  - `struct Calibration: Equatable { var feedShift: Int = -16; var acrossShift: Int = 5 }`
  - `struct LabelSpec: Equatable { var lengthMM: Int = 30; static let headPx = 96; static let dotsPerMM = 8; var rows: Int { lengthMM * 8 } }`
  - `struct Canvas`: landscape, šířka `rows`, výška 96, `pixels: [Bool]` (true = černá), `subscript(x:y:)`.
  - `func printableRect(spec: LabelSpec, cal: Calibration) -> CGRect` v landscape souřadnicích: odebere `max(0,-feedShift)` sloupců vpravo, `max(0,feedShift)` vlevo, `max(0,acrossShift)` řádků dole a `max(0,-acrossShift)` nahoře. Výchozí hodnoty dají `CGRect(x:0, y:0, width:224, height:91)`.
  - `struct LabelBitmap: Equatable { let rows: Int; var bits: [Bool] }` v tiskové orientaci (x 0..<96 napříč, y = pořadí tisku).
    - `static func fromCanvas(_ c: Canvas, cal: Calibration) -> LabelBitmap`: otočí CCW (tiskové `(x,y)` ← landscape `(rows-1-y, x)`, jako `spike/Sources/Bitmap.swift`) a pak posune: obsah o `feedShift` řádků později a o `acrossShift` px k vyššímu x. Co přeteče, se ořízne.
    - `func toCanvas(cal: Calibration) -> Canvas`: přesná inverze (zpětný posun a otočení). Ze `toCanvas` se kreslí náhled.
    - `func packed() -> Data`: MSB první, 1 = černá, 12 B na řádek.

- [ ] **Krok 1: Failing testy**

```swift
func testPrintableRectDefaults() { XCTAssertEqual(printableRect(spec: .init(), cal: .init()), CGRect(x: 0, y: 0, width: 224, height: 91)) }
func testRotationNoCalibration() {
    var c = Canvas(rows: 240); c[239, 0] = true        // pravý horní roh landscape
    let b = LabelBitmap.fromCanvas(c, cal: .init(feedShift: 0, acrossShift: 0))
    XCTAssertTrue(b.bits[0])                            // první tištěný řádek, x = 0
}
func testPackMSBFirst() {
    var b = LabelBitmap(rows: 1, bits: .init(repeating: false, count: 96)); b.bits[0] = true; b.bits[9] = true
    XCTAssertEqual(b.packed(), Data([0x80, 0x40] + [UInt8](repeating: 0, count: 10)))
}
func testRoundTripInsidePrintableAreaIsLossless() {
    var c = Canvas(rows: 240)
    for x in 0..<224 { for y in 0..<91 where (x + y) % 3 == 0 { c[x, y] = true } }
    XCTAssertEqual(LabelBitmap.fromCanvas(c, cal: .init()).toCanvas(cal: .init()), c)
}
func testRoundTripClipsOutsidePrintableArea() {
    var c = Canvas(rows: 240); c[230, 10] = true; c[10, 94] = true
    let back = LabelBitmap.fromCanvas(c, cal: .init()).toCanvas(cal: .init())
    XCTAssertFalse(back[230, 10]); XCTAssertFalse(back[10, 94])
}
func testPackedLength() { XCTAssertEqual(LabelBitmap.fromCanvas(Canvas(rows: 240), cal: .init()).packed().count, 2880) }
```

- [ ] **Krok 2:** testy → FAIL.
- [ ] **Krok 3:** implementovat oba soubory.
- [ ] **Krok 4:** testy → PASS.
- [ ] **Krok 5:** commit `feat: label bitmap with rotation and calibration`.

---

### Task 3: Vykreslení textu a testovací vzor

**Soubory:**
- Vytvořit: `Stitky/Core/TextRenderer.swift`, `Stitky/Core/TestPattern.swift`
- Test: `StitkyTests/TextRendererTests.swift`

**Rozhraní:**
- Konzumuje: `Canvas`, `LabelSpec`, `Calibration`, `printableRect`, `LabelBitmap.fromCanvas` (Task 2).
- Produkuje:
  - `struct RenderResult { let bitmap: LabelBitmap; let preview: Canvas; let fits: Bool; let isEmpty: Bool; var canPrint: Bool { fits && !isEmpty } }`. `preview` = `bitmap.toCanvas(cal:)`.
  - `enum TextRenderer { static let innerMargin = 4; static let minCapHeightDots: CGFloat = 16; static func render(_ text: String, spec: LabelSpec, cal: Calibration) -> RenderResult }`
  - `enum TestPattern { static func render(spec: LabelSpec, cal: Calibration) -> LabelBitmap }`: pravítko podle `Patterns.testPattern` ve spiku.
  - `extension Canvas { var inkBounds: CGRect? }` (nejmenší obdélník s černými pixely, nil u prázdného plátna).

**Pravidla:** text se ořízne o prázdné řádky a whitespace na začátku a konci. Prázdný text → `isEmpty = true`, prázdné plátno. Vykresluje se přes `UIGraphicsImageRenderer` (scale 1, antialiasing a font smoothing vypnuté, práh 128), systémové tučné písmo, zarovnání na střed. Pole = `printableRect` zmenšené o `innerMargin`. Binární hledání největší velikosti písma, kdy se `boundingRect` (`.usesLineFragmentOrigin`, šířka 10 000) vejde do pole. Text se svisle centruje v poli. Když u nalezené velikosti `UIFont.capHeight < minCapHeightDots`, použije se velikost odpovídající `capHeight == 16`, `fits = false` a přetečení se ořízne.

- [ ] **Krok 1: Failing testy**

```swift
let spec = LabelSpec(), cal = Calibration()
func testEmptyAndWhitespace() {
    XCTAssertFalse(TextRenderer.render("", spec: spec, cal: cal).canPrint)
    XCTAssertTrue(TextRenderer.render("  \n \n", spec: spec, cal: cal).isEmpty)
}
func testShortWordFitsInsidePrintableArea() {
    let r = TextRenderer.render("KABELY", spec: spec, cal: cal)
    XCTAssertTrue(r.canPrint)
    let ink = try XCTUnwrap(r.preview.inkBounds)
    XCTAssertTrue(printableRect(spec: spec, cal: cal).insetBy(dx: 4, dy: 4).contains(ink))
    XCTAssertGreaterThan(ink.height, 40)                // velké písmo
}
func testDiacriticsNotClipped() {
    let r = TextRenderer.render("ŠŘŮČ", spec: spec, cal: cal)
    let ink = try XCTUnwrap(r.preview.inkBounds)
    XCTAssertGreaterThanOrEqual(ink.minY, 4)            // háčky nejsou useknuté u horního okraje
    XCTAssertTrue(printableRect(spec: spec, cal: cal).contains(ink))
}
func testTwoLinesSmallerThanOne() {
    let one = try XCTUnwrap(TextRenderer.render("KABELY", spec: spec, cal: cal).preview.inkBounds)
    let two = try XCTUnwrap(TextRenderer.render("KABELY\nUSB-C", spec: spec, cal: cal).preview.inkBounds)
    XCTAssertTrue(TextRenderer.render("KABELY\nUSB-C", spec: spec, cal: cal).fits)
    XCTAssertLessThanOrEqual(two.height, 91); XCTAssertLessThan(two.width, one.width)
}
func testTrailingBlankLinesIgnored() {
    XCTAssertEqual(TextRenderer.render("KABELY\n\n", spec: spec, cal: cal).bitmap,
                   TextRenderer.render("KABELY", spec: spec, cal: cal).bitmap)
}
func testTooLongDoesNotFit() {
    XCTAssertFalse(TextRenderer.render(String(repeating: "W", count: 60), spec: spec, cal: cal).canPrint)
    XCTAssertFalse(TextRenderer.render((1...8).map { "Řádek \($0)" }.joined(separator: "\n"), spec: spec, cal: cal).fits)
}
func testPreviewIsDerivedFromBitmap() {
    let r = TextRenderer.render("KABELY", spec: spec, cal: cal)
    XCTAssertEqual(r.preview, r.bitmap.toCanvas(cal: cal))
}
func testTestPatternHasInk() { XCTAssertTrue(TestPattern.render(spec: spec, cal: cal).bits.contains(true)) }
```

- [ ] **Krok 2:** testy → FAIL.
- [ ] **Krok 3:** implementovat.
- [ ] **Krok 4:** testy → PASS.
- [ ] **Krok 5:** commit `feat: auto-fit multi-line text renderer`.

---

### Task 4: Tisková úloha a spouštěč nad transportem

**Soubory:**
- Vytvořit: `Stitky/Core/PrintJob.swift`, `Stitky/Core/JobRunner.swift`
- Test: `StitkyTests/JobRunnerTests.swift` (obsahuje `FakeTransport`)

**Rozhraní:**
- Konzumuje: `Command`, `Density`, `PrinterStatus`, `isOK` (Task 1), `LabelBitmap.packed()` (Task 2).
- Produkuje:
  - `protocol PrinterTransport: AnyObject { var maxChunk: Int { get }; func write(_ data: Data) async throws; func clearReplies(); func awaitReply(timeout: Duration) async throws -> Data }`. `awaitReply` čeká na první bajty a pak ještě 50 ms dosbírává fragmenty.
  - `enum PrintError: Error, Equatable { case notReady(String), timeout, disconnected, rejected }` s `var message: String` (česky: problém ze stavu / „Tisk nedokončen (vypršel čas)“ / „Tiskárna se odpojila“ / „Tiskárna tisk odmítla“).
  - `enum PrintStep: Equatable { case send(Data), sendExpectingOK(Data, timeout: Duration), checkStatus, sendChunked(Data), pause(Duration) }`
  - `func printSteps(bitmap: LabelBitmap, density: Density) -> [PrintStep]`. Pořadí a pauzy podle specu (sekce Tisková úloha, kroky 1–8): density OK + 100 ms, checkStatus, paper OK + 50 ms, wakeup + 50 ms, enable + 50 ms, sendChunked(hlavička + data), 500 ms, formFeed, 300 ms, stop s OK a timeoutem 60 s. Ostatní `sendExpectingOK` a `checkStatus` mají timeout 2 s.
  - `struct JobRunner { let transport: PrinterTransport; var chunkGap: Duration = .milliseconds(20); func run(_ steps: [PrintStep]) async throws; func readStatus() async throws -> PrinterStatus; func readBattery() async throws -> Int }`. `checkStatus` hodí `.notReady(problem)`, když `!canPrint`. Chunk = `min(200, transport.maxChunk)`.

- [ ] **Krok 1: Failing testy**

```swift
func testStepsOrder() {
    let s = printSteps(bitmap: LabelBitmap(rows: 240, bits: .init(repeating: false, count: 96*240)), density: .medium)
    XCTAssertEqual(s.first, .sendExpectingOK(Command.setDensity(.medium), timeout: .seconds(2)))
    XCTAssertEqual(s.last, .sendExpectingOK(Command.stop(), timeout: .seconds(60)))
    guard case .sendChunked(let d) = s.first(where: { if case .sendChunked = $0 { true } else { false } }) else { return XCTFail() }
    XCTAssertEqual(d.count, 8 + 2880)
}
func testHappyPathWritesChunks() async throws {
    let t = FakeTransport(replies: ["OK", "\u{0}", "OK", "OK"], maxChunk: 237)   // density, status, paper, stop
    try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium))
    XCTAssertTrue(t.writes.allSatisfy { $0.count <= 200 })
    XCTAssertEqual(t.writes.last, Command.stop())
}
func testCoverOpenAborts() async {
    let t = FakeTransport(replies: ["OK", "\u{2}"], maxChunk: 237)
    await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium)), .notReady("Otevřené víko"))
    XCTAssertFalse(t.writes.contains(Command.enable()))
}
func testDisconnectMidJob() async {
    let t = FakeTransport(replies: ["OK", "\u{0}", "OK"], maxChunk: 237, failWriteAt: 6)
    await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run(printSteps(bitmap: .blank240, density: .medium)), .disconnected)
}
func testStaleReplyClearedBeforeCommand() async throws {
    let t = FakeTransport(replies: ["OK"], maxChunk: 237); t.injectStale(Data([0x04]))
    try await JobRunner(transport: t, chunkGap: .zero).run([.sendExpectingOK(Command.setPaperGap(), timeout: .seconds(1))])
    XCTAssertEqual(t.clearCount, 1)
}
func testTimeout() async {
    let t = FakeTransport(replies: [], maxChunk: 237)
    await XCTAssertThrowsErrorAsync(try await JobRunner(transport: t, chunkGap: .zero).run([.sendExpectingOK(Command.stop(), timeout: .milliseconds(50))]), .timeout)
}
```

`FakeTransport` zaznamená `writes`, na každé `awaitReply` vrátí další položku z `replies` (nebo po timeoutu hodí `.timeout`), při `failWriteAt` (index zápisu) hodí `.disconnected`, počítá `clearCount`. `injectStale` nastaví čekající bajty, které `clearReplies` smaže. `XCTAssertThrowsErrorAsync` je malý helper v testovacím souboru. `LabelBitmap.blank240` je testovací extension.

- [ ] **Krok 2:** testy → FAIL.
- [ ] **Krok 3:** implementovat.
- [ ] **Krok 4:** testy → PASS.
- [ ] **Krok 5:** commit `feat: print job steps and runner`.

---

### Task 5: BLE transport a PrinterSession

**Soubory:**
- Vytvořit: `Stitky/BLE/BLETransport.swift`, `Stitky/BLE/PrinterSession.swift`, `Stitky/App/AppSettings.swift`
- Test: `StitkyTests/AppSettingsTests.swift`

**Rozhraní:**
- Konzumuje: `PrinterTransport`, `JobRunner`, `printSteps`, `PrintError`, `PrinterStatus`, `Density`, `Calibration`, `LabelSpec`, `LabelBitmap`.
- Produkuje:
  - `final class AppSettings: ObservableObject` (nad `UserDefaults`, init s `UserDefaults` kvůli testům): `@Published density: Density = .medium`, `calibration: Calibration = .init()`, `spec: LabelSpec = .init()`, `printerID: UUID?`. Ukládá se okamžitě, má `resetCalibration()`.
  - `final class BLETransport: NSObject, PrinterTransport` nad `CBPeripheral` + write a notify charakteristikou. `write` čeká na `canSendWriteWithoutResponse`, odpojení během čekání hodí `.disconnected`.
  - `@MainActor final class PrinterSession: ObservableObject`:
    - `enum State: Equatable { case bluetoothOff, searching, connecting, ready(name: String), notFound }`
    - `@Published state`, `battery: Int?`, `busy: Bool`, `lastError: String?`
    - `init(settings: AppSettings)`, `func start()` (volá se při startu a při návratu do popředí), `func retry()`, `func forget()`, `func print(_ bitmap: LabelBitmap) async`, `var canPrint: Bool { state is ready && !busy }`
    - Připojení: `retrievePeripherals(withIdentifiers: [printerID])`, pak `retrieveConnectedPeripherals(withServices: [18F0])`, pak 10s scan s filtrem jména. Úspěch uloží `printerID`, přečte baterii a stav. Neúspěch → `.notFound`. Při odpojení v popředí se automaticky volá `start()`.
    - Všechny příkazy jdou přes jednu sériovou frontu (actor nebo řetěz `Task`), takže se čtení stavu nikdy nepřekryje s tiskem. Po tisku se znovu přečte baterie.

- [ ] **Krok 1: Failing test** `testSettingsDefaultsAndPersistence`: nová `UserDefaults(suiteName:)` → density `.medium`, calibration `(-16, 5)`, `lengthMM` 30, `printerID` nil. Po změně density na `.thick` a vytvoření nové instance nad stejnou suite vrátí `.thick`. `resetCalibration()` vrátí `(-16, 5)`.
- [ ] **Krok 2:** test → FAIL. **Krok 3:** implementovat všechny tři soubory. **Krok 4:** testy → PASS.
- [ ] **Krok 5: Ověření na zařízení.** Dočasně nahradit tělo `StitkyApp` debug tlačítkem „Tisk testovacího vzoru“ a textem se `state`. Spustit na „Lukáš - iPhone 15 Pro“ (Xcode MCP `RunProject`). Očekávání: `state` přejde na `ready("FICHERO_5836_BLE")` bez ručního hledání. Vytištěný vzor odpovídá `IMG_7995` ze spiku (START celý u levé hrany). Druhé spuštění aplikace se připojí přes uložené ID.
- [ ] **Krok 6:** commit `feat: BLE transport and printer session`.

---

### Task 6: UI – hlavní obrazovka a nastavení

**Soubory:**
- Vytvořit: `Stitky/UI/MainView.swift`, `Stitky/UI/LabelPreview.swift`, `Stitky/UI/SettingsView.swift`
- Upravit: `Stitky/App/StitkyApp.swift`

**Rozhraní:**
- Konzumuje: `AppSettings`, `PrinterSession`, `TextRenderer.render`, `TestPattern.render`, `printableRect`, `Canvas`.
- Produkuje: `LabelPreview(canvas: Canvas, printable: CGRect)`: vykreslí canvas pixel 1:1 (`.interpolation(.none)`, poměr stran `rows:96`) a nepotisknutelné pruhy mimo `printable` šrafuje šedě.

**Chování** (podle specu, sekce Obrazovka):
- Stavový řádek: tečka a jméno nebo „Hledám tiskárnu…“ / „Připojuji…“ / „Tiskárna nenalezena – ťukni pro opakování“ (ťuknutí = `retry()`) / „Zapni Bluetooth“. Dál baterie % a ozubené kolo (sheet `SettingsView`).
- `LabelPreview` z `render(...).preview`. Při `!fits` pod ním červeně „Text se nevejde – zkrať ho nebo rozděl na řádky“.
- `TextEditor` s fokusem po startu (`@FocusState`), v rohu červené tlačítko s ikonou koše (SF Symbol `trash`, `.tint(.red)`, `accessibilityLabel("Smazat text")`) smaže text a nechá fokus. Text se uchovává v `@AppStorage("text")`.
- TISK: `.borderedProminent`, plná šířka, aktivní jen při `session.canPrint && result.canPrint`. Během tisku `ProgressView`. Po úspěchu krátká haptika (`.sensoryFeedback(.success)`) a **text zůstává**. Chyba → `lastError` pod tlačítkem.
- `SettingsView`: sekce s nadpisem „Sytost“ obsahuje jen segment Light/Medium/Thick (bez vlastního popisku); sekce Kalibrace: steppery posun délky (krok 1, −40…40) a napříč (−16…16), tlačítko „Obnovit výchozí kalibraci“, „Vytisknout testovací vzor“, „Zapomenout tiskárnu“, délka štítku jako text „30 mm“ (zatím needitovatelná).
- `scenePhase == .active` → `session.start()`.

- [ ] **Krok 1:** implementovat a ověřit `xcodebuild build` (simulátor).
- [ ] **Krok 2:** kontrola v simulátoru: screenshot hlavní obrazovky s textem „KABELY\nUSB-C“ (náhled vidět, TISK neaktivní, stav „Hledám tiskárnu…“ nebo „Zapni Bluetooth“). Pak dlouhý text → červená hláška.
- [ ] **Krok 3: Ověření na zařízení s autorem.** (a) Otevřít aplikaci a vytisknout „KABELY\nUSB-C“ bez dalších kroků než napsat a ťuknout. (b) Porovnat fotku s náhledem: poloha a velikost textu sedí. (c) Vypnout tiskárnu: stav se změní, TISK neaktivní. Zapnout ji: aplikace se sama znovu připojí. (d) Otevřít víko a tisknout: zobrazí se „Otevřené víko“. (e) Text „ŠŘŮČ“: háčky jsou celé.
- [ ] **Krok 4:** commit `feat: main screen and settings`.
