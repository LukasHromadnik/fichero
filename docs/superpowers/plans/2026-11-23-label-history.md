# Historie štítků – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Cíl:** každý úspěšně vytištěný štítek se uloží do historie synchronizované přes iCloud. Z historie jde štítek načíst do editoru a mazat.

**Architektura:** SwiftData model `HistoryLabel` a bezstavová logika `HistoryStore` (zápis s deduplikací, mazání, deduplikace pro zobrazení) v `Stitky/History`, testovaná nad in-memory `ModelContainer`. `StitkyApp` vytvoří kontejner s CloudKitem (s fallbackem na lokální). `HistoryView` je sheet otevíraný z `MainView`, náhledy kreslí stávající `TextRenderer` + `LabelPreview`.

**Tech stack:** Swift 5 mode, SwiftUI, SwiftData + CloudKit, XCTest, XcodeGen. iOS 17+.

**Spec:** `docs/superpowers/specs/2026-11-23-label-history-design.md`. Mockup: https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-History (stavy 15–19).

## Globální omezení

- iOS 17.0, jen Apple frameworky, texty v UI česky.
- CloudKit: všechny atributy modelu s výchozí hodnotou, žádné `@Attribute(.unique)`, žádné vztahy.
- iCloud kontejner `iCloud.cz.hromadnik.stitky`, `cloudKitDatabase: .private("iCloud.cz.hromadnik.stitky")` (explicitní ekvivalent `.automatic` ze specu), `UIBackgroundModes: [remote-notification]`.
- Klíč duplicity = text oříznutý `trimmingCharacters(in: .whitespacesAndNewlines)` (stejně jako `TextRenderer.render`) + `lengthMM`.
- Zápis do historie nesmí blokovat ani shodit tisk: chyba se jen zaloguje.
- Po `xcodegen generate` znovu vybrat destinaci „Lukáš - iPhone 15 Pro“ (regenerace ji resetuje na simulátor).
- Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 17' -quiet`.

## Hlavní body pro review

1. **Stejný text s jinými mezerami nebo prázdnými řádky na okrajích** („Koření“ vs. „Koření\n“) → jedna položka, ne dvě (test v Task 1).
2. **Duplikáty po synchronizaci** (stejný štítek vytištěný offline na dvou zařízeních) → seznam ukáže jeden řádek a příští `record` je sloučí (testy v Task 1).
3. **iCloud nedostupný nebo kontejner s CloudKitem nejde vytvořit** (chybí entitlement, nepřihlášený účet) → aplikace se spustí a tiskne, historie běží lokálně. Kaskáda CloudKit → lokální → in-memory v Task 2.
4. **Prázdný nebo jen bílý text** → `record` nic neuloží (test v Task 1). V praxi to hlídá i `canPrint`.
5. **Tisk běží** → tlačítko historie je zamčené stejně jako nastavení, takže editor nejde přepsat uprostřed tisku (Task 3, ověřit na zařízení).

---

### Task 1: Model a HistoryStore

**Files:**
- Create: `Stitky/History/HistoryLabel.swift`, `Stitky/History/HistoryStore.swift`
- Test: `StitkyTests/HistoryStoreTests.swift`

**Interfaces:**
- Produces:
  - `@Model final class HistoryLabel { var text: String = ""; var lengthMM: Int = 30; var lastPrinted: Date = .distantPast; init(text: String, lengthMM: Int, lastPrinted: Date) }`
  - `enum HistoryStore` (všechny funkce `@MainActor static`):
    - `normalize(_ text: String) -> String` – ořízne bílé znaky na okrajích.
    - `record(text: String, lengthMM: Int, at date: Date = .now, in context: ModelContext) throws` – prázdný normalizovaný text ignoruje. Najde záznamy se stejným klíčem: žádný → vloží nový; jinak prvnímu nastaví `lastPrinted = date` a ostatní smaže. Na konci `context.save()`.
    - `delete(_ label: HistoryLabel, in context: ModelContext) throws`
    - `deleteAll(in context: ModelContext) throws` – `context.delete(model: HistoryLabel.self)` + save.
    - `forDisplay(_ labels: [HistoryLabel]) -> [HistoryLabel]` – vstup seřazený podle `lastPrinted` sestupně, výstup bez duplicit podle klíče, ponechá první (nejnovější) výskyt.

- [ ] **Krok 1: Napsat padající testy** v `HistoryStoreTests` (XCTest, `@MainActor`). Kontext z `ModelContainer(for: HistoryLabel.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))`. Pomocník `fetchAll()` řadí podle `lastPrinted` sestupně.
  - `testRecordInsertsNewLabel`: `record("Koření", 30, t1)` → 1 záznam, `text == "Koření"`, `lengthMM == 30`, `lastPrinted == t1`.
  - `testRecordSameTextMovesToTop`: `record("A", t1)`, `record("B", t2)`, `record("A", t3)` → 2 záznamy, pořadí `["A", "B"]`, `A.lastPrinted == t3`.
  - `testRecordNormalizesWhitespace`: `record("Koření\n", t1)`, `record("  Koření", t2)` → 1 záznam s `text == "Koření"`.
  - `testRecordKeepsInnerNewlines`: `record("Kabely\nUSB-C")` → `text == "Kabely\nUSB-C"`.
  - `testDifferentLengthIsSeparate`: `record("A", 30)`, `record("A", 40)` → 2 záznamy.
  - `testRecordIgnoresBlank`: `record(" \n ")` → 0 záznamů.
  - `testRecordMergesExistingDuplicates`: ručně vložit 2× `HistoryLabel("A", 30, t1/t2)`, `record("A", t3)` → 1 záznam, `lastPrinted == t3`.
  - `testDeleteOne`: 2 záznamy, `delete(první)` → zbyde druhý.
  - `testDeleteAll`: 3 záznamy, `deleteAll` → 0.
  - `testForDisplayDedupes`: vstup `[A(t3), B(t2), A(t1)]` → texty `["A", "B"]` a A je ten s `t3`.

- [ ] **Krok 2: Spustit testy** – příkaz z globálních omezení. Očekávání: kompilace selže („cannot find 'HistoryStore'“).

- [ ] **Krok 3: Implementovat `HistoryLabel` a `HistoryStore`** podle Interfaces. Dotaz v `record` přes `FetchDescriptor<HistoryLabel>(predicate: #Predicate { $0.text == key && $0.lengthMM == len })`.

- [ ] **Krok 4: Spustit testy.** Očekávání: všechny projdou, včetně stávajících.

- [ ] **Krok 5: Commit** – `feat: label history model and store`.

### Task 2: iCloud v projektu a ModelContainer v aplikaci

**Files:**
- Modify: `project.yml` (target `Stitky`)
- Create: `Stitky/Stitky.entitlements` (generuje XcodeGen z `project.yml`)
- Modify: `Stitky/App/StitkyApp.swift`
- Create: `Stitky/History/HistoryContainer.swift`

**Interfaces:**
- Consumes: `HistoryLabel` (Task 1).
- Produces: `enum HistoryContainer { static func make() -> ModelContainer }`. `StitkyApp` připojí `.modelContainer(HistoryContainer.make())` na `WindowGroup`, takže `MainView` a `HistoryView` mají `@Environment(\.modelContext)`.

- [ ] **Krok 1: `project.yml`.** Do targetu `Stitky` přidat:
  ```yaml
  entitlements:
    path: Stitky/Stitky.entitlements
    properties:
      com.apple.developer.icloud-container-identifiers: [iCloud.cz.hromadnik.stitky]
      com.apple.developer.icloud-services: [CloudKit]
      aps-environment: development
  ```
  Do `info.properties` přidat `UIBackgroundModes: [remote-notification]`. Spustit `xcodegen generate`.

- [ ] **Krok 2: `HistoryContainer.make()`.** Postupně zkusit `ModelConfiguration(cloudKitDatabase: .private("iCloud.cz.hromadnik.stitky"))`, pak `ModelConfiguration(cloudKitDatabase: .none)`, nakonec in-memory. Každé selhání zalogovat přes `print("[STITKY] history container: …")`. Nikdy nespadnout.
  - Při běhu unit testů (`ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil`) rovnou in-memory, aby hostitelská aplikace v testech nesahala na CloudKit.

- [ ] **Krok 3: `StitkyApp`.** `.modelContainer(HistoryContainer.make())` na `WindowGroup`. Kontejner držet v `let` vlastnosti inicializované v `init`, ne volat `make()` v `body`.

- [ ] **Krok 4: Ověřit build a testy.** Spustit `xcodebuild build -project Stitky.xcodeproj -scheme Stitky -destination 'generic/platform=iOS' -allowProvisioningUpdates -quiet` (zaregistruje iCloud kontejner u automatického podepisování) a pak testy. Očekávání: build OK, testy projdou.
  - Pokud podepisování kontejner nezaregistruje (chyba „Provisioning profile … doesn't include the iCloud container“), zastavit se a požádat autora, aby v Xcode → Signing & Capabilities → iCloud zaškrtl kontejner `iCloud.cz.hromadnik.stitky`.

- [ ] **Krok 5: Commit** – `feat: iCloud-backed history container` (včetně `project.yml` a `Stitky/Stitky.entitlements`).

### Task 3: HistoryView a napojení na MainView

**Files:**
- Create: `Stitky/UI/HistoryView.swift`
- Modify: `Stitky/UI/MainView.swift` (`header`, `printButton`, nový sheet)
- Modify: `BACKLOG.md`

**Interfaces:**
- Consumes: `HistoryStore.record/delete/deleteAll/forDisplay`, `HistoryLabel` (Task 1), `modelContext` z prostředí (Task 2), `TextRenderer.render`, `LabelPreview`, `PhysicalScale.pointsPerMM`.
- Produces: `struct HistoryView: View { let calibration: Calibration; let onPick: (HistoryLabel) -> Void }`.

- [ ] **Krok 1: `HistoryView`.** Podle mockupu (stavy 16–18):
  - `@Query(sort: \HistoryLabel.lastPrinted, order: .reverse)`, zobrazovat `HistoryStore.forDisplay(labels)`.
  - `NavigationStack` s titulkem „Historie“ (`.inline`). Toolbar `.topBarLeading`: „Smazat vše“ (`.tint(.red)`, disabled při prázdném seznamu). `.topBarTrailing`: „Hotovo“ (`dismiss`).
  - `List` (`.listStyle(.plain)`, `.scrollContentBackground(.hidden)`, pozadí `systemGroupedBackground`). Řádek = vycentrovaný `LabelPreview(canvas: TextRenderer.render(label.text, spec: LabelSpec(lengthMM: label.lengthMM), cal: calibration).preview, lengthMM: label.lengthMM, pointsPerMM: …)`, `.listRowBackground(Color.clear)`, `.listRowSeparator(.hidden)`, celý řádek jako `Button` → `onPick(label)`. Accessibility label řádku = text štítku.
  - `.swipeActions(edge: .trailing)`: `Button(role: .destructive)` „Smazat“ s ikonou `trash` → `HistoryStore.delete`.
  - „Smazat vše“ → `.alert("Smazat celou historii?")` se zprávou „Smaže se všech \(n) štítků na všech zařízeních s tímto iCloudem. Nejde to vrátit.“ a tlačítky „Zrušit“ (`.cancel`) a „Smazat vše“ (`.destructive`) → `HistoryStore.deleteAll`. České skloňování „štítek/štítky/štítků“ podle `n` řešit přes String Catalog / `^[\(n) štítek](inflect: true)`, nebo jednoduchou funkcí (1 / 2–4 / 5+).
  - Prázdný stav: `ContentUnavailableView("Zatím nic", systemImage: "clock.arrow.circlepath", description: Text("Každý vytištěný štítek se tu objeví. Ťuknutím ho pak vrátíš do editoru."))`.
  - Chyby `try` zalogovat, UI nehlásí.

- [ ] **Krok 2: `MainView`.**
  - `@Environment(\.modelContext)`, `@State private var showHistory = false`.
  - V `header` před tlačítko nastavení přidat stejně stylované kulaté tlačítko s ikonou `clock.arrow.circlepath`, `accessibilityLabel("Historie")`, `.disabled(session.busy)`.
  - `.sheet(isPresented: $showHistory) { HistoryView(calibration: settings.calibration) { label in text = label.text; focused = false; showHistory = false } }`.
  - V `printButton` po `if await session.print(r.bitmap)` zavolat `try? HistoryStore.record(text: text, lengthMM: settings.spec.lengthMM, in: modelContext)` (chybu zalogovat přes `do/catch`) ještě před animací „Vytištěno“.

- [ ] **Krok 3: Build a testy.** Spustit testy (příkaz z globálních omezení). Očekávání: vše projde.

- [ ] **Krok 4: Ověření na zařízení.** Xcode MCP: destinace „Lukáš - iPhone 15 Pro“, spustit aplikaci. Projít scénáře:
  1. Prázdná historie → stav „Zatím nic“, „Smazat vše“ neaktivní.
  2. Vytisknout „Koření“ → je v historii.
  3. Vytisknout jiný štítek, pak znovu „Koření“ → „Koření“ nahoře, bez duplikátu.
  4. Ťuknout na štítek → sheet se zavře, text je v editoru, klávesnice schovaná.
  5. Swipe → Smazat.
  6. „Smazat vše“ → dialog → historie prázdná.
  7. Během tisku je ikona historie zamčená.

  Synchronizaci na druhém zařízení ověří autor. Chyby z konzole hledat filtrem `[STITKY]`.

- [ ] **Krok 5: Backlog.** V `BACKLOG.md` změnit „Historie a oblíbené štítky“ na „Oblíbené štítky“ (historie hotová). Přidat do sekce „Drobnosti“: „Před TestFlight/App Store nasadit CloudKit schéma do produkce (CloudKit Console)“.

- [ ] **Krok 6: Commit** – `feat: label history screen`.
