# AGENTS.md — handover notes for agents working on this repo

Offline-to-notes Connect IQ watch app (Monkey C) for the Garmin Forerunner 265
(416x416 round AMOLED, touch + 5 buttons). Create / read / delete notes (max
140 chars), persisted offline in `Application.Storage`. Read `README.md` for
the full feature/architecture description — it is kept up to date.

## Current state (as of this handover)

**Committed through 2026-12-26** — working tree clean.

Most recent: the numeric-keypad feature + digit removal from the letter grid
(all user-requested, user-approved):

- `source/NumPad.mc` — 4x3 keypad model (1-9 / 0 . -), the ONLY digit entry
  (01234/56789 groups deleted from KeyGroups).
- `CreateNoteView`: `STEP_NUMPAD` mode; right-margin `123`/`ABC` toggle
  circle (ONE fixed size for both modes, sized by the wider "ABC" label
  = 68px); letter grid and keypad span the SAME total row width (220px,
  GROUP_ROW_W: keypad keys 64px x3, letter keys 103px x2) so the back +
  toggle circles hold position/size across toggles; keys are rounded
  rectangles (card radius, NOT stadium pills — a stadium's mid-height
  bulge + its end-padding pushed the toggle out of the bezel); hard
  bezel-chord clamps on both margin circles (`drawModeToggle` /
  `drawBackCircle`, the latter still marked `// EXPERIMENTAL`); utility
  cursor stops are per-mode via `delStop()` / `spaceStop()`, shared by
  touch routing AND drawing (an earlier stop-value collision lit up
  DEL/SPACE when typing keypad 7/8); letter-mode stops: CTRL_DEL=7,
  CTRL_SPACE=8, CTRL_NUM=9, CTRL_COUNT=10; keypad stops: NUM_CTRL_* 13..16.
- Letter grid is 3x2 (6 letter groups), keys grown 52 -> 70px to re-fill
  the freed band; utility bar + margin circles keep their positions.
- `CreateNoteDelegate.onBack`: keypad → letter groups (BACK); letter grid
  keeps the discard guard.
- Keypad taps append AND stay in keypad mode; draft survives toggles;
  27/27 Run No Evil tests pass (incl. testKeyGroupsNoDigits); verified by
  DIAG screenshots of both keypad/letter modes (NoteApp.mc reverted to
  DIAG=false afterwards).

Earlier history (see git log):

1. Pre-existing work from before the UI overhaul (do not revert):
   - `manifest.xml`: +14 devices (fr165, fr965, epix2…), minApiLevel 5.0.0 → 4.0.0.
     NOT yet verified on any device besides fr265.
   - All three delegates: `onSelect()` replaced by `onKey()` (KEY_ENTER) so
     screen taps aren't swallowed; taps/holds always consumed.
   - Visual language: resting controls neutral gray, cyan focus ring is the
     only color.
2. The UI/UX overhaul (all user-requested, user-approved):
   - Editor: "TAP 1/2" prompts removed, keys enlarged; group labels ARE the
     char lists (at the time `01234 / 56789 / QWERT / YUIOP / ASDFG / HJKL /
     ZXCV / BNM.`); DEL/SPACE are icon-only keys (backspace / open-top
     spacebar glyphs); SAVE is an icon-only green floppy inside the text
     box; the 0/140 counter is gone (cap still enforced with "Max 140
     chars" feedback).
   - Step 2: icon-only circular back button (no "Back to Groups" text).
   - Experimental (kept, user-approved): back-to-list circle (Ø52) floating
     in the LEFT margin beside the step-1 grid (`drawGroups`, marked
     `// EXPERIMENTAL`).
   - Discard guard: leaving the editor with text (back circle OR BACK key)
     shows "Discard note? / Unsaved text will be lost / DISCARD | KEEP",
     default KEEP; BACK while confirming = keep editing; empty box → direct
     pop. Test: `testBackDiscardGuard`.
   - Note detail: "Saved:" prefix removed (bare timestamp); grey accent dot
     removed; card vertically centred and width-fitted to the chord in two
     passes (wrap → fit `2·√(r²−(h/2)²)−16` → re-wrap); back/delete are 72px
     circular icon buttons (arrow / red trash).
   - Notes list: uniform row width `300 * screenW / 416` (bottom row no
     longer shrinks; corners may run under the bezel by design); UP chevron
     added when `mTop > 0` (down chevron as before).
   - `strings.xml` trimmed accordingly (removed Tap1/Tap2/BtnSave/BtnDel/
     BtnSpace/BtnDelete/BtnBackNotes/SavedFmt/CounterFmt/BtnGroups).
   - Store assets refreshed at the time: `assets/raw/*.png` re-captured from
     the simulator, `assets/screenshot-*.png` re-framed. Icons untouched.
   - README + `docs/store-listing.md` copy updated to match.

**Status**: builds clean (prg + test prg), 27/27 Run No Evil tests pass.
Everything committed and pushed; the user directs commits/pushes explicitly.

## Build / test (macOS, SDK 9.2.0)

```bash
SDK_BIN="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.2.0-2026-06-09-92a1605b2/bin"
KEY=~/Documents/developer_key
"$SDK_BIN/monkeyc" -f monkey.jungle -d fr265 -y "$KEY" -o bin/OfflineNotes.prg -w
"$SDK_BIN/monkeyc" -f monkey.jungle -d fr265 -y "$KEY" -o bin/OfflineNotes-test.prg -w -t
# tests: start the sim, then
"$SDK_BIN/monkeydo" bin/OfflineNotes-test.prg fr265 -t   # streams results to stdout
```

`scripts/build.sh` wraps the release build. Simulator: `open "$SDK_BIN/ConnectIQ.app"`
(process name is `simulator`). Enable touch once:
`defaults write com.garmin.connectiq.simulator TouchScreenEnabled -bool true`.

## Hard-won gotchas — read before touching drawing code

- **`0xFFFFFFFF` IS `Graphics.COLOR_TRANSPARENT`** in Connect IQ. Any
  `setStroke`/`setFill` with pure white silently draws NOTHING.
  `UiKit.opaque()` (source/UiKit.mc) maps `0xFFFFFF` → `0xFEFEFE` for this
  reason — keep using it for every shape color.
- No `dc.drawPolygon` (stroke-only polygon) in this API — only
  `fillPolygon`; outline shapes are drawn with explicit `drawLine` calls.
- Monkey C `/` on ints is integer division (e.g. `w * 3 / 4` → int) — coords
  are fine as written.
- `Lang.type(...)` does not exist; use `x instanceof Number/Float`.
- Delegates deliberately do NOT implement `onSelect()` — see the comment in
  `CreateNoteDelegate.mc` (a tap is translated to SELECT before `onTap`).

## Simulator automation quirks (screenshot capture loop used last session)

- UI scripting (System Events) is blocked (no assistive access). No input
  injection available; `MonkeyMotion.app` is GPS-only.
- `monkeydo` pushes are flaky after killing the daemon mid-stream: full reset
  (`pkill -9 simulator`, reopen, wait, push) and VERIFY the log got fresh
  output (grep METRICS/NoteStore) before capturing, or you screenshot a stale
  app.
- Capture recipe: `open` the sim (brings its Space forward) → sleep →
  `screencapture -x` → crop the display disc at fixed pixel box
  `(789, 662, 1624, 1498)` (validated on this machine's 2940x1912 screen) →
  `python3 scripts/frame_screenshot.py assets/raw/*.png`.
- To screenshot a specific screen without UI automation: temporarily give
  `OfflineNotesApp` a DIAG mode that seeds notes / boots straight into the
  target view (see git history for the exact temp `NoteApp.mc` used), then
  REVERT `source/NoteApp.mc` afterwards.

## Ideas / next steps (user's backlog)

- Store screenshots are STALE: `assets/raw/*.png` + `assets/screenshot-*.png`
  show the old 8-group letter grid without keypad or margin circles —
  refresh before the next store upload.
- Lowercase mode, edit-existing-note, export via FIT/Comm, glance view.
- Multi-device verification for the expanded manifest (fr165, venu3, …).
