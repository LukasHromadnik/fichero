# Angličtina a nové screenshoty – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Aplikace mluví česky a anglicky podle systému a README ukazuje anglickou verzi.

**Architecture:** Anglické texty jsou klíče v kódu a zdrojový jazyk, čeština je překlad v String Catalogu. Kde má jedno anglické slovo dva české překlady (Queue: Fronta / Do fronty, Size: Velikost / Rozměr), má text vlastní klíč s `defaultValue`. Testy běží v češtině, takže dosavadní testy s českými texty hlídají, že se čeština nezměnila.

**Tech Stack:** SwiftUI, String Catalog, Foundation FormatStyle, XCTest, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-23-english-localization-design.md`

## Global Constraints

- iOS 17.0, jen Apple frameworky. Texty přesně podle tabulek v části 3 zadání.
- Žádná volba jazyka v aplikaci (Mimo rozsah). Jiný jazyk než čeština → angličtina (1.3).
- Čísla formátuje nativní formátovač (2.1, 2.2).
- Po přidání souboru `xcodegen generate`. Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath .build-sim -quiet`.

## Review Focus

1. Text předaný jako `String` se nepřeloží a zůstane anglicky v české aplikaci → Task 1, kontrola exportem lokalizací.
2. Rada za chybou zmizí, protože se páruje podle textu chyby → Task 1, `testErrorHints` a běh v angličtině.
3. Český tvar pro 2–4 štítky → Task 1, `testDeleteAllMessagePluralizesCzech`.
4. Telefon v němčině ukáže češtinu → Task 1, spuštění s `-AppleLanguages "(de)"`.
5. Angličtina s oblastí Česko nesmí rozbít formát čísel → Task 1, spuštění s `-AppleLocale en_CZ`.

---

### Task 1: Lokalizace (1.x, 2.x, 3.x)

**Files:**
- Create: `Stitky/Localizable.xcstrings`, `Stitky/InfoPlist.xcstrings`, `StitkyTests/LocalizationTests.swift`
- Modify: `project.yml` (anglické výchozí hodnoty v Info.plist, testy s `language: cs`, `region: CZ`), všechny soubory s texty v `Stitky/UI`, `Core`, `History`, `Queue`, `BLE/PrinterSession.swift`

- [ ] `LocalizationTests`: `en.lproj` i `cs.lproj` jsou v aplikaci, jméno je „Fichero Labels“ / „Fichero Štítky“, tvary 1 a 5 štítků anglicky podle 2.3. Spustit, musí selhat.
- [ ] Texty v kódu převést na anglické klíče, doplnit katalogy; `StatusText.hint` porovnává se stejnými lokalizovanými konstantami, které chyby vytvářejí.
- [ ] `BlockEditorCard.format` přes `Measurement.formatted`, krok 0.5 a procenta přes `.formatted`.
- [ ] Celá sada testů projde. `xcodebuild -exportLocalizations` neukáže žádný klíč bez češtiny.
- [ ] Commit.

### Task 2: Jméno falešné tiskárny (4.7)

**Files:** `Stitky/Fake/FakePrinterState.swift`, `StitkyTests/FakePrinterStateTests.swift`, `docs/DEBUGGING.md`

- [ ] Test: `name=FICHERO_5836` změní `name`, `name=` vrátí `FICHERO_FAKE`. Selže → implementovat v `set` → projde → commit.

### Task 3: Ověření na simulátoru (1.1–1.5, 3.9)

- [ ] Všechny záložky a chybové stavy v angličtině, kontrola zkrácených textů; čeština; `de` → angličtina.

### Task 4: Screenshoty a README (4.x)

- [ ] iPhone 18 Pro, angličtina, oblast USA, `simctl status_bar` 9:41, tiskárna `FICHERO_5836`, data podle 4.3–4.5.
- [ ] `docs/images/{print,queue,history,settings}.png` šířka 600 px, průhledné rohy; README podle 4.8; commit.
