# Backlog – Fichero Štítky

Stav k 2026-11-22: v1 je hotová (tisk víceřádkového textu, štítek 30 × 14 mm, náhled ve skutečné velikosti).
Podklady: `docs/superpowers/specs/2026-11-22-fichero-ios-design.md`, `docs/superpowers/plans/2026-11-22-fichero-ios-v1.md`.

## v2 – aktualizace firmwaru

Cíl: úplně se zbavit oficiální aplikace.

- [x] **Průzkum bez rizika.** Hotovo 2026-11-23 (`docs/research/2026-11-23-firmware-update.md`): protokol i kontrolní součty jsou popsané, ale server pro D11s žádný firmware nenabízí (ani se SN, ani pro verzi 1.0.0). Původní zadání: Rozebrat APK `com.lj.fichero`, najít server a formát firmwaru a ověřit, jestli pro D11s existuje novější verze než 2.4.9. Na tiskárnu se při průzkumu nic nezapisuje.
- [ ] **Implementace**, jen pokud průzkum vyjde. Pojistky: baterie aspoň 50 %, potvrzení uživatelem, kontrola verze po restartu tiskárny.
  - Protokol aktualizace popsaný v 0xMH (`docs/PROTOCOL.md`) je **netestovaný** a chybí v něm výpočet kontrolního součtu.

## Hned po počítadle štítků

- [x] **Předělat stavovou kapsli tiskárny na hlavní obrazovce.** Hotovo 2026-11-25: ikonky baterie a štítků jen v kritickém pásmu (`docs/superpowers/specs/2026-11-25-status-pill-design.md`).
- [x] **Načítání baterie a baterie v Nastavení.** Hotovo 2026-11-25: načtení jen při událostech, protože každý dotaz vynuluje automatické vypnutí tiskárny (`docs/superpowers/specs/2026-11-25-battery-refresh-design.md`). Ověřeno na iPhonu: tiskárna se s otevřenou aplikací vypne po ~5 min.
- [x] Drobnosti z review načítání baterie (Ovládací centrum, výpis při neúspěchu, souběžná načtení, `BatteryBadge.color`). Hotovo 2026-11-25.

- [ ] **Podrobnosti tiskárny v Nastavení.** Implementováno 2026-11-26: ID zařízení a čtení/nastavení automatického vypnutí (`docs/superpowers/specs/2026-11-26-printer-details-design.md`). MAC adresu iOS nedá. Zbývá ověřit zápis `10 FF 12` na skutečné tiskárně:
  1. Nahrát build na iPhone, připojit tiskárnu, v Nastavení vybrat 10 min (v konzoli `autoOff set 10`).
  2. Tiskárnu vypnout a zapnout.
  3. Po připojení musí řádek ukázat `10 min` (v konzoli `autoOff 10`).
  4. Vrátit 5 min. Až projde, zaškrtnout.

## Vývoj

- [x] **Falešná tiskárna pro testy a simulátor.** Hotovo 2026-11-26: `PrinterLink` odděluje CoreBluetooth, `FakePrinter` simuluje stavy (papír, kryt, přehřátí, baterie, odpojení, neodpovídá). Spuštění `-fakePrinter on`, přepínání `stitky://fake?…` (`docs/superpowers/specs/2026-11-25-fake-printer-design.md`, návod v `docs/DEBUGGING.md`). Ověřeno na iPhonu se skutečnou tiskárnou.

## Funkce

- [ ] Počet kopií
- [ ] Editor: fonty, velikost, zarovnání, ikony, rámečky, čárové kódy
- [ ] Další rozměry štítků v UI (zatím jen 30 × 14 mm; `LabelSpec.lengthMM` už délku umí)
- [ ] Oblíbené štítky (historie hotová)
- [ ] Dávka víc různých štítků najednou
- [ ] Chování po tisku: zatím text zůstává v poli, autor zvažuje změnu (logika je v `MainView.clearText()`)
- [ ] macOS verze
- [ ] Widget a Zkratky

## Drobnosti z recenze kódu (odložené)

- [ ] Opožděné callbacky od staré tiskárny nejsou odfiltrované. Přidat `guard p === peripheral` do delegátů v `PrinterSession`.
- [ ] „Zapomenout tiskárnu“ se může hned znovu připojit ke stejné tiskárně (`cancelPeripheralConnection` je asynchronní).
- [ ] Nastavení není během tisku zamčené a chyba při tisku testovacího vzoru se schová za otevřený sheet.
- [ ] „Vytištěno“ a hláška o stavu tiskárny (např. „Došel papír“) se můžou zobrazit současně.
- [ ] Slabé testy: kontrola mezí u diakritiky je tautologická (kontroluje náhled, který je už oříznutý), test dvou řádků by prošel i bez druhého řádku.
- [ ] Výška obdélníku pro kreslení textu není zaokrouhlená nahoru (`ceil`), takže poslední řádek by mohl vypadnout. Neověřeno.
- [ ] Zápis přes BLE (`BLETransport.write`) nemá časový limit.
- [ ] Náhled ve skutečné velikosti: modely s 326 ppi (iPhone SE 2/3, XR, 11) nejsou v tabulce a náhled je u nich asi o 41 % větší. Display Zoom se ignoruje.
- [ ] Před TestFlight/App Store nasadit CloudKit schéma do produkce (CloudKit Console); nově i s typy záznamů `CD_LabelRoll` a `CD_RollTally` z počítadla štítků.
- [x] Kapsle „Tiskárna nenalezena“ se na iPhonu 18 Pro ořízne na „Tiskárna nenal…“. Hotovo 2026-11-26: „· zkusit znovu“ nahradila ikonka ↻ (`docs/superpowers/specs/2026-11-26-not-found-retry-icon-design.md`).
