# Editor s textovými bloky – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cíl:** štítek se skládá z víc textových bloků s vlastní velikostí a polohou. Výchozí režim Automaticky zvětší vše, aby štítek vyplnilo, a ruční režim se ovládá tlačítky.

**Architektura:** čistý model `LabelDoc` (Codable) a čistá logika v `Stitky/Core`: rozvržení `BlockLayout`, úpravy `LabelDoc+Editing` a vykreslení `TextRenderer.render(_ doc:)`. Všechno se testuje bez UI. Historie ukládá normalizovaný JSON rozvržení do nového atributu. UI je nová karta `BlockEditorCard` v `MainView`. Enter a Backspace na prázdném poli obsluhuje `UITextField` zabalený přes `UIViewRepresentable`.

**Tech stack:** Swift 5 mode, SwiftUI + UIKit (UITextField), SwiftData + CloudKit, XCTest, XcodeGen. iOS 17+.

**Spec:** `docs/superpowers/specs/2026-11-23-text-blocks-editor-design.md`. Mockup: https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-Editor (stavy 23–28).

## Globální omezení

- iOS 17.0, jen Apple frameworky, texty v UI česky.
- Jednotky: 8 bodů = 1 mm (`LabelSpec.dotsPerMM`). Poloha `dx`/`dy` je v bodech, krok šipky 4 body (0,5 mm). Velikost `capMM` je výška písmen v mm, krok 0,5, rozsah 2–10.
- Font: `UIFont.systemFont(ofSize:weight: .bold)`, `fontSize = capMM * 8 / UIFont.systemFont(ofSize: 1, weight: .bold).capHeight`.
- Plocha pro bloky: `printableRect(spec:cal:).insetBy(dx: 4, dy: 4)` (`TextRenderer.innerMargin`).
- Minimum čitelnosti 2 mm (`TextRenderer.minCapHeightDots` = 16).
- Varianta C: automatika nepřidržuje malé bloky na 2 mm. Když má nejmenší blok méně než 2 mm, štítek nesedí (červený, tisk zakázaný).
- Překrývání bloků je povolené.
- CloudKit: nový atribut `HistoryLabel.layout: String = ""`, žádné unikátní klíče.
- Chyba zápisu do historie nesmí blokovat ani shodit tisk.
- Po `xcodegen generate` znovu vybrat destinaci „Lukáš - iPhone 15 Pro“.
- Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 17' -quiet`.

## Hlavní body pro review

1. **Vysoká diakritika u kotvy nahoře** („ŠŮ“ s `v = .top`): háček nesmí být oříznutý. Obdélník bloku je typografický řádek, ne inkoust (test v Task 2).
2. **Poškozený nebo neznámý JSON rozvržení** v historii nebo `@AppStorage` (třeba z novější verze přes iCloud): žádný pád, použije se převod textu po řádcích (test v Task 1).
3. **Migrace dnešního `@AppStorage("text")`** s víc řádky: první spuštění ho převede, potom se starý klíč ignoruje (test v Task 1 na `LabelDoc.restore`, zapojení v Task 6).
4. **Index vybraného bloku mimo rozsah** po smazání, „Smazat vše“ nebo načtení z historie: žádný pád, výběr se ořízne (test v Task 3 na `clampedSelection`).
5. **Jedno dlouhé slovo nebo emoji v automatice**: štítek nesedí, nespadne to a neskončí nekonečnou smyčkou (test v Task 2).

---

### Task 1: Model `LabelDoc`

**Files:**
- Create: `Stitky/Core/LabelDoc.swift`
- Test: `StitkyTests/LabelDocTests.swift`

**Interfaces:**
- Produces:
  - `enum HAnchor: String, Codable, CaseIterable { case leading, center, trailing }`
  - `enum VAnchor: String, Codable, CaseIterable { case top, middle, bottom }`
  - `struct TextBlock: Codable, Equatable, Identifiable { var id: UUID; var text: String; var ratio: Double; var capMM: Double; var h: HAnchor; var v: VAnchor; var dx: Int; var dy: Int }`. Výchozí hodnoty v `init(text:ratio:)`: `id = UUID()`, `ratio = 1`, `capMM = 4`, `.center`, `.middle`, `0`, `0`.
  - `struct LabelDoc: Codable, Equatable { var auto: Bool = true; var blocks: [TextBlock] }`
  - `static func LabelDoc.empty() -> LabelDoc` vrací jeden prázdný blok a `auto = true`.
  - `static func LabelDoc.fromLegacy(_ text: String) -> LabelDoc` udělá z každého neprázdného řádku (po `trimmingCharacters(in: .whitespacesAndNewlines)` celku i řádků) blok s `ratio` 1 v režimu auto. Bez řádků vrátí `.empty()`.
  - `static func LabelDoc.restore(json: String, legacyText: String) -> LabelDoc` dekóduje JSON. Při prázdném nebo nevalidním JSON vrátí `fromLegacy(legacyText)`.
  - `var json: String` (kódování pro `@AppStorage`).
  - `var liveBlocks: [TextBlock]` jsou bloky, jejichž `text` po oříznutí bílých znaků není prázdný.
  - `var isEmpty: Bool`
  - `var joinedText: String` spojí oříznuté texty `liveBlocks` znakem `\n`.
  - `var historyLayout: String` je normalizovaný klíč. Vrací `""`, když je `auto` a všechny `liveBlocks` mají `ratio == 1`. Jinak vrací JSON se seřazenými klíči (`JSONEncoder.outputFormatting = .sortedKeys`) jen z `liveBlocks`, bez `id`. Pro auto obsahuje `{auto, blocks:[{ratio}]}`, pro ruční režim `{auto, blocks:[{capMM,h,v,dx,dy}]}`. Text v klíči není, ten je v `joinedText`.
  - `static func LabelDoc.fromHistory(text: String, layout: String) -> LabelDoc`: pro `layout == ""` vrací `fromLegacy(text)`. Jinak spáruje řádky `text` s bloky z `layout` podle pořadí. Když nesedí počet nebo je JSON nevalidní, vrací `fromLegacy(text)`.

- [ ] **Krok 1: Napsat failing testy** v `LabelDocTests`:
  - `testFromLegacySplitsLines`: `fromLegacy(" Kabely\n\nUSB-C \n")` → 2 bloky `["Kabely","USB-C"]`, oba `ratio == 1`, `auto == true`.
  - `testFromLegacyEmpty`: `fromLegacy("  \n")` → `blocks.count == 1`, `isEmpty`.
  - `testRestoreFallsBackOnGarbage`: `restore(json: "{nonsense", legacyText: "A\nB").joinedText == "A\nB"`. `restore(json: "", legacyText: "")` → `isEmpty`.
  - `testJsonRoundTrip`: dokument s ručním blokem (`capMM 5, .leading, .top, dx 4, dy -8`) → `restore(json: doc.json, legacyText: "") == doc`.
  - `testHistoryLayoutLegacyEquivalentIsEmptyString`: `fromLegacy("A\nB").historyLayout == ""`.
  - `testHistoryLayoutIgnoresIdsAndUnusedValues`: dva auto dokumenty se stejnými texty a ratio `[1, 0.5]`, ale s jinými `id` a `capMM`, mají stejný `historyLayout`, který není `""`.
  - `testFromHistoryRoundTrip`: pro ruční dokument `d` platí `fromHistory(text: d.joinedText, layout: d.historyLayout)` se stejnými texty, `capMM`, kotvami a posuny. `fromHistory(text: "A\nB", layout: "{bad")` vrací 2 bloky.
- [ ] **Krok 2: Spustit testy a ověřit, že selžou** (neexistující typy).
- [ ] **Krok 3: Implementovat `LabelDoc.swift`** podle Interfaces. Normalizovaný klíč kóduje přes pomocné privátní `Codable` struktury.
- [ ] **Krok 4: Spustit testy a ověřit, že projdou.**
- [ ] **Krok 5: Commit** `feat: label document model with text blocks`

### Task 2: Rozvržení bloků `BlockLayout`

**Files:**
- Create: `Stitky/Core/BlockLayout.swift`
- Test: `StitkyTests/BlockLayoutTests.swift`

**Interfaces:**
- Consumes: `LabelDoc`, `TextBlock` (Task 1).
- Produces:
  - `struct PlacedBlock: Equatable { let id: UUID; let text: String; let capMM: Double; let fontSize: CGFloat; let rect: CGRect }`. `rect` je v bodech landscape canvasu a má celočíselný `origin` (zaokrouhlení `.rounded()`).
  - `struct BlockLayoutResult: Equatable { let blocks: [PlacedBlock]; let fits: Bool }`
  - `enum BlockLayout`:
    - `static func fontSize(capMM: Double) -> CGFloat`
    - `static func size(of text: String, capMM: Double) -> CGSize` je typografický `boundingRect` řádku (`.usesLineFragmentOrigin`) s `ceil` na šířce i výšce.
    - `static func compute(_ doc: LabelDoc, box: CGRect) -> BlockLayoutResult` pracuje jen s `liveBlocks` v pořadí.
- Algoritmus pro auto: binárně hledá největší `s` v rozsahu `0.1...30` mm (dokud `hi - lo > 0.01`), při kterém pro velikosti `ratio * s` platí: každá šířka ≤ `box.width` a součet výšek ≤ `box.height`. Když `min(ratio) * s < 2`, nastaví `s = 2 / min(ratio)` a `fits = false`. Bloky pak jdou pod sebe bez mezery, skupina je svisle na středu `box` a každý blok vodorovně na středu.
- Algoritmus pro ruční režim: `x` podle `h` (`minX` / `midX - w/2` / `maxX - w`) plus `dx`, `y` podle `v` (`minY` / `midY - h/2` / `maxY - h`) plus `dy`, velikost `capMM`. `fits = false`, když některý `rect` vyleze z `box` (tolerance 0,5 bodu).
- Vodorovný výpočet středu musí být v obou režimech stejná funkce, aby převod auto → ručně neposunul blok (Task 3).

- [ ] **Krok 1: Napsat failing testy** (`box = printableRect(spec: LabelSpec(), cal: Calibration()).insetBy(dx: 4, dy: 4)`):
  - `testAutoSingleBlockFillsBox`: `fromLegacy("KABELY")` → `fits`, `rect` uvnitř `box`, `capMM > 4`.
  - `testAutoKeepsRatio`: bloky „Kabely“ (1) a „USB-C“ (0.5) → druhý `capMM` je polovina prvního (±0,01), `fits`, druhý `rect.minY >= první rect.maxY`.
  - `testAutoBelowMinimumDoesNotFit`: „Marmeláda“ (1) a „2026-11“ (0.25) → `fits == false`, nejmenší `capMM == 2` (±0,01).
  - `testAutoLongWordTerminates`: `String(repeating: "W", count: 80)` → `fits == false` (výsledek se vrátí, nezacyklí se).
  - `testManualAnchors`: blok `capMM 3`, `.leading/.top`, `dx 0, dy 0` → `rect.origin == box.origin` (zaokrouhleně). `.trailing/.bottom` → `rect.maxX == box.maxX` a `rect.maxY == box.maxY` (±1).
  - `testManualOffsetAndOverflow`: `.leading/.top` s `dx 4` → `minX == box.minX + 4`. S `dy -8` → `fits == false`.
  - `testEmptyBlocksIgnored`: bloky `["A", "  "]` → 1 `PlacedBlock`.
- [ ] **Krok 2: Spustit testy a ověřit, že selžou.**
- [ ] **Krok 3: Implementovat `BlockLayout.swift`.**
- [ ] **Krok 4: Spustit testy a ověřit, že projdou.**
- [ ] **Krok 5: Commit** `feat: auto and manual text block layout`

### Task 3: Úpravy dokumentu (`LabelDoc+Editing`)

**Files:**
- Create: `Stitky/Core/LabelDoc+Editing.swift`
- Test: `StitkyTests/LabelDocEditingTests.swift`

**Interfaces:**
- Consumes: `LabelDoc` (Task 1), `BlockLayout.compute` (Task 2).
- Produces (vše `mutating` na `LabelDoc`, `box: CGRect` jako v Task 2):
  - `func freeze(box: CGRect)`: když je `auto`, zapíše do každého živého bloku `capMM` a `rect` z auta (`h = .center`, `v = .top`, `dx = 0`, `dy = Int(rect.minY - box.minY)`) a nastaví `auto = false`. Prázdné bloky dostanou `capMM = max(2, ratio * s)`. Když je režim ruční, nedělá nic.
  - `func setAuto(_ on: Bool, box: CGRect)`: při `true` přepočítá `ratio = capMM / capMM prvního živého bloku` (nebo bloku 0), polohu nechá být (v autu se ignoruje) a nastaví `auto = true`. Při `false` zavolá `freeze`.
  - `func stepSize(_ id: UUID, by steps: Int, box: CGRect)`: nejdřív `freeze`, pak `capMM = clamp((round(capMM * 2) + steps) / 2, 2...10)`.
  - `func setAnchor(_ id: UUID, h: HAnchor, v: VAnchor, box: CGRect)`: `freeze`, nastaví kotvu a `dx = dy = 0`.
  - `func nudge(_ id: UUID, dx: Int, dy: Int, box: CGRect)`: `freeze`, pak přičte posun (volá se s ±4).
  - `func insertBlock(after index: Int, box: CGRect) -> Int` vrátí index nového bloku. V autu má nový blok `ratio = předchozí.ratio / 2`. V ručním režimu `capMM = max(2, předchozí.capMM / 2)`, `h = předchozí.h`, `v = .top`, `dx = předchozí.dx`, `dy = Int(rect předchozího.maxY - box.minY)` (když předchozí nemá rect, protože je prázdný, `dy = předchozí.dy`).
  - `func removeBlock(at index: Int)`: u jediného bloku jen vyprázdní text, jinak blok odebere.
  - `func clear()`: `self = .empty()`.
  - `func applyTyped(_ text: String, at index: Int, box: CGRect) -> Int`: text bez `\n` jen nastaví. S `\n` (vložení ze schránky) zůstane první část v bloku a každá další část se vloží jako nový blok přes `insertBlock`. Vrátí index posledního dotčeného bloku.
  - `func clampedSelection(_ index: Int) -> Int`: `min(max(0, index), blocks.count - 1)`.

- [ ] **Krok 1: Napsat failing testy:**
  - `testFreezeKeepsBitmapIdentical`: auto dokument „Kabely“ + „USB-C“ (0.5), `before = TextRenderer.render(doc, …).bitmap`, potom `freeze`. Platí `auto == false` a `render(...).bitmap == before`. (Používá Task 4. Tento test se proto přidá v Task 4 kroku 1, tady zůstává jen `testFreezeKeepsRects`: `BlockLayout.compute` dá před i po stejné `rect`.)
  - `testStepSizeSwitchesToManualAndRounds`: auto doc, `stepSize(+1)` → `auto == false`, `capMM` je násobek 0,5. Opakované `-1` skončí na 2. Opakované `+1` skončí na 10.
  - `testSetAnchorResetsOffset`: po `nudge(dx: 4)` a `setAnchor(.trailing, .bottom)` → `dx == 0 && dy == 0`.
  - `testSetAutoRecomputesRatio`: ruční bloky `capMM 6` a `3` → `setAuto(true)` → `ratio` `[1, 0.5]`.
  - `testInsertAfterInAuto`: `insertBlock(after: 0)` u `ratio 1` → nový `ratio 0.5` na indexu 1, vrací 1.
  - `testInsertAfterInManualStacksBelow`: ruční blok `capMM 5`, `.leading/.top` → nový `capMM 2.5`, `.leading`, `dy` = výška prvního rect.
  - `testRemoveLastBlockOnlyClearsText` a `testClearResetsToAutoEmpty`.
  - `testApplyTypedSplitsNewlines`: `applyTyped("A\nB\nC", at: 0)` → texty `["A","B","C"]`, vrací 2.
  - `testClampedSelection`: po `removeBlock` z 3 bloků na 1 → `clampedSelection(2) == 0`, `clampedSelection(-1) == 0`.
- [ ] **Krok 2: Spustit testy a ověřit, že selžou.**
- [ ] **Krok 3: Implementovat `LabelDoc+Editing.swift`.**
- [ ] **Krok 4: Spustit testy a ověřit, že projdou.**
- [ ] **Krok 5: Commit** `feat: text block editing operations`

### Task 4: Vykreslení dokumentu v `TextRenderer`

**Files:**
- Modify: `Stitky/Core/TextRenderer.swift`
- Test: `StitkyTests/TextRendererTests.swift`, `StitkyTests/LabelDocEditingTests.swift`

**Interfaces:**
- Consumes: `LabelDoc`, `BlockLayout` (Task 1–2).
- Produces:
  - `RenderResult` dostane `let blockRects: [UUID: CGRect]` (rect v bodech canvasu, pro rámeček výběru).
  - `static func TextRenderer.render(_ doc: LabelDoc, spec: LabelSpec, cal: Calibration) -> RenderResult`. `box` je jako v Global. Prázdný dokument vrací stejný výsledek jako dnes pro prázdný text. Každý `PlacedBlock` se kreslí `draw(with: rect, options: .usesLineFragmentOrigin, attributes: [font, paragraph .left, .byClipping])` v jednom `rasterize`. `fits` se bere z layoutu.
  - `static func TextRenderer.box(spec: LabelSpec, cal: Calibration) -> CGRect` je jediné místo pro `printableRect(...).insetBy(4, 4)`. UI ho předává do editačních funkcí z Task 3.
  - Stávající `render(_ text: String, …)` = `render(LabelDoc.fromLegacy(text), …)`. Starý binární algoritmus zmizí.

- [ ] **Krok 1: Napsat failing testy:**
  - `testDocTopAnchoredDiacriticsNotClipped`: ruční blok „ŠŮ“, `capMM 4`, `.leading/.top` → `inkBounds.minY >= box.minY` a `printableRect.contains(ink)`.
  - `testDocSmallSecondLine`: auto „KABELY“ (1) + „USB-C“ (0.5) → `canPrint`, výška inkoustu spodní půlky < výška horní (ověřit přes `blockRects`: `rect2.height < rect1.height`).
  - `testDocOverflowCannotPrint`: ruční blok s `dy = -40` → `canPrint == false`.
  - `testFreezeKeepsBitmapIdentical` (v `LabelDocEditingTests`) podle Task 3.
  - Stávající testy v `TextRendererTests` zůstávají beze změny a musí projít.
- [ ] **Krok 2: Spustit testy a ověřit, že nové selžou.**
- [ ] **Krok 3: Implementovat změny v `TextRenderer.swift`.**
- [ ] **Krok 4: Spustit všechny testy a ověřit, že projdou** (i staré renderer testy přes `fromLegacy`).
- [ ] **Krok 5: Commit** `feat: render label documents with text blocks`

### Task 5: Historie s rozvržením

**Files:**
- Modify: `Stitky/History/HistoryLabel.swift`, `Stitky/History/HistoryStore.swift`, `Stitky/UI/HistoryView.swift`
- Test: `StitkyTests/HistoryStoreTests.swift`

**Interfaces:**
- Consumes: `LabelDoc.joinedText`, `historyLayout`, `fromHistory` (Task 1), `TextRenderer.render(_ doc:)` (Task 4).
- Produces:
  - `HistoryLabel.layout: String = ""`, `init(text:layout:lengthMM:lastPrinted:)`, `var doc: LabelDoc { .fromHistory(text: text, layout: layout) }`.
  - `HistoryStore.record(_ doc: LabelDoc, lengthMM: Int, at: Date = .now, in: ModelContext)`: klíč je `doc.joinedText` + `lengthMM` + `doc.historyLayout`. Prázdný dokument neuloží nic. Starý `record(text:…)` zmizí a stávající testy se převedou na `record(.fromLegacy("…"), …)`.
  - `matching`, `delete` a `forDisplay` porovnávají i `layout` (klíč `"\(lengthMM)|\(layout)|\(text)"`).
  - `HistoryView` kreslí náhled z `label.doc` a `onPick` dál předává `HistoryLabel`.

- [ ] **Krok 1: Napsat failing testy:**
  - `testSameTextDifferentLayoutAreTwoEntries`: `fromLegacy("A\nB")` a stejné texty s `ratio [1, 0.5]` → 2 záznamy.
  - `testLegacyRecordMatchesUnchangedReprint`: ručně vložený `HistoryLabel(text: "A\nB", layout: "", …)`, pak `record(.fromLegacy("A\nB"))` → stále 1 záznam s novým `lastPrinted`.
  - `testRecordedDocRestores`: ruční dokument → `record` → `fetchAll()[0].doc` má stejné texty, `capMM` a kotvy.
- [ ] **Krok 2: Spustit testy a ověřit, že selžou.**
- [ ] **Krok 3: Implementovat změny** (model, store, view, převod stávajících testů).
- [ ] **Krok 4: Spustit všechny testy a ověřit, že projdou.**
- [ ] **Krok 5: Commit** `feat: store text block layout in history`

### Task 6: UI editoru bloků

**Files:**
- Create: `Stitky/UI/BlockTextField.swift`, `Stitky/UI/BlockEditorCard.swift`
- Modify: `Stitky/UI/MainView.swift`, `Stitky/UI/LabelPreview.swift`

**Interfaces:**
- Consumes: všechno z Task 1–5.
- Produces:
  - `struct BlockTextField: UIViewRepresentable` s parametry `text: String`, `placeholder: String`, `font: UIFont`, `isFocused: Bool`, `onChange: (String) -> Void` (dostane i text s `\n` z vložení: zachytit v `textField(_:shouldChangeCharactersIn:replacementString:)` a předat celý výsledný řetězec), `onReturn: () -> Void`, `onDeleteWhenEmpty: () -> Void` (podtřída `UITextField` přepíše `deleteBackward()`), `onFocus: () -> Void` a `onBlur: () -> Void`. `returnKeyType = .next`. Fokus řídí `isFocused` (`becomeFirstResponder` / `resignFirstResponder` v `updateUIView`).
  - `struct BlockEditorCard: View` dostane `@Binding doc: LabelDoc`, `@Binding selection: Int`, `@Binding editing: Bool` (klávesnice je otevřená, když má fokus libovolné pole), `layout: [UUID: Double]` (zobrazená `capMM` pro auto) a `box: CGRect`. Layout drží mockup 23–28: přepínač „Automaticky“ s podtitulkem („Velikosti se přizpůsobí štítku“ / „Vypnuto – velikost a polohu řídíš ty“), řádky bloků (první má písmo `.title3` semibold, další `.body` medium, vpravo `capMM` ve formátu `"4,5 mm"`, v autu spočtená). Rozbalené ovládání ukazuje jen vybraný blok, a to jen když `editing == false`: stepper „Velikost“ (− / hodnota / +), mřížka „Poloha“ 3 × 3 (zvýrazněná aktuální kotva, v autu žádná), šipky ▲◀▶▼ a koš bloku. Dole „+ Přidat text“ a „Smazat vše“. Všechny akce volají funkce z Task 3.
  - `LabelPreview` dostane `highlight: CGRect?` (v bodech canvasu) a nakreslí přes náhled čárkovaný rámeček 1 pt `Color.accentColor`. Přepočet rectu: x a y × `pointsPerMM / 8`, k y se přičte odsazení hlavy (`(h - headH) / 2`).
  - `MainView`: `@AppStorage("labelDoc") var docJSON = ""` a `@AppStorage("text") var legacyText = ""`. Stav `@State doc` se v `onAppear` načte přes `LabelDoc.restore(json: docJSON, legacyText: legacyText)` a změny se zapisují do `docJSON`. `result` = `TextRenderer.render(doc, …)`. Tisk volá `HistoryStore.record(doc, …)`. Výběr z historie nastaví `doc = label.doc` a `selection = 0`. `clearText()` zavolá `doc.clear()` a `selection = 0`, fokus dá na blok 0. Hlášky: přesah v autu „Nevejde se – nejmenší text by měl pod 2 mm. Zvětši ho tlačítkem + (přepne na ruční úpravu).“, přesah v ručním režimu „Text přesahuje štítek – zmenši ho nebo posuň“, prázdný štítek „Enter = nový text pod tímto, menším písmem“, ruční režim „Ruční úprava. Zapnutím Automaticky se velikosti zase přizpůsobí štítku.“. Ostatní hlášky (tisk, vytištěno, tiskárna nenalezena) zůstávají. Starý `TextEditor` a stávající koš zmizí, „Smazat vše“ je v kartě. Během tisku je karta `disabled` s `opacity 0.55`. Selekce se po každé změně ořízne přes `clampedSelection`.

- [ ] **Krok 1: Implementovat `BlockTextField` a `BlockEditorCard`** podle Interfaces a mockupu.
- [ ] **Krok 2: Zapojit do `MainView` a `LabelPreview`.**
- [ ] **Krok 3: Build a testy.** `xcodebuild build … -destination 'generic/platform=iOS' -quiet` a pak testy. Očekávání: build OK, všechny testy projdou.
- [ ] **Krok 4: Ověřit na iPhonu** (Xcode MCP, „Lukáš - iPhone 15 Pro“, simulace tisku zapnutá):
  1. Napsat „Kabely“, Enter, „USB-C“. Druhý text je menší a štítek se dá vytisknout.
  2. „Marmeláda“, Enter, „2026-11“. Štítek zčervená. Stisk + u data přepne na ruční úpravu a nic jiného se v náhledu nepohne.
  3. Mřížka vpravo dole a šipky posouvají blok po 0,5 mm a rámeček výběru ho sleduje.
  4. Backspace v prázdném druhém bloku ho smaže a kurzor skočí na konec prvního.
  5. Vložení dvouřádkového textu vytvoří dva bloky.
  6. Po tisku se záznam objeví v historii a ťuknutí na něj obnoví rozvržení. Starý záznam z dřívějška se otevře.
  7. Restart aplikace zachová rozpracovaný štítek.
- [ ] **Krok 5: Commit** `feat: text block editor UI`

### Task 7: Úklid backlogu

**Files:**
- Modify: `BACKLOG.md`

- [ ] **Krok 1:** V `BACKLOG.md` změnit položku „Editor: fonty, velikost, zarovnání…“ na „Editor: fonty, ikony, rámečky, čárové kódy (bloky s velikostí a polohou hotové)“. Zmínku o `MainView.clearText()` v položce „Chování po tisku“ nechat, funkce zůstává.
- [ ] **Krok 2: Commit** `docs: update backlog after text block editor`
