import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Note detail view (Read), matching the design: document-icon header, a
//! card holding the note text plus "Saved: <stamp>" with a small red accent
//! dot on its border, a glowing "trash DELETE NOTE" capsule, and a
//! "← Back to Notes" pill. Delete asks for quick confirmation (inline
//! overlay — no accidental deletions) before removing the note.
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
        } else if (action == :back) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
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

    function onUpdate(dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        mHits = [];

        dc.setFill(UiKit.opaque(Palette.BG));
        dc.fillRectangle(0, 0, w, h);

        if (mConfirming) {
            drawConfirm(dc, cx);
            return;
        }

        UiKit.header(dc, cx, 38, UiKit.str(Rez.Strings.DetailTitle), null, Palette.TEXT);

        // Note card: wrapped text + "Saved: <stamp>", red accent dot.
        var note = NoteStore.getNote(mIndex);
        var stamp = Lang.format(UiKit.str(Rez.Strings.SavedFmt), [NoteStore.formatStamp(note.mTime)]);
        var cardW = 300;
        var cardX = cx - cardW / 2;
        var inner = cardW - 32;
        var font = Graphics.FONT_MEDIUM;
        var lines = UiKit.wrapLines(dc, note.mText, font, inner);
        var lineH = dc.getFontHeight(font) + 6;
        var stampH = dc.getFontHeight(Graphics.FONT_TINY);
        var cardH = 16 + lines.size() * lineH - 6 + 10 + stampH + 16;
        if (cardH > 150) {
            font = Graphics.FONT_SMALL;
            lines = UiKit.wrapLines(dc, note.mText, font, inner);
            lineH = dc.getFontHeight(font) + 6;
            cardH = 16 + lines.size() * lineH - 6 + 10 + stampH + 16;
        }
        var cardY = 96;
        UiKit.card(dc, cardX, cardY, cardW, cardH, Palette.CARD, Palette.BORDER);
        var tx = cardX + 16;
        var ty = cardY + 16;
        for (var i = 0; i < lines.size(); i++) {
            var line = lines[i] as String;
            UiKit.text(dc, tx, ty, font, line, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            ty += lineH;
        }
        UiKit.text(dc, tx, ty - 6 + 10, Graphics.FONT_TINY, stamp, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT_DIM);
        // Red accent dot sitting on the top border of the card.
        dc.setFill(UiKit.opaque(Palette.RED));
        dc.fillCircle(cardX + cardW * 42 / 100, cardY, 5);

        // Glowing DELETE NOTE capsule with trash icon.
        var dy = cardY + cardH + 24;
        var pw = 260;
        var ph = 54;
        UiKit.glowPill(dc, cx - pw / 2, dy, pw, ph, Palette.CARD, Palette.RED, Palette.RED_GLOW);
        var label = UiKit.str(Rez.Strings.BtnDelete);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_MEDIUM);
        var iconS = 22;
        var x0 = cx - (iconS + 10 + labelW) / 2;
        var icy = dy + ph / 2;
        UiKit.trashIcon(dc, x0 + iconS / 2, icy, iconS, Palette.RED);
        UiKit.text(dc, x0 + iconS + 10, UiKit.labelY(dy, ph, dc, Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.RED);
        addHit(cx - pw / 2, dy, pw, ph, :delete, 0);

        // "← Back to Notes" pill.
        var by = dy + ph + 16;
        var bw = 190;
        var bh = 40;
        var half = UiKit.chordHalf(dc, by + bh / 2) - 4;
        if (bw > half * 2) {
            bw = half * 2;
        }
        UiKit.backPill(dc, cx, by, bw, bh, UiKit.str(Rez.Strings.BtnBackNotes));
        addHit(cx - bw / 2, by, bw, bh, :back, 0);
    }

    //! Delete confirmation overlay: "Delete this note?" -> YES / NO.
    private function drawConfirm(dc, cx) as Void {
        UiKit.textCentered(dc, cx, 116, Graphics.FONT_MEDIUM, UiKit.str(Rez.Strings.ConfirmTitle), Palette.TEXT);

        // Snippet preview card.
        var note = NoteStore.getNote(mIndex);
        var lines = UiKit.wrapLines(dc, note.mText, Graphics.FONT_TINY, 250);
        var fh = dc.getFontHeight(Graphics.FONT_TINY);
        var shownL = (lines.size() > 2) ? 2 : lines.size();
        var cardW = 280;
        var cardH = 12 + shownL * (fh + 3) - 3 + 12;
        var cardY = 156;
        UiKit.card(dc, cx - cardW / 2, cardY, cardW, cardH, Palette.CARD, Palette.BORDER);
        var y = cardY + 12;
        for (var i = 0; i < shownL; i++) {
            var line = lines[i] as String;
            UiKit.textCentered(dc, cx, y, Graphics.FONT_TINY, line, Palette.TEXT_DIM);
            y += fh + 3;
        }

        // YES (glowing red) / NO (neutral).
        var ph = 52;
        var py = cardY + cardH + 22;
        var gap = 26;
        var center = py + ph / 2;
        var half = UiKit.chordHalf(dc, center) - 4;
        var avail = half * 2 - gap;
        var bw = 148;
        if (bw * 2 > avail) {
            bw = avail / 2;
        }
        var yesX = cx - bw - gap / 2;
        var noX = cx + gap / 2;

        UiKit.glowPill(dc, yesX, py, bw, ph, Palette.CARD_HI, Palette.RED, Palette.RED_GLOW);
        UiKit.textCentered(dc, yesX + bw / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, UiKit.str(Rez.Strings.BtnYes), Palette.RED);
        addHit(yesX, py, bw, ph, :confirm_yes, 0);

        UiKit.pill(dc, noX, py, bw, ph, Palette.CARD, Palette.BORDER);
        UiKit.textCentered(dc, noX + bw / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_MEDIUM), Graphics.FONT_MEDIUM, UiKit.str(Rez.Strings.BtnNo), Palette.TEXT);
        addHit(noX, py, bw, ph, :confirm_no, 0);
    }
}
