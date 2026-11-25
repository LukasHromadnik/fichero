# Počítadlo štítků — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

## Účel

Vědět, kolik štítků zbývá v roli vložené v tiskárně, aby role nedošla nečekaně. Aplikace počítá úspěšné tisky a odečítá je od počtu štítků, který uživatel zadá při vložení nové role.

## Pojmy

- **Tiskárna** — fyzická tiskárna rozpoznaná podle **sériového čísla** (např. `D263W172621686`). Bluetooth identifikátor nelze použít, protože iOS ho přiděluje každému zařízení jinak.
- **Role** — záznam „do tiskárny X byla vložena role s N štítky v čase T“. Platná je vždy nejnovější role dané tiskárny.
- **Celkem** — počet štítků v platné roli, jak ho zadal uživatel.
- **Použito** — součet úspěšných tisků na platnou roli ze všech zařízení uživatele.
- **Zbývá** — Celkem − Použito. Může být záporné.
- **Zařízení** — iPhone nebo iPad uživatele se stejným iCloud účtem.

## Mimo rozsah

- Historie rolí a statistiky spotřeby.
- Odhad, na kolik dní role vystačí.
- Notifikace (push / lokální) o docházející roli.
- Upozornění na hlavní obrazovce mimo stavovou kapsli (scénáře 6).
- Blokování tisku podle počítadla.
- Ruční úprava čísla „Použito“ (jediný zásah uživatele je založení nové role).

## Zvolené řešení (Approaches)

Zvažované varianty:

1. **Počet za každé zařízení (zvoleno).** Role `{tiskárna, celkem, založena}` + pro každé zařízení vlastní záznam „na tuto roli jsem vytiskl N“. Každé zařízení zapisuje jen do svého záznamu, takže při synchronizaci přes iCloud se žádný tisk neztratí, ani když se tiskne offline z obou zařízení.
2. **Jeden sdílený záznam „použito“.** Nejjednodušší, ale iCloud při souběžných změnách nechá platit poslední zápis a tisky se ztrácejí.
3. **Počítat z historie tisků.** Nejde, historie slučuje stejné texty. Vyžadovalo by nový log všech tisků, který neomezeně roste.

Data se ukládají přes SwiftData + CloudKit (stejně jako historie): nové atributy s výchozí hodnotou, bez unikátních omezení.

---

## Scénáře

Klíčová slova: **Za předpokladu** (výchozí stav), **Když** (akce), **Pak** (očekávaný výsledek), **A** (pokračování).

### 1. Rozpoznání tiskárny

**1.1 Sériové číslo se zapamatuje po připojení**
- Za předpokladu, že se aplikace připojí k tiskárně
- Když tiskárna odpoví na dotaz na sériové číslo (`10 FF 20 F2`)
- Pak aplikace použije toto sériové číslo jako identitu tiskárny pro počítadlo
- A zapamatuje si ho u zapamatované tiskárny, aby ho znala i bez připojení

**1.2 Tiskárna sériové číslo nevrátí**
- Za předpokladu, že tiskárna na dotaz neodpoví nebo vrátí prázdný text
- Když aplikace potřebuje identitu tiskárny
- Pak použije dříve zapamatované sériové číslo této tiskárny
- A pokud žádné nemá, použije název tiskárny (např. `FICHERO_5836_BLE`)

**1.3 Stejná tiskárna na dvou zařízeních**
- Za předpokladu, že iPhone i iPad se připojují ke stejné tiskárně
- Když se podívám do Nastavení na kterémkoli z nich
- Pak vidím stejnou roli a stejné číslo (po synchronizaci iCloudu)

**1.4 Dvě různé tiskárny**
- Za předpokladu, že mám dvě tiskárny s různým sériovým číslem
- Když přepnu na druhou tiskárnu (Zapomenout tiskárnu → připojit jinou)
- Pak počítadlo ukazuje roli druhé tiskárny
- A role první tiskárny zůstane uložená a zobrazí se znovu, až se k ní připojím

**1.5 Zapomenutí tiskárny**
- Za předpokladu, že tiskárna má nastavenou roli
- Když klepnu na „Zapomenout tiskárnu“
- Pak se role ani počty nesmažou
- A po opětovném připojení téže tiskárny se počítadlo zobrazí se stejnými hodnotami

### 2. Co se počítá

**2.1 Úspěšný tisk z hlavní obrazovky**
- Za předpokladu, že tiskárna má platnou roli se stavem Zbývá 87
- Když úspěšně vytisknu štítek
- Pak je Zbývá 86

**2.2 Testovací vzor**
- Za předpokladu, že tiskárna má platnou roli
- Když úspěšně vytisknu testovací vzor v Nastavení
- Pak se Zbývá sníží o 1 (vzor spotřebuje štítek)

**2.3 Simulovaný tisk**
- Za předpokladu, že je zapnuté „Simulovat tisk“
- Když „vytisknu“ štítek nebo testovací vzor
- Pak se Zbývá nezmění

**2.4 Neúspěšný tisk**
- Za předpokladu, že tisk skončí chybou (otevřené víko, došel papír, odpojení, odmítnutí)
- Když se chyba zobrazí
- Pak se Zbývá nezmění

**2.5 Tisk bez nastavené role**
- Za předpokladu, že tiskárna nemá žádnou roli
- Když úspěšně vytisknu štítek
- Pak se nic nezapočítá
- A tisk proběhne normálně

**2.6 Tisk při nulovém nebo záporném stavu**
- Za předpokladu, že Zbývá je 0
- Když vytisknu štítek
- Pak tisk proběhne normálně (počítadlo tisk nikdy neblokuje)
- A Zbývá je −1

**2.7 Tisk offline**
- Za předpokladu, že zařízení nemá internet
- Když vytisknu 5 štítků
- Pak se Zbývá na tomto zařízení hned sníží o 5
- A po obnovení připojení se změna promítne na druhé zařízení

**2.8 Souběžný tisk ze dvou zařízení**
- Za předpokladu, že platná role má Zbývá 50 a obě zařízení jsou offline
- Když z iPadu vytisknu 5 štítků a z iPhonu 3 štítky
- A obě zařízení se znovu připojí k internetu
- Pak obě zařízení po synchronizaci ukazují Zbývá 42

**2.9 Tisk těsně po připojení**
- Za předpokladu, že se tiskárna právě připojila a sériové číslo ještě není přečtené
- Když úspěšně vytisknu štítek
- Pak se tisk započítá k tiskárně podle pravidla 1.2

### 3. Zobrazení v Nastavení

**3.1 Umístění**
- Za předpokladu, že aplikace zná tiskárnu (připojenou, nebo zapamatovanou)
- Když otevřu Nastavení
- Pak v sekci „Tiskárna“ vidím řádek „Štítky“ s hodnotou `Zbývá / Celkem` (např. `87 / 120`)
- A pod ním tlačítko „Nová role…“

**3.2 Odpojená tiskárna**
- Za předpokladu, že zapamatovaná tiskárna není připojená
- Když otevřu Nastavení
- Pak vidím počítadlo poslední známé tiskárny
- A tlačítko „Nová role…“ (případně „Nastavit roli…“) je neaktivní
- A pod sekcí je vysvětlení, že novou roli lze nastavit jen s připojenou tiskárnou

**3.3 Žádná zapamatovaná tiskárna**
- Za předpokladu, že aplikace nezná žádnou tiskárnu
- Když otevřu Nastavení
- Pak se řádek „Štítky“ ani tlačítko „Nová role…“ nezobrazí

**3.4 Tiskárna bez role**
- Za předpokladu, že tiskárna nemá žádnou roli
- Když otevřu Nastavení
- Pak místo čísla vidím tlačítko „Nastavit roli…“
- A to otevře stejný dialog jako „Nová role…“

**3.5 Živá aktualizace**
- Za předpokladu, že mám otevřené Nastavení
- Když se dokončí tisk (např. testovací vzor) nebo dorazí změna z druhého zařízení
- Pak se číslo aktualizuje bez zavření a otevření Nastavení

### 4. Barvy

Pravidla se vyhodnocují shora, platí první, které sedí:

| Stav | Barva |
|---|---|
| Zbývá < 10 **nebo** Zbývá < 10 % z Celkem (včetně 0 a záporných) | červená |
| Zbývá ≤ 25 % z Celkem | oranžová |
| jinak | výchozí barva textu (jako „Celkem“) |

**4.1 Dostatek štítků**
- Za předpokladu, že Celkem je 120 a Zbývá 87
- Pak je celé `87 / 120` ve výchozí barvě textu

**4.2 Docházejí**
- Za předpokladu, že Celkem je 120 a Zbývá 30
- Pak je číslo oranžové

**4.3 Skoro prázdno**
- Za předpokladu, že Celkem je 120 a Zbývá 11
- Pak je číslo červené

**4.4 Malá role**
- Za předpokladu, že Celkem je 40 a Zbývá 9
- Pak je číslo červené (méně než 10 kusů, i když je to víc než 10 %)

**4.5 Záporný stav**
- Za předpokladu, že Celkem je 120 a Zbývá −3
- Pak vidím `−3 / 120` červeně (se skutečným znakem minus `−`)

**4.6 Tmavý režim**
- Za předpokladu, že je zapnutý tmavý režim
- Pak jsou barvy čitelné (systémová barva textu, systémové `orange` / `red`)

### 5. Dialog Nová role

**5.1 Otevření s předvyplněním**
- Za předpokladu, že tiskárna má roli s Celkem 120
- A tiskárna je připojená
- Když klepnu na „Nová role…“
- Pak se otevře dialog „Nová role“ s číselným polem předvyplněným `120`
- A s tlačítky „Zrušit“ a „Uložit“

**5.2 První role**
- Za předpokladu, že tiskárna ještě žádnou roli neměla
- Když klepnu na „Nastavit roli…“
- Pak je pole prázdné a „Uložit“ je neaktivní

**5.3 Uložení**
- Za předpokladu, že dialog je otevřený a v poli je `150`
- Když klepnu na „Uložit“
- Pak se založí nová role s Celkem 150 a Použito 0
- A Nastavení ukazuje `150 / 150` ve výchozí barvě textu
- A druhé zařízení po synchronizaci ukazuje totéž

**5.4 Zrušení**
- Za předpokladu, že dialog je otevřený
- Když klepnu na „Zrušit“
- Pak se nic nezmění

**5.5 Neplatná hodnota**
- Za předpokladu, že dialog je otevřený
- Když je pole prázdné, obsahuje 0, nebo číslo větší než 9999
- Pak je „Uložit“ neaktivní
- A do pole nejde napsat nic jiného než číslice (numerická klávesnice)

**5.6 Tisky po založení role**
- Za předpokladu, že stará role měla Použito 100
- Když založím novou roli s Celkem 120
- Pak nová role začíná na Zbývá 120
- A tisky započítané na starou roli se do nové nepromítnou

**5.7 Souběžné založení role na dvou zařízeních**
- Za předpokladu, že na iPhonu i iPadu založím novou roli dřív, než se synchronizují
- Když se synchronizace dokončí
- Pak obě zařízení ukazují tu roli, která byla založena později
- A tisky započítané na dřívější z obou nových rolí se ztratí (přijatelné, situace je vzácná)

### 6. Stavová kapsle na hlavní obrazovce

Kapsle dnes v připojeném stavu ukazuje `● FICHERO_5836  87 %` (název a baterie).

**6.1 Dostatek štítků**
- Za předpokladu, že připojená tiskárna má roli v pásmu výchozí barvy (scénář 4)
- Pak kapsle počet štítků neukazuje

**6.2 Docházejí**
- Za předpokladu, že připojená tiskárna má Celkem 120 a Zbývá 30
- Pak kapsle za baterií ukazuje `· 30 štítků` oranžově

**6.3 Skoro prázdno**
- Za předpokladu, že připojená tiskárna má Celkem 120 a Zbývá 3
- Pak kapsle ukazuje `· 3 štítky` červeně

**6.4 Nula a záporný stav**
- Za předpokladu, že Zbývá je 0 nebo záporné (např. −3)
- Pak kapsle ukazuje `· 0 štítků` červeně
- A skutečné záporné číslo je vidět jen v Nastavení (scénář 4.5)

**6.5 Skloňování**
- Pak se používá 0 → `0 štítků`, 1 → `1 štítek`, 2–4 → `2 štítky`, 5 a víc → `5 štítků`

**6.6 Bez role nebo bez připojení**
- Za předpokladu, že připojená tiskárna nemá roli, nebo tiskárna není připojená
- Pak kapsle počet štítků neukazuje

**6.7 Aktualizace po tisku**
- Za předpokladu, že Zbývá je 31 z 120 (výchozí barva)
- Když vytisknu štítek
- Pak se v kapsli objeví `· 30 štítků` oranžově

### 7. Ladění

**7.1 Výpis do konzole**
- Za předpokladu, že se tisk započítá nebo se založí role
- Pak se do konzole zapíše řádek s prefixem `[STITKY]` (např. `counter D263W172621686 roll 120 used 34`)
- A řádek se doplní do tabulky v `docs/DEBUGGING.md`

**7.2 Chyba ukládání**
- Za předpokladu, že se zápis počítadla nepodaří
- Pak se chyba vypíše do konzole s prefixem `[STITKY]`
- A tisk se tím nezablokuje ani neoznačí jako neúspěšný

---

## Postup

1. Po schválení tohoto zadání udělám mockupy všech stavů z oddílů 3–6 v prohlížeči a ukážu je uživateli.
2. Mockupy jsou ilustrace tohoto zadání; když se od něj liší, platí zadání (případný rozpor se opraví v zadání).
3. Pak plán a implementace odvozené z tohoto dokumentu.
