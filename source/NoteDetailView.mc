import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Note detail view (Read), measurement-driven for the round display: a
//! card holding the note text (the card is pinned to the band between the
//! header and the button grid; pages scroll with UP/DOWN or the chevron
//! zones) plus the save timestamp. Body font adapts to the note: TINY
//! while the whole note fits two lines, XTINY pages of three for anything
//! longer. Below the card sits a 2x2 grid of icon buttons — edit (pencil)
//! and duplicate (carbon copy) on the top row, back (arrow) and delete
//! (trash) on the bottom row — anchored to the bottom of the screen.
//! Edit opens the editor with the note's text (save overwrites this note
//! in place); copy opens the editor with the same text but saves it as a
//! NEW note at the top of the list, leaving the original untouched. Both
//! open over the detail screen (switchToView), so saving or backing out
//! of them lands on the notes list. Delete asks for quick confirmation
//! (inline overlay) first.
//!
//! Buttons: UP/DOWN scroll long notes (as before); on short notes they
//! move a button cursor over the four circles (cyan ring = focus, START
//! activates it, default stop = delete so START keeps opening the delete
//! confirmation). Taps always work directly on any button.
class NoteDetailView extends WatchUi.View {
    // Button-cursor stops over the 2x2 grid, in visual (reading) order.
    static const CUR_EDIT = 0;
    static const CUR_COPY = 1;
    static const CUR_BACK = 2;
    static const CUR_DEL = 3;
    static const CUR_COUNT = 4;

    var mIndex;
    var mScroll = 0;        // first visible text line (long notes)
    var mLineCount = 0;     // total wrapped lines (cached from the last paint)
    var mShownLines = 0;    // lines visible in the card
    var mConfirming = false;
    var mConfirmSel = 0;    // 0 = NO (safe default), 1 = YES
    var mCursor = CUR_DEL;  // default stop = delete (START keeps opening it)
    var mCursorActive = false;  // ring shows only after UP/DOWN or a tap
    var mHits as Array = [];

    function initialize(index) {
        View.initialize();
        mIndex = index;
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
            doAction(hit[4], hit[5]);
            return true;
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
        if (action == :edit) {
            openEditor(CreateNoteView.MODE_EDIT, mIndex);
        } else if (action == :copy) {
            openEditor(CreateNoteView.MODE_COPY, -1);
        } else if (action == :delete) {
            mCursorActive = true;
            mCursor = CUR_DEL;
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
            mCursorActive = true;
            mCursor = CUR_BACK;
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (action == :scroll_up) {
            scrollLines(-1);
        } else if (action == :scroll_down) {
            scrollLines(1);
        }
    }

    //! Open the editor over this note — via switchToView, which pops the
    //! detail and replaces it with the editor, so the view stack stays
    //! [list, editor] and saving (or backing out) lands on the notes list
    //! directly. EDIT mode saves back into mIndex; COPY mode prepends a
    //! fresh note and leaves the original untouched.
    private function openEditor(mode as Number, editIndex as Number) as Void {
        mCursorActive = true;
        mCursor = (mode == CreateNoteView.MODE_EDIT) ? CUR_EDIT : CUR_COPY;
        var note = NoteStore.getNote(mIndex);
        var editor = new CreateNoteView(mode, note.mText, editIndex);
        WatchUi.switchToView(editor, new CreateNoteDelegate(editor), WatchUi.SLIDE_IMMEDIATE);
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

    //! START button: activate the focused control when the button cursor
    //! is live (default stop = delete, so a plain START still opens the
    //! delete confirmation), else open the confirmation directly.
    function selectAction() as Void {
        if (mConfirming) {
            doAction((mConfirmSel == 1) ? :confirm_yes : :confirm_no, 0);
        } else if (mCursorActive) {
            if (mCursor == CUR_EDIT) {
                doAction(:edit, 0);
            } else if (mCursor == CUR_COPY) {
                doAction(:copy, 0);
            } else if (mCursor == CUR_BACK) {
                doAction(:back, 0);
            } else {
                doAction(:delete, 0);
            }
        } else {
            doAction(:delete, 0);
        }
    }

    //! UP / DOWN on a short note move the button cursor over the 2x2 grid
    //! (cyclically, reading order); long notes keep scrolling instead, so
    //! reading with the buttons never regresses.
    function moveFocus(delta) as Void {
        if (mLineCount > mShownLines) {
            scrollLines(delta);
            return;
        }
        mCursorActive = true;
        mCursor += delta;
        if (mCursor < 0) {
            mCursor = CUR_COUNT - 1;
        }
        if (mCursor > CUR_COUNT - 1) {
            mCursor = 0;
        }
        WatchUi.requestUpdate();
    }

    //! UP / DOWN toggle the YES / NO focus while confirming (the delegate
    //! routes to this only in that state).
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
        var stamp = NoteStore.formatStamp(note.mTime);

        // Card: wrapped body lines + stamp line (XTINY), pinned to the
        // band between the header and the 2x2 button grid so it can never
        // cover either. The band can't hold 3 TINY lines (3*51 + 50 = 203
        // > 176), so the body font adapts: TINY while the whole note fits
        // two lines, XTINY (smallest font, 3*42 + 50 = 176 fits exactly)
        // for pages of three. Lines-per-page is derived from the band
        // height, not hardcoded.
        //
        // Width: the card sits above screen centre, so its top edge is
        // the binding chord — a width fitted at the card's centre lets
        // the top corners fall off the round glass. The fit samples the
        // chord at the corner arcs' latitude (top edge + CARD_RADIUS,
        // where the outline first reaches full width) with a 12px/side
        // buffer, and re-runs after every wrap because a narrower width
        // can wrap to more lines, which grows the card and lowers its
        // top edge. The iteration reaches a stable (width, height) pair;
        // wrapping a 140-char note costs a few dozen text measurements,
        // so this is free.
        var bodyFont = Graphics.FONT_TINY;
        var bodyH = dc.getFontHeight(bodyFont);
        var lineH = bodyH + 8;
        var stampFont = Graphics.FONT_XTINY;
        var stampH = dc.getFontHeight(stampFont);
        var cardTop = 68;                 // below the header
        var cardBot = 244;                // clears the edit/copy button row
        var regionH = cardBot - cardTop;
        var rSafe = w / 2 - UiKit.BEZEL_INSET;
        var maxLines = (regionH - stampH - 16) / lineH;
        var cardW = UiKit.availW(dc, cardTop + regionH / 2, 12);
        var lines = null;
        var shown = 0;
        var cardH = 0;
        var cardY = cardTop;
        for (var pass = 0; pass < 4; pass++) {
            lines = UiKit.wrapLines(dc, note.mText, bodyFont, cardW - 32);
            if (lines.size() > maxLines && bodyFont != Graphics.FONT_XTINY) {
                // The (possibly narrowed) width wraps to more lines than
                // the band holds in TINY — drop to XTINY (3-line pages)
                // and re-wrap at the same width. This must live INSIDE
                // the loop: a note that fits 2 TINY lines at the widest
                // chord can wrap to 3 once the width is fitted to the
                // circle, and the early probe missed that.
                bodyFont = Graphics.FONT_XTINY;
                bodyH = dc.getFontHeight(bodyFont);
                lineH = bodyH + 8;
                maxLines = (regionH - stampH - 16) / lineH;
                lines = UiKit.wrapLines(dc, note.mText, bodyFont, cardW - 32);
            }
            shown = (lines.size() > maxLines) ? maxLines : lines.size();
            mLineCount = lines.size();
            mShownLines = shown;
            cardH = 10 + shown * lineH - 8 + 4 + stampH + 10;
            cardY = cardTop + (regionH - cardH) / 2;
            if (cardY < cardTop) {
                cardY = cardTop;  // never cover the buttons
            }
            // Fit to the chord at whichever card edge is farther from
            // screen centre, sampled at the corner arcs' latitude.
            var dyT = (cardY + UiKit.CARD_RADIUS) - h / 2;
            var dyB = (cardY + cardH - UiKit.CARD_RADIUS) - h / 2;
            var dy = (dyT.abs() > dyB.abs()) ? dyT : dyB;
            var fitW = 150;
            if (rSafe > dy.abs()) {
                fitW = Math.round(2 * Math.sqrt(rSafe * rSafe - dy * dy) - 24);
            }
            if (fitW < cardW) {
                cardW = fitW;
            }
            if (cardW < 150) {
                cardW = 150;
            }
        }
        var cardX = cx - cardW / 2;
        UiKit.card(dc, cardX, cardY, cardW, cardH, Palette.CARD, Palette.BORDER);
        var tx = cardX + 16;
        var ty = cardY + 10;
        for (var i = 0; i < shown; i++) {
            var line = lines[mScroll + i] as String;
            UiKit.text(dc, tx, ty, bodyFont, line, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            ty += lineH;
        }
        UiKit.text(dc, tx, ty - 8 + 4, stampFont, stamp, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT_DIM);

        // Scroll affordances inside/under the card when the note is long.
        var moreBelow = (mScroll + shown < lines.size());
        if (mScroll > 0) {
            UiKit.chevron(dc, cx, cardY - 2, true);
            addHit(cardX, cardY - 12, cardW, 14, :scroll_up, 0);
        }
        if (moreBelow) {
            UiKit.chevron(dc, cx, cardY + cardH + 6, false);
            addHit(cardX, cardY + cardH - 2, cardW, 14, :scroll_down, 0);
        }

        // 2x2 icon buttons, anchored to the screen bottom (not to the
        // card): edit (pencil) + copy (carbon copy) on the top row, back
        // (arrow) + delete (trash) below. Red stays reserved for delete;
        // the other three rest neutral. The cyan ring marks the button
        // cursor's focus and appears only once the cursor is engaged
        // (UP/DOWN on short notes, or a tap/START on one of the buttons),
        // so the resting screen looks exactly as before.
        var d = 60;
        var colOff = 44;      // button centers at cx ± 44
        var topCy = 288;      // edit | copy
        var botCy = 354;      // back | delete
        var cur = mCursorActive ? mCursor : -1;

        drawIconCircle(dc, cx - colOff, topCy, d, cur == CUR_EDIT, Palette.CARD, Palette.BORDER);
        UiKit.pencilIcon(dc, cx - colOff, topCy, 26, Palette.TEXT);
        addHit(cx - colOff - d / 2, topCy - d / 2, d, d, :edit, 0);

        drawIconCircle(dc, cx + colOff, topCy, d, cur == CUR_COPY, Palette.CARD, Palette.BORDER);
        UiKit.copyIcon(dc, cx + colOff, topCy, 26, Palette.TEXT);
        addHit(cx + colOff - d / 2, topCy - d / 2, d, d, :copy, 0);

        drawIconCircle(dc, cx - colOff, botCy, d, cur == CUR_BACK, Palette.CARD, Palette.BORDER);
        UiKit.backArrowIcon(dc, cx - colOff, botCy, 26, Palette.TEXT);
        addHit(cx - colOff - d / 2, botCy - d / 2, d, d, :back, 0);

        drawIconCircle(dc, cx + colOff, botCy, d, cur == CUR_DEL, Palette.RED_GLOW, Palette.RED);
        UiKit.trashIcon(dc, cx + colOff, botCy, 26, Palette.RED);
        addHit(cx + colOff - d / 2, botCy - d / 2, d, d, :delete, 0);
    }

    //! One circular icon button: soft cyan halo + ring when focused,
    //! otherwise the resting fill/stroke pair.
    private function drawIconCircle(dc, cx, cy, d, focused as Boolean, fill, stroke) as Void {
        if (focused) {
            dc.setFill(UiKit.opaque(Palette.CYAN_GLOW));
            dc.fillCircle(cx, cy, d / 2 + 3);
        }
        dc.setFill(UiKit.opaque(focused ? Palette.CARD_HI : fill));
        dc.setStroke(UiKit.opaque(focused ? Palette.CYAN : stroke));
        dc.fillCircle(cx, cy, d / 2);
        dc.drawCircle(cx, cy, d / 2);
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

        // Focused pill (button cursor) gets the cyan focus ring + glow and
        // is the only colored element; resting pills are neutral gray.
        if (mConfirmSel == 1) {
            UiKit.glowPill(dc, yesX, py, yesW, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, yesX, py, yesW, ph, Palette.CARD_HI, Palette.BORDER);
        }
        UiKit.textCentered(dc, yesX + yesW / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, yesLabel, mConfirmSel == 1 ? Palette.CYAN : Palette.TEXT);
        addHit(yesX, py, yesW, ph, :confirm_yes, 0);

        if (mConfirmSel == 0) {
            UiKit.glowPill(dc, noX, py, noW, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, noX, py, noW, ph, Palette.CARD, Palette.BORDER);
        }
        UiKit.textCentered(dc, noX + noW / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, noLabel, mConfirmSel == 0 ? Palette.CYAN : Palette.TEXT);
        addHit(noX, py, noW, ph, :confirm_no, 0);
    }
}
