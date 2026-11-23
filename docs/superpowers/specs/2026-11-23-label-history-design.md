# Historie štítků – design

Datum: 2026-11-23 · Stav: návrh ke schválení · Mockup: [Fichero Štítky – obrazovky](https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-History), stavy 15–19

## Záměr a proč

Autor chce **rychle znovu vytisknout štítek, který už jednou tiskl**. Historie se synchronizuje přes iCloud, aby byla stejná na všech jeho zařízeních.

## Cíle

- Každý **úspěšně** vytištěný štítek se objeví v historii (nejnovější nahoře).
- Seznam ukazuje **jen vizuální podobu štítku** ve skutečné velikosti, bez data a textu navíc.
- Ťuknutí na štítek načte jeho text do editoru a zavře historii. Tiskne se běžně tlačítkem TISK.
- Mazání: swipe doleva smaže jeden štítek. „Smazat vše“ nahoře v historii smaže všechno po potvrzení, **bez možnosti vrátit**.
- Synchronizace přes iCloud (SwiftData + CloudKit).

## Mimo rozsah

- Oblíbené štítky, vyhledávání, řazení, datum tisku v UI.
- Tisk přímo ze seznamu (autor zvolil variantu „do editoru“).
- Více tiskáren s různou kalibrací. Předpoklad: jedna tiskárna, takže náhled vykreslený z textu odpovídá papíru.
- Ukládání testovacího vzoru z nastavení.

## Anti-cíle

- Historie se plní duplikáty stejného štítku.
- Náhled v historii vypadá jinak než to, co vyjede po načtení do editoru.
- Tisk se kvůli historii zpomalí nebo selže (zápis do historie nesmí blokovat ani rozbít tisk).

## Omezení

- iOS 17+, jen Apple frameworky.
- CloudKit vyžaduje: všechny atributy s výchozí hodnotou nebo volitelné, žádné `@Attribute(.unique)`, žádné povinné vztahy.
- Před buildem pro TestFlight/App Store je nutné nasadit schéma do produkce v CloudKit Console. Pro instalaci z Xcode (development prostředí) to potřeba není.
- Synchronizaci lze ověřit jen na reálném zařízení přihlášeném do iCloudu.

## Přístupy

1. **SwiftData + CloudKit** – **zvoleno.** Záznam na štítek, CloudKit slučuje změny po záznamech, souběžný tisk na dvou zařízeních nic neztratí, `@Query` překresluje seznam sám.
2. `NSUbiquitousKeyValueStore` – celé pole jako jeden JSON. Jednodušší, ale poslední zápis vyhrává a souběžné zápisy ztrácí štítky. Zamítnuto.
3. Core Data + `NSPersistentCloudKitContainer` – stejné vlastnosti jako 1, starší API, víc kódu. Zamítnuto.

## Návrh

**Model** `HistoryLabel` (`@Model`):
- `text: String = ""` – text po oříznutí okrajových bílých znaků (stejně jako `TextRenderer`).
- `lengthMM: Int = 30` – délka štítku v době tisku, aby se náhled vykreslil správně i po budoucím přidání dalších rozměrů.
- `lastPrinted: Date = .distantPast` – řazení.

**Zápis:** v `MainView.printButton` po `session.print(...) == true` zavolat `HistoryStore.record(text:lengthMM:)`. Pokud existuje záznam se stejným `text` a `lengthMM`, jen se mu aktualizuje `lastPrinted` (posune se nahoru). Jinak se vloží nový. Chyba uložení se zaloguje a tisk neovlivní.
- Duplicity vzniklé synchronizací (stejný štítek vytištěný offline na dvou zařízeních) se při `record` sloučí: smaže se vše kromě jednoho záznamu. V seznamu se navíc zobrazují deduplikované podle klíče, kdyby slučování ještě neproběhlo.

**Náhled:** `TextRenderer.render(text, spec: LabelSpec(lengthMM:), cal: settings.calibration)` → stávající `LabelPreview` ve skutečné velikosti. Vykreslení probíhá líně při zobrazení řádku.

**UI** (podle mockupu):
- Hlavní obrazovka: ikona hodin (`clock.arrow.circlepath`) vlevo od ozubeného kola, zamčená během tisku jako nastavení.
- Sheet „Historie“: `NavigationStack` + `List`, vlevo nahoře červené „Smazat vše“ (neaktivní při prázdné historii), vpravo „Hotovo“.
- Řádek: jen `LabelPreview` vycentrovaný, bez pozadí buňky. `.swipeActions` → „Smazat“ (destructive, okamžitě).
- „Smazat vše“ → `.alert` „Smazat celou historii?“ / „Smaže se všech N štítků na všech zařízeních s tímto iCloudem. Nejde to vrátit.“ / „Zrušit“ + „Smazat vše“ (destructive).
- Prázdný stav: `ContentUnavailableView` „Zatím nic“ + „Každý vytištěný štítek se tu objeví. Ťuknutím ho pak vrátíš do editoru.“
- Ťuknutí na řádek: nastaví `text` v `MainView`, zavře sheet, klávesnice zůstane schovaná.

**Projekt** (`project.yml`): entitlements s iCloud (CloudKit) a kontejnerem `iCloud.cz.hromadnik.stitky`, `UIBackgroundModes: [remote-notification]`. `ModelContainer` vytvořený v `StitkyApp` s `cloudKitDatabase: .automatic`; testy použijí in-memory kontejner bez CloudKitu.

## Testy

- `HistoryStore.record`: nový štítek, opakovaný tisk posune nahoru bez duplikátu, jiný `lengthMM` = jiný záznam, sloučení předem existujících duplikátů.
- Smazání jednoho / všech.
- Nic se nezapíše, když tisk selže (logika v `MainView` – pokrýt přes extrahovanou funkci, je-li to jednoduché).

## Rozhodnuto Claudem (k ověření při čtení)

- Klíč duplicity = oříznutý text + `lengthMM`.
- Bez limitu počtu položek.
- Jeden štítek na řádek, ne mřížka.
- Text v editoru se při načtení z historie přepíše bez ptaní.
- Ikona `clock.arrow.circlepath`, sheet místo samostatné obrazovky.
