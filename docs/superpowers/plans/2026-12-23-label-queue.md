# Fronta štítků – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Štítky jdou ukládat do synchronizované fronty bez tiskárny a u tiskárny je vytisknout jedním tlačítkem.

**Architecture:** Nový SwiftData model `QueuedLabel` ve stejném CloudKit úložišti jako historie. `PrinterSession` dostane dávku (`beginBatch`/`endBatch`), během níž je `busy` pořád `true`, takže nic jiného netiskne. `QueuePrinter` si před každým štítkem znovu načte frontu; potvrzený štítek hned smaže z úložiště a jen dočasně ho drží pro zelený překryv.

**Tech Stack:** Swift, SwiftUI, SwiftData + CloudKit, XCTest, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-23-label-queue-design.md` (mockup: stavy 67–95 v https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-Queue). Zadání má přednost před mockupem.

## Global Constraints

- iOS 17.0, jen Apple frameworky. CloudKit: každý atribut má výchozí hodnotu, žádné `.unique`.
- Texty přesně podle zadání: „Do fronty“, „Fronta“, „Vytisknout vše (5)“, „Tisknu 1 z 5…“, „Zastavit“, „Zastavuji…“, „Smazat vše“, „Nevejde se, uprav ho“.
- Tisk nikdy nezačne sám: žádné volání tisku z připojení ani ze spuštění (3.1, 3.6, 3.10).
- Po přidání/odebrání souboru `xcodegen generate`. Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath .build-sim -quiet`.
- UI ověřit na simulátoru s `-fakePrinter`, ne na iPhonu uživatele.

## Review Focus

1. Tiskárna se odpojí mezi dvěma štítky (ne uprostřed): běh skončí hláškou „Tiskárna se odpojila“ a nic se nesmaže. → Task 2 `testDisconnectedBetweenLabelsStops`
2. Dva štítky se stejným časem přidání (sync): pořadí je na obou zařízeních stejné. → Task 1 `testSameTimeHasStableOrder`
3. Dva úplně stejné štítky ve frontě: potvrzení jednoho nesmí smazat oba. → Task 2 `testIdenticalLabelsPrintTwice`
4. Dvojité ťuknutí na „Vytisknout vše“ nespustí dva běhy. → Task 2 `testSecondRunIsIgnored`
5. Chyba z běhu zmizí hned po konci, protože dotaz na stav po dávce přepíše `lastError`. → Task 2 `testTimeoutKeepsErrorAndLabel`

---

### Task 1: Úložiště fronty (1.2, 1.4, 1.6, 2.4, 2.5, 2.8, 4.x)

**Files:**
- Create: `Stitky/Queue/QueuedLabel.swift`, `Stitky/Queue/QueueStore.swift`
- Modify: `Stitky/History/HistoryContainer.swift` (oba `ModelContainer(for:)` + `QueuedLabel.self`)
- Test: `StitkyTests/QueueStoreTests.swift`

**Interfaces – Produces:**
- `@Model final class QueuedLabel { var id: UUID; var text: String; var layout: String; var lengthMM: Int; var createdAt: Date; var doc: LabelDoc }`
- `@MainActor enum QueueStore`:
  - `static func add(_ doc: LabelDoc, lengthMM: Int, at: Date = .now, in: ModelContext) throws` (prázdný doc nic; při chybě uložení `rollback()` a throw)
  - `static func all(in: ModelContext) throws -> [QueuedLabel]`
  - `static func sorted(_: [QueuedLabel]) -> [QueuedLabel]` (podle `createdAt`, při shodě `id.uuidString`)
  - `static func delete(_ id: UUID, in: ModelContext) throws`, `static func deleteAll(in: ModelContext) throws` (po objektech kvůli CloudKitu)
  - `static func confirm(id: UUID, doc: LabelDoc, lengthMM: Int, at: Date = .now, in: ModelContext) throws` – smaže z fronty a zapíše do historie jedním `save` (`HistoryStore.record`)

- [ ] **Step 1:** Testy v in-memory kontejneru:
  - `testAddKeepsOrderAndLayout`: ruční doc (`auto = false`, `capMM 5`, `h .leading`) a „B“ přidané v t1, t2 → `all` texty `["A","B"]`, první `doc.auto == false`, `doc.blocks[0].capMM == 5`
  - `testIdenticalLabelsAreKept`: 2× stejný → `count == 2`
  - `testEmptyIsNotAdded`: `.empty()` → `count == 0`
  - `testSameTimeHasStableOrder`: dva se stejným `createdAt`, `sorted([a,b])` a `sorted([b,a])` mají stejná id
  - `testDeleteRemovesOnlyThatOne`: ze dvou stejných smaže jeden → 1; historie prázdná
  - `testDeleteAll` → 0
  - `testConfirmMovesOneToHistory`: ze dvou stejných potvrdit jeden → fronta 1, historie 1 s daným časem
  - `testSurvivesReopen`: kontejner na dočasném souboru, přidat, otevřít nový kontejner nad stejnou URL → štítek tam je
- [ ] **Step 2:** `xcodegen generate`, testy → FAIL (`cannot find 'QueueStore'`).
- [ ] **Step 3:** Implementovat podle Interfaces.
- [ ] **Step 4:** Testy → PASS, celá sada zelená.
- [ ] **Step 5:** Commit `feat: synced label queue store`.

### Task 2: Tisk fronty (3.2–3.13, 2.7, 4.4)

**Files:**
- Modify: `Stitky/BLE/PrinterSession.swift` (dávka), `Stitky/Core/TextRenderer.swift` (`fits`)
- Create: `Stitky/Queue/QueuePrinter.swift`
- Test: `StitkyTests/QueuePrinterTests.swift` (vzor `QuickPrintTests`, `#if DEBUG`)

**Interfaces – Consumes:** Task 1. **Produces:**
- `PrinterSession`: `@Published private(set) var batchActive: Bool`; `func beginBatch() -> Bool` (false, když `!canPrint`; jinak `busy = batchActive = true`, `lastError = nil`); `func printInBatch(_: LabelBitmap) async -> Bool` (bez dotazu na stav po tisku, chyba do `lastError`); `func endBatch() async` (`batchActive = busy = false`, pak `refreshStatus`, která `lastError` přepíše jen když je `nil`). `print(_:)` sdílí stejné jádro a chová se jako dosud.
- `TextRenderer.canPrint(_ doc: LabelDoc, spec: LabelSpec, cal: Calibration) -> Bool` – jen `BlockLayout`, bez kreslení
- `struct QueueRow: Identifiable, Equatable { id: UUID; doc: LabelDoc; text: String; lengthMM: Int; createdAt: Date; init(_: QueuedLabel) }`
- `@MainActor final class QueuePrinter: ObservableObject`:
  - `init(hold: Duration = .milliseconds(1300))`
  - `@Published private(set)`: `isRunning`, `stopping`, `active: UUID?`, `done: [QueueRow]`, `printedCount: Int` (haptika na štítek není; roste jednou za běh, který něco vytiskl a doběhl celý)
  - `func printAll(session:settings:in:) async`, `func printOne(_ id: UUID, session:settings:in:) async`, `func stop()`
  - `func phase(of: UUID) -> QuickPrint.Phase?`
  - `func progress(printable: [UUID]) -> (n: Int, total: Int)` – `n` = započaté v běhu, `total` = započaté + dosud nezapočaté z `printable`; u `printOne` vždy `(1, 1)`
  - `func rows(_ labels: [QueuedLabel]) -> [QueueRow]` – fronta + dobíhající `done` bez duplicit, v pořadí fronty

Smyčka: dokud `!stopping`, načti `QueueStore.all`, vezmi první nezapočatý, který jde vytisknout; není-li, konec. Tisk selže → konec. Potvrzeno a není test → `QueueStore.confirm` + `CounterRecorder.printed`; pak přidej do `done` a za `hold` odeber (nečekat). V testovacím režimu se do úložiště nezapisuje. `simulatePrint` se čte jednou na začátku běhu.

- [ ] **Step 1:** Testy (`printTime` 100 ms, `hold` 50 ms, fronta A, B, C):
  - `testPrintsAllInOrder`: 3 rastry, fronta prázdná, historie obsahuje A, B, C, `printedCount == 1`, `isRunning == false`
  - `testConfirmedLabelLeavesStoreBeforeNextFinishes`: jakmile `active == B`, `QueueStore.all` == [B, C] a `phase(of: A) == .done`
  - `testStopFinishesCurrentLabel`: během A `stop()` → 1 rastr, fronta [B, C]
  - `testOverheatKeepsRestAndContinues`: po `active == B` `overheat=1` platí až pro C → `lastError == "Tiskárna se přehřála"`, fronta [C]; nové `printAll` nic nevytiskne; `overheat=0` a `printAll` → prázdná
  - `testTimeoutKeepsErrorAndLabel`: `drop=print` → fronta [A, B, C], `lastError == "Tiskárna se odpojila"` i po `endBatch`
  - `testDisconnectedBetweenLabelsStops`: `beginBatch`, `link=off`, `printInBatch` → `false`, `lastError == "Tiskárna se odpojila"`
  - `testAddedDuringLastLabelIsPrinted`: během C přidat D → 4 rastry, `progress` total 4
  - `testDeletedWaitingLabelIsSkipped`: během A smazat B → 2 rastry
  - `testIdenticalLabelsPrintTwice`: 2 stejné → 2 rastry, fronta prázdná, historie 1
  - `testOverflowingLabelIsSkipped`: text o 60 znacích mezi A a C → 2 rastry, zůstane ve frontě
  - `testSimulatedRunKeepsQueue`: 0 rastrů, fronta 3, historie 0, počítadlo beze změny, běh skončí
  - `testCountsRoll`: role 100 → zbývá 97
  - `testOthersCantPrintDuringRun`: po celý běh `session.canPrint == false`; po něm `true`
  - `testSecondRunIsIgnored`: druhé `printAll` během běhu → celkem 3 rastry
  - `testPrintOne`: B → fronta [A, C]
- [ ] **Step 2:** Spustit → FAIL (chybí typy).
- [ ] **Step 3:** Implementovat.
- [ ] **Step 4:** Celá sada → PASS (včetně `QuickPrintTests` a `PrinterSessionFakeTests` beze změny).
- [ ] **Step 5:** Commit `feat: print the whole label queue`.

### Task 3: Obrazovky (1.x, 2.x, 3.3, 3.4, 3.7, 3.9, 3.11)

**Files:**
- Create: `Stitky/UI/ActionCapsule.swift` (vzhled tlačítka vpravo nahoře: `.primary`, `.secondary` světle modré, `.success`; neaktivní šedé; výška 44), `Stitky/UI/QueueView.swift`, `Stitky/Queue/QueueText.swift`
- Modify: `Stitky/UI/MainView.swift`, `Stitky/UI/RootView.swift`
- Test: `StitkyTests/QueueTextTests.swift`

**Interfaces – Consumes:** Task 1, 2. **Produces:** `enum QueueText { static func printAll(count: Int) -> String; static func progress(n: Int, total: Int) -> String }`

- [ ] **Step 1:** Test: `printAll(count: 5) == "Vytisknout vše (5)"`, `printAll(count: 0) == "Vytisknout vše"`, `progress(n: 2, total: 6) == "Tisknu 2 z 6…"` → FAIL → implementovat → PASS.
- [ ] **Step 2:** `MainView`: „Do fronty“ (`tray`) vlevo od „Tisk“, `disabled(!r.canPrint)`, nezávisle na `session`. Ťuknutí: `QueueStore.add`, `editing = false`, haptika `.success`; chyba → alert „Štítek se nepodařilo přidat do fronty“ / „OK“. Zámek editoru, „Tisknu…“ a hláška o tisku platí jen pro `session.busy && !session.batchActive`; během dávky je „Tisk“ šedý.
- [ ] **Step 3:** `QueueView`: nahoře připnutá lišta (`safeAreaInset(edge: .top)`, aby šlo „Zastavit“ i v dlouhém seznamu), bez nadpisu. Řádky, překryv a gesta jako `HistoryView`; právě tištěný a potvrzený řádek nemá „Smazat“. Přetečení: `LabelPreview(overflow: true)` + červený text. Prázdný stav, alert „Smazat celou frontu?“ s `HistoryText.deleteAllMessage`. Dole `StatusBar`.
- [ ] **Step 4:** `RootView`: `@StateObject QueuePrinter`, `@Query` fronty, záložka „Fronta“ (`tray`) mezi Tisk a Historie s `.badge(count)`. Během běhu `isIdleTimerDisabled = true` a `beginBackgroundTask`; při `scenePhase == .background` `stop()`.
- [ ] **Step 5:** Celá sada → PASS. Commit `feat: label queue tab`.

### Task 4: Ověření na simulátoru a dokumentace

- [ ] **Step 1:** iPhone 18 Pro, `-fakePrinter on`. Screenshot a porovnání s mockupem: Tisk s oběma tlačítky, přidání při `link=off`, plná a prázdná fronta, průběh, „Zastavit“, `overheat=1` uprostřed a pokračování, potvrzení smazání, obě gesta, testovací režim, restart aplikace (2.8), odchod na plochu během tisku (3.9).
- [ ] **Step 2:** `docs/DEBUGGING.md`: řádek `queue …`. `backlog` TASK-26: plán a poznámky, TASK-24 beze změny (typ záznamu už zmiňuje; doplnit název `CD_QueuedLabel`).
- [ ] **Step 3:** Commit `docs: label queue`.

Na skutečném zařízení zbývá ověřit uživatelem: sync iPhone ↔ iPad (4.1–4.3) a dotištění štítku po zamknutí displeje přes skutečné Bluetooth (3.9).
