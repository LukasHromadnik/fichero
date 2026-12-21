---
id: TASK-26
title: Fronta štítků k tisku
status: To Do
assignee: []
created_date: '2026-12-21T16:17:09Z'
updated_date: '2026-12-21T16:22:03Z'
labels:
  - funkce
dependencies: []
ordinal: 26000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Štítky chci vytvářet, i když nejsem u tiskárny (třeba na cestě nebo na iPadu v jiné místnosti). Když pak přijdu k tiskárně, vytisknu všechny štítky z fronty jedním tlačítkem. Samotné připojení tiskárny tisk nespustí.

Souvisí s TASK-12 (dávka různých štítků najednou) a s TASK-24 (CloudKit), pokud se fronta má synchronizovat mezi zařízeními.

Přehřátí: v původní aplikaci (Fichero 1.1.18, Flutter) nic o přehřívání není: žádná hláška v překladech a žádná pauza mezi štítky. Naše aplikace už čte bit přehřátí ze stavu tiskárny (0x10/0x40, viz Commands.swift) a tisk při něm odmítne. Při tisku celé fronty se tiskárna může přehřát uprostřed.

Otevřená otázka na spec (gwt-spec): synchronizovat frontu mezi iPhonem a iPadem?
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Bez připojené tiskárny jde štítek přidat do fronty místo tisku
- [ ] #2 Fronta přežije zavření a nové spuštění aplikace
- [ ] #3 Připojení tiskárny samo nic nevytiskne, fronta se tiskne až tlačítkem
- [ ] #4 Tlačítko vytiskne všechny štítky z fronty a vytištěné z fronty zmizí
- [ ] #5 Štítek ve frontě jde smazat
- [ ] #6 Když se tiskárna během fronty přehřeje nebo dojde papír, tisk se zastaví, nevytištěné štítky zůstanou ve frontě a jde pokračovat
<!-- AC:END -->
