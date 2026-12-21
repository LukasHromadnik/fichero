---
id: TASK-26
title: Fronta štítků k tisku
status: To Do
assignee: []
created_date: '2026-12-21T16:17:09Z'
labels:
  - funkce
dependencies: []
ordinal: 26000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Štítky chci vytvářet, i když nejsem u tiskárny (třeba na cestě nebo na iPadu v jiné místnosti). Když pak přijdu k tiskárně a připojím se, vytisknou se všechny štítky z fronty.

Souvisí s TASK-12 (dávka různých štítků najednou) a s TASK-24 (CloudKit), pokud se fronta má synchronizovat mezi zařízeními.

Přehřátí: v původní aplikaci (Fichero 1.1.18, Flutter) nic o přehřívání není: žádná hláška v překladech a žádná pauza mezi štítky. Naše aplikace už čte bit přehřátí ze stavu tiskárny (0x10/0x40, viz Commands.swift) a tisk při něm odmítne. Při tisku celé fronty se tiskárna může přehřát uprostřed.

Otevřené otázky na spec (gwt-spec): tisknout frontu samo po připojení, nebo až po potvrzení? Synchronizovat frontu mezi iPhonem a iPadem?
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Bez připojené tiskárny jde štítek přidat do fronty místo tisku
- [ ] #2 Fronta přežije zavření a nové spuštění aplikace
- [ ] #3 Po připojení tiskárny se vytisknou všechny štítky z fronty a vytištěné z fronty zmizí
- [ ] #4 Štítek ve frontě jde smazat
- [ ] #5 Když se tiskárna během fronty přehřeje nebo dojde papír, tisk se zastaví, nevytištěné štítky zůstanou ve frontě a jde pokračovat
<!-- AC:END -->
