# Podrobnosti tiskárny v Nastavení – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** V sekci „Tiskárna“ v Nastavení zobrazit ID zařízení (sériové číslo) a číst a nastavovat čas automatického vypnutí tiskárny.

**Architecture:** Dva nové příkazy (`10 FF 13` čtení, `10 FF 12 HI LO` zápis) v `Command` a `JobRunner`. `PrinterSession` čte hodnotu jen po připojení a zapisuje ji přes sériovou frontu. Při neúspěchu vrátí původní hodnotu. Falešná tiskárna oba příkazy simuluje. `SettingsView` přidá dva řádky. Popisky a volby menu jsou čisté funkce v `StatusText.swift`.

**Tech Stack:** Swift, SwiftUI, XCTest, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-11-26-printer-details-design.md`. Mockup: Design „Fichero Štítky – obrazovky“, artboardy 39–46.

## Global Constraints

- Texty jsou přesně podle zadání: `Automatické vypnutí`, `ID zařízení`, `Nikdy`, `N min` (např. `5 min`), `–`, upozornění `Automatické vypnutí se nepodařilo nastavit` s tlačítkem `OK`.
- Volby menu: 0 (Nikdy), 5, 10, 20, 30, 60 min. Hodnota mimo volby se přidá a seřadí podle velikosti.
- Čas vypnutí se čte **jen** po připojení a po změně. Nikdy při otevření Nastavení, po tisku ani časovačem (3.3).
- Hodnota se v aplikaci nikam neukládá. Žije jen v tiskárně a v `PrinterSession` (4.6).
- Výpis do konzole: `autoOff 5` po přečtení, `autoOff set 10` po úspěšném zápisu (prefix `[STITKY]` přidá `log`).
- Po přidání souborů spustit `xcodegen generate`. Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -quiet`.

## Review Focus

1. **Spojení spadne během zápisu.** Řádek se vrátí na původní hodnotu a aplikace nespadne. Hodnota se zahodí, protože `teardown` nuluje `autoOff`. Test: Task 3, `testSetAutoOffDisconnectedMidWrite`.
2. **Krátká nebo nesmyslná odpověď na `10 FF 13`** (1 bajt, prázdná). Má skončit chybou `rejected`, ne pádem nebo nesmyslným číslem. Řádek pak ukáže `–`. Test: Task 1, `testReadAutoOffShortReplyRejected`.
3. **Hodnota nad 60 nebo velká** (např. 120, 256). Musí se správně složit ze dvou bajtů a zařadit do menu. Testy: Task 1, `testReadAutoOffTwoBytes`, a Task 4, `testOptionsInsertSorted`.
4. **Výměna tiskárny** („Zapomenout“ a připojení jiné tiskárny). Nesmí zůstat čas vypnutí staré tiskárny. Test: Task 3, `testForgetClearsAutoOff`.
5. **Zápis během tisku.** Zápis se zařadí za tisk do sériové fronty a tisk nenaruší. UI ho během tisku nepustí (4.5). Pokrývá to sériová fronta a UI kontroluje `session.busy`, ověří se ručně v Tasku 5.

---

### Task 1: Příkazy a `JobRunner`

**Files:**
- Modify: `Stitky/Core/Commands.swift` (za `getBattery`)
- Modify: `Stitky/Core/JobRunner.swift` (za `readSerial`)
- Test: `StitkyTests/CommandsTests.swift`, `StitkyTests/JobRunnerTests.swift`

**Interfaces:**
- Produces: `Command.getAutoOff() -> Data` = `10 FF 13`. `Command.setAutoOff(minutes: Int) -> Data` = `10 FF 12 HI LO`, kde `HI = minutes / 256` a `LO = minutes % 256`. `JobRunner.readAutoOff() async throws -> Int`. `JobRunner.writeAutoOff(_ minutes: Int) async throws`.

- [ ] **Step 1: Failing testy**

```swift
// CommandsTests
func testAutoOffBytes() {
    XCTAssertEqual(Command.getAutoOff(), Data([0x10, 0xFF, 0x13]))
    XCTAssertEqual(Command.setAutoOff(minutes: 0), Data([0x10, 0xFF, 0x12, 0x00, 0x00]))
    XCTAssertEqual(Command.setAutoOff(minutes: 10), Data([0x10, 0xFF, 0x12, 0x00, 0x0A]))
    XCTAssertEqual(Command.setAutoOff(minutes: 300), Data([0x10, 0xFF, 0x12, 0x01, 0x2C]))
}

// JobRunnerTests – FakeTransport bere stringy; "\u{0}\u{5}" = 00 05
func testReadAutoOff() async throws {
    let r = JobRunner(transport: FakeTransport(replies: ["\u{0}\u{5}"], maxChunk: 237), chunkGap: .zero)
    let v = try await r.readAutoOff()
    XCTAssertEqual(v, 5)
}
func testReadAutoOffTwoBytes() async throws {           // 01 00 = 256
    let r = JobRunner(transport: FakeTransport(replies: ["\u{1}\u{0}"], maxChunk: 237), chunkGap: .zero)
    let v = try await r.readAutoOff()
    XCTAssertEqual(v, 256)
}
func testReadAutoOffShortReplyRejected() async {
    let r = JobRunner(transport: FakeTransport(replies: ["\u{5}"], maxChunk: 237), chunkGap: .zero)
    await XCTAssertThrowsErrorAsync(try await r.readAutoOff(), .rejected)
}
func testWriteAutoOff() async throws {
    let t = FakeTransport(replies: ["OK"], maxChunk: 237)
    try await JobRunner(transport: t, chunkGap: .zero).writeAutoOff(10)
    XCTAssertEqual(t.writes, [Command.setAutoOff(minutes: 10)])
}
func testWriteAutoOffRejected() async {
    let r = JobRunner(transport: FakeTransport(replies: ["ERR"], maxChunk: 237), chunkGap: .zero)
    await XCTAssertThrowsErrorAsync(try await r.writeAutoOff(10), .rejected)
}
```

- [ ] **Step 2: Spustit testy a ověřit, že padají** (nedefinované symboly).
- [ ] **Step 3: Implementace.** `readAutoOff` vezme **poslední dva** bajty odpovědi jako big-endian. Když jsou méně než 2 bajty, vyhodí `PrintError.rejected`. `writeAutoOff` použije `request` a pak `isOK`, jinak vyhodí `.rejected`. Timeout má být 2 s, stejně jako ostatní dotazy.
- [ ] **Step 4: Testy PASS.**
- [ ] **Step 5: Commit** `feat: auto-off read/write commands`

### Task 2: Falešná tiskárna umí čas vypnutí

**Files:**
- Modify: `Stitky/Fake/FakePrinterState.swift`, `Stitky/Fake/FakePrinterTransport.swift`, `Stitky/Fake/FakePrinter.swift`
- Modify: `docs/DEBUGGING.md` (tabulka parametrů)
- Test: `StitkyTests/FakePrinterStateTests.swift`, `StitkyTests/FakePrinterTransportTests.swift`

**Interfaces:**
- Consumes: Task 1 (`Command.*AutoOff`, `JobRunner.readAutoOff/writeAutoOff`).
- Produces: `FakePrinterState.autoOff: Int` (výchozí 5) a query parametr `autoOff` (celé číslo 0…65535, jinak ignorováno). `FakeCommand.autoOff` a `FakeCommand.setAutoOff(Int)`. `FakePrinterTransport.onSetAutoOff: (@MainActor (Int) -> Void)?`. `FakePrinter` v `completeConnect` hook napojí na `self.state.autoOff = m`, stejně jako `onDropDuringPrint`.

- [ ] **Step 1: Failing testy**

```swift
// FakePrinterStateTests
func testAutoOff() {
    var s = FakePrinterState()
    XCTAssertEqual(s.autoOff, 5)
    XCTAssertEqual(s.apply(query: "autoOff=15"), ["fake autoOff=15"])
    XCTAssertEqual(s.autoOff, 15)
    XCTAssertEqual(s.apply(query: "autoOff=-1&autoOff=x&autoOff=70000"),
                   ["fake ignored autoOff=-1", "fake ignored autoOff=x", "fake ignored autoOff=70000"])
    XCTAssertEqual(s.autoOff, 15)
}

// FakePrinterTransportTests
func testAutoOffRead() async throws {
    let (t, r) = make { $0.autoOff = 15 }
    let v = try await r.readAutoOff()
    XCTAssertEqual(v, 15)
    XCTAssertEqual(t.received, [.autoOff])
}
func testAutoOffWriteCallsHook() async throws {
    let (t, r) = make()
    var stored: Int?
    t.onSetAutoOff = { stored = $0 }
    try await r.writeAutoOff(300)
    XCTAssertEqual(t.received, [.setAutoOff(300)])
    XCTAssertEqual(stored, 300)
}
func testAutoOffWriteRejectedKeepsValue() async {
    let (t, r) = make { $0.reply = .reject }
    var stored: Int?
    t.onSetAutoOff = { stored = $0 }
    await XCTAssertThrowsErrorAsync(try await r.writeAutoOff(10), .rejected)
    XCTAssertNil(stored)
}
```

- [ ] **Step 2: Testy FAIL.**
- [ ] **Step 3: Implementace.**
  - `match`: `10 FF 13` → `.autoOff` (3 bajty). `10 FF 12` s aspoň 5 bajty → `.setAutoOff(hi*256+lo)` (5 bajtů).
  - `record`: `.autoOff` odpoví `[hi, lo]` z `current.autoOff`. `.setAutoOff(m)` odpoví `ok`, a jen když `reply == .normal`, zavolá `onSetAutoOff?(m)`. Kontrola `reply != .none` na začátku `record` zůstává.
  - Do `DEBUGGING.md` přidat řádek tabulky `` | `autoOff` | minuty `0`–`65535` | odpověď na `10 FF 13`, zápis `10 FF 12` ji změní (výchozí 5) | ``.
- [ ] **Step 4: Testy PASS** (celé `FakePrinter*Tests`).
- [ ] **Step 5: Commit** `feat: fake printer auto-off`

### Task 3: `PrinterSession` čte a zapisuje čas vypnutí

**Files:**
- Modify: `Stitky/BLE/PrinterSession.swift`
- Test: `StitkyTests/PrinterSessionFakeTests.swift`

**Interfaces:**
- Consumes: Task 1 a 2.
- Produces:
  - `@Published private(set) var autoOff: Int?`, kde nil = nenačteno nebo nepřipojeno.
  - `@Published private(set) var savingAutoOff = false`.
  - `func setAutoOff(_ minutes: Int) async -> Bool`, kde true = tiskárna potvrdila.

- [ ] **Step 1: Failing testy** (helpery `makeSession`, `waitUntil`, `ready` už v souboru jsou)

```swift
// 3.1
func testConnectReadsAutoOff() async throws {
    let (session, _) = makeSession(query: "autoOff=15")
    session.start()
    try await waitUntil { session.autoOff == 15 }
}
// 4.1, 4.6
func testSetAutoOff() async throws {
    let (session, fake) = makeSession()
    session.start()
    try await waitUntil { session.autoOff == 5 }
    let ok = await session.setAutoOff(10)
    XCTAssertTrue(ok)
    XCTAssertEqual(session.autoOff, 10)
    XCTAssertFalse(session.savingAutoOff)
    XCTAssertEqual(fake.state.autoOff, 10)
}
// 4.4
func testSetAutoOffNoReplyReverts() async throws {
    let (session, fake) = makeSession()
    session.start()
    try await waitUntil { session.autoOff == 5 }
    fake.apply(query: "reply=none")
    let ok = await session.setAutoOff(10)
    XCTAssertFalse(ok)
    XCTAssertEqual(session.autoOff, 5)
    XCTAssertFalse(session.savingAutoOff)
}
// Review Focus 1
func testSetAutoOffDisconnectedMidWrite() async throws {
    let (session, fake) = makeSession()
    session.start()
    try await waitUntil { session.autoOff == 5 }
    fake.apply(query: "reply=none")
    async let ok = session.setAutoOff(10)
    fake.apply(query: "link=off")
    let result = await ok
    XCTAssertFalse(result)
    XCTAssertNil(session.autoOff)          // teardown proběhl
}
// 3.4: neodpovídá při připojení → nil, bez chyby
// Rozšířit existující testNoReplyConnectsWithoutInfo o XCTAssertNil(session.autoOff)
// Review Focus 4
func testForgetClearsAutoOff() async throws {
    let (session, _) = makeSession()
    session.start()
    try await waitUntil { session.autoOff == 5 }
    session.forget()
    XCTAssertNil(session.autoOff)
}
// 3.3: žádné další čtení
func testAutoOffReadOnlyOnConnect() async throws {
    let (session, fake) = makeSession()
    session.start()
    try await waitUntil { session.autoOff == 5 }
    session.refreshBattery()
    _ = await session.print(.blank240)
    XCTAssertEqual(fake.received.filter { $0 == .autoOff }.count, 1)
}
```

- [ ] **Step 2: Testy FAIL.**
- [ ] **Step 3: Implementace.**
  - `refreshInfo`: po načtení sériového čísla a před `refreshStatus()` přidat `retrying(times: 3, …) { serial { r.readAutoOff() } }`. Při úspěchu nastavit `autoOff` a zalogovat `autoOff \(v)`. Při neúspěchu nic.
  - `teardown`: přidat `autoOff = nil` a `savingAutoOff = false`.
  - `setAutoOff`: když stav není `.ready`, je `busy` nebo `savingAutoOff`, vrátit `false`. Jinak zapamatovat původní hodnotu `old`, nastavit `autoOff = minutes` a `savingAutoOff = true`. Pak `try await serial { r.writeAutoOff(minutes) }`. Při úspěchu zalogovat `autoOff set \(minutes)` a vrátit `true`. Při chybě obnovit `autoOff = old`, ale jen pokud `transport` pořád existuje (po teardown zůstane nil), a vrátit `false`. `savingAutoOff = false` nastavit v `defer`. `lastError` nenastavovat, protože chybu ukazuje UI jako upozornění.
- [ ] **Step 4: Testy PASS** (celý `PrinterSessionFakeTests`).
- [ ] **Step 5: Commit** `feat: read and set printer auto-off`

### Task 4: Řádky v Nastavení

**Files:**
- Modify: `Stitky/Core/StatusText.swift` (nový `enum AutoOffText`)
- Modify: `Stitky/UI/SettingsView.swift`
- Test: `StitkyTests/StatusTextTests.swift`

**Interfaces:**
- Consumes: Task 3 (`session.autoOff`, `session.savingAutoOff`, `session.setAutoOff`), `settings.printerSerial`.
- Produces: `AutoOffText.presets: [Int] = [0, 5, 10, 20, 30, 60]`. `AutoOffText.label(_ minutes: Int?) -> String`, kde nil → `–`, 0 → `Nikdy`, jinak `"\(n) min"`. `AutoOffText.options(current: Int?) -> [Int]`, což jsou presets plus `current`, bez duplicit a seřazené vzestupně.

- [ ] **Step 1: Failing testy**

```swift
func testAutoOffLabel() {
    XCTAssertEqual(AutoOffText.label(nil), "–")
    XCTAssertEqual(AutoOffText.label(0), "Nikdy")
    XCTAssertEqual(AutoOffText.label(5), "5 min")
    XCTAssertEqual(AutoOffText.label(120), "120 min")
}
func testOptionsInsertSorted() {
    XCTAssertEqual(AutoOffText.options(current: nil), [0, 5, 10, 20, 30, 60])
    XCTAssertEqual(AutoOffText.options(current: 5), [0, 5, 10, 20, 30, 60])
    XCTAssertEqual(AutoOffText.options(current: 15), [0, 5, 10, 15, 20, 30, 60])
    XCTAssertEqual(AutoOffText.options(current: 120), [0, 5, 10, 20, 30, 60, 120])
}
```

- [ ] **Step 2: FAIL → implementace `AutoOffText` → PASS.**
- [ ] **Step 3: `SettingsView`, sekce „Tiskárna“ podle zadání 1.1 a mockupu 39–46:**
  - Za řádek „Baterie“ přidat, jen když je tiskárna připojená, řádek `LabeledContent("Automatické vypnutí")`. Obsah je `Menu`, v něm `Picker` (inline) přes `AutoOffText.options(current: session.autoOff)` s popisky `AutoOffText.label`. Popisek menu je `HStack`: `ProgressView().controlSize(.mini)`, když `savingAutoOff`, pak hodnota šedě a `Image(systemName: "chevron.up.chevron.down")`. Při `disabled` se chevron nezobrazuje. Řádek je `.disabled(session.autoOff == nil || session.savingAutoOff || session.busy)` a disabled hodnota je `–` v `.tertiary`.
  - Výběr spustí `Task { if !(await session.setAutoOff(m)) { showAutoOffError = true } }`, jen když se `m` liší od aktuální hodnoty.
  - Za něj přidat, když `settings.printerSerial` není nil, řádek `LabeledContent("ID zařízení")`: hodnota `.font(.body.monospaced())`, `.foregroundStyle(.secondary)`, `.textSelection(.enabled)`. Ukazuje se i bez připojení.
  - Přidat `.alert("Automatické vypnutí se nepodařilo nastavit", isPresented: $showAutoOffError) { Button("OK") {} }`.
  - Poznámka pod sekcí zůstává beze změny (3.5).
- [ ] **Step 4: Build a celé testy PASS.**
- [ ] **Step 5: Commit** `feat: auto-off and device ID rows in Settings`

### Task 5: Dokumentace a ověření

**Files:**
- Modify: `docs/DEBUGGING.md`, `BACKLOG.md`

- [ ] **Step 1: `DEBUGGING.md`.**
  - Do výpisu přidat řádky `autoOff 5` (po připojení) a `autoOff set 10` (po změně).
  - V oddílu „Baterie a automatické vypnutí“ nahradit „aplikace ho nepoužívá“ za odkaz na zadání `2026-11-26-printer-details-design.md`.
  - Přidat zjištění: MAC adresu oficiální aplikace bere z Androidu, tiskárna ji nevrací.
- [ ] **Step 2: Simulátor s falešnou tiskárnou** (`-fakePrinter on`): projít stavy 39–46.
  - `autoOff=15` → hodnota 15 je v menu.
  - `reply=none`, pak změna → upozornění, řádek se vrátí na původní hodnotu.
  - `link=off` → řádek Automatické vypnutí zmizí, ID zůstane.
  - Screenshoty porovnat s mockupem.
- [ ] **Step 3: Release build** `xcodebuild build -project Stitky.xcodeproj -scheme Stitky -configuration Release -destination 'generic/platform=iOS Simulator' -quiet` PASS. Falešná tiskárna je jen v `#if DEBUG`.
- [ ] **Step 4: Skutečná tiskárna (iPhone).** Změnit čas na 10 min, vypnout a zapnout tiskárnu. Po novém připojení musí řádek ukázat 10 min (4.6). Pak vrátit 5 min. Ověřuje to zápis `10 FF 12`, který zatím nikdo nezkoušel.
- [ ] **Step 5: `BACKLOG.md`** doplnit položku jako hotovou s odkazem na zadání. Commit `docs: printer details done`.
