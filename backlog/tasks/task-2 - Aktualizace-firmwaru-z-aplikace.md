---
id: TASK-2
title: Aktualizace firmwaru z aplikace
status: To Do
assignee: []
created_date: '2026-11-27T11:23:08Z'
labels:
  - firmware
dependencies:
  - TASK-1
documentation:
  - docs/research/2026-11-23-firmware-update.md
  - docs/PROTOCOL.md
ordinal: 2000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Cíl v2: úplně se zbavit oficiální aplikace. Dělat jen, pokud průzkum vyjde – zatím server pro D11s žádný firmware nenabízí. Protokol aktualizace popsaný v 0xMH (docs/PROTOCOL.md) je netestovaný a chybí v něm výpočet kontrolního součtu.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Aktualizace se nespustí při baterii pod 50 %
- [ ] #2 Před zápisem uživatel aktualizaci potvrdí
- [ ] #3 Po restartu tiskárny aplikace ověří novou verzi firmwaru
<!-- AC:END -->
