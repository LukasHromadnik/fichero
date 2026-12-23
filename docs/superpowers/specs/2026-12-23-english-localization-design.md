# Angličtina a nové screenshoty — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

## Účel

Projekt je veřejný na GitHubu, ale aplikace i screenshoty jsou jen česky. Aplikace bude mluvit anglicky i česky podle telefonu a README ukáže anglickou verzi. Úspěch: návštěvník bez češtiny ze screenshotů pochopí, co aplikace umí, a autorovi zůstane aplikace česky beze změny.

## Mimo rozsah

- Další jazyky a jakákoliv volba jazyka v aplikaci. Jazyk určuje jen systém podle části 1. (iOS může u aplikací s více jazyky sám ukázat v Nastavení řádek Jazyk; aplikace ho nepřidává a nijak s ním nepracuje.)
- Změny českých textů, vzhledu a chování aplikace.
- Překlad textů, které si uživatel napsal na štítky.
- Překlad ladicích výpisů `[STITKY]`, `docs/DEBUGGING.md`, zadání, plánů a backlogu.
- Změna názvu projektu, bundle ID, schématu `stitky://` a iCloud kontejneru.
- Automatické pořizování screenshotů.

## Přístupy

**Jazyk**
1. **A – Angličtina i čeština podle telefonu (zvoleno).** Srozumitelné všem a autor o češtinu nepřijde. Cena: každý nový text se píše dvakrát.
2. **B – Jen angličtina (zamítnuto).** Jednodušší kód, ale čeština by zmizela.

**Screenshoty**
1. **A – Hlavní obrázek se sloganem a obrazovky v rámečku iPhonu (zamítnuto).** Hned ukáže, k čemu aplikace je. Hůř se aktualizuje. Autor viděl ukázku a zamítl ji.
2. **B – Čisté screenshoty v dnešním rozložení (zvoleno).** Snadno se aktualizují.
3. **C – Varianta A a GIF (zamítnuto).** Po každé změně vzhledu by se musel natočit znovu.

---

## Scénáře

### 1. Volba jazyka

**1.1 Telefon v češtině**
- Za předpokladu, že první jazyk telefonu je čeština
- Když otevřu aplikaci
- Pak jsou všechny texty česky a stejné jako dosud

**1.2 Telefon v angličtině**
- Za předpokladu, že první jazyk telefonu je angličtina (jakákoliv oblast)
- Pak jsou všechny texty aplikace anglicky podle tabulek v části 3

**1.3 Telefon v jiném jazyce**
- Za předpokladu, že v seznamu jazyků telefonu není čeština ani angličtina (například jen němčina)
- Pak je aplikace anglicky

**1.5 Název pod ikonou**
- Pak se aplikace anglicky jmenuje „Fichero Labels“ a česky „Fichero Štítky“

### 2. Čísla a množná čísla

**2.1 Desetinná čísla**
- Pak velikost textu a krok posunu formátuje nativní formátovač iOS podle nastavení systému (jazyk a oblast), aplikace nemá vlastní pravidla
- A na telefonu s angličtinou a oblastí USA je to „3.8 mm“ a „0.5“, s češtinou a oblastí Česko „3,8 mm“ a „0,5“
- A zobrazí se nejvýš jedno desetinné místo a celé číslo je bez něj: „4 mm“

**2.2 Procenta**
- Pak baterii formátuje také nativní formátovač podle nastavení systému
- A na telefonu s angličtinou a oblastí USA je to „80%“, s češtinou a oblastí Česko „80 %“

**2.3 Smazání všech štítků, anglicky**
- Když potvrzuji smazání jednoho štítku, pak vidím „This deletes 1 label on all devices using this iCloud account. This can’t be undone.“
- Když jich je víc, například 5, pak vidím „This deletes all 5 labels on all devices using this iCloud account. This can’t be undone.“

**2.4 Smazání všech štítků, česky**
- Pak zůstanou tvary „1 štítek“, „všechny 3 štítky“ a „všech 5 štítků“ jako dosud

### 3. Anglické texty

**3.1 Záložky a stav tiskárny**

| Česky | Anglicky |
|---|---|
| Tisk / Fronta / Historie / Nastavení | Print / Queue / History / Settings |
| Hledám tiskárnu… | Looking for printer… |
| Připojuji k FICHERO_5836… | Connecting to FICHERO_5836… |
| Připojuji k tiskárně… | Connecting to printer… |
| Tiskárna nenalezena | Printer not found |
| Bluetooth je vypnutý | Bluetooth is off |
| Bez přístupu k Bluetooth | No Bluetooth access |
| Tiskárna (když nemá jméno) | Printer |

**3.2 Karty s návodem a žádost o Bluetooth**

| Česky | Anglicky |
|---|---|
| Zapni Bluetooth | Turn on Bluetooth |
| Ovládací centrum → ikona Bluetooth. Jakmile ho zapneš, aplikace se k tiskárně připojí sama. | Control Center → Bluetooth icon. Once it’s on, the app connects to the printer by itself. |
| Povol přístup k Bluetooth | Allow Bluetooth access |
| Bez něj se aplikace k tiskárně nepřipojí. Nastavení → Fichero Štítky → Bluetooth. | The app can’t connect to the printer without it. Settings → Fichero Labels → Bluetooth. |
| Otevřít Nastavení | Open Settings |
| Zapni tiskárnu Fichero | Turn on your Fichero printer |
| Podrž tlačítko na tiskárně, dokud se nerozsvítí. Aplikace ji najde a připojí se sama – příště už automaticky. | Hold the button on the printer until it lights up. The app finds it and connects by itself, next time too. |
| Připojení k tiskárně štítků. (systémová žádost) | Connects to your label printer. |

**3.3 Editor**

| Česky | Anglicky |
|---|---|
| Do fronty / Tisk / Tisknu… / Vytištěno | Queue / Print / Printing… / Printed |
| Automaticky | Automatic |
| Velikosti se přizpůsobí štítku | Text sizes adapt to the label |
| Vypnuto – velikost a polohu řídíš ty | Off – you set size and position |
| Napiš text štítku… / Další text… | Type label text… / More text… |
| Velikost / Poloha | Size / Position |
| Přidat text / Smazat vše | Add text / Clear all |
| Prázdný štítek | Empty label |
| Hotovo (nad klávesnicí) | Done |
| Štítek se nepodařilo přidat do fronty | Couldn’t add the label to the queue |

**3.4 Poznámky pod editorem**

| Česky | Anglicky |
|---|---|
| Během tisku nejde text ani nastavení měnit | Text and settings can’t be changed while printing |
| Text zůstává – tiskni znovu, nebo ho smaž košem | Your text stays – print again, or clear it with the trash button |
| Zapni tiskárnu – aplikace se připojí sama. Ťuknutím na stav dole to zkusíš hned. | Turn on the printer – the app connects by itself. Tap the status below to retry now. |
| Enter = nový text pod tímto, menším písmem | Return = new, smaller text below this one |
| Ruční úprava. Zapnutím Automaticky se velikosti zase přizpůsobí štítku. | Manual layout. Turn on Automatic to fit sizes to the label again. |
| Text přesahuje štítek – zmenši ho nebo posuň | Text runs off the label – make it smaller or move it |
| Nevejde se – nejmenší text by měl pod 2 mm. Zvětši ho tlačítkem + (přepne na ruční úpravu). | Doesn’t fit – the smallest text would be under 2 mm. Enlarge it with + (switches to manual layout). |
| Text se nevejde – zkrať ho nebo rozděl na řádky | Text doesn’t fit – shorten it or split it into lines |

**3.5 Fronta a historie**

| Česky | Anglicky |
|---|---|
| Fronta je prázdná | The queue is empty |
| Tlačítkem Do fronty na záložce Tisk sem přidáš štítky, které vytiskneš později. | Use the Queue button on the Print tab to add labels to print later. |
| Vytisknout vše (3) / Vytisknout vše | Print all (3) / Print all |
| Tisknu 2 z 5… | Printing 2 of 5… |
| Zastavit / Zastavuji… | Stop / Stopping… |
| Nevejde se, uprav ho | Doesn’t fit, edit it |
| Smazat vše / Smazat / Zrušit | Delete all / Delete / Cancel |
| Smazat celou frontu? | Delete the whole queue? |
| Zatím nic | Nothing yet |
| Každý vytištěný štítek se tu objeví. Ťuknutím ho pak vrátíš do editoru. | Every label you print shows up here. Tap one to load it back into the editor. |
| Smazat celou historii? | Delete all history? |

**3.6 Chyby tisku**

| Česky | Anglicky |
|---|---|
| Otevřené víko – zavři ho a zkus to znovu. | Cover open – close it and try again. |
| Došel papír – vlož novou roli štítků. | Out of paper – load a new roll of labels. |
| Tiskárna se přehřála – chvíli počkej. | Printer overheated – wait a moment. |
| Tiskárna se odpojila – připojuji znovu… | Printer disconnected – reconnecting… |
| Tisk nedokončen (vypršel čas) – zkus to znovu. | Print not finished (timed out) – try again. |
| Tiskárna tisk odmítla – vypni a zapni ji. | Printer rejected the job – turn it off and on. |

**3.7 Nastavení**

| Česky | Anglicky |
|---|---|
| Sytost: Light / Medium / Thick | Density: Light / Medium / Thick |
| Štítek / Rozměr | Label / Size |
| Kalibrace | Calibration |
| Posun délky −16 bodů | Lengthwise shift −16 dots |
| Posun napříč +5 px | Crosswise shift +5 px |
| Vytisknout testovací vzor | Print test pattern |
| Obnovit výchozí kalibraci | Reset calibration |
| Když text na papíře nesedí s náhledem, vytiskni vzor a dolaď posuny. 8 bodů = 1 mm. | If the print doesn’t match the preview, print the pattern and adjust the shifts. 8 dots = 1 mm. |
| Testovací vzor jde vytisknout jen s připojenou tiskárnou. | Connect the printer to print the test pattern. |
| Tiskárna / Nepřipojeno / Žádná tiskárna | Printer / Not connected / No printer |
| Baterie / nabíjí se | Battery / charging |
| Automatické vypnutí / Nikdy / 5 min | Auto power-off / Never / 5 min |
| Automatické vypnutí se nepodařilo nastavit | Couldn’t set auto power-off |
| ID zařízení | Device ID |
| Štítky | Labels |
| Nastavit roli… / Nová role… / Nová role | Set up roll… / New roll… / New roll |
| Počet štítků / Kolik štítků je v nové roli? / Uložit | Number of labels / How many labels are on the new roll? / Save |
| Novou roli jde nastavit jen s připojenou tiskárnou. | Connect the printer to set up a new roll. |
| Zapomenout tiskárnu | Forget printer |
| Vývojář / Simulovat tisk | Developer / Simulate printing |
| Tiskárna se připojí a zkontroluje stav (víko, papír), ale štítek se nevytiskne. Tisk skončí úspěchem a zapíše se do historie. Platí i pro testovací vzor. | The printer connects and checks its status (cover, paper), but no label is printed. The job succeeds and is saved to history. Also applies to the test pattern. |
| Testovací režim · štítek se nevytiskne | Test mode · no label will be printed |

**3.8 VoiceOver**

| Česky | Anglicky |
|---|---|
| Náhled štítku ve skutečné velikosti | Label preview at actual size |
| Zmenšit / Zvětšit | Smaller / Larger |
| Smazat tento text / Smazat celý štítek | Delete this text / Clear the whole label |
| Posunout nahoru / dolů / doleva / doprava | Move up / down / left / right |
| Kotva nahoře vlevo (nahoře, uprostřed, dole × vlevo, uprostřed, vpravo) | Anchor top left (top, middle, bottom × left, center, right) |
| Text 1 | Text 1 |
| Tisknu / Vytištěno | Printing / Printed |
| Tiskárna nenalezena, zkusit znovu | Printer not found, try again |
| slabá baterie 12 % / nabíjí se | low battery 12% / charging |
| docházejí štítky, zbývá 8 | labels running low, 8 left |

**3.9 Dlouhé texty**
- Za předpokladu, že je aplikace anglicky na iPhonu 18 Pro se základní velikostí písma
- Pak žádné tlačítko, záložka ani stavová kapsle nemá text zkrácený třemi tečkami

### 4. Screenshoty a README

**4.1 Rozložení**
- Pak README ukazuje čtyři screenshoty vedle sebe v dnešním pořadí: editor, fronta, historie, nastavení
- A jsou z iPhonu 18 Pro ve světlém režimu, široké 600 px, s průhlednými rohy a bez rámečku telefonu

**4.2 Obsah snímků**
- Pak je na všech aplikace anglicky s oblastí USA, čas 9:41, plný signál a plná baterie telefonu
- A tiskárna se jmenuje `FICHERO_5836` a je připojená
- A nikde není vidět slovo „FAKE“ ani skutečné sériové číslo

**4.3 Editor**
- Pak je na štítku „CABLES“ a pod ním „USB-C“, vybraný je první text a klávesnice je zavřená

**4.4 Fronta**
- Pak je ve frontě pět štítků, aby obrazovka nebyla poloprázdná: „TOOLS / workshop“, „Xmas lights“, „Adapters / HDMI / DP“, „Paint / living room“, „Spare keys“

**4.5 Historie**
- Pak je v ní pět štítků: „CABLES / USB-C“, „M3 screws“, „WARRANTY / until 12/2028“, „AA batteries“, „Winter hats“

**4.6 Nastavení**
- Pak je vidět začátek obrazovky se sytostí, rozměrem a kalibrací
- A plovoucí kapsle ani záložky nepřekrývají rozpoznatelný text řádku
- A aplikace se kvůli snímku nemění: obrazovka se jen posune
- A když by to nešlo čistě, použije se místo toho konec obrazovky s podrobnostmi tiskárny

**4.7 Jméno falešné tiskárny**
- Za předpokladu, že jde o Debug build
- Když aplikaci spustím s `-fakePrinter "name=FICHERO_5836"`
- Pak se falešná tiskárna jmenuje `FICHERO_5836`
- A bez parametru `name`, nebo s prázdnou hodnotou, se jmenuje `FICHERO_FAKE` jako dosud
- A stejně funguje `serial` pro ID zařízení (výchozí `FAKE00000001`), aby na snímku Nastavení nebylo „FAKE“ (4.2)

**4.8 Texty v README**
- Pak je v nadpisu a popisku ikony „Fichero Labels“
- A věta „The interface is in Czech; *štítky* means "labels".“ se změní na „The app is available in English and Czech.“
