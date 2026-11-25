# Pravidla projektu

## Postup u nové funkce (má přednost před skillem `superpowers:brainstorming`)

Brainstorming skill se použije, ale jeho výstupem je **zadání ve tvaru given-when-then schválené v Plannotatoru**, ne design doc a otázky v chatu.

1. **Průzkum** – projít kód, související zadání a plány.
2. **Otázky v chatu** – nejvýš jedna, a jen když bez odpovědi nejde zadání vůbec napsat. Všechny ostatní otevřené věci jdou do zadání jako bloky `:::question`.
3. **Zadání** – česky, scénáře *Za předpokladu / Když / Pak / A*, soubor `docs/superpowers/specs/YYYY-MM-DD-<téma>-design.md`. Obsahuje oddíly Účel, Mimo rozsah, Zvolené řešení (Approaches: 2–3 varianty, doporučená označená) a Scénáře. Navržené hodnoty (hranice, barvy, texty) se píšou rovnou do scénářů jako návrh.
4. **Schválení** – otevřít zadání nástrojem plannotator (`annotate`, `gate: true`), zapracovat anotace, opakovat do schválení. Pak commit.
5. **Zadání je pravda** – plán, testy i kód se odvozují z něj. Při rozporu (mockup, implementace) se opraví zadání.
6. **Mockup** – po schválení zadání mockup všech stavů v prohlížeči (pokud jde o UI).
7. **Plán** – `superpowers:writing-plans` až po schválení zadání.
