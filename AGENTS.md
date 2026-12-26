# AGENTS.md — handover notes for agents working on this repo

Offline-to-notes Connect IQ watch app (Monkey C) for the Garmin Forerunner 265
(416x416 round AMOLED, touch + 5 buttons). Create / read / delete notes (max
140 chars), persisted offline in `Application.Storage`. Read `README.md` for
the full feature/architecture description — it is kept up to date.

## Current state (as of this handover)

**Working tree has UNCOMMITTED work** (user directs commits explicitly): the
note-detail edit / duplicate feature, built on top of everything below.

Most recent (edit + duplicate, all user-requested):

- Note detail now shows a 2x2 icon-button grid, anchored to the screen
  bottom (card centres in the band 68..246 above it, chord-fitted at its
  own vertical centre): top row EDIT (pencil, `UiKit.pencilIcon`) + COPY
  (carbon copy, `UiKit.copyIcon`), bottom row back (arrow) + delete
  (trash, 60px circles at cx±44, cy 288/354; hit rects + slop = old 72px
  targets).
- `NoteDetailView` modes via `CreateNoteView` constructor args
  `(mode, initialText, editIndex)` — MODE_NEW / MODE_EDIT / MODE_COPY;
  editor header follows (NEW NOTE / EDIT NOTE / COPY NOTE strings).
- EDIT save → `NoteStore.updateNote(i, text)` (in-place overwrite, keeps
  position AND original timestamp — deliberate choice). COPY save →
  `addNote` prepends, original untouched. BOTH return to the notes list
  (user's explicit call, rev 2): `NoteDetailView.openEditor` uses
  `WatchUi.switchToView` ("pop the current View and push a new one", per
  api.debug.xml), so the editor REPLACES the detail on the stack
  ([list, editor]); the editor's save/back pops straight to the list.
  (Rev 1 pushed the editor on top of the detail and popped back to it —
  replaced. The mDetail index-bump handoff is gone; SDK 9.2 still has no
  `popToView`, switchToView is the supported way.)
- Light button cursor on the detail screen: UP/DOWN scroll long notes as
  before; on short notes they cycle a 4-stop cursor (edit, copy, back,
  delete; cyan ring on focus; default stop = DELETE so a plain START
  still opens the delete confirm). Taps/START engage the cursor on the
  control they activate (app-wide convention). Edit/copy on long notes
  are touch-only (documented in README exceptions).
- Long-note display fixes (both user-reported, rev 3):
  - Card overflow: `MAX_LINES` const deleted; lines-per-page is derived
    from the card band (cardTop 68, cardBot 244 — 244 not 246 so the
    scroll-down chevron's hit rect bottom (≤256) can't tie-steal taps
    from the button rects at 258). Body font adapts: TINY while the note
    wraps to ≤2 lines, XTINY pages of three otherwise (3 TINY lines
    can't fit the band: 3*51+50=203 > 176; XTINY: 3*42+50=176 exactly).
    `maxLines = (regionH - stampH - 16) / lineH`.
  - Unspaced-run overflow: `UiKit.wrapLines` now hard-breaks words wider
    than maxW — flush cur, then emit the largest fitting prefix as its
    own line (`UiKit.fitPrefix`, binary search over prefix length; width
    is monotonic; returns >= 1 so it can't stall) and re-feed the
    remainder into the greedy flow. Benefits the delete-confirm snippet
    too. NOT unit-tested (needs a live Dc; only `Layer.getDc` exists in
    SDK 9.2, no `WatchUi.getDc`) — user verifies visually.
  - Top-corner clipping (rev 4, user-reported: 3-line card's top corners
    slightly off the glass): the width fit used the chord at the card's
    CENTRE, but the card's top edge sits higher where the circle is
    narrower (3-line spans y 68..244; chord at y=68 is only ~257px vs the
    ~350px centre fit). Fit now samples the chord at the corner arcs'
    latitude (edge ± CARD_RADIUS, where the outline first reaches full
    width) of whichever edge is farther from screen centre, minus a
    12px/side buffer (-24 total, was -16). 4-pass wrap→fit loop (was 2):
    a narrower width can wrap to more lines → taller card → lower top
    edge → refit; converges because width only shrinks and cardH is
    capped by the band. Resulting widths: 3-line 260px, 2-line 293,
    1-line 318 (XTINY); all corners ≥12px inside the bezel at every
    latitude (verified by hand against chord math). Buttons untouched —
    user's arc-grid idea not needed; O(1) per pass, no latency concern.
  - List scroll-up chevron overlapped the top row (rev 5, user-reported,
    ~2px of the glyph sat on the row card — the CTA/row gap was 8px, the
    glyph is 10): CTA moved y 70 → 66 (availW yc 97 → 93), chevron cy
    rowTop-2 → rowTop-6 (=126; glyph 121..130, clear of pill bottom 119
    and row top 132), hit rect top 118 → 120 (ties on the row strip go
    to the row, which is added first). Effective chevron-only tap zone
    grew 8 → 12 rows. Down chevron untouched (hangs clear below row 378).
    NOT visually verified (user tests that).
  - Rev 6 (user rejected rev 5's tight clearances): list rows moved DOWN
    10px (rowTop 132 → 142) and the down chevron moves WITH the rows
    (cyDown row-anchored, not h-28: 388 → 398, same 6px gap below the
    bottom card). Rule the user set: the up chevron's padding above (CTA
    bottom edge 119) and below (first row top 142) must EQUAL the down
    chevron's gap below the bottom card (6px). So up chevron cy 131
    (glyph 126..135, 6px both sides), CTA stays at py 66. Up hit rect
    125..148 (chevron-only tap zone 17 rows, ties on 142..148 go to the
    row — added first). Third card crops a bit more into the bezel —
    user explicitly okayed. NOT visually verified (user tests that).
  - Rev 7 (user-reported: 2-line TINY note forced a scroll): the font
    switch was probed ONCE before the fit loop, at the widest chord; the
    loop then narrowed the width, the note wrapped to 3 TINY lines, and
    no re-check happened → 3 lines crammed into a 2-line page. The
    TINY→XTINY adaptation now lives INSIDE the fit loop (re-wrap at the
    same width on switch; stale pre-loop probe deleted), so the decision
    always uses the final fitted width.
- Store prep (2.0.1): `AppVersion` string bumped 1.0.0 → 2.0.1 (the v3
  manifest has NO version attribute; the store version is set on the
  dashboard at upload). Manifest keeps all 15 products (user accepted the
  unverified-device risk). Old 5 framed + 5 raw screenshots DELETED (old
  UI); user hand-captured + framed a new 6-shot set with the new
  `assets/frame-template-new.png` (kept alongside the old template +
  json): listing-screen-1, view-2, group-3, type-4, discard-5,
  delete-6 (1236x1700). Captions + checklist + release notes in
  docs/store-listing.md. Release .iq built via scripts/package.sh.
- Tests: 32/32 Run No Evil pass (5 new: updateNote overwrite, edit-save,
  copy-save + index bump, cursor cycle, START-default-still-deletes).
  NOT yet visually verified in the simulator (user tests that).

Previous feature: the step-2 dice-pip layouts (user-requested):

- `CreateNoteView.charRowPlan(n)` returns the step-2 row distribution:
  5 chars → [2,1,2], 4 chars → [2,0,2] (blank middle row keeps its slot
  in the vertical rhythm), EXCEPT the last group (BNM., 9 chars) which
  keeps the generic packing [3,3,3] via the fallback (perRow 2 if n<=5
  else 3). `drawChars` iterates the plan; a 0-entry row skips drawing but
  still advances y. Char indices stay in visual top-to-bottom order
  (running `ci`), so hit rects, button-cursor stops and UP/DOWN cycle
  needed no changes. Pill sizing untouched — per-row chord clamp still
  applies, so the lowest pair in a 3-row plan clamps to ~154px vs 170px
  above (round bezel; unavoidable, same rule as everywhere). Back button
  (fixed at 330) unchanged — 3-row plans end at 320, 10px clear. NOT
  visually verified (user tests that).

Previous feature: the numeric-keypad + digit removal work (all
user-requested, user-approved):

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
  27/27 Run No Evil tests passed at the time (incl. testKeyGroupsNoDigits);
  verified by DIAG screenshots of both keypad/letter modes (NoteApp.mc
  reverted to DIAG=false afterwards).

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

**Status**: builds clean (prg + test prg), 32/32 Run No Evil tests pass.
The edit/duplicate feature is UNCOMMITTED in the working tree; the user
directs commits/pushes explicitly.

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

- Multi-device verification for the expanded manifest (fr165, venu3, …)
  — user knowingly ships unverified for the non-fr265 devices.
- Lowercase mode, export via FIT/Comm, glance view.
