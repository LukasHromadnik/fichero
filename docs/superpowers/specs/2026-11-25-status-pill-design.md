# Stavová kapsle tiskárny — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

## Účel

Kapsle na hlavní obrazovce má být klidná. V běžném stavu ukazuje jen název tiskárny. Na baterii nebo štítky upozorní ikonkou až tehdy, když dochází.

## Vztah k zadání počítadla štítků

Tento dokument **nahrazuje oddíl 6** zadání počítadla (`2026-11-25-label-counter-design.md`): text `· 30 štítků` se skloňováním v kapsli zmizí a nahradí ho ikonka. Oddíl 6 v zadání počítadla se nahradí odkazem sem. Barevná pásma štítků (oddíl 4 počítadla) platí beze změny.

## Mimo rozsah

- Stavy kapsle mimo připojenou tiskárnu (hledám, připojuji, nenalezena, Bluetooth vypnutý, bez přístupu). Zůstávají, jak jsou.
- Klepnutí na ikonku (detail, přechod do Nastavení).
- Zobrazení procent baterie kdekoli jinde než v kapsli.
- Pojistka „baterie aspoň 50 %“ pro aktualizaci firmwaru.

## Zvolené řešení (Approaches)

1. **A – Ikonky jen v kritickém pásmu (zvoleno).** Název + 0–2 ikonky. Běžně je kapsle prázdná a ikonka sama znamená „řeš to“. Kolik přesně zbývá, je vidět v Nastavení. Vyhrála, protože kapsle má upozorňovat, ne podávat přehled.
2. **B – Ikonky vždy, barevné jen v kritickém pásmu.** Ukazuje, že aplikace hodnoty zná, ale kapsle je pořád plná, šedá baterie se plete se stavem telefonu a změna barvy se přehlédne.
3. **C – Ikonka s číslem v kritickém pásmu.** Je vidět, jak moc to hoří, ale kapsle se prodlouží a s velkým písmem se na iPhonu nemusí vejít na řádek; číslo je beztak v Nastavení.

---

## Scénáře

Klíčová slova: **Za předpokladu** (výchozí stav), **Když** (akce), **Pak** (očekávaný výsledek), **A** (pokračování).

### 1. Základní podoba

**1.1 Všechno v pořádku**
- Za předpokladu, že je tiskárna připojená, baterie má 80 %, nenabíjí se a štítků zbývá 87 ze 120
- Pak kapsle ukazuje `● FICHERO_5836` (zelená tečka a název)
- A neukazuje procenta, text „nabíjí se“ ani počet štítků

**1.2 Pořadí ikonek**
- Za předpokladu, že se zobrazuje ikonka baterie (docházející nebo nabíjení) i ikonka štítků
- Pak kapsle ukazuje `● FICHERO_5836  [baterie] [štítky]`
- A ikonky jsou vpravo od názvu, vedle sebe, baterie první

**1.3 Neznámé hodnoty**
- Za předpokladu, že baterie ještě nebyla přečtena, nebo tiskárna nemá roli štítků
- Pak se příslušná ikonka nezobrazí
- A výjimkou je nabíjení (2.4), které se ukáže i bez znalosti procent

### 2. Baterie

Pravidla se vyhodnocují shora, platí první, které sedí:

| Stav | Ikonka |
|---|---|
| tiskárna se nabíjí | `battery.100percent.bolt`, modrá (systémová `blue`) |
| baterie ≤ 10 % | `battery.0percent`, červená (systémová `red`) |
| baterie ≤ 20 % | `battery.25percent`, oranžová (systémová `orange`) |
| jinak | žádná |

Hranice ≤ 10 % nahrazuje dnešní `StatusText.lowBatteryThreshold` (15 %).

**2.1 Dostatek baterie**
- Za předpokladu, že baterie má 21 % a tiskárna se nenabíjí
- Pak se ikonka baterie nezobrazí

**2.2 Docházející baterie**
- Za předpokladu, že baterie má 20 %
- Pak kapsle ukazuje oranžovou ikonku baterie

**2.3 Skoro vybitá baterie**
- Za předpokladu, že baterie má 10 %
- Pak kapsle ukazuje červenou ikonku baterie

**2.4 Nabíjení**
- Za předpokladu, že se tiskárna nabíjí
- Pak kapsle ukazuje modrou ikonku `battery.100percent.bolt`, bez ohledu na procenta (i při 80 % nebo 5 %)
- A ikonka je vidět, i když procenta ještě nebyla přečtena

**2.5 Konec nabíjení**
- Za předpokladu, že se tiskárna nabíjela a má 80 %
- Když ji odpojím od nabíječky
- Pak modrá ikonka zmizí a platí pravidla podle procent (zde žádná ikonka)

**2.6 Změna za běhu**
- Za předpokladu, že baterie má 21 % a ikonka není vidět
- Když tiskárna nahlásí 20 %
- Pak se objeví oranžová ikonka bez restartu aplikace

### 3. Štítky

Barva podle oddílu 4 zadání počítadla:

| Stav | Ikonka |
|---|---|
| Zbývá < 10 **nebo** < 10 % z Celkem (včetně 0 a záporných) | `tag.fill`, červená (systémová `red`) |
| Zbývá ≤ 25 % z Celkem | `tag.fill`, oranžová (systémová `orange`) |
| jinak | žádná |

**3.1 Dostatek štítků**
- Za předpokladu, že Celkem je 120 a Zbývá 31
- Pak se ikonka štítků nezobrazí

**3.2 Docházejí**
- Za předpokladu, že Celkem je 120 a Zbývá 30
- Pak kapsle ukazuje oranžovou ikonku štítků

**3.3 Skoro prázdno, nula a záporný stav**
- Za předpokladu, že Celkem je 120 a Zbývá 11, 0 nebo −3
- Pak kapsle ukazuje červenou ikonku štítků

**3.4 Aktualizace po tisku**
- Za předpokladu, že Zbývá je 31 ze 120
- Když vytisknu štítek
- Pak se v kapsli objeví oranžová ikonka štítků

**3.5 Bez role**
- Za předpokladu, že připojená tiskárna nemá roli
- Pak se ikonka štítků nezobrazí

### 4. Přístupnost a vzhled

**4.1 VoiceOver**
- Za předpokladu, že je zapnutý VoiceOver
- Když se zaměřím na kapsli
- Pak slyším název a ke každé zobrazené ikonce popis s hodnotou, např. „FICHERO_5836, slabá baterie 12 %, docházejí štítky, zbývá 30“
- A při nabíjení slyším „nabíjí se“ (s procenty, pokud jsou známá)

**4.2 Tmavý režim**
- Za předpokladu, že je zapnutý tmavý režim
- Pak jsou ikonky čitelné (systémové barvy `blue` / `orange` / `red`)

**4.3 Velké písmo**
- Za předpokladu, že je zapnuté velké písmo (Dynamic Type)
- Pak se ikonky zvětšují s textem a kapsle zůstává na jednom řádku

---

## Postup

1. Po schválení tohoto zadání mockup všech stavů kapsle v prohlížeči.
2. Mockup je ilustrace zadání; při rozporu platí zadání (rozpor se opraví v zadání).
3. Úprava oddílu 6 zadání počítadla a jeho plánu, pak implementace.
