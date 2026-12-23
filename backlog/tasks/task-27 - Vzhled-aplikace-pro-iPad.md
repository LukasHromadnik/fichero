---
id: TASK-27
title: Vzhled aplikace pro iPad
status: To Do
assignee: []
created_date: '2026-12-23T11:24:24Z'
labels:
  - funkce
dependencies: []
ordinal: 27000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Aplikace je nastavená jen pro iPhone (TARGETED_DEVICE_FAMILY 1, pouze na výšku), takže na iPadu běží v režimu kompatibility jako iPhone aplikace a nevyužívá displej. iPad mini 6 se přitom používá k psaní štítků do fronty (TASK-26), když tiskárna není po ruce.

Konkrétní rozložení (např. editor vedle fronty), otáčení a práce ve více oknech nejsou rozhodnuté, patří do zadání podle skillu gwt-spec a do mockupu všech stavů. Souvisí s TASK-23 (skutečná velikost náhledu na 326ppi modelech).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Na iPadu aplikace běží nativně přes celý displej, ne v režimu kompatibility pro iPhone
- [ ] #2 Záložky Tisk, Fronta, Historie a Nastavení mají rozložení přizpůsobené šířce iPadu podle schváleného mockupu
- [ ] #3 Chování na výšku i na šířku odpovídá schválenému zadání
- [ ] #4 Vzhled a chování na iPhonu se nezmění
<!-- AC:END -->
