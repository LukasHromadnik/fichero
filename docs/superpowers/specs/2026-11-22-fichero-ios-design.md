# Fichero iOS – design v1

Datum: 2026-11-22 · Stav: návrh ke schválení

## Záměr a proč

Autor používá BLE tiskárnu štítků **Fichero** (rebrand **AiYin D11s**, LuckPrinter SDK) na rychlé štítky pro kategorizaci věcí. Oficiální aplikace (`com.lj.fichero`) se po poslední aktualizaci zhoršila: náhled na obrazovce nesedí s výsledkem na papíře a kvalita tisku klesla. Navíc je přeplácaná.

Cíl je **osobní, osekaná nativní iOS aplikace**: napíšu text, vidím přesně to, co vyjede, zmáčknu tisk. Zároveň je to hobby projekt, autor si chce takovou věc postavit.

**Hlavní princip:** náhled se kreslí ze **stejné 1bitové bitmapy**, která se posílá do tiskárny. Obrazovka a papír se tak nemůžou rozejít.

## Cíle

- Tisk textu na štítek 30 × 14 mm, **víc řádků na jednom štítku** (Enter = nový řádek).
- Písmo se automaticky přizpůsobí potisknutelné ploše (co největší, aby se vešlo).
- Náhled 1:1 (pixel po pixelu), včetně vyznačení nepotisknutelných okrajů.
- Rychlost: po otevření se aplikace sama připojí k poslední tiskárně a kurzor je v textovém poli. Na štítek stačí napsat a ťuknout.
- Srozumitelný stav tiskárny: připojeno/nepřipojeno, baterie, chyby (otevřené víko, došel papír, přehřátí).

## Mimo v1 (backlog)

Počet kopií, editor (fonty, velikosti, zarovnání, ikony, rámečky, čárové kódy), další rozměry štítků v UI, historie a oblíbené štítky, dávka víc různých štítků, macOS, widget a Zkratky.

**v2: aktualizace firmwaru.** Cíl je zbavit se oficiální aplikace úplně. Nejdřív průzkum bez rizika: rozebrat APK, najít server a formát firmwaru a ověřit, jestli pro D11s existuje novější verze než 2.4.9. Na tiskárnu se při něm nic nezapisuje. Teprve když průzkum vyjde, přijde implementace s pojistkami (baterie aspoň 50 %, potvrzení, kontrola verze po restartu). Protokol aktualizace v 0xMH je netestovaný. V1 jen zobrazuje verzi firmwaru v nastavení.

## Anti-cíle (v1 by selhala, i kdyby technicky fungovala)

- Náhled se liší od výsledku na papíře.
- Tisk jednoho štítku vyžaduje víc než otevřít aplikaci, napsat a ťuknout (u zapnuté tiskárny, ke které se aplikace sama připojí).
- Aplikace roste o funkce, které autor nepoužívá.

## Omezení

- Jen pro autora: instalace z Xcode na jeho iPhone 15 Pro, placený vývojářský účet (team `M8U76WWE65`). Žádný App Store.
- iOS přes CoreBluetooth umí jen **BLE**. Klasické SPP tiskárny bez MFi použít nejde.
- Bez závislostí třetích stran, jen Apple frameworky.
- Protokol podle [0xMH/fichero-printer](https://github.com/0xMH/fichero-printer) (MIT), ověřený spikem.

## Ověřená fakta (spike, 2026-11-22, tiskárna FICHERO_5836, fw 2.4.9)

Spike je v `spike/`. Je to kód na zahození, slouží jen jako reference.

**BLE**
- Objevení: iOS u této tiskárny **nevyplňuje `CBPeripheral.name`**. Jméno je jen v `advertisementData[CBAdvertisementDataLocalNameKey]`, inzerované jako `FICHERO_5836_BLE`. Filtr: prefix `FICHERO` nebo `D11`.
- Služba `18F0`: zápis do `2AF1` (write without response), notifikace z `2AF0`. Další tři UART služby (`FF00`, `E7810A71-…`, `49535343-…`) existují, nepoužíváme je.
- `maximumWriteValueLength(.withoutResponse)` = 237. Data se posílají po 200 B s pauzou 20 ms a flow control přes `canSendWriteWithoutResponse`. Štítek (2888 B) se odešle za 0,33 s.

**Tisková úloha** (všechny kroky potvrzené, odpovědi čte notifikace)
1. Sytost `10 FF 10 00 nn` (0 light, 1 medium, 2 thick) → odpověď `OK`, pak 100 ms pauza.
2. Stav `10 FF 40` → 1 bajt, `0x00` = připraveno. Bitová maska: 0x01 tiskne, 0x02 otevřené víko, 0x04 došel papír, 0x08 slabá baterie, 0x10/0x40 přehřátí, 0x20 nabíjí. Tisk se odmítne při víku, papíru nebo přehřátí.
3. Typ papíru `10 FF 84 00` (gap/štítky) → `OK`, pak 50 ms.
4. Probuzení 12 × `0x00`, pak 50 ms.
5. Enable `10 FF FE 01` (varianta AiYin), pak 50 ms.
6. Raster `1D 76 30 00 0C 00 yL yH` + data: 12 B na řádek, MSB = levý pixel, 1 = černá.
7. 500 ms, form feed `1D 0C`, 300 ms.
8. Stop `10 FF FE 45` → čeká se na `OK` nebo `0xAA`, timeout 60 s.

**Info:** `10 FF 20 F0` model (`D11s`), `10 FF 20 F1` firmware, `10 FF 50 F1` baterie (poslední bajt = %), `10 FF 70` vše oddělené `|`.

**Geometrie a kalibrace**
- 203 DPI = 8 bodů/mm. Hlava má 96 px (12 mm) napříč štítkem. Štítek 30 mm = 240 řádků.
- Orientace: obsah se kreslí naležato (240 × 96, jak se štítek čte) a otočí se CCW do tiskové orientace: tiskový pixel `(x, y)` ← naležato `(rows-1-y, x)`. První tištěný řádek je pravý konec textu. Obraz se nezrcadlí.
- **Posun podél délky:** tisk začíná ~2 mm za náběžnou hranou štítku. Data se posunou o **−16 řádků**, tedy prvních 16 řádků (pravých 2 mm naležato) se zahodí a obsah se doplní prázdnými řádky na konci. Potom souřadnice obsahu odpovídají štítku 1:1. **Pravé ~2 mm štítku jsou nepotisknutelné.** Zbytková chyba ~0,5 mm.
- **Posun napříč:** hlava neleží na 14mm štítku uprostřed. Posun **+5 px** (k vyššímu x) obsah vycentruje. Hlava pokrývá ~12 mm ze 14 mm a zbylé okraje jsou nepotisknutelné.
- Sytost: u textu jsou Light, Medium i Thick skoro stejné, Light je o něco slabší na tenkých čarách. **Výchozí Medium.**
- Text vykreslený UIKitem s vypnutým antialiasingem a prahem 128 vychází ostře (ověřeno tiskem).

## Varianty (zvolena 1)

1. **Nativní SwiftUI + CoreBluetooth** ← zvoleno. Žádné závislosti, plná kontrola nad bitmapou a tím i nad shodou náhledu s tiskem.
2. Totéž multiplatformně (iOS + macOS): víc práce s UI, Mac zatím není potřeba. Je v backlogu.
3. Zavrženo: web (Safari na iOS nemá Web Bluetooth) a Flutter/RN (jen Apple platformy, vrstva navíc bez přínosu).

## Rozhodnutí o „jak“

**Rozhodl autor:** nativní iOS, jen pro sebe; víc řádků na štítku v1; kopie až v backlogu; spike napřed; TISK bez připojení neaktivní; text po tisku zůstává a smaže se červeným tlačítkem s košem.

**Navrhl Claude a autor odsouhlasil:** jedna obrazovka (náhled, textové pole, TISK); automatické připojení k poslední tiskárně; nastavení pod ikonou (sytost, kalibrace, velikost štítku) s výchozími hodnotami Medium, −16 / +5, 30 × 14 mm.

### Obrazovka

```
┌──────────────────────────┐
│ ● FICHERO_5836  🔋100% ⚙︎ │  stav připojení, baterie, nastavení
│ ┌──────────────────────┐ │
│ │      KABELY       ░░ │ │  náhled 1:1 z bitmapy, ░ = nepotisknutelné
│ │      USB-C        ░░ │ │
│ └──────────────────────┘ │
│ ┌──────────────────────┐ │
│ │ Kabely             🗑 │ │  víceřádkové pole s fokusem při startu,
│ │ USB-C                │ │  🗑 = smazat text (červený koš)
│ └──────────────────────┘ │
│ [         TISK         ] │  neaktivní bez připojení, při prázdném textu, přetečení nebo běžícím tisku
└──────────────────────────┘
```

**(Rozhodl autor) Text po tisku zůstává** v poli. Červené tlačítko s košem ho smaže a kurzor zůstane v poli. Autor zmínil, že se tohle chování může později změnit, proto ho drž na jednom místě, aby šlo snadno upravit.

### Pravidla vykreslení textu

- Plátno naležato 240 × 96 (podle nastavení štítku), bílé pozadí, vypnutý antialiasing a font smoothing, práh 128.
- Text se vejde do **potisknutelné plochy** (plátno bez nepotisknutelných okrajů) zmenšené o vnitřní okraj. Binárním hledáním se najde největší velikost písma, při které se vejde nejdelší řádek i celková výška. Řádky se zalamují jen na Enter, ne automaticky.
- *(Volba Clauda)* **Minimální velikost písma:** když by výška versálek klesla pod ~2 mm (16 bodů), nic se nezmenšuje dál. Náhled ukáže přetečení, pod náhledem se objeví „Text se nevejde, zkrať ho nebo rozděl na řádky“ a TISK se deaktivuje. Přesný práh se doladí zkušebním tiskem.
- Systémové bezpatkové písmo, tučné, vycentrované vodorovně i svisle v potisknutelné ploše.
- Náhled = výsledná bitmapa po kalibraci, zpětně převedená do souřadnic štítku a zvětšená bez interpolace (`.interpolation(.none)`). Nepotisknutelné okraje jsou šrafované.

### Chování připojení

- Při startu se podle uloženého `identifier` zavolá `retrievePeripherals(withIdentifiers:)` a připojí se. Když to selže, spustí se skenování s filtrem jména a připojí se první nalezená tiskárna. Fallback na `retrieveConnectedPeripherals(withServices:)`.
- **(Rozhodl autor) TISK je bez připojení neaktivní.** Aplikace se k tiskárně připojuje sama na pozadí, při startu a po odpojení, dokud je v popředí. Stavový řádek ukazuje „Připojuji…“ nebo „Tiskárna nenalezena“ a ťuknutím na něj se dá připojení zkusit znovu.
- *(Volba Clauda)* **Stav tiskárny se čte jen při připojení, před tiskem a po tisku**, bez dotazování během nečinnosti. Baterie a stav se obnoví při těchto událostech. Všechny příkazy jdou přes jednu sériovou frontu, takže se nikdy nepřekrývají.
- Tisky jdou za sebou, nikdy souběžně: během tisku je TISK neaktivní.
- Chyby se ukazují česky a jednou větou: „Tiskárna není připojená“, „Otevřené víko“, „Došel papír“, „Tiskárna se přehřála“, „Tisk nedokončen (vypršel čas)“.

### Nastavení (perzistentní, `UserDefaults`)

Sytost (L/M/T), posun délky (body), posun napříč (px), délka štítku (mm, zatím jen 30) a „Zapomenout tiskárnu“. V nastavení bude i tlačítko pro tisk testovacího vzoru (pravítko jako ve spiku) na dokalibrování.

## Co zbývá na stavitele

- Struktura kódu a vrstev (doporučení: oddělený čistý model pro protokol, sestavení bajtů a bitmapu, testovatelný bez BLE; BLE transport; SwiftUI view).
- Unit testy: kódování příkazů, packování bitmapy, kalibrační posun, auto-fit.
- Přesná velikost vnitřního okraje textu a šrafování v náhledu.
- Jméno aplikace, bundle ID (prefix `cz.hromadnik`) a ikona. Minimální iOS 17.
- Generátor projektu (k dispozici je XcodeGen, ve spiku funguje).
