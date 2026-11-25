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
| `serial "<SN>" [hex]` | Po připojení (`10 FF 20 F2`), surová odpověď v hexu | `serial "D263W172621686" [44 32 36 33 …]` |
| `battery <n\|-> charging <true\|false>` | Po načtení baterie a stavu: připojení, tisk, návrat do aplikace, otevření Nastavení | `battery 100 charging false` |
| `counter <SN> roll <celkem> used <použito>` | Po započítaném tisku (simulovaný tisk se nepočítá) | `counter D263W172621686 roll 120 used 34` |
| `counter <SN> new roll <celkem>` | Po založení nové role | `counter D263W172621686 new roll 120` |
| `history …` | Chyba zápisu nebo mazání historie (tisk se tím neblokuje) | `history record: …` |

## Sériové číslo

Přidáno při průzkumu aktualizace firmwaru (`docs/research/2026-11-23-firmware-update.md`). Server výrobce (`public/firmware`) přijímá SN jako parametr. SN se ukládá v nastavení (`printerSerial`) a slouží jako identita tiskárny pro počítadlo štítků; nikam se neodesílá.

Naměřené hodnoty (2026-11-23):
- Tiskárna FICHERO_5836: model `D11s`, firmware `2.4.9`, SN `D263W172621686`.
- Server pro ni žádný firmware nenabízí.

## Baterie a automatické vypnutí

Pokus na iPhonu 2026-11-25 (zadání `docs/superpowers/specs/2026-11-25-battery-refresh-design.md`):
- **Každý dotaz na tiskárnu vynuluje odpočet automatického vypnutí.** S dotazem každých 25 s se tiskárna nevypnula ani po 7,5 min, bez dotazů se vypnula po ~5 min. Proto aplikace baterii nikdy nedotazuje časovačem.
- Čas vypnutí jde přečíst `10 FF 13` → `00 05` (5 min). Nastavení `10 FF 12 HI LO` (minuty, 0 = nikdy), aplikace ho nepoužívá.
- Tiskárna hlásí trvale 100 %: `10 FF 50 F1` → `00 64` a `10 FF 70` → `FICHERO_5836|…|2.4.9|D263W172621686|100`. Hodnotu posílá sama tiskárna, aplikace ji jen zobrazuje.
