import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Root view (Read): saved notes, newest first, plus an empty state.
//! Matches the design: document-icon header ("NOTES • 3 SAVED"), glowing
//! cyan "+ NEW NOTE" capsule, card-style rows with left-aligned text and
//! relative timestamps, scroll chevrons. Supports touch (tap rows / CTA,
//! swipe or chevrons to scroll) and physical buttons (UP/DOWN move the
//! selection, START opens, BACK exits via the system prompt).
class NotesListView extends WatchUi.View {
    static const VISIBLE_ROWS = 3;
    static const ROW_H = 58;
    static const ROW_GAP = 8;

    var mSelected = 0;  // selected note index in the store
    var mTop = 0;       // first visible row index
    var mHits as Array = [];  // hit-test rects refreshed every paint

    function initialize() {
        View.initialize();
    }

    //! Register a tappable rect for the next frame: [x, y, w, h, action, param].
    function addHit(x, y, w, h, action, param) as Void {
        mHits.add([x, y, w, h, action, param]);
    }

    //! @return true when the tap landed on a control.
    function handleTap(x, y) as Boolean {
        for (var i = 0; i < mHits.size(); i++) {
            var r = mHits[i] as Array;
            if (x >= r[0] && x < r[0] + r[2] && y >= r[1] && y < r[1] + r[3]) {
                doAction(r[4], r[5]);
                return true;
            }
        }
        return false;
    }

    //! Actions shared by touch and physical buttons.
    function doAction(action, param) as Void {
        if (action == :new_note) {
            var editor = new CreateNoteView();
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

    //! START button / tapping the list when empty.
    function selectAction() as Void {
        if (NoteStore.getCount() == 0) {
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
        if (mSelected < 0) {
            mSelected = 0;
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

        dc.setFill(UiKit.opaque(Palette.BG));
        dc.fillRectangle(0, 0, w, h);

        var count = NoteStore.getCount();
        if (count == 0) {
            drawEmpty(dc, cx, h / 2);
            return;
        }

        // The store may have changed underneath us (add/delete) — re-clamp.
        if (mSelected > count - 1) {
            mSelected = count - 1;
        }
        if (mSelected < 0) {
            mSelected = 0;
        }
        clampTop();

        var countStr = Lang.format(UiKit.str(Rez.Strings.CountFmt), [count]);
        UiKit.header(dc, cx, 38, UiKit.str(Rez.Strings.ListTitle), countStr, Palette.TEXT_DIM);

        drawNewNoteCta(dc, cx);
        drawRows(dc, cx, count);
    }

    //! Glowing cyan "+ NEW NOTE" capsule.
    private function drawNewNoteCta(dc, cx) as Void {
        var pw = 240;
        var ph = 54;
        var py = 94;
        UiKit.glowPill(dc, cx - pw / 2, py, pw, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        var label = UiKit.str(Rez.Strings.BtnNewNote);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_MEDIUM);
        var iconS = 20;
        var x0 = cx - (iconS + 10 + labelW) / 2;
        var cy = py + ph / 2;
        UiKit.plusIcon(dc, x0 + iconS / 2, cy, iconS, Palette.CYAN);
        UiKit.text(dc, x0 + iconS + 10, UiKit.labelY(py, ph, dc, Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.CYAN);
        addHit(cx - pw / 2, py, pw, ph, :new_note, 0);
    }

    private function drawRows(dc, cx, count) as Void {
        var hFont = Graphics.FONT_MEDIUM;
        var tFont = Graphics.FONT_TINY;
        var textH = dc.getFontHeight(hFont);
        var timeH = dc.getFontHeight(tFont);
        var rowTop = 156;
        var shown = 0;
        for (var r = 0; r < VISIBLE_ROWS; r++) {
            var idx = mTop + r;
            if (idx >= count) {
                break;
            }
            var y = rowTop + r * (ROW_H + ROW_GAP);
            var half = UiKit.chordHalf(dc, y + ROW_H / 2) - 4;
            var avail = half * 2;
            var rw = (avail < 300) ? avail : 300;
            var selected = (idx == mSelected);
            var fill = selected ? Palette.CARD_HI : Palette.CARD;
            var border = selected ? Palette.BORDER_HI : Palette.BORDER;
            UiKit.card(dc, cx - rw / 2, y, rw, ROW_H, fill, border);

            var note = NoteStore.getNote(idx);
            var inner = rw - 28;
            var snippet = UiKit.fitLine(dc, note.mText, hFont, inner);
            var stamp = NoteStore.formatStamp(note.mTime);
            var blockH = textH + 5 + timeH;
            var top = y + (ROW_H - blockH) / 2;
            var tx = cx - rw / 2 + 14;
            UiKit.text(dc, tx, top, hFont, snippet, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            UiKit.text(dc, tx, top + textH + 5, tFont, stamp, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT_DIM);
            addHit(cx - rw / 2, y, rw, ROW_H, :open, idx);
            shown++;
        }
        // Scroll affordances: chevron + tap zone (swiping also scrolls).
        if (mTop > 0) {
            UiKit.chevron(dc, cx, 76, true);
            addHit(cx - 45, 62, 90, 26, :page_up, 0);
        }
        if (mTop + shown < count) {
            UiKit.chevron(dc, cx, 372, false);
            addHit(cx - 45, 360, 90, 26, :page_down, 0);
        }
    }

    private function drawEmpty(dc, cx, cy) as Void {
        UiKit.header(dc, cx, 38, UiKit.str(Rez.Strings.ListTitle), null, Palette.TEXT_DIM);
        UiKit.textCentered(dc, cx, 148, Graphics.FONT_MEDIUM, UiKit.str(Rez.Strings.EmptyTitle), Palette.TEXT);
        var lines = UiKit.wrapLines(dc, UiKit.str(Rez.Strings.EmptyHint), Graphics.FONT_TINY, 260);
        var fh = dc.getFontHeight(Graphics.FONT_TINY);
        var y = 188;
        for (var i = 0; i < lines.size(); i++) {
            var line = lines[i] as String;
            UiKit.textCentered(dc, cx, y, Graphics.FONT_TINY, line, Palette.TEXT_DIM);
            y += fh + 4;
        }
        var pw = 240;
        var ph = 54;
        var py = 248;
        UiKit.glowPill(dc, cx - pw / 2, py, pw, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        var label = UiKit.str(Rez.Strings.BtnNewNote);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_MEDIUM);
        var iconS = 20;
        var x0 = cx - (iconS + 10 + labelW) / 2;
        var cy2 = py + ph / 2;
        UiKit.plusIcon(dc, x0 + iconS / 2, cy2, iconS, Palette.CYAN);
        UiKit.text(dc, x0 + iconS + 10, UiKit.labelY(py, ph, dc, Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.CYAN);
        addHit(cx - pw / 2, py, pw, ph, :new_note, 0);
    }
}
