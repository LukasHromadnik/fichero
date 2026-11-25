# Načítání baterie – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refresh battery and charging state on user events (return to app, open Settings) in addition to connect and print, never on a timer, and show the battery in Settings.

**Architecture:** `PrinterSession` gets a public `refreshBattery()` that queues the existing battery+status reads behind any running job (the `serial` queue already orders BLE requests). The app calls it from `scenePhase == .active` and from `SettingsView.onAppear`. A pure `StatusText.settingsBattery` decides the Settings row text and colour band; `BatteryBadge` gets a shared `color` so pill and Settings use one mapping.

**Tech Stack:** Swift 5, SwiftUI, CoreBluetooth, XCTest, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-11-25-battery-refresh-design.md` (Czech given-when-then; "1.3" etc. refer to it).

## Global Constraints

- No timers, no periodic BLE requests anywhere (1.5). Every query resets the printer's auto-off countdown.
- Refresh = `10 FF 50 F1` battery + `10 FF 40` status, the same reads `refreshStatus()` does today.
- Settings row: label „Baterie“, value `"<n> %"` or `nabíjí se` (no percent while charging). Colours: charging `.blue`, ≤ 10 % `.red`, ≤ 20 % `.orange`, else `.primary`. Hidden when disconnected or when percent unknown and not charging.
- Failed reads keep the last values and show no error (1.7).
- Log line after each refresh: `[STITKY] battery <n|-> charging <true|false>`.
- Tests: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -quiet` (the iPhone 17 simulator is broken on this Mac).

## Review Focus

1. Settings opened while printing (1.6) → refresh waits for the job via `serial`; must not interleave with print chunks. Covered by design (`serial`), checked in review.
2. Event refresh must not clear or overwrite a visible print error banner (`lastError`) — e.g. „Tiskárna neodpověděla“ stays after opening Settings. Task 1 keeps `lastError` untouched on event refresh.
3. Refresh called while not `.ready` (app returns to foreground during searching) → no request, no crash.
4. Charging with unknown percent in Settings → `nabíjí se` (2.2 wins over 2.4). Test in Task 2.
5. Returning to app via Control Center (inactive→active) triggers one extra read — acceptable, one query per user action.

---

### Task 1: Event refresh in PrinterSession

**Files:**
- Modify: `Stitky/BLE/PrinterSession.swift` (`refreshStatus`, new `refreshBattery`)
- Modify: `Stitky/App/StitkyApp.swift` (`onChange(of: scenePhase)`)
- Modify: `docs/DEBUGGING.md`

**Interfaces:**
- Produces: `func refreshBattery()` on `PrinterSession` — no-op unless `state` is `.ready`; otherwise `Task { await refreshStatus(updatingError: false) }`.

- [ ] **Step 1:** Change `refreshStatus()` to `refreshStatus(updatingError: Bool = true)`; set `lastError = s.problem` only when `updatingError` (connect and print keep today's behaviour). After both reads, `log("battery \(battery.map(String.init) ?? "-") charging \(charging)")`.
- [ ] **Step 2:** Add `refreshBattery()` per Interfaces. In `StitkyApp`, on `.active` call `session.start()` then `session.refreshBattery()` (1.3).
- [ ] **Step 3:** `docs/DEBUGGING.md`: add the `battery …` row to the table (when: after connect, print, return to app, opening Settings; example `battery 100 charging false`), and a short section „Baterie a automatické vypnutí“ with the 2026-11-25 findings from the spec (each query resets auto-off; printer reports 100 in both `10 FF 50 F1` → `00 64` and `10 FF 70` → `…|100`; auto-off read via `10 FF 13` → `00 05`).
- [ ] **Step 4:** Full suite PASS (no unit test: `PrinterSession` wraps CoreBluetooth and has no harness; behaviour is verified on the device in Task 3).
- [ ] **Step 5: Commit** `feat: refresh battery on return to app`.

### Task 2: Battery row in Settings

**Files:**
- Modify: `Stitky/Core/StatusText.swift`
- Modify: `Stitky/UI/SettingsView.swift`, `Stitky/UI/MainView.swift` (`ReadyPillContent` uses the shared colour)
- Test: `StitkyTests/StatusTextTests.swift`

**Interfaces:**
- Consumes: `BatteryBadge`, `PrinterSession.refreshBattery()` (Task 1).
- Produces: `StatusText.settingsBattery(percent: Int?, charging: Bool) -> (text: String, badge: BatteryBadge?)?`; SwiftUI extension `BatteryBadge.color: Color` (`.charging` → `.blue`, `.critical` → `.red`, `.low` → `.orange`) in `MainView.swift` next to `ReadyPillContent`.

- [ ] **Step 1: Failing test** `testSettingsBattery`:
  - `(87, false)` → text `"87 %"`, badge `nil`
  - `(20, false)` → `"20 %"`, `.low`
  - `(10, false)` → `"10 %"`, `.critical`
  - `(80, true)` → `"nabíjí se"`, `.charging`
  - `(nil, true)` → `"nabíjí se"`, `.charging`
  - `(nil, false)` → `nil`
- [ ] **Step 2:** Run, expect FAIL (`settingsBattery` undefined).
- [ ] **Step 3:** Implement `settingsBattery` (charging first, nil percent → nil, else `"\(p) %"` with `BatteryBadge.of`). Add `BatteryBadge.color` and use it in `ReadyPillContent`. In `SettingsView`, right after the printer-name `LabeledContent`, when `connected` and `settingsBattery(...)` is non-nil: `LabeledContent("Baterie") { Text(v.text).monospacedDigit().foregroundStyle(v.badge?.color ?? .primary) }`. On the `NavigationStack` add `.onAppear { session.refreshBattery() }` (1.4).
- [ ] **Step 4:** Full suite PASS.
- [ ] **Step 5: Commit** `feat: battery row in settings`.

### Task 3: Device run

- [ ] Run on „Lukáš - iPhone 15 Pro“ via Xcode MCP. Console (`pattern "STITKY"`): `battery 100 charging false` after connect; open Settings → another `battery …` line and the row shows `100 %`; background and return to app → another line. Then leave the app idle on the main screen: no `battery` lines appear and the printer powers off after ~5 min (`state searching`/`notFound`). Report results to the user.
