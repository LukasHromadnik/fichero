# Simulace tisku – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cíl:** přepínač „Simulovat tisk“, se kterým aplikace normálně komunikuje s tiskárnou a zkontroluje její stav, ale štítek nevytiskne a tisk skončí úspěchem.

**Architektura:** rozhodnutí je v čisté funkci `printSteps(bitmap:density:simulate:)`. Při simulaci vrátí jen úvodní kroky (sytost, kontrola stavu, mezera) a pauzu 1,5 s. `PrinterSession.print` předá hodnotu z `AppSettings`. UI má přepínač v nastavení a kapsli na hlavní obrazovce.

**Tech stack:** Swift 5 mode, SwiftUI, XCTest, XcodeGen. iOS 17+.

**Spec:** `docs/superpowers/specs/2026-11-23-simulated-print-design.md`. Mockup: https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-DevSettings (stavy 20–22).

## Globální omezení

- Bez simulace musí být tisková sekvence beze změny.
- UserDefaults klíč `simulatePrint`, výchozí `false`.
- Pauza simulace `.milliseconds(1500)`.
- Texty: sekce „Vývojář“, přepínač „Simulovat tisk“, patička „Tiskárna se připojí a zkontroluje stav (víko, papír), ale štítek se nevytiskne. Tisk skončí úspěchem a zapíše se do historie. Platí i pro testovací vzor.“, kapsle „Testovací režim · štítek se nevytiskne“.
- Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 17' -quiet`.
- Po `xcodegen generate` znovu vybrat destinaci „Lukáš - iPhone 15 Pro“.

## Hlavní body pro review

1. **Otevřené víko nebo došlý papír při simulaci** → stejná chyba jako u skutečného tisku, žádný zápis do historie (test `testSimulatedCoverOpenAborts` v Task 1).
2. **Simulace nepošle nic, co posouvá papír** → mezi zápisy do transportu není raster, wakeup, enable, form feed ani stop (test `testSimulatedRunWritesNoPrintData` v Task 1).
3. **Vypnutá simulace** → sekvence je identická s dnešní (test `testNonSimulatedStepsUnchanged` v Task 1).
4. **Restart aplikace** → přepínač zůstane, jak byl (test v Task 1).
5. **Zapomenutá simulace** → kapsle na hlavní obrazovce je vidět, dokud je simulace zapnutá (Task 2, ověřit vizuálně).

---

### Task 1: Simulované kroky tisku a nastavení

**Files:**
- Modify: `Stitky/Core/PrintJob.swift` (`printSteps`)
- Modify: `Stitky/App/AppSettings.swift`
- Modify: `Stitky/BLE/PrinterSession.swift` (`print`)
- Test: `StitkyTests/JobRunnerTests.swift`, `StitkyTests/AppSettingsTests.swift`

**Interfaces:**
- Produces: `func printSteps(bitmap: LabelBitmap, density: Density, simulate: Bool = false) -> [PrintStep]`; `AppSettings.simulatePrint: Bool` (`@Published`).

- [ ] **Krok 1: Padající testy** v `JobRunnerTests`:
  - `testSimulatedStepsStopBeforePrinting`: `let s = printSteps(bitmap: .blank240, density: .medium, simulate: true)` → `s == Array(printSteps(bitmap: .blank240, density: .medium).prefix(5)) + [.pause(.milliseconds(1500))]`, `s.contains(.checkStatus)`.
  - `testSimulatedRunWritesNoPrintData`: `FakeTransport(replies: ["OK", "\u{0}", "OK"], maxChunk: 237)`, `run(printSteps(…, simulate: true))` s `chunkGap: .zero` → zápisy přesně `[Command.setDensity(.medium), Command.getStatus(), Command.setPaperGap()]`.
  - `testSimulatedCoverOpenAborts`: stejné odpovědi jako stávající `testCoverOpenAborts`, `simulate: true` → hází `.notReady("Otevřené víko")`.
  - `testNonSimulatedStepsUnchanged`: `printSteps(…, simulate: false) == printSteps(…)`.
  
  V `AppSettingsTests` nový test `testSimulatePrintPersists`: výchozí `false`; nastavit `true` → `AppSettings(defaults:)` znovu načtené má `true`.
  
  Pozn.: 1,5 s pauza v `testSimulatedRunWritesNoPrintData` a `testSimulatedCoverOpenAborts` (u druhého se k ní nedojde) je přijatelná.

- [ ] **Krok 2: Spustit testy.** Očekávání: kompilace selže („extra argument 'simulate'“).

- [ ] **Krok 3: Implementace.** `printSteps` při `simulate` vrátí `Array(full.prefix(5)) + [.pause(.milliseconds(1500))]`, kde `full` je dnešní sekvence. `AppSettings.simulatePrint` stejným vzorem jako `density` (klíč `simulatePrint`). V `PrinterSession.print` předat `simulate: settings.simulatePrint`.

- [ ] **Krok 4: Spustit testy.** Očekávání: vše projde.

- [ ] **Krok 5: Commit** – `feat: simulated print steps and setting`.

### Task 2: UI – přepínač a kapsle

**Files:**
- Modify: `Stitky/UI/SettingsView.swift`, `Stitky/UI/MainView.swift`

**Interfaces:**
- Consumes: `AppSettings.simulatePrint` (Task 1).

- [ ] **Krok 1: `SettingsView`.** Za sekci „Tiskárna“ přidat `Section` s hlavičkou „Vývojář“, `Toggle("Simulovat tisk", isOn: $settings.simulatePrint).tint(.orange)` a patičkou z globálních omezení.

- [ ] **Krok 2: `MainView`.** V `bottomBar` nad `printButton` (pod `ErrorBanner`), když `settings.simulatePrint`: kapsle `Label("Testovací režim · štítek se nevytiskne", systemImage: "flask")`, `.font(.footnote.weight(.semibold))`, popředí `Color(red: 0.54, green: 0.29, blue: 0)`, pozadí `Color.orange.opacity(0.15)` v `Capsule()`, padding 12/6.

- [ ] **Krok 3: Build a testy.** Očekávání: vše projde.

- [ ] **Krok 4: Ověření na simulátoru** (ios-simulator MCP): zapnout přepínač v nastavení → kapsle na hlavní obrazovce; vypnout → kapsle zmizí; po restartu aplikace stav zůstane. Pak nasadit na „Lukáš - iPhone 15 Pro“; simulovaný tisk s tiskárnou ověří autor.

- [ ] **Krok 5: Commit** – `feat: simulated print toggle and badge`.
