# Ovládání bloku při psaní – plán implementace

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ovládání vybraného bloku (Velikost, Poloha, šipky, křížek) zůstává vidět i s otevřenou klávesnicí.

**Architecture:** V `BlockEditorCard` přestane `editing` schovávat ovládání a zvýraznění řádku. Hláška `EditorText.keyboardOpen` zmizí. `MainView` při psaní posune `ScrollView` (`ScrollViewReader`), aby řádek vybraného bloku i jeho ovládání byly nad tlačítkem TISK.

**Tech Stack:** Swift, SwiftUI, XCTest, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-11-27-controls-while-typing-design.md` (mockup: artboardy 26 a 47–49 v https://claude.ai/artifact/HkPCGTn4M3Dpe72HKscWr5)

## Global Constraints

- Vzhled ovládání se nemění (zadání, Mimo rozsah). Mění se jen to, kdy je vidět.
- Během tisku zůstává ovládání schované (1.7): podmínka `isEnabled` zůstává.
- Testy: `xcodebuild test -project Stitky.xcodeproj -scheme Stitky -destination 'id=<booted sim>' -derivedDataPath .build-sim`. Po přidání nebo odebrání souboru `xcodegen generate`.
- UI ověřit na simulátoru (`-fakePrinter on`), ne na iPhonu uživatele.

## Review Focus

1. Ťuknutí na −/+, mřížku, šipku zavře klávesnici nebo přesune kurzor na konec (1.2). `BlockTextField.focusAtEnd` má guard `!isFirstResponder`, ale překreslení po změně `doc` nesmí pole znovu vytvořit (stejné `id` bloku).
2. Křížek při psaní: smazané pole pošle `onBlur`, který nesmí shodit `editing` (1.3). `blurred(_:)` porovnává id s vybraným blokem, ověřit ručně.
3. Posun obrazovky skáče i u horního bloku, nebo se děje i bez klávesnice (1.4). Posouvat jen při `editing == true`.
4. Posun proběhne dřív, než se klávesnice vysune, takže ovládání skončí pod ní (1.4).
5. Přepnutí na jiný blok při psaní (1.5) sbalí ovládání předchozího a klávesnice zůstane.

---

### Task 1: Ovládání a hláška při psaní (scénáře 1.1, 1.2, 1.3, 1.5, 1.6, 1.7)

**Files:**
- Modify: `Stitky/UI/BlockEditorCard.swift` (`blockRow`: podmínka ovládání a pozadí řádku; komentář u typu)
- Modify: `Stitky/UI/MainView.swift` (`note(_:)`: větev `else if editing`)
- Modify: `Stitky/Core/EditorText.swift` (smazat `keyboardOpen`)
- Test: `StitkyTests/EditorTextTests.swift` (smazat `testKeyboardNote`)

- [ ] **Step 1:** V `blockRow` změnit `if selected && !editing && isEnabled` na `if selected && isEnabled` a pozadí na `selected ? Color.accentColor.opacity(0.04) : Color.clear`. Komentář typu: „controls of the selected block (also while typing)“.
- [ ] **Step 2:** V `MainView.note(_:)` odstranit větev `else if editing { footnote(EditorText.keyboardOpen) }`. Ostatní větve beze změny (1.6: stejné hlášky jako bez klávesnice).
- [ ] **Step 3:** Smazat `EditorText.keyboardOpen` a `testKeyboardNote`. `grep -rn keyboardOpen Stitky StitkyTests` nevrátí nic.
- [ ] **Step 4:** Spustit testy. Očekávání: `** TEST SUCCEEDED **`, o jeden test méně než předtím (199 → 198).
- [ ] **Step 5:** Commit `feat: block controls stay visible while typing`.

### Task 2: Posun nad TISK (scénář 1.4) a ověření na simulátoru

**Files:**
- Modify: `Stitky/UI/MainView.swift` (`ScrollViewReader` kolem obsahu `ScrollView`)
- Modify: `Stitky/UI/BlockEditorCard.swift` (`.id(block.id)` na celém `VStack` řádku včetně ovládání)
- Modify: `docs/testing/2026-11-23-text-blocks-device-test.md` (krok: při psaní je ovládání vidět, −/+ a šipky nezavřou klávesnici)

- [ ] **Step 1:** Obalit obsah `ScrollView` do `ScrollViewReader { proxy in … }`. Při `editing == true` po změně `selection` nebo `editing` zavolat `withAnimation { proxy.scrollTo(<id vybraného bloku>, anchor: .bottom) }`. Spouštět po vysunutí klávesnice (např. `UIResponder.keyboardDidShowNotification` přes `.onReceive`, plus `onChange(of: selection)` když už klávesnice je venku). Při `editing == false` nic neposouvat.
- [ ] **Step 2:** Testy jako v Task 1 Step 4 (logika je jen ve view, nový test se nepřidává).
- [ ] **Step 3:** Ověřit na simulátoru s `-fakePrinter on`, screenshot každého stavu:
  - Psaní v 1. bloku dvoublokového štítku: ovládání vidět, obrazovka neposunutá (artboard 26).
  - Enter → 2. blok: řádek i ovládání 2. bloku nad TISK, ovládání 1. bloku sbalené (47, 1.5).
  - Ťuknout na +, buňku mřížky, šipku: náhled se změní, klávesnice zůstane, psaní pokračuje na stejném místě (1.2), hláška „Ruční úprava…“ (48).
  - Křížek u 2. bloku: kurzor na konci 1. bloku, klávesnice otevřená (1.3).
  - „Smazat vše“ při psaní: hláška „Enter = nový text pod tímto, menším písmem“ (49).
  - Hotovo: klávesnice zmizí, ovládání zůstane (1.7).
- [ ] **Step 4:** Doplnit krok do `docs/testing/2026-11-23-text-blocks-device-test.md`.
- [ ] **Step 5:** Commit `feat: scroll typed block controls above print button`.
