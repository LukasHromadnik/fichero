# Falešná tiskárna pro testy a simulátor — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

## Účel

1. **Automatické testy proti stavům tiskárny.** Agent (i autor) při vývoji napíše test „za předpokladu, že tiskárna hlásí otevřené víko, když tisknu, pak…“ a ověří skutečnou logiku `PrinterSession`: připojení, timeout, načtení informací, baterii, tisk a chyby. `PrinterSession` dnes testy nemá.
2. **Proklikávání v iOS Simulatoru.** Simulator nemá Bluetooth, takže se tam aplikace nikdy nepřipojí. S falešnou tiskárnou ji agent spustí v simulátoru, přepíná stavy za běhu a kontroluje UI (screenshot, `ui_describe_all`).

## Mimo rozsah

- Sekce „Vývojář“ v Nastavení s ovládáním falešné tiskárny (může přijít později).
- Falešná tiskárna v Release buildu.
- Vykreslení přijatého rastru jako obrázku (test může ověřit bajty, náhled štítku ne).
- Simulace bitu „slabá baterie“ (`0x08`), aplikace ho nepoužívá.
- Simulace více tiskáren najednou (výběr tiskárny aplikace nemá).
- Sloučení dnešního `FakeTransport` v `JobRunnerTests` s novou falešnou tiskárnou (může zůstat).
- Změna funkce „Simulovat tisk“. Zůstává beze změny a s falešnou tiskárnou funguje stejně jako se skutečnou.

## Anti-cíle

- Chování se skutečnou tiskárnou se po refaktoru jakkoli změní.
- Falešná tiskárna odpovídá jinak než skutečná, takže testy procházejí a aplikace na iPhonu selže.
- Kód falešné tiskárny se dostane do Release buildu.

## Zvolené řešení (Approaches)

1. **A – Jen falešný transport (zamítnuto).** Implementace `PrinterTransport`, která odpovídá na bajty. Malý zásah, ale `PrinterSession` se bez `CBCentralManager` nikdy nedostane do stavu „připojeno“. V simulátoru tedy nepomůže a stavy připojení nepokryje.
2. **B – Oddělit spojení od `PrinterSession` (zvoleno).** CoreBluetooth se z `PrinterSession` přesune za rozhraní spojení (pracovní název `PrinterLink`: stav Bluetooth, hledání, připojení, odpojení a transport). Dvě implementace: `BLELink` (dnešní kód přesunutý beze změny chování) a `FakePrinter`. Logika `PrinterSession` (stavový automat, timeout, `refreshInfo`, tisk) je pro obě společná, takže se testuje doopravdy. Cena: refaktor `PrinterSession`, riziko regrese BLE, ověření na iPhonu.
3. **C – Falešná session (zamítnuto).** UI by mluvilo s protokolem a `FakeSession` by nastavovala stav přímo. Nejrychlejší, ale obchází skutečnou logiku. Testy by testovaly fake, ne aplikaci.

**Ovládání v simulátoru:** launch argument zapne falešnou tiskárnu a nastaví počáteční stav, URL schéma mění stav za běhu (zvoleno autorem). Jen launch argument by vyžadoval restart při každé změně, ovládání v UI je pomalé a křehké pro agenta.

---

## Scénáře

Klíčová slova: **Za předpokladu** (výchozí stav), **Když** (akce), **Pak** (očekávaný výsledek), **A** (pokračování).

### 1. Zapnutí falešné tiskárny

**1.1 Spuštění s falešnou tiskárnou**
- Za předpokladu Debug buildu
- Když aplikaci spustím s argumentem `-fakePrinter on`
- Pak aplikace místo Bluetooth použije falešnou tiskárnu
- A do konzole se zapíše `[STITKY] fake printer on`

**1.2 Počáteční stav v argumentu**
- Když aplikaci spustím s `-fakePrinter "nopaper=1&battery=15"`
- Pak falešná tiskárna začne ve výchozím stavu (1.4) s těmito změnami
- A formát je stejný jako parametry URL v oddílu 2

**1.3 Bez argumentu**
- Když aplikaci spustím bez `-fakePrinter`
- Pak aplikace používá Bluetooth přesně jako dnes

**1.4 Výchozí stav falešné tiskárny**
- Pak falešná tiskárna:
  - je zapnutá a najde se po 0,5 s pod jménem `FICHERO_FAKE`
  - hlásí model `D11s`, firmware `2.4.9`, SN `FAKE00000001`
  - má baterii 80 %, nenabíjí se, víko zavřené, papír vložený, nepřehřátá
  - odpovídá na každý příkaz normálně a tisk trvá 1,5 s (od rastru po OK na `stop`)

**1.5 Release build**
- Za předpokladu Release buildu
- Pak kód falešné tiskárny není v aplikaci zkompilovaný (`#if DEBUG`)
- A argument `-fakePrinter` ani URL `stitky://fake…` nemají žádný účinek

**1.6 Identita falešné tiskárny**
- Za předpokladu, že se aplikace připojí k falešné tiskárně
- Pak aplikace zobrazuje tiskárnu `FICHERO_FAKE` se SN `FAKE00000001` a počítadlo štítků s ní pracuje jako se skutečnou
- A jméno, identifikátor ani SN se **neukládají** do nastavení (`printerID`, `printerName`, `printerSerial`), drží se jen v paměti
- A po spuštění bez `-fakePrinter` se aplikace rovnou připojuje k zapamatované skutečné tiskárně jako dřív

**1.7 Historie a počítadlo jen lokálně**
- Za předpokladu, že aplikace běží s falešnou tiskárnou
- Pak historie štítků i počítadlo (role, započítané tisky) používají **samostatné lokální úložiště bez iCloudu** (vlastní soubor, ne ten skutečný)
- A testovací štítky se nikdy neobjeví v historii na iPhonu ani iPadu
- A skutečná historie a počítadlo nejsou během běhu s falešnou tiskárnou vidět ani se nemění
- A po spuštění bez `-fakePrinter` je skutečná historie beze změny

### 2. Změna stavu za běhu (URL)

URL má tvar `stitky://fake?<parametr>=<hodnota>&…`. Agent ho pošle přes `open_url` (ios-simulator MCP) nebo `xcrun simctl openurl booted "<url>"`.

**2.1 Parametry**

| Parametr | Hodnoty | Význam |
|---|---|---|
| `link` | `on`, `off`, `bluetoothOff`, `unauthorized` | `on` tiskárna zapnutá a najde se, `off` tiskárna vypnutá (nenajde se, spojení spadne), stav Bluetooth v telefonu |
| `cover` | `0`, `1` | otevřené víko (bit `0x02`) |
| `nopaper` | `0`, `1` | došel papír (bit `0x04`) |
| `overheat` | `0`, `1` | přehřátí (bit `0x10`) |
| `charging` | `0`, `1` | nabíjí se (bit `0x20`) |
| `battery` | `0`–`100` | odpověď na `10 FF 50 F1` |
| `reply` | `normal`, `none`, `reject` | `none` na nic neodpoví (vyprší čas), `reject` místo `OK` pošle `ERR` |
| `drop` | `print` | při příštím tisku se odpojí uprostřed rastru |
| `connectDelay` | sekundy, např. `0.5` | za jak dlouho se po zapnutí najde |
| `printTime` | sekundy, např. `1.5` | jak dlouho trvá tisk |
| `reset` | `1` | vrátí výchozí stav (1.4), pak se použijí ostatní parametry |

**2.2 Změna stavu**
- Za předpokladu, že běží aplikace s falešnou tiskárnou
- Když otevřu `stitky://fake?cover=1`
- Pak falešná tiskárna hlásí otevřené víko na příští dotaz na stav
- A do konzole se zapíše `[STITKY] fake cover=1`

**2.3 Stav se projeví jako u skutečné tiskárny**
- Za předpokladu, že jsem změnil baterii na 15 %
- Pak se kapsle ani Nastavení nezmění hned, ale až při další události z zadání načítání baterie (návrat do aplikace, otevření Nastavení, tisk)
- A aplikace se tedy chová stejně jako se skutečnou tiskárnou

**2.4 Neznámý parametr**
- Když otevřu `stitky://fake?foo=1` nebo `battery=abc`
- Pak se stav nezmění
- A do konzole se zapíše `[STITKY] fake ignored foo=1`

**2.5 Bez falešné tiskárny**
- Za předpokladu, že aplikace běží s Bluetooth (bez `-fakePrinter`)
- Když otevřu `stitky://fake?cover=1`
- Pak se nic nestane

### 3. Připojení

**3.1 Nalezení**
- Za předpokladu `link=on` a `connectDelay=0.5`
- Když aplikace začne hledat
- Pak kapsle ukáže „Hledám tiskárnu…“, po 0,5 s „Připojuji k …“ a pak připojenou tiskárnu `FICHERO_FAKE`
- A načtou se model, firmware, SN, baterie a stav (jako dnes)

**3.2 Tiskárna nenalezena**
- Za předpokladu `link=off`
- Když aplikace začne hledat
- Pak se po 10 s ukáže „Tiskárna nenalezena“ (dnešní timeout)

**3.3 Zapnutí tiskárny po „nenalezena“**
- Za předpokladu stavu „Tiskárna nenalezena“
- Když otevřu `stitky://fake?link=on`
- Pak se aplikace sama připojí, stejně jako když se zapne skutečná tiskárna

**3.4 Vypnutí tiskárny**
- Za předpokladu připojené tiskárny
- Když otevřu `stitky://fake?link=off`
- Pak se spojení přeruší a aplikace se hned znovu připojuje k zapamatované tiskárně: kapsle ukazuje „Připojuji k FICHERO_FAKE…“ (dnešní chování po odpojení)
- A po `link=on` se do `connectDelay` připojí

**3.5 Bluetooth vypnutý / bez oprávnění**
- Když otevřu `stitky://fake?link=bluetoothOff` (nebo `unauthorized`)
- Pak kapsle ukáže „Bluetooth je vypnutý“ s hláškou „Zapni Bluetooth“ (nebo „Bez přístupu k Bluetooth“ s hláškou „Povol přístup k Bluetooth“)
- A po `link=on` se znovu připojí

**3.6 Neodpovídá při připojení**
- Za předpokladu `reply=none`
- Když se aplikace připojí
- Pak je tiskárna připojená, ale model, baterie a stav zůstanou neznámé (dnešní chování: tři pokusy, pak nic)

### 4. Tisk

**4.1 Úspěšný tisk**
- Za předpokladu výchozího stavu
- Když tisknu štítek
- Pak tisk projde stejnou sekvencí jako skutečný (sytost, stav, mezera, wakeup, enable, raster, form feed, stop)
- A po `printTime` falešná tiskárna odpoví `OK` na `stop` a aplikace ukáže „Vytištěno“

**4.2 Problém tiskárny**
- Za předpokladu `cover=1` (nebo `nopaper=1`, `overheat=1`)
- Když tisknu
- Pak tisk skončí chybou „Otevřené víko“ (nebo „Došel papír“, „Tiskárna se přehřála“) při kontrole stavu
- A raster se nepošle

**4.3 Odmítnutí**
- Za předpokladu `reply=reject`
- Když tisknu
- Pak tisk skončí chybou „Tiskárna tisk odmítla“

**4.4 Neodpovídá**
- Za předpokladu `reply=none`
- Když tisknu
- Pak tisk skončí chybou „Tisk nedokončen (vypršel čas)“ po timeoutu prvního příkazu (2 s)

**4.5 Odpojení uprostřed tisku**
- Za předpokladu `drop=print`
- Když tisknu
- Pak se falešná tiskárna odpojí během posílání rastru
- A tisk skončí chybou „Tiskárna se odpojila“
- A aplikace se znovu připojuje („Připojuji k FICHERO_FAKE…“) a po `connectDelay` je tiskárna zase připojená
- A `drop` se po použití vrátí na nic (odpojí se jen jednou)

**4.6 Simulovaný tisk**
- Za předpokladu zapnutého „Simulovat tisk“
- Když tisknu
- Pak falešná tiskárna dostane jen sytost, stav a mezeru (stejně jako skutečná)

### 5. Automatické testy

**5.1 Ovládání z testu**
- Za předpokladu testu v `StitkyTests`
- Pak test vytvoří `FakePrinter` a `PrinterSession` nad ním, bez Bluetooth
- A stav nastavuje stejnými parametry jako URL (sdílený parser i typ stavu)

**5.2 Záznam přijatých příkazů**
- Za předpokladu, že aplikace poslala falešné tiskárně příkazy
- Pak test přečte seznam přijatých příkazů v pořadí (např. ověří raster se 112 řádky, nebo že se při otevřeném víku raster neposlal)
- A v simulátoru se každý přijatý příkaz zapíše do konzole jako `[STITKY] fake rx 10 FF 40`

**5.3 Testy nečekají na skutečný čas**
- Pak test může nastavit `connectDelay`, `printTime` a timeout připojení na nulu nebo zlomky sekundy, aby sada testů běžela rychle

**5.4 Pokrytí**
- Pak k funkci patří testy `PrinterSession` pro scénáře 3.1–3.6 a 4.1–4.5

### 6. Skutečná tiskárna po refaktoru

**6.1 Beze změny chování**
- Za předpokladu iPhonu se skutečnou tiskárnou (bez `-fakePrinter`)
- Když se připojím, vytisknu štítek, vypnu a zapnu tiskárnu, vypnu a zapnu Bluetooth
- Pak se aplikace chová stejně jako před refaktorem (ruční ověření autorem nebo agentem na iPhonu 15 Pro)

### 7. Dokumentace

**7.1 Návod pro agenta**
- Pak `docs/DEBUGGING.md` dostane oddíl „Falešná tiskárna“: jak spustit simulátor s `-fakePrinter`, tabulka parametrů URL (2.1), příklady příkazů (`xcrun simctl launch booted <bundle id> -fakePrinter on`, `xcrun simctl openurl booted "stitky://fake?nopaper=1"`)
- A nové výpisy `fake …` se doplní do tabulky výpisů

---

## Rozhodnuto Claudem (k ověření při čtení)

- Jméno `FICHERO_FAKE`, SN `FAKE00000001`, výchozí baterie 80 %, `connectDelay` 0,5 s, `printTime` 1,5 s.
- Schéma `stitky://fake`, názvy parametrů a hodnot v 2.1.
- Změna stavu se projeví až při dalším dotazu aplikace (2.3), falešná tiskárna sama nic neposílá, stejně jako skutečná.
- `drop=print` platí jen pro jeden tisk.
- URL schéma `stitky` je registrované v Info.plist i v Release, ale obsluha existuje jen v Debug (1.5).
