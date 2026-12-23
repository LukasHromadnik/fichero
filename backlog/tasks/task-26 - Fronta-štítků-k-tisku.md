---
id: TASK-26
title: Fronta štítků k tisku
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-21T16:17:09Z'
updated_date: '2026-12-23T10:25:31Z'
labels:
  - funkce
dependencies: []
documentation:
  - docs/superpowers/specs/2026-12-23-label-queue-design.md
  - docs/superpowers/plans/2026-12-23-label-queue.md
ordinal: 26000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Štítky chci vytvářet, i když nejsem u tiskárny (třeba na cestě nebo na iPadu v jiné místnosti). Když pak přijdu k tiskárně, vytisknu všechny štítky z fronty jedním tlačítkem. Samotné připojení tiskárny tisk nespustí. Fronta je společná pro iPhone a iPad přes CloudKit, stejně jako ostatní synchronizovaná data.

Souvisí s TASK-12 (dávka různých štítků najednou). Nový typ záznamu pro frontu se musí přidat do nasazení CloudKit schématu do produkce (TASK-24).

Přehřátí: v původní aplikaci (Fichero 1.1.18, Flutter) nic o přehřívání není: žádná hláška v překladech a žádná pauza mezi štítky. Naše aplikace už čte bit přehřátí ze stavu tiskárny (0x10/0x40, viz Commands.swift) a tisk při něm odmítne. Při tisku celé fronty se tiskárna může přehřát uprostřed.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Bez připojené tiskárny jde štítek přidat do fronty místo tisku
- [ ] #2 Fronta přežije zavření a nové spuštění aplikace
- [ ] #3 Připojení tiskárny samo nic nevytiskne, fronta se tiskne až tlačítkem
- [ ] #4 Tlačítko vytiskne všechny štítky z fronty a vytištěné z fronty zmizí
- [ ] #5 Štítek ve frontě jde smazat
- [ ] #6 Když se tiskárna během fronty přehřeje nebo dojde papír, tisk se zastaví, nevytištěné štítky zůstanou ve frontě a jde pokračovat
- [ ] #7 Štítek přidaný do fronty na iPhonu se objeví ve frontě na iPadu a naopak
- [ ] #8 Štítek vytištěný nebo smazaný na jednom zařízení zmizí z fronty i na druhém
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Viz docs/superpowers/plans/2026-12-23-label-queue.md: 1. úložiště, 2. tisk fronty, 3. obrazovky, 4. ověření na simulátoru
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Zadání schváleno v Plannotatoru 2026-12-23. Mockup: https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5 stavy 67-95, čeká na schválení.

Implementováno ve větvi label-queue: QueueStore, QueuePrinter, dávka v PrinterSession, záložka Fronta. Ověřeno testy a na simulátoru s falešnou tiskárnou. Na zařízení zbývá: sync iPhone/iPad a dotištění po zamknutí displeje.
<!-- SECTION:NOTES:END -->
