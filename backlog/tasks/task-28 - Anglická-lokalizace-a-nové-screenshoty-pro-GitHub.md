---
id: TASK-28
title: Anglická lokalizace a nové screenshoty pro GitHub
status: Done
assignee:
  - '@claude'
created_date: '2026-12-23T12:23:40Z'
updated_date: '2026-12-23T14:08:40Z'
field_updated_at:
  status: '2026-12-23T14:08:40.926Z'
  assignee: '2026-12-23T12:28:19.025Z'
  content: '2026-12-23T14:08:40.926Z'
labels:
  - funkce
dependencies: []
documentation:
  - docs/superpowers/specs/2026-12-23-english-localization-design.md
  - docs/superpowers/plans/2026-12-23-english-localization.md
ordinal: 28000
workflow_history:
  - at: '2026-12-23T12:23:42Z'
    status: To Do
  - at: '2026-12-23T12:28:19Z'
    from: To Do
    status: In Progress
  - at: '2026-12-23T14:08:40Z'
    from: In Progress
    status: Done
    checked: {ac: [1, 2, 3]}
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Projekt je veřejný na GitHubu, ale aplikace i screenshoty jsou jen česky, takže jim návštěvník bez češtiny nerozumí. Autor chce češtinu zachovat pro sebe.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Aplikace je česky na českém telefonu a anglicky na všech ostatních
- [x] #2 České texty zůstanou beze změny
- [x] #3 README ukazuje anglické screenshoty podle zadání
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Viz docs/superpowers/plans/2026-12-23-english-localization.md
<!-- SECTION:PLAN:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Aplikace je anglicky i česky, jiné jazyky přejdou na angličtinu. README má anglické screenshoty; snímek Nastavení ukazuje konec obrazovky podle 4.6. Falešná tiskárna umí parametry name a serial. Testy 239/239, záložky a chybové stavy ověřené na simulátoru.
<!-- SECTION:FINAL_SUMMARY:END -->
