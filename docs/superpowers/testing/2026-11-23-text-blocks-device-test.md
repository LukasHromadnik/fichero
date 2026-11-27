# Editor s textovými bloky – test na zařízení

Větev: `feature/text-blocks` · Spec: `docs/superpowers/specs/2026-11-23-text-blocks-editor-design.md`

## Příprava

- Stejnou verzi nainstalovat na iPhone 15 Pro **i** iPad mini 6. Stará verze na druhém zařízení by při tisku mazala z historie štítky s novým rozvržením.
- Nastavení → zapnout simulaci tisku. Tiskárna musí být zapnutá a připojená, jinak je TISK šedý i v testovacím režimu.
- Začít čistě: „Smazat vše“ (přepínač Automaticky je pak zapnutý).

**Důležité:** kroky 1–2 dělej jen psaním a Enterem. Jakékoli ťuknutí na −/+, mřížku nebo šipky přepne štítek na ruční úpravu. Velikosti a polohy pak zůstanou zmrazené a automatika je přestane hlídat.

## Scénář

| # | Postup | Očekávání | OK? |
|---|--------|-----------|-----|
| 1 | Napiš „Kabely“, Enter, „USB-C“. Nic jiného nemačkej. | Druhý řádek je zhruba poloviční. Automaticky zůstane zapnuté, štítek není červený a TISK jde stisknout (tiskárna připojená). | |
| 2 | „Smazat vše“, napiš „Marmeláda“, Enter, „2026-11“. | Štítek zčervená, pod ním hláška „Nevejde se – nejmenší text by měl pod 2 mm…“. | |
| 3 | Pokračuj z kroku 2: vyber řádek 2026-11 a stiskni +. | Automaticky se vypne a nic jiného se v náhledu nepohne (jen datum o krok větší). Aby šel štítek vytisknout, je potřeba zmenšit i nadpis (−). | |
| 4 | Na libovolném textu: mřížka (např. vpravo dole) a šipky. | Blok skočí ke zvolenému rohu, šipky ho posouvají po 0,5 mm a čárkovaný rámeček v náhledu ho sleduje. | |
| 5 | Přepínač Automaticky zase zapnout. | Velikosti se znovu přizpůsobí štítku a poměr velikostí zůstane zachovaný. | |
| 6 | Při zavřené klávesnici ťukni přímo do textu jiného řádku. | Klávesnice se otevře a hned se znovu **nezavře**. Kurzor je tam, kam jsi ťukl. | |
| 7 | V prázdném druhém bloku stiskni Backspace. | Blok zmizí, kurzor skočí na konec bloku nad ním. | |
| 8 | Zkopíruj odjinud dva řádky (např. z Poznámek) a vlož je do bloku. | Vzniknou dva bloky se **stejnou** velikostí. | |
| 9 | Přijmi návrh z prediktivního textu (přidá mezeru za slovo). | Text zůstane vycentrovaný, mezera ho neposune. | |
| 10 | Vytiskni (simulace), otevři historii a ťukni na štítek. | Načte se celé rozvržení: počet bloků, velikosti, ruční polohy. | |
| 11 | V historii otevři starý štítek (vytištěný před touto verzí). | Otevře se a vypadá stejně jako dřív. Když ho beze změny vytiskneš znovu, posune se nahoru a nevznikne duplikát. | |
| 12 | Rozdělej ruční úpravu, zavři aplikaci (vyswipovat) a otevři ji znovu. | Štítek je přesně jako před zavřením. | |
| 13 | Spusť tisk (simulace). | Během tisku je editor zašedlý a nejde měnit. Rámeček výběru zmizí. | |
| 14 | iCloud: vytiskni na iPhonu štítek s ručním rozvržením, otevři historii na iPadu. | Štítek se objeví a otevře se se stejným rozvržením. | |
| 15 | Při otevřené klávesnici ve druhém bloku ťukni na +, buňku mřížky a šipku, pak křížek u bloku. | Ovládání je vidět nad TISK, klávesnice se nezavře a kurzor zůstane na místě. Po křížku skočí kurzor na konec bloku nad ním (`2026-11-27-controls-while-typing-design.md`). | |

## Poznatek z prvního testu (2026-11-23)

Autor ručně manipuloval s mřížkou a šipkami, aniž by věděl, že to vypne automatiku. Uložený stav pak vypadal jako chyba: druhý řádek posunutý mimo štítek a štítek červený. Zvážit, jestli UI nemá přechod na ruční úpravu dát víc najevo (např. krátká hláška při prvním přepnutí nebo tlačítko „Vrátit automatiku“ přímo u červené hlášky).
