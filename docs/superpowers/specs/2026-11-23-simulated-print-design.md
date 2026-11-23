# Simulace tisku (testovací režim) – design

Datum: 2026-11-23 · Stav: návrh ke schválení · Mockup: [Fichero Štítky – obrazovky](https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-DevSettings), stavy 20–22

## Záměr a proč

Autor testuje aplikaci (historie, synchronizace, chování po tisku) a nechce při tom spotřebovávat štítky. Potřebuje přepínač, se kterým aplikace normálně komunikuje s tiskárnou, ale štítek se nevytiskne a tisk skončí úspěchem.

## Cíle

- V nastavení sekce „Vývojář“ s přepínačem „Simulovat tisk“.
- Při simulaci proběhne připojení i první část tiskové sekvence beze změny: nastavení sytosti, **kontrola stavu** a nastavení mezery. Problém tiskárny (víko, papír, přehřátí) simulaci **zastaví stejnou chybou** jako skutečný tisk (autor zvolil variantu A).
- Kroky, které spotřebují štítek (wakeup, enable, raster, form feed, stop), se nepošlou. Místo nich pauza 1,5 s, aby „Tisknu…“ a „Vytištěno“ vypadaly jako při skutečném tisku.
- Úspěšná simulace se chová jako úspěšný tisk: „Vytištěno“, haptika, zápis do historie, obnovení stavu baterie.
- Simuluje se i testovací vzor v nastavení (jde přes stejné `PrinterSession.print`).
- Přepínač se pamatuje i po restartu (UserDefaults, výchozí vypnuto).
- Na hlavní obrazovce nad tlačítkem TISK je oranžový štítek „Testovací režim · štítek se nevytiskne“, dokud je simulace zapnutá.

## Mimo rozsah

- Simulace bez připojené tiskárny.
- Simulace chyb na přání (např. vynucené „Došel papír“).
- Skrytí sekce „Vývojář“ v Release buildu (aplikace je jen pro autora).

## Anti-cíle

- Skutečný tisk se jakkoli změní, když je simulace vypnutá.
- Autor zapomene, že je simulace zapnutá, a hledá chybu tiskárny.

## Přístupy

1. **Upravit seznam kroků tisku** – **zvoleno.** `printSteps(bitmap:density:simulate:)` při `simulate == true` vrátí kroky do nastavení mezery včetně a pak `.pause(1.5 s)`. Rozhodnutí je na jednom místě a testuje se stejně jako dnešní kroky.
2. Transport, který tisková data zahodí – musí rozumět bajtům protokolu a sám odpovídat na `stop`. Křehké. Zamítnuto.
3. Podmínka v `PrinterSession.print` – rozdělí tiskovou logiku a `PrinterSession` nemá testy. Zamítnuto.

## Návrh

- `AppSettings.simulatePrint: Bool` (`@Published`, klíč `simulatePrint`, výchozí `false`).
- `printSteps(bitmap:density:simulate: Bool = false)`. Simulace = první 5 kroků dnešní sekvence (sytost, pauza, kontrola stavu, mezera, pauza) + `.pause(.milliseconds(1500))`. Bez simulace sekvence beze změny.
- `PrinterSession.print` předá `settings.simulatePrint`.
- `SettingsView`: poslední sekce „Vývojář“, `Toggle("Simulovat tisk")` s oranžovým tintem a patičkou: „Tiskárna se připojí a zkontroluje stav (víko, papír), ale štítek se nevytiskne. Tisk skončí úspěchem a zapíše se do historie. Platí i pro testovací vzor.“
- `MainView`: když je simulace zapnutá, nad tlačítkem TISK kapsle s ikonou `flask` a textem „Testovací režim · štítek se nevytiskne“ (oranžové pozadí, tmavě oranžový text).

## Testy

- Simulace neobsahuje raster, wakeup, enable, form feed ani stop.
- Simulace obsahuje kontrolu stavu (chyba tiskárny ji zastaví).
- Simulace končí pauzou 1,5 s.
- Bez simulace je sekvence beze změny (stávající testy).
- `AppSettings.simulatePrint`: výchozí `false`, přežije nové načtení.

## Rozhodnuto Claudem

- Délka pauzy 1,5 s.
- Text a umístění štítku na hlavní obrazovce.
- Název sekce „Vývojář“ a přepínače „Simulovat tisk“.
