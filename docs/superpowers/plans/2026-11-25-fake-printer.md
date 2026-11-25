# Falešná tiskárna – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Debug-only fake Fichero printer that drives the real `PrinterSession` logic in unit tests and in the iOS Simulator, with state set by launch argument and changed live via `stitky://fake?…`.

**Architecture:** CoreBluetooth moves out of `PrinterSession` into `BLELink` behind a `PrinterLink` protocol (power state, discovery, connect, disconnect, ready-with-transport events). `PrinterSession` keeps all policy (which printer, timeout, retry, `refreshInfo`, print) and talks only to the protocol. `FakePrinter` implements `PrinterLink` and a byte-level `PrinterTransport` that answers the AiYin commands from a `FakePrinterState`, which is parsed from the same query syntax for launch argument, URL and tests.

**Tech Stack:** Swift 5, SwiftUI, CoreBluetooth, SwiftData, XCTest, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-11-25-fake-printer-design.md` (Czech given-when-then; „3.2“ etc. refer to it).

## Global Constraints

- All fake code under `Stitky/Fake/`, every file wrapped in `#if DEBUG … #endif`. App wiring that references it also `#if DEBUG`. Release build must compile without it (1.5).
- Without `-fakePrinter` the BLE behaviour is byte-for-byte and state-for-state unchanged (anti-goal, 6.1).
- Fake defaults (1.4): name `FICHERO_FAKE`, model `D11s`, firmware `2.4.9`, SN `FAKE00000001`, battery 80, not charging, cover closed, paper in, not overheated, `link=on`, `reply=normal`, `connectDelay` 0.5 s, `printTime` 1.5 s.
- Query parameters exactly as spec table 2.1: `link` (`on|off|bluetoothOff|unauthorized`), `cover|nopaper|overheat|charging` (`0|1`), `battery` (`0…100`), `reply` (`normal|none|reject`), `drop` (`print`), `connectDelay`, `printTime` (seconds, Double ≥ 0), `reset=1` (applied first).
- Log lines (prefix `[STITKY] ` via existing `print` style): `fake printer on`, `fake <key>=<value>` per applied parameter, `fake ignored <key>=<value>`, `fake rx <HEX BYTES>` per received command (raster: header only, as `fake rx 1D 76 30 00 … (raster <n> rows)`).
- Fake mode: printer identity (`printerID`, `printerName`, `printerSerial`) never written to `UserDefaults` (1.6); history + counter in a separate local store without CloudKit (1.7).
- After adding/removing Swift files run `xcodegen generate`. Tests: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -quiet`.

## Review Focus

1. Raster split across 200-byte chunks with the header in the first chunk → fake must consume exactly `12 × rows` data bytes and not misread pixel bytes as commands (e.g. a chunk starting `10 FF …`). Test in Task 3.
2. URL changes while a print is running (`cover=1`, `link=off`) → no crash, the running job finishes or fails with `Tiskárna se odpojila`; never hangs. Test in Task 4 (`link=off` during print).
3. `link=off` while scanning, then `link=on` after „Tiskárna nenalezena“ → must connect without `retry()` (3.3); a stale discovery timer from before `off` must not fire. Test in Task 4.
4. `reset=1` combined with other parameters in one URL → reset first, then the rest, regardless of order in the query. Test in Task 2.
5. Repeated `start()` from `scenePhase == .active` in fake mode → no duplicate connects/discoveries. Test in Task 4.

---

### Task 1: `PrinterLink` + `BLELink`, `PrinterSession` on the protocol

Pure refactor, no behaviour change.

**Files:**
- Create: `Stitky/BLE/PrinterLink.swift`, `Stitky/BLE/BLELink.swift`
- Modify: `Stitky/BLE/PrinterSession.swift` (all CoreBluetooth code), `Stitky/BLE/BLETransport.swift`

**Interfaces:**
- Produces:
```swift
/// A transport the session can invalidate when the link drops.
protocol ConnectedTransport: PrinterTransport {
    @MainActor func markDisconnected()
}

@MainActor protocol PrinterLinkDelegate: AnyObject {
    func linkPowerChanged(_ state: CBManagerState)
    func linkDiscovered(_ id: UUID, name: String)
    func linkReady(_ id: UUID, name: String?, transport: ConnectedTransport)
    func linkFailedToConnect(_ id: UUID)
    func linkDisconnected(_ id: UUID)
    /// Connected device lacks service 18F0 / characteristics 2AF1+2AF0.
    func linkRejected(_ id: UUID)
}

@MainActor protocol PrinterLink: AnyObject {
    var delegate: PrinterLinkDelegate? { get set }   // weak in implementations
    var power: CBManagerState { get }
    /// `retrievePeripherals(withIdentifiers:)` hit.
    func knows(_ id: UUID) -> Bool
    /// First peripheral already connected with service 18F0 (`retrieveConnectedPeripherals`).
    func connectedPrinter() -> UUID?
    func scan()
    func stopScan()
    func connect(_ id: UUID)
    func cancel(_ id: UUID)
}
```
- `PrinterSession.init(settings: AppSettings, link: PrinterLink? = nil, connectTimeout: Duration = .seconds(10))` — `nil` → `BLELink()`. `static let connectTimeout` becomes the instance property.
- `BLETransport: ConnectedTransport`.

- [ ] **Step 1:** Move into `BLELink` everything that touches `CBCentralManager`/`CBPeripheral`: central creation (`queue: .main`), peripheral cache by UUID (from discovery and `retrievePeripherals`), service/characteristic discovery, `setNotifyValue`, creation of `BLETransport`, forwarding `didUpdateValueFor` to the current transport, `markDisconnected` on disconnect. Name filtering, `names`, `failedIDs`, timeout, `ConnectionRules` and all state stay in `PrinterSession`.
- [ ] **Step 2:** `PrinterSession` replaces `central.*` calls with `link.*`, `apply(ConnectionRules.reaction(to: link.power))` in `start()`, delegate methods map 1:1 to today's handlers (`linkRejected` → `failedIDs.insert` + `link.cancel`). Peripheral reference becomes `peripheralID: UUID?`.
- [ ] **Step 3:** `xcodegen generate`, run full test suite. Expected: all existing tests PASS, no warnings about unused CoreBluetooth in `PrinterSession` beyond `CBManagerState`.
- [ ] **Step 4:** Commit `refactor: move CoreBluetooth behind PrinterLink`.

### Task 2: `FakePrinterState` and query parser

**Files:**
- Create: `Stitky/Fake/FakePrinterState.swift`
- Test: `StitkyTests/FakePrinterStateTests.swift`

**Interfaces:**
- Produces:
```swift
struct FakePrinterState: Equatable {
    enum Link: String { case on, off, bluetoothOff, unauthorized }
    enum Reply: String { case normal, none, reject }
    var link = Link.on
    var cover = false, noPaper = false, overheat = false, charging = false
    var battery = 80
    var reply = Reply.normal
    var dropOnPrint = false
    var connectDelay: Duration = .milliseconds(500)
    var printTime: Duration = .milliseconds(1500)
    let name = "FICHERO_FAKE", model = "D11s", firmware = "2.4.9", serial = "FAKE00000001"

    /// Status byte for `10 FF 40` (bits as `PrinterStatus`).
    var statusByte: UInt8
    /// Applies `a=1&b=2` (or `on` = no change). `reset=1` first. Returns log lines
    /// (`fake cover=1` / `fake ignored foo=1`) in query order.
    @discardableResult mutating func apply(query: String) -> [String]
}
```

- [ ] **Step 1: Failing tests**
```swift
func testDefaults() { let s = FakePrinterState(); XCTAssertEqual(s.battery, 80); XCTAssertEqual(s.link, .on); XCTAssertEqual(s.statusByte, 0) }
func testStatusBits() { var s = FakePrinterState(); s.apply(query: "cover=1&nopaper=1&overheat=1&charging=1")
    XCTAssertEqual(PrinterStatus(byte: s.statusByte), PrinterStatus(byte: 0x02 | 0x04 | 0x10 | 0x20)) }
func testOnIsNoChange() { var s = FakePrinterState(); s.apply(query: "on"); XCTAssertEqual(s, FakePrinterState()) }
func testAllParameters() { var s = FakePrinterState()
    s.apply(query: "link=bluetoothOff&battery=15&reply=reject&drop=print&connectDelay=0&printTime=0.25")
    XCTAssertEqual(s.link, .bluetoothOff); XCTAssertEqual(s.battery, 15); XCTAssertEqual(s.reply, .reject)
    XCTAssertTrue(s.dropOnPrint); XCTAssertEqual(s.connectDelay, .zero); XCTAssertEqual(s.printTime, .milliseconds(250)) }
func testInvalidIgnored() { var s = FakePrinterState()
    let log = s.apply(query: "foo=1&battery=abc&battery=101&cover=2&link=maybe")
    XCTAssertEqual(s, FakePrinterState())
    XCTAssertEqual(log, ["fake ignored foo=1", "fake ignored battery=abc", "fake ignored battery=101", "fake ignored cover=2", "fake ignored link=maybe"]) }
func testResetAppliedFirstRegardlessOfOrder() { var s = FakePrinterState(); s.apply(query: "battery=10&cover=1")
    s.apply(query: "nopaper=1&reset=1"); XCTAssertFalse(s.cover); XCTAssertTrue(s.noPaper); XCTAssertEqual(s.battery, 80) }
func testLogLines() { var s = FakePrinterState(); XCTAssertEqual(s.apply(query: "cover=1"), ["fake cover=1"]) }
```
- [ ] **Step 2:** Run, expect FAIL (type missing).
- [ ] **Step 3:** Implement. Parse with `URLComponents(string: "x:?" + query)?.queryItems`.
- [ ] **Step 4:** Run, expect PASS.
- [ ] **Step 5:** Commit `feat: fake printer state and query parser`.

### Task 3: Fake transport answering the protocol

**Files:**
- Create: `Stitky/Fake/FakePrinterTransport.swift`
- Test: `StitkyTests/FakePrinterTransportTests.swift`

**Interfaces:**
- Consumes: `FakePrinterState` (Task 2), `ConnectedTransport` (Task 1), `Command`, `JobRunner`, `printSteps`.
- Produces:
```swift
enum FakeCommand: Equatable {
    case density(UInt8), status, paperGap, wakeup, enable, raster(rows: Int), formFeed, stop
    case model, firmware, serial, battery, unknown(Data)
}
final class FakePrinterTransport: ConnectedTransport, @unchecked Sendable {
    init(state: @escaping @MainActor () -> FakePrinterState, log: @escaping (String) -> Void = { _ in })
    var maxChunk: Int { 200 }
    @MainActor private(set) var received: [FakeCommand]
    /// Called on the first raster chunk when `dropOnPrint` is set (Task 4 hooks the disconnect here).
    var onDropDuringPrint: (@MainActor () -> Void)?
}
```
Replies (reply=normal): density/paperGap → `"OK"`; status → `[statusByte]`; battery → `[0x00, battery]`; model/firmware/serial → ASCII text; stop → `"OK"` after `printTime`; wakeup/enable/raster/formFeed → none. `reply=none` → no reply at all. `reply=reject` → `"ERR"` instead of every `"OK"`. Raster: header `1D 76 30 00 0C 00 lo hi` may arrive with pixel data in the same write; consume exactly `12 × rows` following bytes as data. After `markDisconnected()` every `write`/`awaitReply` throws `.disconnected`.

- [ ] **Step 1: Failing tests** (run through real `JobRunner` with `chunkGap: .zero`, state with `printTime = .zero`)
```swift
func testFullPrintSequenceRecorded() async throws {
    // printSteps(bitmap: .blank240, density: .medium) → received ==
    // [.density(1), .status, .paperGap, .wakeup, .enable, .raster(rows: 240), .formFeed, .stop]
}
func testRasterPixelsThatLookLikeCommandsAreNotParsed() async throws {
    // bitmap whose packed bytes are repeated 10 FF 40 → still exactly one .raster(rows:) and no extra .status
}
func testQueries() async throws { // readInfo == ("D11s", "2.4.9"); readSerial().text == "FAKE00000001"; readBattery() == 80 }
func testCoverOpenStopsBeforeRaster() async { // cover=1 → run throws .notReady("Otevřené víko"); received == [.density(1), .status] }
func testNoPaperAndOverheat() async { // "Došel papír", "Tiskárna se přehřála" }
func testReplyNoneTimesOut() async { // reply=none → run throws .timeout }
func testReplyRejectRejected() async { // reply=reject → run throws .rejected }
func testDisconnectedThrows() async { // markDisconnected() → write throws .disconnected }
func testRxLog() async throws { // log receives "fake rx 10 FF 40" and "fake rx 1D 76 30 00 … (raster 240 rows)" }
```
- [ ] **Step 2:** Run, expect FAIL.
- [ ] **Step 3:** Implement. Keep mutable buffers on `@MainActor` like `BLETransport`; `awaitReply` polls the buffer with `timeout` exactly like `BLETransport.awaitReply`.
- [ ] **Step 4:** Run, expect PASS.
- [ ] **Step 5:** Commit `feat: fake printer transport`.

### Task 4: `FakePrinter` link + session connection tests

**Files:**
- Create: `Stitky/Fake/FakePrinter.swift`
- Test: `StitkyTests/PrinterSessionFakeTests.swift` (+ shared helper `waitUntil(_ timeout: Duration = .seconds(2), _ cond: @MainActor () -> Bool) async throws` in the same file)

**Interfaces:**
- Consumes: Tasks 1–3.
- Produces:
```swift
@MainActor final class FakePrinter: PrinterLink {
    static let id: UUID   // fixed, e.g. UUID(uuidString: "FA4E0000-0000-0000-0000-000000000001")
    init(state: FakePrinterState = .init(), log: @escaping (String) -> Void = { Swift.print("[STITKY] \($0)") })
    private(set) var state: FakePrinterState
    var received: [FakeCommand] { get }   // from the current transport, kept across reconnects
    /// Applies a query and reacts (power change, printer on/off). Returns nothing; logs lines.
    func apply(query: String)
}
```
Behaviour: `power` from `link` (`bluetoothOff` → `.poweredOff`, `unauthorized` → `.unauthorized`, else `.poweredOn`); a change of power calls `linkPowerChanged`. `knows(id)` true for `FakePrinter.id`; `connectedPrinter()` nil. `scan()` while `link=on` → `linkDiscovered(id, name: "FICHERO_FAKE")` after `connectDelay`. `connect` → `linkReady` with a new `FakePrinterTransport` after `connectDelay`, or pending until `link=on`. `link=off` while connected → `markDisconnected` + `linkDisconnected`. `link=on` with pending connect → completes; while scanning → discovery. `stopScan`/`cancel`/a new `apply` cancel stale timers. `dropOnPrint` → on first raster chunk: clear flag, `markDisconnected`, `linkDisconnected`, the write throws `.disconnected`.

- [ ] **Step 1: Failing tests** (session with `connectTimeout: .milliseconds(300)`, state `connectDelay=0`, `printTime=0`, fresh `AppSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!)`)
```swift
func testConnectsAndReadsInfo() async throws {          // 3.1
    // start() → waitUntil state == .ready(name: "FICHERO_FAKE"); model "D11s", firmware "2.4.9", battery 80, counterKey "FAKE00000001"
}
func testNotFoundAfterTimeout() async throws {           // 3.2 link=off → .notFound
}
func testTurnsOnAfterNotFound() async throws {           // 3.3 then apply("link=on") → .ready without retry()
}
func testPrinterOffReconnectsWhenBack() async throws {   // 3.4 ready → link=off → .searching; link=on → .ready
}
func testBluetoothOffAndUnauthorized() async throws {    // 3.5 → .bluetoothOff / .unauthorized; link=on → .ready
}
func testNoReplyConnectsWithoutInfo() async throws {     // 3.6 reply=none → .ready, battery nil, model nil (allow ~7 s: 3 retries × 1 s + timeouts; or skip retries by making them fast — see Step 3)
}
func testRepeatedStartConnectsOnce() async throws {      // Review Focus 5: start() ×3 → exactly one linkReady
}
func testStaleDiscoveryDoesNotFireAfterOff() async throws { // Review Focus 3
}
```
- [ ] **Step 2:** Run, expect FAIL.
- [ ] **Step 3:** Implement `FakePrinter`. If 3.6 makes the suite slow, add `retryDelay: Duration = .seconds(1)` to `PrinterSession.init` (passed to the existing `retrying(times:delay:)` calls) and use `.zero` in tests.
- [ ] **Step 4:** Run, expect PASS.
- [ ] **Step 5:** Commit `feat: fake printer link and session connection tests`.

### Task 5: Session print tests

**Files:**
- Test: `StitkyTests/PrinterSessionFakeTests.swift`

**Interfaces:** Consumes Task 4.

- [ ] **Step 1: Tests** (connected session as in Task 4)
```swift
func testPrintSucceeds() async { // 4.1: await print(.blank240) == true; lastError nil; received suffix [.raster(rows: 240), .formFeed, .stop] }
func testPrinterProblemBlocksRaster() async { // 4.2 for cover/nopaper/overheat: false, lastError matches text, no .raster }
func testRejected() async { // 4.3 lastError == "Tiskárna tisk odmítla" }
func testNoReply() async { // 4.4 lastError == "Tisk nedokončen (vypršel čas)" }
func testDropDuringPrintThenReconnects() async throws { // 4.5 lastError == "Tiskárna se odpojila"; then .ready again; second print succeeds (drop only once) }
func testSimulatedPrintSendsNoRaster() async { // 4.6 settings.simulatePrint = true → received == [.density(_), .status, .paperGap] + post-print battery/status reads }
func testPrinterOffDuringPrint() async { // Review Focus 2: apply("link=off") while print running → returns false, lastError "Tiskárna se odpojila", no hang }
```
- [ ] **Step 2:** Run. Expected PASS if Tasks 1–4 are right; fix the fake (not the session) where a fake deviates from the spec. A session change here is a regression → stop and report.
- [ ] **Step 3:** Commit `test: session print scenarios against fake printer`.

### Task 6: Fake-mode settings and local store

**Files:**
- Modify: `Stitky/App/AppSettings.swift`, `Stitky/History/HistoryContainer.swift`
- Test: `StitkyTests/AppSettingsTests.swift`

**Interfaces:**
- Produces: `AppSettings.init(defaults: UserDefaults = .standard, persistsPrinter: Bool = true)` — when `false`, `printerID/printerName/printerSerial` start `nil` and their `didSet` does not write. `HistoryContainer.make(localStoreName: String? = nil)` — non-nil → only `ModelConfiguration(localStoreName, cloudKitDatabase: .none)` (own file, falls back to in-memory as today).

- [ ] **Step 1: Failing tests**
```swift
func testFakeModeDoesNotPersistPrinter() {
    // defaults with printerID X stored; AppSettings(defaults:, persistsPrinter: false) → printerID nil;
    // set printerID/Name/Serial → defaults still hold X / old values; density change still persists
}
```
- [ ] **Step 2:** Run, expect FAIL. **Step 3:** Implement both. **Step 4:** Run, expect PASS.
- [ ] **Step 5:** Commit `feat: fake mode keeps printer identity and history local`.

### Task 7: App wiring, URL scheme, docs, simulator check

**Files:**
- Modify: `Stitky/App/StitkyApp.swift`, `project.yml` (info → `CFBundleURLTypes: [{CFBundleURLName: cz.hromadnik.stitky, CFBundleURLSchemes: [stitky]}]`), `docs/DEBUGGING.md`
- Create: `Stitky/Fake/FakeLaunch.swift`

**Interfaces:**
- Produces: `enum FakeLaunch { static func printer(arguments: UserDefaults = .standard) -> FakePrinter? }` — reads string key `fakePrinter`; nil when absent; else `FakePrinter(state:)` with the value applied, logs `fake printer on`. `FakeLaunch.handle(_ url: URL, printer: FakePrinter?)` — only `stitky://fake?…`, else no-op.

- [ ] **Step 1:** `StitkyApp.init`: `#if DEBUG` `let fake = FakeLaunch.printer()` → `AppSettings(persistsPrinter: fake == nil)`, `PrinterSession(settings:, link: fake)`, `HistoryContainer.make(localStoreName: fake == nil ? nil : "Fake")`; `#else` today's code. `.onOpenURL` under `#if DEBUG` calls `FakeLaunch.handle`.
- [ ] **Step 2:** Unit test `FakeLaunch.printer(arguments:)` with a suite containing `fakePrinter = "nopaper=1&battery=15"` → state.noPaper, battery 15; absent key → nil. `handle` with `stitky://other?cover=1` → no change.
- [ ] **Step 3:** `xcodegen generate`; full test suite PASS; Release build `xcodebuild build -project Stitky.xcodeproj -scheme Stitky -configuration Release -destination 'generic/platform=iOS Simulator' -quiet` PASS (1.5).
- [ ] **Step 4: Simulator check** (ios-simulator MCP): install Debug build, `xcrun simctl launch booted cz.hromadnik.stitky -fakePrinter on` → screenshot shows connected `FICHERO_FAKE`; `open_url stitky://fake?nopaper=1`, print → error „Došel papír“; `stitky://fake?link=off` → „Hledám tiskárnu…“ then „Tiskárna nenalezena“ after 10 s; `stitky://fake?link=on` → connected; `stitky://fake?link=bluetoothOff` → „Zapni Bluetooth“. Screenshot each.
- [ ] **Step 5:** `docs/DEBUGGING.md`: section „Falešná tiskárna“ with the launch/openurl commands, the parameter table from spec 2.1, and new rows `fake …` in the log table.
- [ ] **Step 6:** Commit `feat: fake printer launch argument and URL scheme`.

### Task 8: Real printer regression (6.1)

- [ ] **Step 1:** Run Debug build on „Lukáš - iPhone 15 Pro“ without `-fakePrinter` (Xcode MCP `RunProject`, console `STITKY`). Check: connects to remembered printer, prints a label, printer off → „Hledám…“/„Tiskárna nenalezena“, printer on → reconnects, Bluetooth off/on in Control Center → „Zapni Bluetooth“ → reconnects. Log matches pre-refactor lines (`state …`, `info …`, `serial …`, `battery …`).
- [ ] **Step 2:** Report result to the author; if anything differs, stop and debug before merging. Update `BACKLOG.md` (new done item).
- [ ] **Step 3:** Commit `docs: backlog – fake printer done`.
