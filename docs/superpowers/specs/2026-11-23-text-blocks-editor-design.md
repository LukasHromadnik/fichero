# Editor s textovými bloky – design

Datum: 2026-11-23 · Stav: schváleno · Mockup: [Fichero Štítky – obrazovky](https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-Editor), stavy 23–28

## Záměr a proč

Autor tiskne štítky, kde je **první řádek velkým písmem a druhý malým** (např. název + datum). Dnešní aplikace umí jen jeden text, který se celý automaticky zvětší a vycentruje, takže oba řádky mají stejnou velikost. Cílem je základ editoru: na štítek jde vložit víc různě velkých textů a každý umístit svisle i vodorovně. Ovládá se **tlačítky**, ne taháním v náhledu (náhled ve skutečné velikosti je ~3 × 1,4 cm, prst by zakryl celý štítek).

## Cíle

- Štítek = seznam **textových bloků**. Každý blok má jeden řádek textu, velikost a polohu.
- Nejčastější štítek (velký + malý řádek) se napíše stejně rychle jako dnes: text, Enter, text.
- Režim **Automaticky** (výchozí) zachovává dnešní pohodlí: velikosti se samy zvětší, aby štítek vyplnily.
- Ruční ladění velikosti a polohy tlačítky s krokem 0,5 mm.
- Náhled dál ukazuje pixel po pixelu to, co vyjede z tiskárny.
- Historie uloží a obnoví celé rozvržení.

## Mimo rozsah

- Fonty, tučnost, kurzíva, ikony, rámečky, čárové kódy (další položky backlogu „Editor“).
- Tahání bloků prstem v náhledu, otáčení textu.
- Víc řádků v jednom bloku s vlastním zarovnáním.
- Další rozměry štítků (zůstává 30 × 14 mm).

## Anti-cíle

- Napsat velký + malý řádek trvá déle nebo vyžaduje víc ťuknutí než dnes napsat dva řádky.
- Náhled se liší od vytištěného štítku.
- Přepnutí z automatiky na ruční režim způsobí viditelný skok rozvržení.
- Staré záznamy v historii se po aktualizaci nedají otevřít nebo vypadají jinak.
- Štítek, který přesahuje tiskovou plochu, jde vytisknout.

## Omezení

- iOS 17+, jen Apple frameworky, SwiftUI.
- Tisková plocha: `printableRect(spec:cal:)` (≈ 240 × 96 bodů, 8 bodů/mm, minus kalibrace), uvnitř okraj `TextRenderer.innerMargin` = 4 body.
- Minimální čitelná výška písmen 2 mm (`TextRenderer.minCapHeightDots` = 16 bodů).
- CloudKit: každý nový atribut `HistoryLabel` musí mít výchozí hodnotu; žádné unikátní klíče.
- Překrývání bloků je povolené (rozhodnutí autora).

## Přístupy

1. **Styl po řádcích** – jedno textové pole, každý řádek má velikost a zarovnání, celý blok jde posunout nahoru/dolů. Nejmenší změna, ale řádky drží pohromadě; volné umístění (velký vlevo nahoře, malý vpravo dole) jen napůl. Zamítnuto.
2. **Samostatné textové bloky** – každý blok má vlastní text, velikost a polohu (kotva 3 × 3 + šipky). Nový blok se automaticky skládá pod předchozí. **Zvoleno autorem**: odpovídá požadavku na volné pozicování a dá se na něm stavět.
3. Šablony rozvržení (např. „velký + malý“) – rychlé, ale nepružné. Zamítnuto.

## Návrh

### Model

```swift
struct LabelDoc: Codable, Equatable {
    var auto: Bool = true
    var blocks: [TextBlock]
}
struct TextBlock: Codable, Equatable, Identifiable {
    var id: UUID
    var text: String            // jeden řádek, bez \n
    var ratio: Double           // relativní velikost pro režim Automaticky (první blok 1.0)
    var capMM: Double           // výška písmen v mm pro ruční režim (krok 0,5, rozsah 2–10)
    var h: HAnchor              // .leading / .center / .trailing
    var v: VAnchor              // .top / .middle / .bottom
    var dx: Int, dy: Int        // posun od kotvy v bodech tiskárny (krok 4 = 0,5 mm)
}
```

- Stav editoru se ukládá jako JSON (`@AppStorage`, nahradí dnešní klíč `text`). Při prvním spuštění se dnešní `text` převede: každý neprázdný řádek = blok, `ratio` 1.0, Automaticky. Vypadá tak prakticky stejně jako dnes; shoda na pixel se nevyžaduje a prázdné řádky uprostřed se zahodí (vzácné). *(Volba Clauda.)*
- Prázdné bloky (jen bílé znaky) se při vykreslení a ukládání do historie ignorují. Štítek bez neprázdného bloku je „prázdný“ (tisk neaktivní jako dnes).

### Vykreslování

`TextRenderer.render(_ doc: LabelDoc, spec:, cal:) -> RenderResult` (stávající `render(String…)` zůstane jako obal, nebo zmizí – volba builderu).

- Velikost písma z výšky písmen: `fontSize = capMM * 8 / UIFont.systemFont(ofSize: 1, weight: .bold).capHeight`. Font zůstává systémový tučný.
- **Automaticky:** bloky pod sebou ve stejném pořadí, skupina svisle na středu plochy, každý blok vodorovně na střed. Hledá se největší měřítko `s` (binárně jako dnes), aby se při velikostech `ratio * s` všechny bloky vešly do plochy šířkou i součtem výšek. Vejde se, jen pokud nejmenší blok má aspoň 2 mm; jinak se vykreslí při měřítku, kdy má nejmenší blok právě 2 mm, a štítek je přesahující (červený, tisk zakázaný).
  - **Rozhodnutí autora (varianta C):** poměry se nezaokrouhlují ani nepřidržují na 2 mm. Delší nadpis + poloviční řádek (např. „Marmeláda“ ≈ 3,2 mm → datum ≈ 1,6 mm) tedy zčervená a autor si velikost doladí ručně. Zamítnuté alternativy: přidržet malé bloky na 2 mm a zbytek dát větším (A); menší krok zmenšení, např. 60 % (B).
- **Ručně:** každý blok se umístí do plochy podle kotvy (`h`, `v`) a posunu (`dx`, `dy`), velikost `capMM`. Přesah = jakýkoli blok, jehož obdélník vyleze z plochy → červený náhled, tisk zakázaný.
- Vše se kreslí do jednoho `rasterize` → `LabelBitmap` → náhled odvozený z bitmapy (beze změny principu „preview == paper“).

### Přechody mezi režimy

- Jakákoli ruční změna velikosti nebo polohy kteréhokoli bloku → `auto = false`. Předtím se do **všech** bloků zapíšou hodnoty spočtené automatikou (`capMM`, kotva + posun), aby se rozvržení nepohnulo. Způsob zápisu kotvy (např. `.center`/`.top` + `dy`) je na builderu; podmínka: bitmapa před a po přepnutí je shodná (test).
- Tlačítko **„Automaticky“** vrátí `auto = true`. `ratio` se přepočítá z aktuálních `capMM` (poměr k prvnímu bloku), poloha se zahodí.
- Změna textu režim nemění.

### Nový blok

- **Enter** v bloku vloží nový blok hned pod něj a přesune do něj kurzor.
  - Automaticky: `ratio` = polovina bloku nad ním.
  - Ručně: `capMM` = polovina bloku nad ním (min. 2 mm), stejná vodorovná kotva, svisle umístěný těsně pod blok nad ním. Když se nevejde, štítek zčervená a autor si ho doladí.
- Tlačítko **„+ Přidat text“** pod seznamem dělá totéž za posledním blokem.
- Backspace v prázdném bloku ho smaže a kurzor skočí na konec bloku nad ním (pokud to není jediný blok).
- Vložení textu se `\n` (schránka) rozdělí na víc bloků.

### UI (hlavní obrazovka)

```
┌──────── náhled 30×14 ────────┐
│ ┊SKLEP – ZAVAŘENINY┊          │   ← vybraný blok orámovaný (jen na displeji)
│   2026-11                    │
└──────────────────────────────┘
[Automaticky ✓]
▸ SKLEP – ZAVAŘENINY        5 mm   (vybraný, rozbalený)
   Velikost  − 5 mm +
   Poloha    ┌┬┬┐   ▲
             ├┼┼┤  ◀ ▶
             └┴┴┘   ▼          [koš]
▸ 2026-11                 2,5 mm   (sbalený)
[+ Přidat text]
```

- Každý blok je jednořádkové textové pole. Vybraný blok (ten s kurzorem / naposledy ťuknutý) ukazuje ovládání; ostatní jsou sbalené (text + velikost).
- **Velikost:** stepper − / + po 0,5 mm, 2–10 mm. V automatice ukazuje aktuální spočtenou hodnotu.
- **Poloha:** mřížka 3 × 3 vybere kotvu (posun se vynuluje), šipky posunou o 0,5 mm. Zvýrazněná buňka mřížky = aktuální kotva.
- Koš u bloku smaže blok. Smazání posledního zbývajícího bloku jen vyprázdní text.
- **Koš pro celý štítek** (jako dnešní koš u editoru) smaže všechny bloky a vrátí jeden prázdný blok v režimu Automaticky. Po tisku tak stačí jedno ťuknutí jako dnes. Logika zůstává v jednom místě (`clearText()`), protože chování po tisku je v backlogu otevřené. *(Volba Clauda.)*
- Rámeček vybraného bloku se kreslí přes `LabelPreview` jako overlay (není v bitmapě).
- Během tisku je editor zamčený jako dnes. Hlášky pod editorem zůstávají (text „Enter = nový řádek na stejném štítku“ → „Enter = nový text pod tímto“).
- Přepínač **Automaticky** (iOS switch) je nahoře v kartě s bloky, pod ním řádky bloků, dole „+ Přidat text“ a „Smazat vše“.
- **Při otevřené klávesnici** se ovládání vybraného bloku schová (zůstanou jen řádky s textem); ukáže se po zavření klávesnice. TISK zůstává nad klávesnicí. *(Volba Clauda, schváleno v mockupu.)*
- Vzhled a rozmístění podle schváleného mockupu (stavy 23–28).

### Historie

- `HistoryLabel` dostane `layout: String = ""` (JSON `LabelDoc`). `text` dál obsahuje texty bloků spojené `\n` (čitelné, kompatibilní).
- Klíč pro deduplikaci: `text + lengthMM + layout`, kde `layout` je **normalizovaný** JSON: bez `id` bloků a jen s hodnotami, které aktuální režim používá (Automaticky: `ratio`; Ručně: `capMM`, kotva, posun). Štítek v režimu Automaticky se všemi `ratio` = 1.0 se ukládá jako `layout = ""`, takže se shoduje se starými záznamy – opakovaný tisk starého štítku beze změny jen posune záznam nahoru. *(Volba Clauda.)*
- Staré záznamy (`layout == ""`) se otevřou převodem jako u `@AppStorage` (řádek = blok, Automaticky) a vypadají stejně jako dřív.
- Náhled v historii se vykresluje z `LabelDoc`.
- Ťuknutí na záznam načte celý `LabelDoc` do editoru.

## Co zbývá na builderovi

- Přesná metrika obdélníku bloku pro kotvení a detekci přesahu (typografický obdélník řádku vs. inkoust); musí být konzistentní mezi automatikou, ručním režimem a převodem.
- Mezera mezi bloky v automatice (výchozí: typografická výška řádku, bez extra mezery).
- Jak zapsat kotvu při převodu automatika → ručně.
- Rozdělení kódu (nový `LabelLayout` modul vs. rozšíření `TextRenderer`).
- Testy: převod starého textu, shodná bitmapa při přepnutí režimu, přesah v obou režimech, Enter/backspace logika, kódování historie.
