# Podrobnosti tiskárny v Nastavení — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

## Účel

Sekce „Tiskárna“ v Nastavení má ukazovat a nastavovat to, co oficiální aplikace na obrazovce „Podrobnosti o zařízení“ a co dnes chybí: **ID zařízení** (sériové číslo) a **čas automatického vypnutí**. Je to další krok, jak se úplně zbavit oficiální aplikace.

## Zjištění (rozbor APK `com.lj.fichero` 1.1.18, 2026-11-26)

- **MAC adresa:** oficiální aplikace ji nečte z tiskárny, bere ji z Androidu (`BluetoothDevice.getAddress()`, `XDeviceInfoActivity`). Pole `bluetoothMac` v SDK nic nevyplňuje a příkaz tiskárny pro MAC adresu neexistuje. iOS MAC adresu nedá, proto ji aplikace nezobrazí.
- **Čas vypnutí, zápis:** `10 FF 12 HI LO` (minuty, 0 = nikdy). Tiskárna odpoví textem `OK` (`BaseNormalDevice.setShutTimeLuck`).
- **Čas vypnutí, čtení:** `10 FF 13` → `00 05` (minuty, dva bajty), ověřeno na tiskárně 2026-11-25. Oficiální aplikace hodnotu z tiskárny nečte, ukazuje jen naposledy uloženou (výchozí 20).
- **Volby v oficiální aplikaci:** Nikdy, 5, 10, 20, 30 a 60 min (`ShutTimeDialog`).
- **Sériové číslo** aplikace už čte (`10 FF 20 F2`) a ukládá (`printerSerial`), zatím ho ale nezobrazuje.

## Mimo rozsah

- MAC adresa (viz Zjištění).
- Kontrola aktualizací firmwaru: pro D11s žádný firmware není (`docs/research/2026-11-23-firmware-update.md`).
- Samostatná obrazovka tiskárny. Vše zůstává v Nastavení.
- Přesun sytosti: sekce „Sytost“ zůstává, kde je.
- Ostatní příkazy z APK (rychlost tisku, obnovení továrního nastavení).

## Zvolené řešení (Approaches)

1. **A – Samostatná obrazovka tiskárny otevíraná z kapsle (zamítnuto).** Oddělí nastavení tiskárny od nastavení aplikace. Otevřít by ale šla jen s připojenou tiskárnou, a tím by nepřipojenou tiskárnu nešlo zapomenout. Autor se rozhodl zůstat u jednoho Nastavení.
2. **B – Doplnit chybějící položky do sekce „Tiskárna“ v Nastavení (zvoleno).** Malá změna bez nové navigace. Zůstává jedno místo pro všechno.

---

## Scénáře

Klíčová slova: **Za předpokladu** (výchozí stav), **Když** (akce), **Pak** (očekávaný výsledek), **A** (pokračování).

### 1. Pořadí řádků v sekci „Tiskárna“

**1.1 Pořadí**
- Za předpokladu, že je tiskárna známá
- Když otevřu Nastavení
- Pak sekce „Tiskárna“ obsahuje řádky v tomto pořadí (zobrazí se jen ty, které podle svých scénářů mají být vidět):
  1. název tiskárny (model · firmware, nebo „Nepřipojeno“), beze změny
  2. Baterie, beze změny
  3. **Automatické vypnutí** (nové)
  4. **ID zařízení** (nové)
  5. Štítky, beze změny
  6. Nastavit roli… / Nová role…, beze změny
  7. Zapomenout tiskárnu, beze změny

### 2. ID zařízení

**2.1 Zobrazení**
- Za předpokladu, že aplikace zná sériové číslo tiskárny
- Když otevřu Nastavení
- Pak vidím řádek „ID zařízení“ s hodnotou, např. `D263W172621686`, šedě a neproporcionálním písmem (číslice stejně široké)

**2.2 Bez připojení**
- Za předpokladu, že tiskárna není připojená, ale aplikace si sériové číslo pamatuje z dřívějška
- Pak se řádek „ID zařízení“ zobrazí stejně jako ve 2.1

**2.3 Neznámé sériové číslo**
- Za předpokladu, že aplikace sériové číslo nezná (tiskárna ho nevrátila nebo ještě nebylo načtené)
- Pak se řádek „ID zařízení“ nezobrazí

**2.4 Kopírování**
- Za předpokladu, že je řádek „ID zařízení“ vidět
- Když na hodnotu podržím prst
- Pak ji můžu zkopírovat (výběr textu)

**2.5 Po zapomenutí tiskárny**
- Když ťuknu na „Zapomenout tiskárnu“
- Pak řádek „ID zařízení“ zmizí spolu s ostatními řádky tiskárny (beze změny proti dnešku)

### 3. Automatické vypnutí – čtení

**3.1 Načtení po připojení**
- Za předpokladu, že se aplikace připojí k tiskárně
- Pak aplikace přečte čas vypnutí (`10 FF 13`) spolu s modelem, firmwarem a sériovým číslem
- A do konzole zapíše řádek s prefixem `[STITKY]`, např. `autoOff 5`

**3.2 Zobrazení**
- Za předpokladu, že je tiskárna připojená a čas vypnutí je načtený
- Když otevřu Nastavení
- Pak vidím řádek „Automatické vypnutí“ s hodnotou vpravo: `Nikdy` pro 0, jinak `N min`, např. `5 min`

**3.3 Žádné další dotazy**
- Pak se čas vypnutí nečte při otevření Nastavení, po tisku ani časovačem, jen po připojení (3.1) a po změně (4.1)
- Důvod: každý dotaz vynuluje odpočet automatického vypnutí (`docs/DEBUGGING.md`)

**3.4 Nenačtená hodnota**
- Za předpokladu, že je tiskárna připojená, ale čas vypnutí se nepodařilo přečíst (tiskárna neodpověděla ani po opakování, nebo vrátila nesmyslnou hodnotu nad 1440 min = 24 h)
- Pak řádek „Automatické vypnutí“ ukazuje `–`, šedě, a nejde na něj ťuknout
- A nezobrazí se žádná chyba

**3.5 Odpojená tiskárna**
- Za předpokladu, že tiskárna není připojená
- Pak se řádek „Automatické vypnutí“ nezobrazí (stejně jako řádek „Baterie“)
- A poznámka pod sekcí zůstává beze změny („Novou roli jde nastavit jen s připojenou tiskárnou.“)

### 4. Automatické vypnutí – změna

**4.1 Výběr**
- Za předpokladu, že je tiskárna připojená a čas vypnutí je načtený
- Když ťuknu na řádek „Automatické vypnutí“
- Pak se otevře menu s volbami `Nikdy`, `5 min`, `10 min`, `20 min`, `30 min`, `60 min` a aktuální hodnota je zaškrtnutá
- Když vyberu jinou volbu
- Pak aplikace pošle `10 FF 12 HI LO` (minuty, 0 = nikdy)
- A po odpovědi `OK` řádek ukazuje novou hodnotu
- A do konzole zapíše `autoOff set 10`

**4.2 Hodnota mimo nabízené volby**
- Za předpokladu, že tiskárna vrátí hodnotu, která mezi volbami není, např. 15
- Pak řádek ukazuje `15 min`
- A v menu je tato hodnota navíc, zařazená podle velikosti, a je zaškrtnutá

**4.3 Během zápisu**
- Za předpokladu, že jsem vybral novou volbu a tiskárna ještě neodpověděla
- Pak řádek ukazuje novou hodnotu a malé kolečko načítání
- A na řádek nejde znovu ťuknout

**4.4 Zápis selže**
- Za předpokladu, že tiskárna na zápis neodpoví `OK` (jiná odpověď, nic do 2 s, nebo spojení spadne)
- Pak se řádek vrátí na původní hodnotu
- A zobrazí se upozornění „Automatické vypnutí se nepodařilo nastavit“ s tlačítkem „OK“

**4.5 Během tisku**
- Za předpokladu, že právě probíhá tisk (např. testovacího vzoru)
- Pak na řádek „Automatické vypnutí“ nejde ťuknout
- A po dokončení tisku jde znovu

**4.6 Hodnota žije v tiskárně**
- Za předpokladu, že jsem nastavil čas vypnutí na 10 min
- Když tiskárnu vypnu, zapnu a aplikace se znovu připojí
- Pak řádek ukazuje hodnotu přečtenou z tiskárny (10 min), aplikace si ji nikam neukládá

### 5. Falešná tiskárna a ladění

**5.1 Falešná tiskárna**
- Za předpokladu, že běží falešná tiskárna (`-fakePrinter on`)
- Pak odpovídá na `10 FF 13` uloženým časem vypnutí (výchozí 5 min) a na `10 FF 12 HI LO` odpovědí `OK` a hodnotu si uloží
- A nový parametr `autoOff` v `stitky://fake?autoOff=…` nastaví hodnotu (minuty, např. `15`), takže jde vyzkoušet scénář 4.2

**5.2 Selhání zápisu na falešné tiskárně**
- Za předpokladu, že je falešná tiskárna ve stavu „neodpovídá“ (dnešní parametr)
- Když změním čas vypnutí
- Pak nastane scénář 4.4

**5.3 Dokumentace**
- Pak `docs/DEBUGGING.md` obsahuje:
  - nový parametr `autoOff` v tabulce falešné tiskárny,
  - řádky `autoOff …` a `autoOff set …` ve výpisu,
  - v oddílu „Baterie a automatické vypnutí“ místo věty „aplikace ho nepoužívá“ odkaz na toto zadání a zjištění o MAC adrese.

---

## Postup

1. Mockup sekce „Tiskárna“ v prohlížeči: připojeno, nepřipojeno, otevřené menu, zápis, chyba.
2. Plán a implementace odvozené z tohoto dokumentu.
3. Ověření na simulátoru s falešnou tiskárnou, potom zápis na skutečné tiskárně (zápis `10 FF 12` zatím nikdo nezkoušel).
