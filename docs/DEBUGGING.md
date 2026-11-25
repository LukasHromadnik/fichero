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
| `counter <SN> roll <celkem> used <použito>` | Po započítaném tisku (simulovaný tisk se nepočítá) | `counter D263W172621686 roll 120 used 34` |
| `counter <SN> new roll <celkem>` | Po založení nové role | `counter D263W172621686 new roll 120` |
| `history …` | Chyba zápisu nebo mazání historie (tisk se tím neblokuje) | `history record: …` |

## Sériové číslo

Přidáno při průzkumu aktualizace firmwaru (`docs/research/2026-11-23-firmware-update.md`). Server výrobce (`public/firmware`) přijímá SN jako parametr. SN se ukládá v nastavení (`printerSerial`) a slouží jako identita tiskárny pro počítadlo štítků; nikam se neodesílá.

Naměřené hodnoty (2026-11-23):
- Tiskárna FICHERO_5836: model `D11s`, firmware `2.4.9`, SN `D263W172621686`.
- Server pro ni žádný firmware nenabízí.
