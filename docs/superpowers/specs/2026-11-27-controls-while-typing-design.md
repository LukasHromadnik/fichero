# Ovládání bloku při psaní — zadání

> Tento dokument je jediný zdroj pravdy pro tuto změnu. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí změny.

## Účel

V editoru textových bloků se dnes při otevřené klávesnici schová ovládání vybraného bloku (Velikost, Poloha, šipky, smazání bloku) a ukáže se až po „Hotovo“. Autor chce při psaní rovnou ladit velikost a polohu, bez zavírání klávesnice. Mění odrážku „Při otevřené klávesnici…“ v sekci UI zadání `2026-11-23-text-blocks-editor-design.md`.

## Mimo rozsah

- Lišta s ovládáním nad klávesnicí (varianta C).
- Změny vzhledu ovládání samotného.

## Zvolené řešení (Approaches)

1. **A – Při psaní zůstane celé ovládání vybraného bloku (zvoleno).** Nejmenší změna, stejný vzhled s klávesnicí i bez ní.
2. **B – Při psaní jen Poloha (zamítnuto).** O řádek méně místa, ale dva vzhledy téhož ovládání a velikost by šla ladit až po zavření klávesnice.
3. **C – Poloha v liště nad klávesnicí (zamítnuto).** Klávesnice ji nezakryje, ale je to nový prvek a ovládání by bylo dvakrát.

---

## Scénáře

### 1. Ovládání při psaní

**1.1 Ovládání zůstává vidět**
- Za předpokladu, že píšu do bloku (klávesnice je otevřená, kurzor je v bloku)
- Pak pod jeho řádkem vidím stejné ovládání jako bez klávesnice: Velikost − / + , křížek „Smazat tento text“, mřížku polohy 3 × 3 a šipky
- A řádek má stejné zvýraznění jako vybraný blok bez klávesnice

**1.2 Úprava nezavře klávesnici**
- Za předpokladu, že píšu do bloku
- Když ťuknu na − / +, na buňku mřížky nebo na šipku
- Pak se změna projeví v náhledu stejně jako bez klávesnice (včetně přepnutí Automaticky na vypnuto)
- A klávesnice zůstane otevřená a kurzor zůstane ve stejném bloku na stejném místě

**1.3 Smazání bloku při psaní**
- Za předpokladu, že píšu do bloku a štítek má víc bloků
- Když ťuknu na křížek „Smazat tento text“
- Pak se blok smaže a kurzor skočí na konec bloku nad ním (u prvního bloku na nový první blok), klávesnice zůstane otevřená
- A jeho ovládání se ukáže pod ním

**1.4 Viditelnost nad klávesnicí**
- Za předpokladu, že píšu do bloku, jehož ovládání by bylo pod klávesnicí nebo pod tlačítkem TISK
- Pak se obrazovka posune tak, aby řádek bloku i celé jeho ovládání byly vidět nad tlačítkem TISK

**1.5 Přepnutí bloku při psaní**
- Za předpokladu, že píšu do bloku
- Když ťuknu do textu jiného bloku
- Pak se kurzor přesune do něj, jeho ovládání se ukáže a ovládání předchozího bloku se sbalí
- A klávesnice zůstane otevřená

**1.6 Hláška pod editorem**
- Za předpokladu, že je otevřená klávesnice
- Pak se hláška „Při psaní je ovládání schované – ukáže se po Hotovo“ už nezobrazuje
- A pod editorem se ukazují stejné hlášky jako bez klávesnice (např. „Enter = nový text pod tímto, menším písmem“ u prázdného štítku, poznámka o ruční úpravě)

**1.7 Beze změny**
- Pak tlačítko „Hotovo“ klávesnici zavře a ovládání zůstane vidět (jako dnes)
- A během tisku je editor zamčený a ovládání schované (jako dnes)
