import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Root view (Read): saved notes, newest first, plus an empty state.
//! Layout is measurement-driven for the round display: header, glowing
//! cyan "+ NEW NOTE" capsule, and card rows are sized from real text
//! widths and clamped to the circle's chord at their vertical position.
//! Touch: tap rows / CTA, swipe or chevron to scroll. Buttons: UP/DOWN
//! move the selection, START opens, BACK exits via the system prompt.
class NotesListView extends WatchUi.View {
    static const VISIBLE_ROWS = 3;
    static const ROW_H = 78;
    static const ROW_GAP = 6;

    var mSelected = 0;  // selected note index; -1 = the "+ NEW NOTE" CTA
    var mTop = 0;       // first visible row index
    var mHits as Array = [];  // hit-test rects refreshed every paint

    function initialize() {
        View.initialize();
    }

    //! Register a tappable rect for the next frame: [x, y, w, h, action, param].
    function addHit(x, y, w, h, action, param) as Void {
        mHits.add([x, y, w, h, action, param]);
    }

    //! @return true when the tap landed on a control (or within TAP_SLOP
    //! of one — finger contact patches exceed the painted bounds).
    function handleTap(x, y) as Boolean {
        var hit = UiKit.hitTest(mHits, x, y);
        if (hit != null) {
            UiKit.dbg("LIST tap(" + x + "," + y + ") -> " + hit[4] + " param=" + hit[5]);
            doAction(hit[4], hit[5]);
            return true;
        }
        UiKit.dbg("LIST tap(" + x + "," + y + ") MISS n=" + mHits.size());
        return false;
    }

    //! Long-press forgiveness: a hold acts as a tap on the same control
    //! (open note / + NEW NOTE / scroll) so slow presses never fall through
    //! to the system's SELECT fallback.
    function handleHold(x, y) as Boolean {
        return handleTap(x, y);
    }

    //! Actions shared by touch and physical buttons.
    function doAction(action, param) as Void {
        if (action == :new_note) {
            var editor = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
            WatchUi.pushView(editor, new CreateNoteDelegate(editor), WatchUi.SLIDE_IMMEDIATE);
        } else if (action == :open) {
            openNote(param);
        } else if (action == :up) {
            moveSelection(-1);
        } else if (action == :down) {
            moveSelection(1);
        } else if (action == :page_up) {
            page(-1);
        } else if (action == :page_down) {
            page(1);
        }
    }

    //! START button: open the focused note, or create when the "+ NEW NOTE"
    //! CTA (selection -1) is focused / the list is empty.
    function selectAction() as Void {
        if (NoteStore.getCount() == 0 || mSelected < 0) {
            doAction(:new_note, 0);
        } else {
            doAction(:open, mSelected);
        }
    }

    function moveSelection(delta) as Void {
        var count = NoteStore.getCount();
        if (count == 0) {
            return;
        }
        mSelected += delta;
        if (mSelected < -1) {
            mSelected = -1;  // -1 = "+ NEW NOTE" (always reachable by UP)
        }
        if (mSelected > count - 1) {
            mSelected = count - 1;
        }
        ensureVisible();
        WatchUi.requestUpdate();
    }

    private function page(delta) as Void {
        var count = NoteStore.getCount();
        if (count == 0) {
            return;
        }
        mTop += delta * VISIBLE_ROWS;
        clampTop();
        // Keep the selection inside the visible window.
        if (delta > 0) {
            mSelected = mTop;
        } else {
            mSelected = mTop + VISIBLE_ROWS - 1;
        }
        if (mSelected > count - 1) {
            mSelected = count - 1;
        }
        if (mSelected < 0) {
            mSelected = 0;
        }
        WatchUi.requestUpdate();
    }

    private function ensureVisible() as Void {
        if (mSelected < 0) {
            // CTA focus: it is always visible at the top of the screen.
            clampTop();
            return;
        }
        if (mSelected < mTop) {
            mTop = mSelected;
        }
        if (mSelected > mTop + VISIBLE_ROWS - 1) {
            mTop = mSelected - VISIBLE_ROWS + 1;
        }
        clampTop();
    }

    private function clampTop() as Void {
        var maxTop = NoteStore.getCount() - VISIBLE_ROWS;
        if (maxTop < 0) {
            maxTop = 0;
        }
        if (mTop < 0) {
            mTop = 0;
        }
        if (mTop > maxTop) {
            mTop = maxTop;
        }
    }

    private function openNote(i) as Void {
        var view = new NoteDetailView(i);
        WatchUi.pushView(view, new NoteDetailDelegate(view), WatchUi.SLIDE_IMMEDIATE);
    }

    function onUpdate(dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        mHits = [];
        UiKit.dumpMetrics(dc);

        dc.setFill(UiKit.opaque(Palette.BG));
        dc.fillRectangle(0, 0, w, h);

        var count = NoteStore.getCount();
        if (count == 0) {
            drawEmpty(dc, cx);
            return;
        }

        // The store may have changed underneath us (add/delete) — re-clamp.
        // (mSelected == -1 is the CTA and always valid.)
        if (mSelected > count - 1) {
            mSelected = count - 1;
        }
        if (mSelected < -1) {
            mSelected = -1;
        }
        clampTop();

        var countStr = Lang.format(UiKit.str(Rez.Strings.CountFmt), [count]);
        UiKit.headerFit(dc, cx, 30, UiKit.str(Rez.Strings.ListTitle), countStr, Palette.TEXT_DIM, false);

        drawNewNoteCta(dc, cx);
        drawRows(dc, cx, count);

        if (UiKit.DEBUG) {
            var dump = "LIST RECTS n=" + mHits.size() + ":";
            for (var i = 0; i < mHits.size(); i++) {
                var r = mHits[i] as Array;
                dump += " [" + r[0] + "," + r[1] + "," + r[2] + "," + r[3] + "]";
            }
            UiKit.dbg(dump);
        }
    }

    //! Cyan "+ NEW NOTE" capsule, width from measured content. The glow
    //! ring shows when it is the focused control (button cursor == -1).
    private function drawNewNoteCta(dc, cx) as Void {
        var label = UiKit.str(Rez.Strings.BtnNewNote);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        var content = 20 + 10 + labelW;
        var ph = 54;
        var pw = content + 40;
        var maxW = UiKit.availW(dc, 93, 8);
        if (pw > maxW) {
            pw = maxW;
        }
        // y 66 anchors the top of the list so the CTA/row gap fits the
        // scroll-up chevron with 6px padding on both sides (see drawRows).
        var py = 66;
        var x0 = cx - content / 2;
        var cy = py + ph / 2;
        var focused = (mSelected < 0);
        if (focused) {
            UiKit.glowPill(dc, cx - pw / 2, py, pw, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
            UiKit.plusIcon(dc, x0 + 10, cy, 20, Palette.CYAN);
            UiKit.text(dc, x0 + 30, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.CYAN);
        } else {
            UiKit.pill(dc, cx - pw / 2, py, pw, ph, Palette.CARD, Palette.BORDER);
            UiKit.plusIcon(dc, x0 + 10, cy, 20, Palette.TEXT_DIM);
            UiKit.text(dc, x0 + 30, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
        }
        addHit(cx - pw / 2, py, pw, ph, :new_note, 0);
    }

    private function drawRows(dc, cx, count) as Void {
        var hFont = Graphics.FONT_XTINY;
        var textH = dc.getFontHeight(hFont);
        // Row band starts at 142 (10px lower than the CTA bottom edge of
        // 119 needs on its own): the extra room leaves the scroll-up
        // chevron 6px of padding against the CTA above AND the first row
        // below — the same 6px the scroll-down chevron keeps below the
        // bottom row. The third card crops a little more into the bezel,
        // which is by design anyway.
        var rowTop = 142;
        var shown = 0;
        // One uniform width for every row: proportional to the display
        // instead of clamped per-row by the chord. A card whose bottom
        // corners run under the bezel reads cleaner than a shrunken bottom
        // row, and the text content stays well inside the glass.
        var rw = 300 * dc.getWidth() / 416;
        if (rw < 150) {
            rw = 150;
        }
        for (var r = 0; r < VISIBLE_ROWS; r++) {
            var idx = mTop + r;
            if (idx >= count) {
                break;
            }
            var y = rowTop + r * (ROW_H + ROW_GAP);
            var selected = (idx == mSelected);
            var fill = selected ? Palette.CARD_HI : Palette.CARD;
            // The selection is the only colored element on the screen.
            var border = selected ? Palette.CYAN : Palette.BORDER;
            UiKit.card(dc, cx - rw / 2, y, rw, ROW_H, fill, border);

            var note = NoteStore.getNote(idx);
            var inner = rw - 24;
            var snippet = UiKit.fitLine(dc, note.mText, hFont, inner);
            var stamp = NoteStore.formatStamp(note.mTime);
            var top = y + 7;
            var tx = cx - rw / 2 + 12;
            UiKit.text(dc, tx, top, hFont, snippet, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            UiKit.text(dc, tx, top + textH + 3, hFont, stamp, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT_DIM);
            addHit(cx - rw / 2, y, rw, ROW_H, :open, idx);
            shown++;
        }
        // Scroll affordances: chevrons + tap zones (swiping also scrolls).
        // Up is centred in the CTA/row gap with 6px padding on both sides
        // (glyph 126..135; CTA pill ends at 119, first row starts at 142).
        // Its tap zone starts just above the glyph; taps landing on the
        // row strip below resolve to the row (hitTest favors the earlier
        // rect on distance ties). Down hangs below the bottom row with the
        // same 6px gap (glyph 394..403 vs row bottom edge 387), anchored
        // to the row — not the screen edge — so it moved down with the
        // rows. The down chevron only ever shows with all 3 rows drawn.
        if (mTop > 0) {
            var cyUp = rowTop - 11;
            UiKit.chevron(dc, cx, cyUp, true);
            addHit(cx - 45, cyUp - 6, 90, 24, :page_up, 0);
        }
        if (mTop + shown < count) {
            var cyDown = rowTop + (VISIBLE_ROWS - 1) * (ROW_H + ROW_GAP) + ROW_H + 10;
            UiKit.chevron(dc, cx, cyDown, false);
            addHit(cx - 45, cyDown - 12, 90, 24, :page_down, 0);
        }
    }

    private function drawEmpty(dc, cx) as Void {
        UiKit.headerFit(dc, cx, 30, UiKit.str(Rez.Strings.ListTitle), null, Palette.TEXT_DIM, false);
        UiKit.textCentered(dc, cx, 110, Graphics.FONT_TINY, UiKit.str(Rez.Strings.EmptyTitle), Palette.TEXT);
        var lines = UiKit.wrapLines(dc, UiKit.str(Rez.Strings.EmptyHint), Graphics.FONT_XTINY, UiKit.availW(dc, 190, 16));
        var fh = dc.getFontHeight(Graphics.FONT_XTINY);
        var y = 162;
        for (var i = 0; i < lines.size(); i++) {
            var line = lines[i] as String;
            UiKit.textCentered(dc, cx, y, Graphics.FONT_XTINY, line, Palette.TEXT_DIM);
            y += fh + 3;
        }
        drawNewNoteCtaAt(dc, cx, 250);
    }

    //! CTA at an arbitrary y (empty state places it mid-screen). It is the
    //! only control on the empty screen, so it is always focused / colored.
    private function drawNewNoteCtaAt(dc, cx, py) as Void {
        var label = UiKit.str(Rez.Strings.BtnNewNote);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        var content = 20 + 10 + labelW;
        var ph = 54;
        var pw = content + 40;
        var maxW = UiKit.availW(dc, py + ph / 2, 8);
        if (pw > maxW) {
            pw = maxW;
        }
        UiKit.glowPill(dc, cx - pw / 2, py, pw, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        var x0 = cx - content / 2;
        var cy = py + ph / 2;
        UiKit.plusIcon(dc, x0 + 10, cy, 20, Palette.CYAN);
        UiKit.text(dc, x0 + 30, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.CYAN);
        addHit(cx - pw / 2, py, pw, ph, :new_note, 0);
    }
}
