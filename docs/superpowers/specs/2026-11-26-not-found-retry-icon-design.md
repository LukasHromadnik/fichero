# Kapsle „Tiskárna nenalezena“ s ikonkou znovu — zadání

> Tento dokument je jediný zdroj pravdy pro tuto funkci. Plán, testy i implementace se odvozují z něj. Co tu není, není součástí funkce.

## Účel

Kapsle `● Tiskárna nenalezena · zkusit znovu` se na iPhonu nevejde na řádek a konec se zkracuje na „…“. Text „· zkusit znovu“ nahradí ikonka, takže se celý stav vejde a pořád je zřejmé, že klepnutím se dá hledat znovu.

## Vztah k zadání stavové kapsle

Zadání `2026-11-25-status-pill-design.md` stav „nenalezena“ ponechalo mimo rozsah. Tento dokument mění jen tento jeden stav, ostatní stavy kapsle zůstávají beze změny.

## Mimo rozsah

- Ostatní stavy kapsle (hledám, připojuji, připojeno, Bluetooth vypnutý, bez přístupu).
- Logika `session.retry()` a co se děje po klepnutí.
- Animace ikonky (otáčení při klepnutí apod.).
- Tlačítko historie a další prvky v horním řádku.

## Zvolené řešení (Approaches)

1. **A – Ikonka uvnitř kapsle (zvoleno).** `● Tiskárna nenalezena ↻`, klepnout se dá dál na celou kapsli. Nejmenší změna, chování zůstává, velká plocha na klepnutí a ladí s ikonkami baterie a štítků v připojeném stavu. Vyhrála, protože ušetří nejvíc místa a nic nemění.
2. **B – Samostatné kulaté tlačítko vedle kapsle.** Je zjevnější, že jde o tlačítko, ale vlastní pozadí a mezera zaberou víc místa a vedle tlačítka historie by stálo další kulaté tlačítko se šipkou.
3. **C – Zkrácený text „Nenalezena“ + ikonka.** Nejvíc místa, ale bez slova „Tiskárna“ není jasné, co nebylo nalezeno.

---

## Scénáře

Klíčová slova: **Za předpokladu** (výchozí stav), **Když** (akce), **Pak** (očekávaný výsledek), **A** (pokračování).

### 1. Podoba

**1.1 Tiskárna nenalezena**
- Za předpokladu, že aplikace tiskárnu nenašla
- Pak kapsle ukazuje `● Tiskárna nenalezena ↻`
- A tečka je oranžová (systémová `orange`), jako dnes
- A text „Tiskárna nenalezena“ je tučný v akcentové barvě, jako dnes (celá kapsle je tlačítko a přebírá jeho barvu)
- A ikonka je SF Symbol `arrow.clockwise` v akcentové barvě aplikace, vpravo od textu
- A text „· zkusit znovu“ se už nezobrazuje

**1.2 Vejde se na iPhonu**
- Za předpokladu, že je zobrazena kapsle „Tiskárna nenalezena“ na iPhonu 15 Pro s výchozí velikostí písma
- Pak se celý text i ikonka vejdou na jeden řádek bez zkrácení na „…“

### 2. Ovládání

**2.1 Klepnutí na kapsli**
- Za předpokladu, že kapsle ukazuje „Tiskárna nenalezena“
- Když uživatel klepne kamkoli na kapsli (na text i na ikonku)
- Pak aplikace začne hledat tiskárnu znovu (`session.retry()`), jako dnes
- A kapsle přejde do stavu „Hledám tiskárnu…“

**2.2 VoiceOver**
- Za předpokladu, že je zapnutý VoiceOver a kapsle ukazuje „Tiskárna nenalezena“
- Když se na kapsli přesune fokus
- Pak VoiceOver přečte „Tiskárna nenalezena, zkusit znovu“ a označí ji jako tlačítko
- A ikonku nečte zvlášť
