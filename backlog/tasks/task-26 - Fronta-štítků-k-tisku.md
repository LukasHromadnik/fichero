---
id: TASK-26
title: Fronta štítků k tisku
status: Done
assignee:
  - '@claude'
created_date: '2026-12-21T16:17:09Z'
updated_date: '2026-12-23T11:24:24Z'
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
- [x] #1 Bez připojené tiskárny jde štítek přidat do fronty místo tisku
- [x] #2 Fronta přežije zavření a nové spuštění aplikace
- [x] #3 Připojení tiskárny samo nic nevytiskne, fronta se tiskne až tlačítkem
- [x] #4 Tlačítko vytiskne všechny štítky z fronty a vytištěné z fronty zmizí
- [x] #5 Štítek ve frontě jde smazat
- [x] #6 Když se tiskárna během fronty přehřeje nebo dojde papír, tisk se zastaví, nevytištěné štítky zůstanou ve frontě a jde pokračovat
- [x] #7 Štítek přidaný do fronty na iPhonu se objeví ve frontě na iPadu a naopak
- [x] #8 Štítek vytištěný nebo smazaný na jednom zařízení zmizí z fronty i na druhém
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Viz docs/superpowers/plans/2026-12-23-label-queue.md: 1. úložiště, 2. tisk fronty, 3. obrazovky, 4. ověření na simulátoru
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Zadání schváleno v Plannotatoru 2026-12-23. Mockup: https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5 stavy 67-95, čeká na schválení.

Implementováno ve větvi label-queue: QueueStore, QueuePrinter, dávka v PrinterSession, záložka Fronta. Ověřeno testy a na simulátoru s falešnou tiskárnou. Na zařízení zbývá: sync iPhone/iPad a dotištění po zamknutí displeje.

Mockup schválen 2026-12-23. Revize našla a opravila chybu: přepnutí Simulovat tisk během tisku fronty odebíralo nevytištěné štítky (6ac092b). Sada 230/230. Kritéria 7 a 8 čekají na ověření na iPhonu a iPadu.
Odložené drobnosti: VoiceOver čte číslo záložky jako hodnotu tlačítek ve Frontě; obnovení stavu po připojení může smazat chybu právě spuštěného tisku; přepočet náhledů u dlouhé fronty (neměřeno); vibrace na konci fronty po Zastavit u posledního štítku nebo z jiné záložky; text u Simulovat tisk v Nastavení neplatí pro frontu; chybí test odpojení mezi štítky přes QueuePrinter.

Ověřeno na iPhonu 15 Pro se skutečnou tiskárnou 2026-12-23: fronta se vytiskla. Nepotvrzeno: zamknutí displeje během tisku a sync s iPadem.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Záložka Fronta: štítky se přidají i bez tiskárny a vytisknou jedním tlačítkem, fronta je společná pro iPhone a iPad. Z fronty zmizí jen štítek potvrzený tiskárnou nebo smazaný uživatelem.
Ověřeno: 231 testů, simulátor s falešnou tiskárnou, skutečná tiskárna z iPhonu 15 Pro, sync s iPadem mini 6 (potvrzeno uživatelem 2026-12-23).
Nepotvrzeno: dotištění štítku po zamknutí displeje. Odložené drobnosti jsou v poznámkách. Produkční CloudKit schéma řeší TASK-24.
<!-- SECTION:FINAL_SUMMARY:END -->
