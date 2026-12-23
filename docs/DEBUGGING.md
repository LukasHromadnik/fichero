# Ladění

Aplikace píše ladicí výpisy na standardní výstup s prefixem `[STITKY]` (`PrinterSession.log()` a několik `print` v historii). Výpisy zůstávají záměrně i v produkčním buildu (rozhodnutí autora z 2026-11-23).

## Jak výpisy číst

- **Xcode:** spustit na zařízení (⌘R) a filtrovat konzoli podle `STITKY`.
- **Claude / Xcode MCP:** `RunProject` na „Lukáš - iPhone 15 Pro“, pak `GetConsoleOutput` s `pattern: "STITKY"`.
- Aplikace nainstalovaná přes `devicectl` (bez Xcode) konzoli nemá.

## Co se vypisuje

| Výpis | Kdy | Příklad |
|---|---|---|
| `state …` | Každá změna stavu připojení | `state ready(name: "FICHERO_5836_BLE")` |
| `error …` | Chyba zobrazená uživateli | `error Otevřené víko` |
| `info <model> <firmware>` | Po připojení (`10 FF 20 F0` / `10 FF 20 F1`) | `info D11s 2.4.9` |
| `serial "<SN>" [hex]` | Po připojení (`10 FF 20 F2`), surová odpověď v hexu | `serial "D263W0000001" [44 32 36 33 …]` |
| `battery <n\|-> charging <true\|false>` | Po načtení baterie a stavu: připojení, tisk, návrat do aplikace, otevření Nastavení | `battery 100 charging false` |
| `autoOff <minuty>` | Po připojení (`10 FF 13`), jinak se čas vypnutí nečte | `autoOff 5` |
| `autoOff set <minuty>` | Po úspěšné změně času vypnutí v Nastavení (`10 FF 12 HI LO`) | `autoOff set 10` |
| `counter <SN> roll <celkem> used <použito>` | Po započítaném tisku (simulovaný tisk se nepočítá) | `counter D263W0000001 roll 120 used 34` |
| `counter <SN> new roll <celkem>` | Po založení nové role | `counter D263W0000001 new roll 120` |
| `history …` | Chyba zápisu nebo mazání historie (tisk se tím neblokuje) | `history record: …` |
| `queue printed <n> [failed\|stopped]` | Konec tisku fronty, `n` = potvrzené štítky | `queue printed 3 stopped` |
| `queue …` | Chyba čtení, zápisu nebo mazání fronty | `queue add: …` |
| `fake printer on` | Start s `-fakePrinter` (jen Debug) | `fake printer on` |
| `fake <parametr>=<hodnota>` | Přijatý parametr z `-fakePrinter` nebo `stitky://fake?…` | `fake nopaper=1` |
| `fake ignored <parametr>=<hodnota>` | Neznámý parametr nebo neplatná hodnota, stav se nemění | `fake ignored foo=1` |
| `fake connected` / `fake disconnected` | Falešná tiskárna se připojila / spojení spadlo (`link=off`, `drop=print`) | `fake connected` |
| `fake rx <hex>` | Každý příkaz, který falešná tiskárna přijala (raster zkráceně) | `fake rx 10 FF 40`, `fake rx 1D 76 30 00 … (raster 112 rows)` |

## Falešná tiskárna

Jen v Debug buildu (zadání `docs/superpowers/specs/2026-11-25-fake-printer-design.md`). Simulátor nemá Bluetooth; s falešnou tiskárnou se aplikace v simulátoru připojí k `FICHERO_FAKE` (SN `FAKE00000001`, baterie 80 %). Jméno ani SN se neukládají do nastavení a historie s počítadlem jdou do samostatného lokálního úložiště bez iCloudu, takže skutečná data zůstanou nedotčená. V Release buildu kód falešné tiskárny není a argument ani URL nic nedělají.

```sh
# build a instalace do simulátoru
xcodebuild build -project Stitky.xcodeproj -scheme Stitky -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath .build-sim -quiet
xcrun simctl install booted .build-sim/Build/Products/Debug-iphonesimulator/Stitky.app

# spuštění s falešnou tiskárnou (výpisy [STITKY] jdou do terminálu)
xcrun simctl launch --console-pty --terminate-running-process booted cz.hromadnik.stitky -fakePrinter on
# nebo rovnou s počátečním stavem (stejný formát jako URL)
xcrun simctl launch booted cz.hromadnik.stitky -fakePrinter "nopaper=1&battery=15"

# změna stavu za běhu
xcrun simctl openurl booted "stitky://fake?nopaper=1"
xcrun simctl openurl booted "stitky://fake?reset=1&link=off"
```

Když je aplikace v popředí, iOS se před otevřením URL zeptá „Otevřít v aplikaci „Fichero Štítky“?“ – je potřeba ťuknout na **Otevřít**. Totéž jde přes ios-simulator MCP (`launch_app`, `open_url`).

| Parametr | Hodnoty | Význam |
|---|---|---|
| `link` | `on`, `off`, `bluetoothOff`, `unauthorized` | `on` tiskárna zapnutá a najde se, `off` tiskárna vypnutá (nenajde se, spojení spadne), stav Bluetooth v telefonu |
| `cover` | `0`, `1` | otevřené víko (bit `0x02`) |
| `nopaper` | `0`, `1` | došel papír (bit `0x04`) |
| `overheat` | `0`, `1` | přehřátí (bit `0x10`) |
| `charging` | `0`, `1` | nabíjí se (bit `0x20`) |
| `battery` | `0`–`100` | odpověď na `10 FF 50 F1` |
| `autoOff` | minuty `0`–`65535` | odpověď na `10 FF 13`, zápis `10 FF 12` ji změní (výchozí 5) |
| `reply` | `normal`, `none`, `reject` | `none` na nic neodpoví (vyprší čas), `reject` místo `OK` pošle `ERR` |
| `drop` | `print` | při příštím tisku se odpojí uprostřed rastru (jen jednou) |
| `name` | text, např. `FICHERO_5836` | jméno tiskárny (výchozí `FICHERO_FAKE`), projeví se při dalším připojení; aplikace přijme jen jména začínající `FICHERO` nebo `D11S` |
| `serial` | text | ID zařízení (výchozí `FAKE00000001`), načte se při dalším připojení |
| `connectDelay` | sekundy, např. `0.5` | za jak dlouho se po zapnutí najde |
| `printTime` | sekundy, např. `1.5` | jak dlouho trvá tisk |
| `reset` | `1` | vrátí výchozí stav, pak se použijí ostatní parametry |

Hodnota `on` v `-fakePrinter` znamená výchozí stav. Změna stavu se projeví až při dalším dotazu aplikace (stav při tisku, baterie při návratu do aplikace nebo otevření Nastavení), stejně jako u skutečné tiskárny. Po `link=off` se aplikace hned znovu připojuje („Připojuji k FICHERO_FAKE…“) a po 10 s ukáže „Tiskárna nenalezena“.

## Sériové číslo

Přidáno při průzkumu aktualizace firmwaru (`docs/research/2026-11-23-firmware-update.md`). Server výrobce (`public/firmware`) přijímá SN jako parametr. SN se ukládá v nastavení (`printerSerial`) a slouží jako identita tiskárny pro počítadlo štítků; nikam se neodesílá.

Naměřené hodnoty (2026-11-23):
- Tiskárna FICHERO_5836: model `D11s`, firmware `2.4.9`, SN `D263W0000001` (smyšlené, skutečné SN se do repozitáře nepíše).
- Server pro ni žádný firmware nenabízí.

## Baterie a automatické vypnutí

Pokus na iPhonu 2026-11-25 (zadání `docs/superpowers/specs/2026-11-25-battery-refresh-design.md`):
- **Každý dotaz na tiskárnu vynuluje odpočet automatického vypnutí.** S dotazem každých 25 s se tiskárna nevypnula ani po 7,5 min, bez dotazů se vypnula po ~5 min. Proto aplikace baterii nikdy nedotazuje časovačem.
- Čas vypnutí jde přečíst `10 FF 13` → `00 05` (5 min). Nastavení `10 FF 12 HI LO` (minuty, 0 = nikdy), tiskárna odpoví `OK`. Aplikace ho čte po připojení a mění v Nastavení (zadání `docs/superpowers/specs/2026-11-26-printer-details-design.md`).
- MAC adresu oficiální aplikace bere z Androidu (`BluetoothDevice.getAddress()`), tiskárna ji žádným příkazem nevrací. iOS ji nedá, proto ji aplikace nezobrazuje.
- Tiskárna hlásí trvale 100 %: `10 FF 50 F1` → `00 64` a `10 FF 70` → `FICHERO_5836|…|2.4.9|D263W0000001|100`. Hodnotu posílá sama tiskárna, aplikace ji jen zobrazuje.
