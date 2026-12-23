# Aktualizace firmwaru FICHERO_5836 (D11s): rozbor oficiální aplikace

Zdroj: Android aplikace `com.lj.fichero` 1.1.18 (XAPK z APKPure). Dekompilace: jadx 1.5.7. Při průzkumu se na tiskárnu nic nezapisovalo.
Datum: 2026-11-23. Větev: `research/firmware-update`.

## Shrnutí

- Aplikace je postavená na Flutteru, ale komunikaci s tiskárnou včetně aktualizace dělá Java SDK `com.luckprinter.sdk_new`.
- `FICHERO_5836` je v `PrinterEnum` mapované na třídu `aiyin.D11s` (`AiYinNormalDevice`, šířka tisku 96 bodů). Aktualizace jde přes `aiyin.firmupdate.AiyinFirmwareUpdater` → `UpdatePrinterESC`.
- Firmware je **surový binární soubor** stažený z URL, kterou vrátí server. Aplikace ho nijak nedešifruje ani nepodepisuje, jen ho rozseká na pakety po 256 B.
- Kontrolní součty, které v 0xMH `PROTOCOL.md` chyběly, jsou dva:
  - každý rámec končí 8bitovým součtem bajtů,
  - na konci tiskárna vrátí 32bitový součet všech bajtů souboru a aplikace ho porovná se svým.

## 1. Kde aplikace zjistí, že existuje nový firmware

- Endpoint (Retrofit, `Y0/a.java`): `GET {baseUrl}public/firmware`
  - query: `bluetooth_name`, `sn`, `model`, `version`.
- `baseUrl` se nastavuje za běhu (`Y0.d.baseUrl`, přepínání test/produkce v `AboutUSActivity`). Ostatní API volání používají `https://api.fichero.luckjingle.com/api/apis/`, takže pravděpodobná URL je `https://api.fichero.luckjingle.com/api/apis/public/firmware`. **Neověřeno.**
- Parametry (`XDeviceInfoActivity`):
  - jméno BT zařízení,
  - SN tiskárny (pokud chybí, aplikace ho nejdřív přečte přes `printerSNLuck`),
  - model,
  - aktuální verze firmwaru.
- Odpověď `BaseRespose<FirmWare>`:
  - `version`,
  - `lang_content` (poznámky k verzi),
  - `media.files` (**URL binárky**),
  - `bluetooth_name`, `status`, `created_at`.
- Dialog `DeviceVersionUpgradeDialog` se ukáže, jen když přijde `media`. Uživatel může verzi „ignorovat“: aplikace ukládá počítadlo `firmware_ignore_count_` a po 2 ignorováních dialog přestane nabízet.

## 2. Přenos do tiskárny

Kód: `UpdatePrinterESC.update()`, `DataOperate`, `DataAnalyzeESC`. Zápis jde přes `F.e.f().f567a.h(null, data, waitForReply, 3)`, tedy stejnou BLE cestou jako tisk.

### Rámec (`DataAnalyzeESC.Package(cmd, payload)`)

```
vnitřní  = cmd, 00, 00, 00, lenHi, lenLo, payload…           (len = délka payloadu)
rámec    = 1B, 10, innerLenHi, innerLenLo, 00, 00, vnitřní…, sum
           innerLen = len + 6, celková délka = len + 13
           sum = (součet bajtů rámce bez posledního) & 0xFF
```

Odpověď (`analyzePacket`):
- délka 13–320 B, začíná `1B 10` a poslední bajt je 8bitový součet předchozích;
- **typ** = bajt 6;
- délka dat = bajty 10–11 (big-endian, max 300);
- data od bajtu 12.

### Průběh

| Krok | Odeslat | Očekávaná odpověď |
|---|---|---|
| 1 | Surově `10 FF E0 AA AA` (bez rámce), čekat 1 s | (nečeká na odpověď; zřejmě přepnutí do bootloaderu) |
| 2 | Surově `10 FF FF <náhodný bajt 0–254>`, čte odpověď | (odpověď se ignoruje) |
| 3 | `cmd 0x02` bez dat, až 10×; chybějící/poškozená odpověď = okamžitý konec s chybou | typ 2 → „start“ (jiný typ → další pokus; po 10 pokusech se pokračuje i bez typu 2) |
| 4 | `cmd 0x02` | typ 2, jinak chyba |
| 5 | `cmd 0x03`, 9 B: `flashSel(00)`, `startAddr` u32 BE, `endAddr` u32 BE | typ 3 (pravděpodobně mazání oblasti) |
| 6 | Pro každý paket i: `cmd 0x04`, `flashSel`, `i` u32 BE, `lenHi lenLo`, ≤256 B dat | typ 4 (jinak chyba) |
| 7 | `cmd 0x06`, stejných 9 B jako v kroku 5 | typ 6, `data[0] == 0`, `data[1..4]` u32 BE == součet všech bajtů souboru |
| 8 | `cmd 0x02` | typ 2 |
| 9 | `cmd 0x07` | konec (pravděpodobně restart do nového firmwaru) |

- Pakety mají 256 B, poslední je kratší (`len % 256`).
- `flashSel = 0`.
- `endAddr = startAddr + délka souboru`.
- **`startAddr` = `0x01020000`** (16908288). Ověřeno dekompilací bez nahrazování konstant (`jadx --no-replace-consts`); `android.R.id.background` byl jen klam jadx.
- Chybové stavy SDK: `MSG_OTA_DATA_COMMAND_SEND_FAILED_PRINTER` (242). Jiné kódy (`LJOtaErrorCode`: MD5, podpis, timeout) patří k jiným rodinám tiskáren (`LJFirmwareEncryptUpdater`, `HYFirmwareUpdater`…), ne k D11s.

## 3. Rizika a neznámé

- **Bootloader bez návratu.** Krok 1 přepne tiskárnu do režimu aktualizace ještě před ověřením souboru. Kdyby se přenos přerušil (baterie, ztráta BLE), může tiskárna zůstat v bootloaderu. Není jasné, jestli se z něj dá zotavit opakovaným spuštěním aktualizace (krok 2 by měl i tak odpovědět typem 2).
- **Žádná validace obsahu.** Ověřuje se jen součet bajtů. Soubor pro jiný model by tiskárna nejspíš přijala.
- **Neověřené detaily:**
  - jestli v kroku 2 na odpovědi záleží;
  - časování mezi pakety (SDK čeká na odpověď ke každému paketu, zápis má 3 pokusy);
  - BLE charakteristika a MTU (pravděpodobně stejné jako pro tisk; rámec má až 269 B, takže se musí dělit podle MTU);
  - odpověď u `cmd 0x07`.
- Pořadí kroků 2–3 a smyčka ověřeny v surových instrukcích (`jadx -m fallback`); běžný výstup jadx je měl přeházené.

## 4. Dotaz na server (2026-11-23)

- `GET https://api.fichero.luckjingle.com/api/apis/public/firmware?bluetooth_name=FICHERO_5836&sn=&model=D11s&version=2.4.9` vrací `{"msg":"success","code":200,…}` **bez dat**. To je v aplikaci stav „není aktualizace“.
- Endpoint opravdu existuje: neexistující cesta vrací 401.
- Bez `data` je odpověď ale u **všech** zkoušených kombinací:
  - verze 0.0.1–2.4.8;
  - model `D11s`, UUID z `printer_model_list.json` i prázdný;
  - jiné Fichero modely.
- Server tedy buď firmware veřejně nenabízí vůbec, nebo ho filtruje podle **SN**. Zatím nerozhodnuto.
- SN se čte příkazem `10 FF 20 F2`. Odpověď je ASCII řetězec, aplikace ho jen ořízne (`BaseNormalDevice.printerSNLuck`). Je to obdoba našeho `getFirmware` (`10 FF 20 F1`), tedy jen čtení a bez rizika.

### Dotaz se SN (2026-11-23)

- Tiskárna vrátila: model `D11s`, firmware `2.4.9`, SN `D263W0000001` (zde smyšlené; příkaz `10 FF 20 F2`, odpověď je čisté ASCII bez prefixu). Jméno v BLE inzerci je `FICHERO_5836_BLE`.
- Odpověď serveru byla i se SN pořád `success` bez `data`. Vyzkoušené kombinace:
  - `bluetooth_name` = `FICHERO_5836` i `FICHERO_5836_BLE`;
  - `model` = `D11s` i prázdný;
  - `version` = `2.4.9` i `1.0.0`.
- **Závěr:** výrobce pro D11s žádný firmware veřejně nenabízí, ani pro tiskárnu se starou verzí. 2.4.9 je z pohledu oficiální aplikace nejnovější. Aktualizaci teď nemá smysl implementovat, protože není co nahrát.

## 5. Další krok (až výrobce nějaký firmware zveřejní)

1. Přečíst SN tiskárny (`10 FF 20 F2`) a zopakovat dotaz se SN.
2. Pokud server vrátí `media.files`, stáhnout binárku a prozkoumat ji (velikost, verze uvnitř). Nic neposílat do tiskárny.
3. Až potom rozhodnout o implementaci. Pojistky z backlogu: baterie aspoň 50 %, potvrzení uživatelem, kontrola verze po restartu.
