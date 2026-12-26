# Connect IQ Store Listing — Offline Notes

Everything needed to submit **Offline Notes** to the Connect IQ Store.
Copy the fields below into the developer dashboard at
<https://apps.garmin.com/developer/dashboard>.

## App name

**Offline Notes**

(Short on-device launcher name is already "Offline Notes".)

## Short description (one line)

> Quick, easy to type notes on your watch. 100% offline.

## Full description

> **Offline Notes turn your watch into a quick-capture notepad. Offline only, no login needed.**
>
> Need to remember a pace target, a parking spot, a gift idea, or that thing
> your coach said mid-run? Type it on the watch, find it later, delete it
> when it's done. Everything lives on the watch itself.
>
> **A keyboard designed for a round AMOLED**
> Writing on a 416×416 circle is different, so the keyboard is too: tap a
> letter group (QWERT, YUIOP, ASDFG, HJKL, ZXCV, BNM), then tap the
> character. Two taps per letter, every control comfortably inside the
> round bezel. A green floppy-disk button saves from the text box itself,
> a live counter tracks the 140-character limit, and holding the
> backspace key erases a whole word. Numbers? Digits live on a one-tap
> phone keypad behind the `123` circle — one tap per digit.
>
> **Built for quick capture**
> • Notes list, newest first, with time stamps (Today / Yesterday / date)
> • Tap a note to read it full-screen, word-wrapped for the round display
> • Long notes scroll with UP/DOWN
> • Edit a note in place, or duplicate it and tweak the copy — both open
>   the same keyboard with the note's text loaded
> • Deleting asks first — no lost notes from a stray tap
> • Full button support: UP/DOWN to move, START to select, BACK to go back
>
> **Truly offline, truly private**
> Notes are stored on the watch only. The app requests zero permissions,
> makes zero network calls and collects zero data — there is nothing to
> leak.
>
> Works great for runners, triathletes and gym rats who think faster than
> they type. Free, forever.

## Category

Tools & Utilities (secondary: Lifestyle)

## Compatible devices

Forerunner 265, Forerunner 165 / 165 Music, Forerunner 965, Epix (Gen 2)
and Epix Pro (42/47/51 mm), Marq (Gen 2) / Marq Aviator (Gen 2), D2 Mach 1 /
Mach 2, Venu 3 / Venu 3S, Vivoactive 5.

## Permissions requested

**None.** The app uses no permissions at all — no internet, no FIT, no
position, no profile. All data stays in `Application.Storage` on the watch.

## Privacy policy

Not required — the app collects no personal data and makes no network
requests. If the dashboard asks for a URL, state that no data is collected
or transmitted (fully offline note storage on the device).

## Store assets

| Asset | Requirement | File |
|---|---|---|
| Store icon | Square, provided at multiple sizes | `assets/500x500icon.png`, `assets/128x128icon.png` |
| Screenshots | 1–10, device-framed | `assets/screenshot-{listing-screen-1,view-2,group-3,type-4,discard-5,delete-6}.png` (framed with `assets/frame-template-new.png`) |
| App binary | Signed `.iq` package | produced by `./scripts/package.sh` → `bin/OfflineNotes.iq` |

Screenshot order and captions:

1. **listing-screen-1** — "All your notes, one tap away."
2. **view-2** — "Read it later — edit, duplicate or delete, right there."
3. **group-3** — "A keyboard designed for the round display."
4. **type-4** — "Two taps per letter, keys spaced like dice pips."
5. **discard-5** — "Leaving with unsaved text? It asks first."
6. **delete-6** — "Deleting asks first. No stray-tap casualties."

## Release notes (2.0.1)

- Edit a note in place, or duplicate it and tweak the copy (new pencil /
  carbon-copy actions on the note screen).
- Long notes fit the round display better: adaptive text size, safer card
  width (no clipped corners), and unbroken text now wraps instead of
  running off-screen.
- Number keys moved to a one-tap phone keypad behind the `123` circle.
- Letter keys spaced out (dice-pip layout) for fewer mis-taps.

## Pricing

Free.

## Submission checklist

- [x] Connect IQ developer account exists (published Pranayama already)
- [x] `developer_key` (`~/Documents/developer_key`) — same account key used to sign
- [x] `./scripts/package.sh` produces `bin/OfflineNotes.iq` with no errors
- [x] Store icon generated (500×500 + 128×128)
- [x] Screenshots captured + framed (6, via `frame-template-new`)
- [ ] Upload icon + framed screenshots with captions
- [ ] Description, category, permissions (none), privacy statement filled in
- [ ] Set version to 2.0.1 on the dashboard (the in-app `AppVersion`
      string is already 2.0.1; the store version is set at upload)
- [ ] Upload `bin/OfflineNotes.iq` and submit for review
