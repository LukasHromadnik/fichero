# Načítání baterie a baterie v Nastavení — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

## Účel

1. Stav baterie a nabíjení má být čerstvý i bez tisku, ale **nesmí rozbít automatické vypnutí tiskárny** (u autora nastavené na 5 minut).
2. V Nastavení je vidět aktuální stav baterie v procentech, při nabíjení text „nabíjí se“.

## Zjištění (pokus na iPhonu 2026-11-25)

- **Každý dotaz na tiskárnu vynuluje její odpočet automatického vypnutí.** Dotaz na baterii a stav každých 25 s: tiskárna se nevypnula ani po 7,5 min. Bez dotazů: vypnula se mezi 289. a 315. sekundou (nastaveno 5 min, ověřeno dotazem `10 FF 13` → `00 05`).
- **Trvalých 100 % hlásí sama tiskárna.** Odpověď na `10 FF 50 F1` je `00 64` (= 100) a dotaz na všechny parametry `10 FF 70` končí také `|100`. Oficiální aplikace čte baterii stejně (druhý bajt, bez přepočtu). Aplikace hodnotu jen zobrazuje, opravit ji nejde.
- Oficiální aplikace se ptá na baterii každých 25 s, dokud je otevřená její hlavní obrazovka. Tím tiskárnu drží zapnutou.

## Vztah k zadání stavové kapsle

Tento dokument **nahrazuje scénáře 2.5 a 2.6** zadání `2026-11-25-status-pill-design.md` („změna za běhu“). Kapsle i Nastavení ukazují hodnoty z posledního načtení podle oddílu 1 níže. Pravidla ikonek (barvy, hranice, nabíjení) platí beze změny.

## Mimo rozsah

- Pravidelné (časované) dotazování tiskárny.
- Oprava nebo přepočet hodnoty, kterou tiskárna hlásí (např. trvalých 100 %).
- Čtení a nastavení času automatického vypnutí v aplikaci.
- Bit „slabá baterie“ (`0x08`) ze stavu tiskárny.

## Zvolené řešení (Approaches)

1. **A – Pravidelné dotazování (zamítnuto).** Živé hodnoty, ale každý dotaz vynuluje odpočet vypnutí, takže s otevřenou aplikací by se tiskárna nikdy nevypnula.
2. **B – Načtení při událostech (zvoleno).** Baterie a stav se přečtou při připojení, po tisku, při návratu do aplikace a při otevření Nastavení. Automatické vypnutí funguje; každá z událostí je činnost uživatele, takže vynulování odpočtu nevadí. Cena: změna (např. odpojení nabíječky) se projeví až při další události.
3. **C – B + dotazování jen s otevřeným Nastavením (zamítnuto).** Živé hodnoty v Nastavení, ale tiskárna se s otevřeným Nastavením nevypne.

---

## Scénáře

Klíčová slova: **Za předpokladu** (výchozí stav), **Když** (akce), **Pak** (očekávaný výsledek), **A** (pokračování).

### 1. Kdy se baterie a stav načtou

„Načtení“ = dotaz na baterii (`10 FF 50 F1`) a stav (`10 FF 40`), stejně jako dnes po tisku.

**1.1 Po připojení**
- Za předpokladu, že se aplikace připojí k tiskárně
- Pak se baterie a stav načtou (beze změny proti dnešku)

**1.2 Po tisku**
- Za předpokladu, že je tiskárna připojená
- Když dokončím tisk štítku nebo testovacího vzoru (úspěšně, i simulovaně)
- Pak se baterie a stav načtou (beze změny proti dnešku)

**1.3 Návrat do aplikace**
- Za předpokladu, že je tiskárna připojená a aplikace byla na pozadí
- Když se vrátím do aplikace
- Pak se baterie a stav načtou

**1.4 Otevření Nastavení**
- Za předpokladu, že je tiskárna připojená
- Když otevřu Nastavení
- Pak se baterie a stav načtou
- A řádek „Baterie“ se po načtení aktualizuje bez zavření Nastavení

**1.5 Žádné časované dotazy**
- Za předpokladu, že je tiskárna připojená, aplikace je otevřená a nic nedělám
- Pak se aplikace na tiskárnu nijak neptá
- A tiskárna se vypne po nastaveném čase (u autora 5 min)

**1.6 Během tisku**
- Za předpokladu, že právě probíhá tisk
- Když nastane událost 1.3 nebo 1.4
- Pak se načtení provede až po dokončení tisku a tisk nijak nenaruší

**1.7 Neúspěšné načtení**
- Za předpokladu, že tiskárna na dotaz neodpoví
- Pak zůstanou poslední známé hodnoty
- A nezobrazí se žádná chyba

**1.8 Odpojení nabíječky**
- Za předpokladu, že se tiskárna nabíjela a kapsle ukazuje modrou ikonku
- Když odpojím nabíječku a zůstanu na hlavní obrazovce
- Pak se ikonka změní až při další události z 1.2–1.4 (nebo po novém připojení)

### 2. Baterie v Nastavení

**2.1 Umístění**
- Za předpokladu, že je tiskárna připojená a baterie je načtená
- Když otevřu Nastavení
- Pak v sekci „Tiskárna“ pod řádkem s názvem tiskárny vidím řádek „Baterie“ s hodnotou, např. `87 %`

**2.2 Nabíjení**
- Za předpokladu, že se tiskárna nabíjí
- Pak řádek „Baterie“ ukazuje text `nabíjí se` (bez procent)

**2.3 Barvy**
- Pak se hodnota barví stejně jako ikonka v kapsli: ≤ 10 % červeně, ≤ 20 % oranžově, `nabíjí se` modře, jinak výchozí barvou textu

**2.4 Neznámá hodnota**
- Za předpokladu, že je tiskárna připojená, ale baterie ještě nebyla načtená a tiskárna se nenabíjí
- Pak se řádek „Baterie“ nezobrazí

**2.5 Odpojená tiskárna**
- Za předpokladu, že tiskárna není připojená
- Pak se řádek „Baterie“ nezobrazí

### 3. Ladění

**3.1 Výpis do konzole**
- Za předpokladu, že se baterie a stav načtou
- Pak se do konzole zapíše řádek s prefixem `[STITKY]`, např. `battery 100 charging false`
- A řádek se doplní do tabulky v `docs/DEBUGGING.md` spolu se zjištěními z tohoto pokusu (každý dotaz vynuluje odpočet vypnutí, trvalých 100 %)

---

## Postup

1. Po schválení tohoto zadání úprava scénářů 2.5 a 2.6 v zadání kapsle (odkaz sem).
2. Plán a implementace odvozené z tohoto dokumentu.
