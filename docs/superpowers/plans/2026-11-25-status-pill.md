# Stavová kapsle – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

> **Do not start before the label counter (`feature/label-counter`, plan `2026-11-25-label-counter.md`) is finished and verified on the device.** The author asked to wait for it.

**Goal:** In the connected state the status pill shows only the printer name plus at most two coloured icons (battery, labels), and only when the value is known and in a warning band.

**Architecture:** A pure `BatteryBadge` rule and a pure accessibility-label builder live in `StatusText.swift` and are unit-tested. `StatusPill` (`MainView.swift`) maps `BatteryBadge` and the existing `CounterLevel` to SF Symbols and system colours. The old battery text and the counter's pill text are removed.

**Tech Stack:** Swift 5, SwiftUI, SF Symbols, XCTest, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-11-25-status-pill-design.md` (Czech given-when-then; numbers such as "2.4" refer to it). It replaces section 6 of `2026-11-25-label-counter-design.md`; the counter's colour bands (section 4, `CounterLevel.of`) stay unchanged.

## Global Constraints

- iOS 17.0, iPhone only, Swift 5 language mode, no new dependencies.
- Battery rules, first match wins: charging → `battery.100percent.bolt` `.blue`; `percent <= 10` → `battery.0percent` `.red`; `percent <= 20` → `battery.25percent` `.orange`; else no icon. Unknown percent and not charging → no icon. Charging shows even with unknown percent.
- Labels: `CounterLevel.critical` → `tag.fill` `.red`; `.low` → `tag.fill` `.orange`; `.normal` or no status → no icon.
- Order: dot, name, battery icon, labels icon. Pill keeps `.lineLimit(1)`. Icons are `Image(systemName:)` inside the pill's `.subheadline` font, so they scale with Dynamic Type (4.3).
- Only the `.ready` state changes; other pill states stay exactly as they are.
- After adding/removing Swift files run `xcodegen generate`. Tests: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 17' -quiet`.

## Review Focus

1. Charging with battery not yet read (`battery == nil`, `charging == true`) → blue icon shows (2.4, 1.3). Test in Task 1.
2. Exact boundaries 10 / 11 / 20 / 21 % → red / orange / orange / none. Test in Task 1.
3. Charging at 5 % → blue, not red (charging wins). Test in Task 1.
4. Negative remaining labels (−3) in VoiceOver → spoken as „zbývá 0“, never a minus. Test in Task 1.
5. Accessibility text size on a 6.1" iPhone: the pill must stay on one line. Checked on the device in Task 3.

---

### Task 1: Badge rules and VoiceOver text

**Files:**
- Modify: `Stitky/Core/StatusText.swift`
- Modify: `Stitky/Counter/LabelCounter.swift` (remove `CounterText.pill`)
- Test: `StitkyTests/StatusTextTests.swift`, `StitkyTests/LabelCounterTests.swift` (remove `testPillText`)

**Interfaces:**
- Consumes: `CounterStatus`, `CounterLevel` (`Stitky/Counter/LabelCounter.swift`).
- Produces:
  - `enum BatteryBadge: Equatable { case charging, low, critical; static func of(percent: Int?, charging: Bool) -> BatteryBadge? }`
  - `StatusText.pillAccessibility(name: String, percent: Int?, battery: BatteryBadge?, labels: CounterStatus?) -> String`

- [ ] **Step 1: Write failing tests** in `StatusTextTests`, replacing `testBatteryText`:
  - `testBatteryBadge`: `(80,false)→nil`, `(21,false)→nil`, `(20,false)→.low`, `(11,false)→.low`, `(10,false)→.critical`, `(0,false)→.critical`, `(nil,false)→nil`, `(5,true)→.charging`, `(80,true)→.charging`, `(nil,true)→.charging`.
  - `testPillAccessibility`:
    - `(name:"FICHERO_5836", percent:80, battery:nil, labels:CounterStatus(87,120))` → `"FICHERO_5836"`
    - `(…, percent:12, battery:.low, labels:CounterStatus(30,120))` → `"FICHERO_5836, slabá baterie 12 %, docházejí štítky, zbývá 30"`
    - `(…, percent:8, battery:.critical, labels:nil)` → `"FICHERO_5836, slabá baterie 8 %"`
    - `(…, percent:80, battery:.charging, labels:nil)` → `"FICHERO_5836, nabíjí se, 80 %"`
    - `(…, percent:nil, battery:.charging, labels:nil)` → `"FICHERO_5836, nabíjí se"`
    - `(…, percent:80, battery:nil, labels:CounterStatus(-3,120))` → `"FICHERO_5836, docházejí štítky, zbývá 0"`
- [ ] **Step 2:** Run tests, expect FAIL (`BatteryBadge` undefined).
- [ ] **Step 3: Implement.** Add `BatteryBadge` next to `StatusText`. `pillAccessibility` joins with `", "`: name; battery part (`.low`/`.critical` → `"slabá baterie \(p) %"`, `.charging` → `"nabíjí se"` plus `", \(p) %"` when known); labels part only when `level != .normal` → `"docházejí štítky, zbývá \(max(0, remaining))"`. Remove `StatusText.battery(percent:charging:)`, `lowBatteryThreshold`, `CounterText.pill` and `testPillText` (pill text is replaced by the icon, spec section 6 of the counter is superseded).
- [ ] **Step 4:** Run the full suite, expect PASS (build fails only if something still calls the removed functions – that is `MainView`, fixed in Task 2; if so, do Task 2 Step 1 before running).
- [ ] **Step 5: Commit** `feat: battery badge rules and pill accessibility text`.

### Task 2: Icons in the pill

**Files:**
- Modify: `Stitky/UI/MainView.swift` (`StatusPill`, `case .ready`)

**Interfaces:**
- Consumes: Task 1 (`BatteryBadge.of`, `StatusText.pillAccessibility`), `LabelCounter.status`, `session.counterKey`, `session.battery`, `session.charging`.

- [ ] **Step 1:** In `case .ready`, replace the battery `Text` and the `· N štítků` `Text` with: `if let b = BatteryBadge.of(percent: session.battery, charging: session.charging) { Image(systemName:).foregroundStyle(...) }` per Global Constraints, then `if let s = status, s.level != .normal { Image(systemName: "tag.fill").foregroundStyle(s.level == .critical ? .red : .orange) }`. Compute `status` once from `counterKey`. On the pill content add `.accessibilityElement(children: .ignore).accessibilityLabel(StatusText.pillAccessibility(name: StatusText.displayName(name), percent: session.battery, battery: badge, labels: status))`.
- [ ] **Step 2:** Add a `#Preview` that renders the ready-state pill content for: nothing, orange battery, red battery, charging, orange labels, red labels, both icons. Render it with Xcode MCP `RenderPreview` in light and dark mode and check icons are visible (4.2) and in order (1.2). If `StatusPill` can't be previewed without a live `PrinterSession`, extract the ready-state content into `private struct ReadyPillContent: View { name: String; battery: BatteryBadge?; labels: CounterLevel? }` and preview that.
- [ ] **Step 3:** Full test suite PASS, app builds.
- [ ] **Step 4: Commit** `feat: status pill shows battery and label icons`.

### Task 3: Device run and backlog

**Files:**
- Modify: `BACKLOG.md` (tick „Předělat stavovou kapsli…“)

- [ ] **Step 1:** Run on „Lukáš - iPhone 15 Pro“ via Xcode MCP (re-select the destination after `xcodegen generate`). With a charged printer the pill shows only `● FICHERO_5836`; plugged in, a blue bolt icon appears. Ask the user to check the largest accessibility text size (Review Focus 5) and VoiceOver.
- [ ] **Step 2:** Tick the backlog item, commit `docs: backlog – status pill done`.
