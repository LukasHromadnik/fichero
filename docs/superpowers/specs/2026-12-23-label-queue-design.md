# Fronta štítků k tisku — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

Úkol v backlogu: TASK-26 · Schválený mockup: [Fichero Štítky – obrazovky](https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5#artboard-Queue), stavy 67–95

## Účel

Autor chce vytvářet štítky, i když není u tiskárny (na cestě, na iPadu v jiné místnosti). Štítky čekají ve frontě společné pro iPhone a iPad. U tiskárny je pak vytiskne všechny jedním tlačítkem. Úspěch: žádný štítek se z fronty neztratí, aniž by ho tiskárna potvrdila nebo ho autor smazal.

## Mimo rozsah

- Automatický tisk po připojení tiskárny. Tisk vždy spouští tlačítko.
- Automatické pokračování po vychladnutí nebo výměně role. Pokračuje se ručně.
- Počet kopií u štítku (TASK-8). Víc kusů jde získat opakovaným přidáním, viz 1.4.
- Ruční změna pořadí ve frontě.
- Varování, že na roli zbývá méně štítků, než je ve frontě.
- Nasazení CloudKit schématu do produkce (TASK-24). Nový typ záznamu se do něj jen doplní.

## Přístupy

1. **A – Vlastní záložka „Fronta“ (zvoleno).** Počet čekajících štítků je vidět odkudkoliv a je tu místo na průběh i pokračování po chybě. Cena: čtvrtá záložka je vidět i při prázdné frontě.
2. **B – Sekce nahoře v Historii (zamítnuto).** Bez nové obrazovky, ale míchá vytištěné s nevytištěným a „Smazat vše“ by bylo nejasné.
3. **C – Lišta na obrazovce Tisk (zamítnuto).** Vše na jednom místě, ale ubírá místo editoru a z ostatních záložek není vidět.

---

## Scénáře

### 1. Přidání do fronty

**1.1 Tlačítko „Do fronty“**
- Za předpokladu, že jsem na záložce Tisk
- Pak nahoře vlevo od tlačítka „Tisk“ vidím tlačítko „Do fronty“
- A je vidět vždy, s připojenou tiskárnou i bez ní

**1.2 Přidání bez tiskárny**
- Za předpokladu, že štítek má text, který se vejde
- A tiskárna není připojená, Bluetooth je vypnutý nebo k němu aplikace nemá přístup
- Když ťuknu na „Do fronty“
- Pak se štítek přidá na konec fronty včetně velikostí a polohy textů
- A telefon krátce zavibruje; tlačítko se nemění
- A číslo na záložce Fronta se zvýší o 1

**1.3 Editor po přidání**
- Když se štítek přidá do fronty
- Pak se editor zachová stejně jako po tisku: text v něm zůstane a klávesnice se zavře
- Důvod: chování po tisku i po přidání je stejné; se zavřenou klávesnicí je vidět i nové číslo na záložce Fronta.

**1.4 Stejný štítek dvakrát**
- Za předpokladu, že štítek už ve frontě je
- Když přidám úplně stejný
- Pak je ve frontě dvakrát a vytisknou se oba

**1.5 Štítek nejde přidat**
- Za předpokladu, že je štítek prázdný nebo se text nevejde
- Pak je „Do fronty“ šedé a nereaguje
- A v ostatních případech jde přidat vždy, i během tisku

**1.6 Uložení selže**
- Když se štítek nepodaří uložit
- Pak se zobrazí upozornění „Štítek se nepodařilo přidat do fronty“ s tlačítkem „OK“
- A text v editoru zůstane

**1.7 Vzhled tlačítka**
- Pak je „Do fronty“ světle modré s modrým textem a „Tisk“ zůstává plně modré, takže je hlavní

### 2. Záložka Fronta

**2.1 Umístění a počet**
- Pak jsou záložky v pořadí Tisk, Fronta, Historie, Nastavení
- A na ikoně Fronty je počet čekajících štítků; při prázdné frontě tam číslo není

**2.2 Seznam**
- Za předpokladu, že ve frontě jsou štítky
- Pak je vidím ve skutečné velikosti jako v Historii, nejstarší nahoře
- A vpravo nahoře, na stejném místě jako „Tisk“ na záložce Tisk, je tlačítko „Vytisknout vše (5)“ se skutečným počtem
- A dole je stav tiskárny jako na ostatních záložkách

**2.3 Prázdná fronta**
- Za předpokladu, že je fronta prázdná
- Pak vidím „Fronta je prázdná“ a „Tlačítkem Do fronty na záložce Tisk sem přidáš štítky, které vytiskneš později.“
- A tlačítko „Vytisknout vše“ (bez čísla) je vidět, ale je neaktivní; „Smazat vše“ je také neaktivní

**2.4 Smazání jednoho**
- Když na štítku přejedu doleva a ťuknu na „Smazat“
- Pak hned zmizí z fronty a do Historie se nezapíše

**2.5 Smazání všech**
- Když ťuknu na „Smazat vše“ vlevo nahoře
- Pak se zobrazí „Smazat celou frontu?“ s textem „Smaže se všech 5 štítků na všech zařízeních s tímto iCloudem. Nejde to vrátit.“ a tlačítky „Zrušit“ a „Smazat vše“ (skloňování podle počtu jako v Historii)
- A teprve potvrzení frontu vyprázdní

**2.6 Ťuknutí na štítek**
- Když ťuknu na štítek ve frontě
- Pak se načte do editoru na záložce Tisk a přepíše jeho obsah, stejně jako z Historie
- A ve frontě zůstane beze změny

**2.7 Tisk jednoho štítku**
- Za předpokladu, že je tiskárna připravená
- Když na štítku přejedu doprava („Tisk“)
- Pak se vytiskne jen on a dál platí 3.2
- A bez připravené tiskárny je akce šedá, telefon zavibruje a nic se nevytiskne, stejně jako v Historii

**2.8 Po novém spuštění**
- Když aplikaci zavřu a znovu otevřu
- Pak je fronta stejná, ve stejném pořadí

**2.9 Bez nadpisu**
- Pak záložka Fronta nemá nahoře nadpis, stejně jako záložka Tisk; vlevo je „Smazat vše“, vpravo „Vytisknout vše (5)“

### 3. Tisk fronty

**3.1 Připojení samo netiskne**
- Za předpokladu, že ve frontě jsou štítky
- Když se tiskárna připojí
- Pak se nic nevytiskne, jen „Vytisknout vše“ přestane být šedé

**3.2 Tisk všech**
- Za předpokladu, že je tiskárna připravená
- Když ťuknu na „Vytisknout vše (5)“
- Pak se štítky tisknou jeden po druhém odshora
- A tlačítko ukazuje „Tisknu 1 z 5…“, „Tisknu 2 z 5…“ atd.
- A tištěný štítek má modrý překryv s kolečkem, po potvrzení tiskárnou zelený s fajfkou, a pak ze seznamu zmizí
- A každý potvrzený štítek se hned zapíše do Historie a odečte z počítadla role
- A další štítek nečeká na konec animace předchozího

**3.3 Tiskárna není připravená**
- Za předpokladu, že tiskárna není připojená
- Pak je „Vytisknout vše (5)“ šedé a nereaguje; důvod ukazuje stav tiskárny dole

**3.4 Zastavení**
- Za předpokladu, že se fronta tiskne
- Když ťuknu na „Zastavit“ vlevo nahoře (během tisku je tam místo „Smazat vše“)
- Pak se právě tištěný štítek dotiskne, další už ne
- A tlačítko „Zastavit“ je do té doby šedé s textem „Zastavuji…“
- A nevytištěné štítky zůstanou ve frontě

**3.5 Přehřátí, došlý papír nebo otevřené víko**
- Za předpokladu, že se fronta tiskne
- Když tiskárna ohlásí problém
- Pak se tisk zastaví a zobrazí se dnešní hláška: „Tiskárna se přehřála – chvíli počkej.“, „Došel papír – vlož novou roli štítků.“ nebo „Otevřené víko – zavři ho a zkus to znovu.“
- A potvrzené štítky ve frontě nejsou, všechny ostatní zůstanou ve stejném pořadí
- A tlačítko ukazuje „Vytisknout vše (3)“ se zbývajícím počtem; ťuknutí pokračuje prvním nevytištěným
- A pokud problém trvá, ťuknutí ukáže stejnou hlášku a nic se nevytiskne

**3.6 Odpojení, vypršení času nebo odmítnutí**
- Když se tiskárna během štítku odpojí, neodpoví včas nebo tisk odmítne
- Pak se tisk zastaví s dnešní hláškou („Tiskárna se odpojila“, „Tisk nedokončen (vypršel čas)“, „Tiskárna tisk odmítla“)
- A rozpracovaný štítek zůstane ve frontě, i když mohl fyzicky vyjet
- A po opětovném připojení se tisk sám neobnoví
- Důvod: raději štítek dvakrát než vůbec.

**3.7 Zamčení ostatního tisku**
- Za předpokladu, že se fronta tiskne
- Pak až do konce fronty nejde tisknout ze záložky Tisk, z Historie ani jednotlivě z Fronty, ani mezi dvěma štítky
- A editor zamčený není: další štítek jde napsat a přidat do fronty (viz 3.8). Při tisku ze záložky Tisk zůstává zamčený jako dnes
- A právě tištěný štítek nejde smazat; čekající smazat jde a nevytisknou se

**3.8 Štítek přibyde během tisku**
- Za předpokladu, že se fronta tiskne
- Když přibyde štítek dřív, než tiskárna potvrdí poslední štítek (z editoru, nebo synchronizací z druhého zařízení)
- Pak se zařadí do fronty a vytiskne se ve stejném běhu
- A celkový počet v průběhu se zvýší, např. z „Tisknu 2 z 5…“ na „Tisknu 2 z 6…“
- A štítek přidaný až po ťuknutí na „Zastavit“, po chybě nebo po konci tisku zůstane ve frontě a čeká na „Vytisknout vše“

**3.9 Zamykání displeje a odchod z aplikace**
- Za předpokladu, že se fronta tiskne
- Pak se displej sám nezamkne
- A když aplikaci opustím nebo zamknu displej, právě tištěný štítek se dotiskne a tisk se zastaví; po návratu pokračuji tlačítkem

**3.10 Aplikace skončí uprostřed**
- Když se aplikace během tisku fronty ukončí
- Pak po spuštění ve frontě nejsou štítky, které tiskárna potvrdila, a ostatní v ní jsou
- A tisk se sám neobnoví

**3.11 Štítek se nevejde**
- Za předpokladu, že se text štítku ve frontě po změně kalibrace už nevejde
- Pak má náhled stejné označení přetečení jako v editoru a pod ním je červeně „Nevejde se, uprav ho“
- A „Vytisknout vše“ ho přeskočí, nezapočítá do čísla a nechá ve frontě
- A pokud nejde vytisknout žádný, je tlačítko šedé

**3.12 Testovací režim**
- Za předpokladu, že je zapnuté „Simulovat tisk“
- Když vytisknu frontu
- Pak proběhne průběh i překryvy, ale štítky ve frontě zůstanou, do Historie se nezapíšou a počítadlo role se nezmění
- Důvod: nic nevyjelo, takže by zmizením štítky přišly nazmar.

**3.13 Konec fronty**
- Když se vytiskne poslední štítek
- Pak telefon zavibruje a zobrazí se prázdný stav z 2.3

### 4. Synchronizace

**4.1 Přidání**
- Když na iPadu přidám štítek
- Pak se po synchronizaci objeví ve frontě i na iPhonu včetně čísla na záložce, a naopak
- A pořadí je na obou zařízeních stejné, podle času přidání

**4.2 Vytištění nebo smazání**
- Když štítek na jednom zařízení vytisknu nebo smažu
- Pak po synchronizaci zmizí z fronty i na druhém

**4.3 Druhé zařízení je offline**
- Za předpokladu, že iPhone štítek vytiskl a iPad je bez internetu
- Pak ho iPad ukazuje, dokud se nesynchronizuje, a do té doby ho jde vytisknout podruhé

**4.4 Štítek zmizí během tisku**
- Za předpokladu, že iPhone tiskne frontu
- Když synchronizace odstraní čekající štítek
- Pak se nevytiskne a tisk pokračuje dalším

**4.5 Bez iCloudu**
- Za předpokladu, že zařízení není přihlášené k iCloudu nebo je offline
- Pak fronta na tomto zařízení funguje celá, jen se nesynchronizuje
