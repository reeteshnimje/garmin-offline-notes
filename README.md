# Offline Notes for Garmin Forerunner 265

A 100% offline note-taking Connect IQ watch app in Monkey C for the
**Garmin Forerunner 265** (416x416 circular AMOLED, touch + 5 buttons).

Create, read, and delete short notes (max **140 characters**) entirely on the
watch. Notes persist locally in `Toybox.Application.Storage` across app
restarts — no phone, no network, no permissions.

## Features

- **Notes List (Read)** — newest first, with snippet + timestamp, selection
  cursor, empty state with a prominent `+ New Note` action.
- **Create Note** — two-tap circular keyboard:
  - Step 1: a 3x2 grid of letter groups whose labels ARE the character
    lists (`QWERT`, `YUIOP`, `ASDFG`, `HJKL`, `ZXCV`, `BNM`) plus
    icon-only backspace / space utility keys.
  - Step 2: the expanded characters of the tapped group as large pills;
    tapping a character appends it and returns to step 1.
  - **Numeric mode**: a `123` circle in the right margin (mirror of the
    back circle) swaps the letter grid for a single-tap 4x3 phone keypad
    (`1-9` / `0` `.` `-`) — one tap per digit for numbers like phone
    numbers. `ABC` swaps back; the BACK key too. The draft, save, back,
    backspace and space all carry over untouched.
  - Live header with `NEW NOTE` + `n / 140` counter, auto-scrolling text box
    with blinking cursor, and a **green inline floppy-disk save button
    attached to the text box** (tap to save; empty notes are rejected with
    feedback).
  - Holding the backspace key deletes the last word.
- **Note Detail (Read)** — full text, word-wrapped inside the circular safe
  area, the save timestamp, and two large icon buttons — back (arrow) and
  delete (trash) — with an inline `Delete this note? → YES / NO`
  confirmation so accidental taps never lose a note.
- Full **touch + physical button** support:

| Screen          | UP / DOWN            | START              | BACK                        | Touch                          |
|-----------------|----------------------|--------------------|-----------------------------|--------------------------------|
| Notes list      | move selection (top stop = `+ New Note`) | open selected / create | exit prompt | tap row to open, tap `+ New Note`, swipe / chevrons to scroll |
| Create — letters | cycle SAVE → 6 groups → backspace → space → `123` | activate focused control | confirm discard if text (default KEEP) | tap group / backspace / space / save / circles (hold backspace = delete word) |
| Create — keypad | cycle SAVE → 12 keys → backspace → space → `ABC` | activate focused control | back to letter groups | tap key / circles (hold backspace = delete word) |
| Create — step 2 | cycle characters     | append + return to step 1 | back to step 1       | tap character / back arrow     |
| Note detail     | scroll long notes (YES/NO focus while confirming) | open delete confirm / activate focused | back to list | tap back / delete / chevron zones   |
| Delete confirm  | toggle YES / NO      | activate focused (default NO) | cancel           | tap YES / NO                   |

Every control on every screen is reachable with the buttons alone —
touch is never required. (One exception: deleting a whole word via the
backspace key's long-press is touch-only; with buttons, press START on
the backspace key repeatedly.)

## Project layout

```
├── manifest.xml               # app manifest (fr265, watch-app, no permissions)
├── monkey.jungle              # build jungle -> manifest.xml
├── resources/
│   ├── drawables/             # launcher icon (60x60, fr265 requirement)
│   ├── strings/strings.xml    # all UI strings via Rez.Strings
│   └── layouts/layouts.xml    # empty by design — screens are custom-drawn
└── source/
    ├── NoteApp.mc             # AppBase entry point (starts on the list)
    ├── Note.mc                # note model (text + timestamp)
    ├── NoteStore.mc           # storage layer (Application.Storage, offline)
    ├── KeyGroups.mc           # two-tap keyboard model (8 character groups)
    ├── Palette.mc             # AMOLED palette (near-black bg, accents)
    ├── UiKit.mc               # circular layout math + draw/text helpers
    ├── NotesListView.mc / NotesListDelegate.mc
    ├── CreateNoteView.mc / CreateNoteDelegate.mc
    ├── NoteDetailView.mc / NoteDetailDelegate.mc
    └── NoteTests.mc           # Run No Evil unit tests (build with -t)
```

Design notes:

- **Circular safe margins** — `UiKit.chordHalf()` computes the usable chord
  width at any y (`sqrt(R² − dy²)` with an 18px bezel inset) from
  `dc.getWidth()/getHeight()`; every grid row and pill is sized/positioned
  from that, so controls never clip against the round bezel.
- **Storage guards** — `NoteStore.load()` null-checks `getValue` results and
  keeps the text/timestamp arrays parallel; `MAX_NOTES = 50` guards the
  storage budget; `MAX_CHARS = 140` is enforced on every append.
- Everything user-facing lives in `resources/strings/strings.xml` and is
  loaded via `WatchUi.loadResource(Rez.Strings...)`.

## Build & run

Requirements: [Garmin Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/)
(9.x) and a developer key for device builds (`-y path/to/developer_key`;
generate one with the SDK's "Developer Key Generator" tool). Simulator
builds don't need a key.

### CLI

```bash
SDK="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/<your-sdk-dir>"

# Build (signed, sideload-able prg for the real watch)
"$SDK/bin/monkeyc" -f monkey.jungle -d fr265 \
    -y ~/Documents/developer_key -o bin/OfflineNotes.prg -w

# Launch the simulator, then push the app to it
"$SDK/bin/connectiq" &
"$SDK/bin/monkeydo" bin/OfflineNotes.prg fr265
```

### VS Code

Install the **Monkey C** extension (`garmin.monkey-c`), point it at the SDK,
then: `Monkey C: Build for Device` / `Monkey C: Start Test Device` (F5) with
`fr265` as the product.

### Unit tests (Run No Evil)

```bash
"$SDK/bin/monkeyc" -f monkey.jungle -d fr265 -y ~/Documents/developer_key \
    -o bin/OfflineNotes-test.prg -w -t
"$SDK/bin/monkeydo" bin/OfflineNotes-test.prg fr265 -t
```

Covers storage round-trips (add newest-first, delete-by-index, parallel-array
integrity), the keyboard model (labels ↔ character sets), timestamp
formatting, tap/hit-rect routing, the 140-char cap, and the text utils
(`trim`, `splitWords`).

### Simulator touch input (important!)

By default the Connect IQ **simulator** maps mouse clicks to the SELECT
button — `onTap` never fires and the app behaves as if you pressed START.
This is a simulator setting, not an app bug; on a real FR265 touch works
natively. Enable it once via the simulator's "Toggle Touch Screen" menu
item, or persist it from the shell:

```bash
defaults write com.garmin.connectiq.simulator TouchScreenEnabled -bool true
```

(Restart the simulator after changing the default.)

## Publishing to the Garmin Connect IQ Store

Store submission assets and copy live in [`docs/store-listing.md`](docs/store-listing.md).
The release artifact is the signed `.iq` package:

```bash
./scripts/build.sh      # signed debug .prg (simulator / sideload)
./scripts/package.sh    # signed release .iq (store upload)
```

Store icons (`assets/500x500icon.png`, `assets/128x128icon.png`) are
generated by `scripts/gen_store_icons.py`; marketing screenshots are raw
simulator captures (`assets/raw/`) composited into the device frame by
`scripts/frame_screenshot.py`.

## Limitations & ideas

- Uppercase-only input (that's the two-tap group design); no edit screen by
  design (create / read / delete lifecycle).
- Word-deletion (DEL long-press) is the only touch-only gesture; everything
  else is fully operable with the five buttons.
- Ideas: lowercase mode, edit-existing, export via FIT/Comm, glance view.

## License

MIT — see [LICENSE](LICENSE).
