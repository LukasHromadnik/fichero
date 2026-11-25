# Počítadlo štítků – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Count successful prints per printer roll, synced across the user's devices, and show remaining / total in Settings and (when low) in the main-screen status pill.

**Architecture:** Two new SwiftData models (`LabelRoll`, `RollTally`) live in the existing CloudKit container next to `HistoryLabel`. Each device writes only its own `RollTally` row per roll, so CloudKit merges never lose prints. A pure function turns the fetched rows into a `CounterStatus`; views read rows with `@Query`, so CloudKit imports update them live. The printer is identified by its serial number (`PrinterSession` already reads it), stored in `AppSettings`.

**Tech Stack:** Swift 5, SwiftUI, SwiftData + CloudKit, XCTest, XcodeGen (`xcodegen generate` after adding files).

**Spec:** `docs/superpowers/specs/2026-11-25-label-counter-design.md` (Czech given-when-then; scenario numbers below such as "3.2" refer to it). Mockups: https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5 artboards 29–38. The spec wins over mockups.

## Global Constraints

- iOS 17.0, iPhone only, Swift 5 language mode, no new dependencies.
- CloudKit-compatible models: every stored attribute has a default value, no `@Attribute(.unique)`, no relationships.
- UI copy is Czech, exactly as in the spec: „Štítky“, „Nová role…“, „Nastavit roli…“, dialog title „Nová role“, message „Kolik štítků je v nové roli?“, field placeholder „Počet štítků“, buttons „Zrušit“ / „Uložit“, Settings footer „Novou roli jde nastavit jen s připojenou tiskárnou.“
- Settings value format `"<remaining> / <total>"`, negative uses U+2212 `−` (e.g. `−3 / 120`).
- Pill format `"· <n> štítků|štítek|štítky"`, n = max(0, remaining); 0 → `0 štítků`, 1 → `1 štítek`, 2–4 → `N štítky`, ≥5 → `N štítků`.
- Colour levels, first match wins: critical (`remaining < 10` or `remaining*10 < total`) → `.red`; low (`remaining*4 <= total`) → `.orange`; else normal → default text colour (`.primary`). Same rule for Settings and pill; pill only shows low/critical.
- Never block or fail a print because of the counter; counter errors only log `[STITKY] counter …`.
- Debug logs keep the `[STITKY]` prefix (see `docs/DEBUGGING.md`).
- Simulated prints (`settings.simulatePrint`) and failed prints never count.
- After adding Swift files run `xcodegen generate`. Tests: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 17' -quiet`.

## Review Focus

1. Print right after connect, before the serial is read (2.9) → counted under remembered serial, else name; never dropped silently when a roll exists for that key.
2. Switching to a different printer must not inherit the previous printer's remembered serial (1.4) → serial cleared when `printerID` changes and on forget.
3. Two devices offline (2.8) and two rolls created concurrently (5.7) → sum of per-device tallies of the newest roll only.
4. Dialog input: paste of non-digits, 5+ digits, `0`, empty (5.5) → field keeps only digits, max 4 chars, „Uložit“ disabled unless 1…9999.
5. Settings open while a test pattern prints or a CloudKit change arrives (3.5) → value updates without reopening (requires `@Query`, not a one-off fetch).

---

### Task 1: Counter model and rules

**Files:**
- Create: `Stitky/Counter/LabelRoll.swift` (both `@Model` classes)
- Create: `Stitky/Counter/LabelCounter.swift` (`CounterStatus`, `CounterLevel`, `LabelCounter`, `CounterText`)
- Modify: `Stitky/History/HistoryContainer.swift` (register the two models in every `ModelContainer(for:)` call)
- Test: `StitkyTests/LabelCounterTests.swift`

**Interfaces:**
- Produces:
  - `@Model final class LabelRoll { var id: UUID = UUID(); var printerKey: String = ""; var total: Int = 0; var createdAt: Date = Date.distantPast; init(printerKey: String, total: Int, createdAt: Date) }`
  - `@Model final class RollTally { var rollID: UUID = UUID(); var deviceID: String = ""; var count: Int = 0; init(rollID: UUID, deviceID: String, count: Int) }`
  - `struct CounterStatus: Equatable { let remaining: Int; let total: Int; var level: CounterLevel }`
  - `enum CounterLevel: Equatable { case normal, low, critical; static func of(remaining: Int, total: Int) -> CounterLevel }`
  - `@MainActor enum LabelCounter`:
    - `static func currentRoll(_ rolls: [LabelRoll], printerKey: String) -> LabelRoll?` — newest `createdAt` for the key; tie → greater `id.uuidString`.
    - `static func status(rolls: [LabelRoll], tallies: [RollTally], printerKey: String) -> CounterStatus?` — nil without a roll; used = sum of `count` of all tallies with the current roll's id.
    - `static func startRoll(printerKey: String, total: Int, at: Date = .now, in: ModelContext) throws`
    - `static func recordPrint(printerKey: String, deviceID: String, in: ModelContext) throws -> CounterStatus?` — no roll → no write, returns nil; else increments this device's tally for the current roll (creates it with count 1 if missing), saves, returns the new status.
  - `enum CounterText { static func settings(_ s: CounterStatus) -> String; static func pill(remaining: Int) -> String }` (pill text without the leading `· `).

- [ ] **Step 1: Write the failing tests** in `LabelCounterTests` (in-memory container with `HistoryLabel`, `LabelRoll`, `RollTally`, pattern as `HistoryStoreTests`):
  - `testNoRollMeansNoStatusAndNoWrite`: `recordPrint` returns nil, `RollTally` fetch count 0.
  - `testPrintDecrementsRemaining`: `startRoll(key "SN1", total 120)`, 33 × `recordPrint(deviceID "A")` → status `CounterStatus(remaining: 87, total: 120)`.
  - `testTalliesFromTwoDevicesAreSummed` (2.8): roll 50, device A 5×, device B 3× → remaining 42; exactly 2 `RollTally` rows.
  - `testNewRollResetsUsage` (5.6): roll 120, 100 prints, `startRoll(total 120, later date)` → remaining 120.
  - `testNewestRollWinsAcrossDevices` (5.7): two rolls for same key at t1 (total 80) and t2 (total 150) inserted directly, tally on t1 roll → status total 150, remaining 150.
  - `testRollsArePerPrinter` (1.4): rolls for "SN1" and "SN2" independent.
  - `testNegativeRemaining` (2.6): roll 2, 3 prints → remaining −1.
  - `testLevels`: `(87,120)→.normal`, `(30,120)→.low`, `(31,120)→.normal`, `(11,120)→.critical`, `(12,120)→.low`, `(9,40)→.critical`, `(0,120)→.critical`, `(-3,120)→.critical`.
  - `testSettingsText`: `87 / 120`; `−3 / 120` (U+2212).
  - `testPillText`: 0→`0 štítků`, −3→`0 štítků`, 1→`1 štítek`, 2→`2 štítky`, 4→`4 štítky`, 5→`5 štítků`, 30→`30 štítků`.
- [ ] **Step 2:** `xcodegen generate`, run tests → FAIL (types missing).
- [ ] **Step 3: Implement** the files above. `HistoryContainer.make()` passes `HistoryLabel.self, LabelRoll.self, RollTally.self` to all three `ModelContainer` initialisers. Pill plural uses n = max(0, remaining) (Czech rule: 1 → štítek, 2…4 → štítky, else štítků).
- [ ] **Step 4:** Run full test suite → PASS.
- [ ] **Step 5: Commit** `feat: label roll counter model and rules`.

### Task 2: Printer identity and device ID

**Files:**
- Modify: `Stitky/App/AppSettings.swift`
- Create: `Stitky/Counter/PrinterKey.swift`
- Modify: `Stitky/BLE/PrinterSession.swift`
- Test: `StitkyTests/AppSettingsTests.swift`, `StitkyTests/PrinterKeyTests.swift`

**Interfaces:**
- Consumes: `JobRunner.readSerial() -> (text: String, hex: String)` (exists).
- Produces:
  - `AppSettings.printerSerial: String?` (`@Published`, persisted, key `"printerSerial"`).
  - `AppSettings.deviceID: String` (`let`, generated `UUID().uuidString` on first use and persisted under `"deviceID"`; stable across `AppSettings` instances on the same defaults; never synced).
  - `enum PrinterKey { static func resolve(serial: String?, name: String?) -> String? }` — trimmed non-empty serial wins, else trimmed non-empty name, else nil.
  - `PrinterSession.counterKey: String?` = `PrinterKey.resolve(serial: settings.printerSerial, name: settings.printerName)`.

- [ ] **Step 1: Failing tests:**
  - `testPrinterSerialPersists`, `testDeviceIDIsStable` (same id from two `AppSettings(defaults:)` on one suite, non-empty), different suites → different ids.
  - `PrinterKeyTests`: `("D263W172621686","FICHERO_5836_BLE")→"D263W172621686"`, `("  ","FICHERO_5836_BLE")→"FICHERO_5836_BLE"`, `(nil,nil)→nil`, `(nil,"")→nil`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3: Implement.** In `PrinterSession`:
  - `didBecomeReady`: if `p.identifier != settings.printerID` (before overwriting it) set `settings.printerSerial = nil`.
  - `refreshInfo` serial block: if trimmed `sn.text` is non-empty, `settings.printerSerial = sn.text` (keep the existing log line).
  - `forget()`: also `settings.printerSerial = nil`.
  - Add `counterKey` as above.
- [ ] **Step 4:** Tests PASS.
- [ ] **Step 5: Commit** `feat: identify printer by serial for label counter`.

### Task 3: Count successful prints

**Files:**
- Modify: `Stitky/UI/MainView.swift` (print button success path)
- Modify: `Stitky/UI/SettingsView.swift` (test pattern button)
- Create: `Stitky/Counter/CounterRecorder.swift`
- Modify: `docs/DEBUGGING.md` (log table rows)
- Test: `StitkyTests/LabelCounterTests.swift`

**Interfaces:**
- Consumes: Task 1 `LabelCounter.recordPrint`, Task 2 `counterKey`, `deviceID`.
- Produces: `@MainActor enum CounterRecorder { static func printed(printerKey: String?, deviceID: String, simulated: Bool, in: ModelContext) }` — returns without writing when `simulated` or `printerKey == nil`; calls `recordPrint`; logs `[STITKY] counter <key> roll <total> used <total-remaining>` on a counted print; catches errors and logs `[STITKY] counter: <error>`; never throws.
  Also log `[STITKY] counter <key> new roll <total>` from the UI save path in Task 4 (add a `CounterRecorder.startRoll(printerKey:total:in:)` wrapper here that does the log + error handling).

- [ ] **Step 1: Failing tests:** `testRecorderSkipsSimulated` (roll 10, `printed(simulated: true)` → remaining 10), `testRecorderSkipsMissingKey` (no throw, no tally rows), `testRecorderCounts` (remaining 9), `testStartRollWrapperCreatesRoll`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3: Implement.** Call sites capture `let simulated = settings.simulatePrint` and `let key = session.counterKey` **before** `await session.print(...)`; after it returns true call `CounterRecorder.printed(...)` with `modelContext` (`@Environment(\.modelContext)`; SettingsView is a sheet of MainView and inherits the container). MainView: right after the existing history record. SettingsView test pattern: `Task { if await session.print(...) { CounterRecorder.printed(...) } }`. Add rows to the DEBUGGING.md table: `counter <SN> roll <celkem> used <použito>` (po započítaném tisku) and `counter <SN> new roll <celkem>` (po založení role).
- [ ] **Step 4:** Tests PASS.
- [ ] **Step 5: Commit** `feat: count successful prints against the current roll`.

### Task 4: Settings row and „Nová role“ dialog

**Files:**
- Modify: `Stitky/UI/SettingsView.swift`
- Create: `Stitky/Counter/RollInput.swift`
- Test: `StitkyTests/RollInputTests.swift`

**Interfaces:**
- Consumes: Tasks 1–3.
- Produces: `enum RollInput { static func sanitize(_ s: String) -> String; static func value(_ s: String) -> Int? }` — sanitize keeps ASCII digits only, first 4; value returns Int in 1...9999 else nil.

- [ ] **Step 1: Failing tests:** sanitize `"12a3"→"123"`, `"12345"→"1234"`, `" 9 "→"9"`, `"−5"→"5"`; value `""→nil`, `"0"→nil`, `"0120"→120`, `"9999"→9999`, `"abc"→nil`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3: Implement UI** in section „Tiskárna“, between the printer row and „Zapomenout tiskárnu“, only when `session.knownPrinterName != nil` and `session.counterKey != nil` (3.3):
  - `@Query` all `LabelRoll` and `RollTally`; `status = LabelCounter.status(rolls:tallies:printerKey:)`.
  - With status: `LabeledContent("Štítky") { Text(CounterText.settings(status)).monospacedDigit().foregroundStyle(color(status.level)) }` then `Button("Nová role…")`. Without: `Button("Nastavit roli…")` (3.4). Both `.disabled(!connected)` (3.2).
  - Section footer when `!connected` and the counter rows are shown: „Novou roli jde nastavit jen s připojenou tiskárnou.“
  - Dialog: `.alert("Nová role", isPresented:)` with `TextField("Počet štítků", text: $draft).keyboardType(.numberPad)`, `onChange(of: draft) { draft = RollInput.sanitize($0) }` when it differs, `Button("Zrušit", role: .cancel)`, `Button("Uložit") { CounterRecorder.startRoll(...) }.disabled(RollInput.value(draft) == nil)`, message `Text("Kolik štítků je v nové roli?")`. On open: `draft = status.map { String($0.total) } ?? ""` (5.1, 5.2).
  - Colour helper: `.normal → .primary`, `.low → .orange`, `.critical → .red`.
- [ ] **Step 4:** Tests PASS. Build and run on the iPhone 17 simulator: open Settings, set roll 120, check `120 / 120`; check that „Uložit“ is disabled for empty/0. If the alert ignores `.disabled`, replace the alert with a `.sheet` containing a `Form` with the same texts and a toolbar „Zrušit“/„Uložit“ and record that in the report.
- [ ] **Step 5: Commit** `feat: label counter in settings with new roll dialog`.

### Task 5: Status pill shows low stock

**Files:**
- Modify: `Stitky/UI/MainView.swift` (`StatusPill`)

**Interfaces:**
- Consumes: Tasks 1–2 (`LabelCounter.status`, `CounterText.pill`, `CounterLevel`, `session.counterKey`).

- [ ] **Step 1:** In `StatusPill`, add `@Query` for `LabelRoll` and `RollTally`. In `case .ready`, after the battery text: when `counterKey` resolves to a status whose level is `.low` or `.critical`, add `Text("· " + CounterText.pill(remaining: s.remaining)).fontWeight(.semibold).foregroundStyle(.orange / .red)`. Nothing in other states or at `.normal` (6.1, 6.6). Pill keeps `.lineLimit(1)`.
- [ ] **Step 2:** Full test suite PASS and the app builds. The simulator has no printer (pill never reaches `.ready`), so the visual check of the pill happens in Task 6 on the device; the level/text rules are covered by Task 1 tests.
- [ ] **Step 3: Commit** `feat: show low label stock in status pill`.

### Task 6: Device run

- [ ] Run on „Lukáš - iPhone 15 Pro“ via Xcode MCP (`RunProject`, re-select destination after `xcodegen generate`). Check console `GetConsoleOutput pattern "STITKY"` shows `serial …`. Report the result; the user tests the scenarios on the device.
