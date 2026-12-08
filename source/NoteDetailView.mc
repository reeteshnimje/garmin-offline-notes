import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Note detail view (Read), measurement-driven for the round display: a
//! card holding the note text (up to 3 lines at once — longer notes scroll
//! with UP/DOWN or the chevron zones) plus "Saved: <stamp>", a red accent
//! dot on the card border, a glowing "trash DELETE NOTE" capsule, and a
//! "← Back to Notes" pill. Delete asks for quick confirmation (inline
//! overlay — no accidental deletions) before removing the note.
class NoteDetailView extends WatchUi.View {
    static const MAX_LINES = 3;

    var mIndex;
    var mScroll = 0;      // first visible text line (long notes)
    var mLineCount = 0;   // total wrapped lines (cached from the last paint)
    var mShownLines = 0;  // lines visible in the card
    var mConfirming = false;
    var mConfirmSel = 0;  // 0 = NO (safe default), 1 = YES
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

    //! Long-press forgiveness: a hold acts as a tap on the same control, so
    //! a slightly slow press on YES / NO / DELETE still does what the user
    //! meant (an unconsumed hold would otherwise fall through to the
    //! system's SELECT fallback and cancel the dialog).
    function handleHold(x, y) as Boolean {
        return handleTap(x, y);
    }

    function doAction(action, param) as Void {
        if (action == :delete) {
            mConfirming = true;
            mConfirmSel = 0;  // safe default: NO
            mScroll = 0;
            WatchUi.requestUpdate();
        } else if (action == :confirm_yes) {
            mConfirmSel = 1;
            NoteStore.deleteNote(mIndex);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (action == :confirm_no) {
            mConfirmSel = 0;
            mConfirming = false;
            WatchUi.requestUpdate();
        } else if (action == :back) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (action == :scroll_up) {
            scrollLines(-1);
        } else if (action == :scroll_down) {
            scrollLines(1);
        }
    }

    //! UP / DOWN scroll long notes (line counts cached from the last paint).
    function scrollLines(delta) as Void {
        var maxScroll = mLineCount - mShownLines;
        if (maxScroll < 0) {
            maxScroll = 0;
        }
        mScroll += delta;
        if (mScroll < 0) {
            mScroll = 0;
        }
        if (mScroll > maxScroll) {
            mScroll = maxScroll;
        }
        WatchUi.requestUpdate();
    }

    //! START button: open confirmation, or activate the focused YES/NO.
    function selectAction() as Void {
        if (mConfirming) {
            doAction((mConfirmSel == 1) ? :confirm_yes : :confirm_no, 0);
        } else {
            doAction(:delete, 0);
        }
    }

    //! UP / DOWN toggle the YES / NO focus while confirming; they scroll
    //! the note otherwise.
    function moveConfirmSel(delta) as Void {
        mConfirmSel = (mConfirmSel == 0) ? 1 : 0;
        WatchUi.requestUpdate();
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

        UiKit.headerFit(dc, cx, 30, UiKit.str(Rez.Strings.DetailTitle), null, Palette.TEXT, false);

        var note = NoteStore.getNote(mIndex);
        var stamp = Lang.format(UiKit.str(Rez.Strings.SavedFmt), [NoteStore.formatStamp(note.mTime)]);

        // Card: up to MAX_LINES wrapped TINY lines + stamp line (XTINY).
        var cardW = 300;
        var cardX = cx - cardW / 2;
        var inner = cardW - 32;
        var bodyFont = Graphics.FONT_TINY;
        var bodyH = dc.getFontHeight(bodyFont);
        var lineH = bodyH + 8;
        var stampFont = Graphics.FONT_XTINY;
        var stampH = dc.getFontHeight(stampFont);
        var lines = UiKit.wrapLines(dc, note.mText, bodyFont, inner);
        var shown = (lines.size() > MAX_LINES) ? MAX_LINES : lines.size();
        mLineCount = lines.size();
        mShownLines = shown;
        var cardH = 10 + shown * lineH - 8 + 4 + stampH + 10;
        var cardY = 70;
        UiKit.card(dc, cardX, cardY, cardW, cardH, Palette.CARD, Palette.BORDER);
        var tx = cardX + 16;
        var ty = cardY + 10;
        for (var i = 0; i < shown; i++) {
            var line = lines[mScroll + i] as String;
            UiKit.text(dc, tx, ty, bodyFont, line, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            ty += lineH;
        }
        UiKit.text(dc, tx, ty - 8 + 4, stampFont, stamp, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT_DIM);
        // Red accent dot sitting on the top border of the card.
        dc.setFill(UiKit.opaque(Palette.RED));
        dc.fillCircle(cardX + cardW * 42 / 100, cardY, 5);

        // Scroll affordances inside/under the card when the note is long.
        var moreBelow = (mScroll + shown < lines.size());
        if (mScroll > 0) {
            UiKit.chevron(dc, cx, cardY - 2, true);
            addHit(cardX, cardY - 12, cardW, 14, :scroll_up, 0);
        }
        if (moreBelow) {
            UiKit.chevron(dc, cx, cardY + cardH + 2, false);
            addHit(cardX, cardY + cardH - 2, cardW, 14, :scroll_down, 0);
        }

        // Glowing DELETE NOTE capsule with trash icon.
        var dy = cardY + cardH + 14;
        var delLabel = UiKit.str(Rez.Strings.BtnDelete);
        var delW = dc.getTextWidthInPixels(delLabel, Graphics.FONT_XTINY);
        var content = 22 + 10 + delW;
        var ph = 42;
        var pw = content + 28;
        var maxW = UiKit.availW(dc, dy + ph / 2, 8);
        if (pw > maxW) {
            pw = maxW;
        }
        UiKit.glowPill(dc, cx - pw / 2, dy, pw, ph, Palette.CARD, Palette.RED, Palette.RED_GLOW);
        var x0 = cx - content / 2;
        var icy = dy + ph / 2;
        UiKit.trashIcon(dc, x0 + 11, icy, 22, Palette.RED);
        UiKit.text(dc, x0 + 32, UiKit.labelY(dy, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, delLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.RED);
        addHit(cx - pw / 2, dy, pw, ph, :delete, 0);

        // "← Back to Notes" pill (label falls back to "Back" when tight).
        var by = dy + ph + 8;
        var bh = 42;
        var backLabel = UiKit.str(Rez.Strings.BtnBackNotes);
        var backContent = 14 + 5 + dc.getTextWidthInPixels(backLabel, Graphics.FONT_XTINY);
        if (backContent + 24 > UiKit.availW(dc, by + bh / 2, 6)) {
            backLabel = "Back";
        }
        var bw = UiKit.backPill(dc, cx, by, bh, backLabel);
        addHit(cx - bw / 2, by, bw, bh, :back, 0);
    }

    //! Delete confirmation overlay: "Delete this note?" -> YES / NO.
    private function drawConfirm(dc, cx) as Void {
        UiKit.textCentered(dc, cx, 96, Graphics.FONT_TINY, UiKit.str(Rez.Strings.ConfirmTitle), Palette.TEXT);

        // Snippet preview card.
        var note = NoteStore.getNote(mIndex);
        var lines = UiKit.wrapLines(dc, note.mText, Graphics.FONT_XTINY, 250);
        var fh = dc.getFontHeight(Graphics.FONT_XTINY);
        var shownL = (lines.size() > 2) ? 2 : lines.size();
        var cardW = 280;
        var cardH = 10 + shownL * (fh + 3) - 3 + 10;
        var cardY = 152;
        UiKit.card(dc, cx - cardW / 2, cardY, cardW, cardH, Palette.CARD, Palette.BORDER);
        var y = cardY + 10;
        for (var i = 0; i < shownL; i++) {
            var line = lines[i] as String;
            UiKit.textCentered(dc, cx, y, Graphics.FONT_XTINY, line, Palette.TEXT_DIM);
            y += fh + 3;
        }

        // YES (glowing red) / NO (neutral), width from measured labels.
        var yesLabel = UiKit.str(Rez.Strings.BtnYes);
        var noLabel = UiKit.str(Rez.Strings.BtnNo);
        var yesW = dc.getTextWidthInPixels(yesLabel, Graphics.FONT_XTINY) + 40;
        var noW = dc.getTextWidthInPixels(noLabel, Graphics.FONT_XTINY) + 40;
        var ph = 46;
        var py = cardY + cardH + 12;
        var gap = 20;
        var total = yesW + noW + gap;
        var avail = UiKit.availW(dc, py + ph / 2, 10);
        if (total > avail) {
            var scale = avail * 1.0 / total;
            yesW = (yesW * scale) as Number;
            noW = (noW * scale) as Number;
        }
        var yesX = cx - total / 2;
        var noX = yesX + yesW + gap;

        // Focused pill (button cursor) gets the cyan focus ring + glow.
        if (mConfirmSel == 1) {
            UiKit.glowPill(dc, yesX, py, yesW, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, yesX, py, yesW, ph, Palette.CARD_HI, Palette.RED);
        }
        UiKit.textCentered(dc, yesX + yesW / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, yesLabel, Palette.RED);
        addHit(yesX, py, yesW, ph, :confirm_yes, 0);

        if (mConfirmSel == 0) {
            UiKit.glowPill(dc, noX, py, noW, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, noX, py, noW, ph, Palette.CARD, Palette.BORDER);
        }
        UiKit.textCentered(dc, noX + noW / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, noLabel, Palette.TEXT);
        addHit(noX, py, noW, ph, :confirm_no, 0);
    }
}
