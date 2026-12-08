import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Note detail view (Read): the full note text, word-wrapped inside the
//! circular safe area, with a DELETE action that asks for quick confirmation
//! (an inline overlay — no accidental deletions) before removing the note.
class NoteDetailView extends WatchUi.View {
    var mIndex;
    var mConfirming = false;
    var mHits as Array = [];

    function initialize(index) {
        View.initialize();
        mIndex = index;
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

    function doAction(action, param) as Void {
        if (action == :delete) {
            mConfirming = true;
            WatchUi.requestUpdate();
        } else if (action == :confirm_yes) {
            NoteStore.deleteNote(mIndex);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (action == :confirm_no) {
            mConfirming = false;
            WatchUi.requestUpdate();
        }
    }

    //! START button: open confirmation, or confirm while confirming.
    function selectAction() as Void {
        if (mConfirming) {
            doAction(:confirm_yes, 0);
        } else {
            doAction(:delete, 0);
        }
    }

    //! BACK button: cancel confirmation if confirming, else let the system pop.
    //! @return true when the back press was consumed.
    function cancelAction() as Boolean {
        if (mConfirming) {
            doAction(:confirm_no, 0);
            return true;
        }
        return false;
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        mHits = [];

        dc.setFill(Palette.BG);
        dc.fillRectangle(0, 0, w, h);

        if (mConfirming) {
            drawConfirm(dc, cx);
            return;
        }

        var note = NoteStore.getNote(mIndex);
        var stamp = NoteStore.formatTime(note.mTime);
        var tiny = Graphics.FONT_TINY;
        var tinyH = dc.getFontHeight(tiny);
        UiKit.textCentered(dc, cx, 40, tiny, UiKit.str(Rez.Strings.DetailTitle), Palette.TEXT_DIM);
        UiKit.textCentered(dc, cx, 40 + tinyH + 4, tiny, stamp, Palette.TEXT_DIM);

        // Body: wrapped note text, centered in the space above the delete pill.
        var font = Graphics.FONT_MEDIUM;
        var maxW = 300;
        var lines = UiKit.wrapLines(dc, note.mText, font, maxW);
        var lineH = dc.getFontHeight(font) + 6;
        var total = lines.size() * lineH - 6;
        if (total > 200) {
            font = Graphics.FONT_SMALL;
            lines = UiKit.wrapLines(dc, note.mText, font, maxW);
            lineH = dc.getFontHeight(font) + 6;
            total = lines.size() * lineH - 6;
        }
        var y = 208 - total / 2;
        for (var i = 0; i < lines.size(); i++) {
            var line = lines[i] as String;
            UiKit.textCentered(dc, cx, y, font, line, Palette.TEXT);
            y += lineH;
        }

        // Delete action (bottom, coral accent).
        var ph = 42;
        var py = 350;
        var pw = 170;
        UiKit.pill(dc, cx - pw / 2, py, pw, ph, Palette.SURFACE, Palette.RED);
        UiKit.textCentered(dc, cx, UiKit.labelY(py, ph, dc, Graphics.FONT_SMALL), Graphics.FONT_SMALL, UiKit.str(Rez.Strings.BtnDelete), Palette.RED);
        addHit(cx - pw / 2, py, pw, ph, :delete, 0);
    }

    //! Delete confirmation overlay: Delete? -> YES / NO.
    private function drawConfirm(dc, cx) {
        UiKit.textCentered(dc, cx, 124, Graphics.FONT_SMALL, UiKit.str(Rez.Strings.ConfirmTitle), Palette.TEXT);

        var note = NoteStore.getNote(mIndex);
        var lines = UiKit.wrapLines(dc, note.mText, Graphics.FONT_XTINY, 240);
        var fh = dc.getFontHeight(Graphics.FONT_XTINY);
        var shown = (lines.size() > 2) ? 2 : lines.size();
        var y = 158;
        for (var i = 0; i < shown; i++) {
            var line = lines[i] as String;
            UiKit.textCentered(dc, cx, y, Graphics.FONT_XTINY, line, Palette.TEXT_DIM);
            y += fh + 3;
        }

        var ph = 56;
        var py = 240;
        var gap = 30;
        var center = py + ph / 2;
        var half = UiKit.chordHalf(dc, center) - 4;
        var avail = half * 2 - gap;
        var bw = 150;
        if (bw * 2 > avail) {
            bw = avail / 2;
        }
        var yesX = cx - bw - gap / 2;
        var noX = cx + gap / 2;

        UiKit.pill(dc, yesX, py, bw, ph, Palette.SURFACE_HI, Palette.RED);
        UiKit.textCentered(dc, yesX + bw / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, UiKit.str(Rez.Strings.BtnYes), Palette.RED);
        addHit(yesX, py, bw, ph, :confirm_yes, 0);

        UiKit.pill(dc, noX, py, bw, ph, Palette.SURFACE, Palette.BORDER);
        UiKit.textCentered(dc, noX + bw / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, UiKit.str(Rez.Strings.BtnNo), Palette.TEXT);
        addHit(noX, py, bw, ph, :confirm_no, 0);
    }
}
