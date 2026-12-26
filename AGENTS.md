# AGENTS.md — handover notes for agents working on this repo

Offline-to-notes Connect IQ watch app (Monkey C) for the Garmin Forerunner 265
(416x416 round AMOLED, touch + 5 buttons). Create / read / delete notes (max
140 chars), persisted offline in `Application.Storage`. Read `README.md` for
the full feature/architecture description — it is kept up to date.

## Current state (as of this handover)

**Nothing is committed.** The working tree holds ONE large uncommitted
changeset that combines:

1. Pre-existing work from before the UI overhaul (do not revert):
   - `manifest.xml`: +14 devices (fr165, fr965, epix2…), minApiLevel 5.0.0 → 4.0.0.
     NOT yet verified on any device besides fr265.
   - All three delegates: `onSelect()` replaced by `onKey()` (KEY_ENTER) so
     screen taps aren't swallowed; taps/holds always consumed.
   - Visual language: resting controls neutral gray, cyan focus ring is the
     only color.
2. The UI/UX overhaul from the latest session (all user-requested, user-approved):
   - Editor: "TAP 1/2" prompts removed, keys enlarged; group labels ARE the
     char lists (`01234 / 56789 / QWERT / YUIOP / ASDFG / HJKL / ZXCV / BNM.`);
     all 8 group keys uniform width (widest label + 44, capped by bottom-row
     chord); DEL/SPACE are icon-only keys (backspace / open-top spacebar
     glyphs); SAVE is an icon-only green floppy inside the text box; the
     0/140 counter is gone (cap still enforced with "Max 140 chars" feedback).
   - Step 2: icon-only circular back button (no "Back to Groups" text).
   - Experimental (kept, user-approved): back-to-list circle (Ø52) floating
     in the LEFT margin beside the step-1 grid (`drawGroups`, marked
     `// EXPERIMENTAL`); right margin intentionally untouched so far.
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
   - Store assets refreshed: `assets/raw/*.png` re-captured from the
     simulator, `assets/screenshot-*.png` re-framed. Icons untouched.
   - README + `docs/store-listing.md` copy updated to match.

**Status**: builds clean (prg + test prg), 21/21 Run No Evil tests pass.
Nothing has been committed — user reviews/commits themselves.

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

- Mirror/something for the RIGHT margin of the step-1 grid (left circle won).
- Lowercase mode, edit-existing-note, export via FIT/Comm, glance view.
- Multi-device verification for the expanded manifest (fr165, venu3, …).
