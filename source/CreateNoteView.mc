import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

//! Create view (Create): two-step text entry built for the circular display.
//! All sizes are measurement-driven (fr265's smallest font is 34px tall).
//!
//!   Step 1 — 4x2 grid of character groups (each label IS the group's
//!            characters) + icon-only DEL / SPACE utility keys. The green
//!            inline floppy SAVE sits inside the right end of the text box.
//!   Step 2 — the expanded characters of the active group as large pills
//!            (2/2/1 for five chars, 2/2 for four, 3/3/3 for the symbol
//!            group); tapping a character appends it and returns to step 1.
//!
//! Both steps share the NEW NOTE header with a live character counter and
//! the auto-scrolling text box with a blinking cursor. No prompt lines:
//! the keys themselves say what they do, and the freed bands go to the
//! controls.
class CreateNoteView extends WatchUi.View {
    static const MAX_CHARS = 140;

    static const STEP_GROUPS = 1;
    static const STEP_CHARS = 2;

    //! Button cursor stops in step 1, in visual (top-to-bottom) order:
    //! SAVE lives inside the text box, then the 8 group pills (cursor
    //! values 1..8 = groups 0..7), then the utility bar. Every control on
    //! this screen is reachable with the buttons alone.
    static const CTRL_SAVE = 0;
    static const CTRL_DEL = 9;
    static const CTRL_SPACE = 10;
    static const CTRL_COUNT = 11;

    var mStep = STEP_GROUPS;
    var mGroup = 0;    // active group (step 2)
    var mCursor = 0;   // highlighted group / character (button navigation)
    var mText = "";
    var mCursorOn = true;
    var mFeedback = null;
    var mConfirming = false;  // discard confirmation overlay
    var mConfirmSel = 0;      // 0 = KEEP (safe default), 1 = DISCARD
    var mHits as Array = [];  // hit-test rects refreshed every paint
    var mBlinkTimer = null;
    var mFeedbackTimer = null;

    function initialize() {
        View.initialize();
        mBlinkTimer = new Timer.Timer();
        mFeedbackTimer = new Timer.Timer();
    }

    function onShow() {
        mBlinkTimer.start(method(:blink), 550, true);
    }

    function onHide() {
        mBlinkTimer.stop();
        mFeedbackTimer.stop();
    }

    //! Blink the text box cursor.
    function blink() as Boolean {
        mCursorOn = !mCursorOn;
        WatchUi.requestUpdate();
        return true;
    }

    //! Auto-clear the transient feedback line in the header.
    function clearFeedback() as Boolean {
        mFeedback = null;
        WatchUi.requestUpdate();
        return false;
    }

    function showFeedback(msg) as Void {
        mFeedback = msg;
        mFeedbackTimer.stop();
        mFeedbackTimer.start(method(:clearFeedback), 1600, false);
        WatchUi.requestUpdate();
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
            UiKit.dbg("CREATE tap(" + x + "," + y + ") -> action=" + hit[4] + " param=" + hit[5]);
            doAction(hit[4], hit[5]);
            return true;
        }
        UiKit.dbg("CREATE tap(" + x + "," + y + ") MISS n=" + mHits.size() + " step=" + mStep);
        return false;
    }

    //! Long-press support: holding DEL removes the last word. Holding any
    //! other control is forgiven and treated as a tap on it.
    function handleHold(x, y) as Boolean {
        var hit = UiKit.hitTest(mHits, x, y);
        if (hit == null) {
            return false;
        }
        if (hit[4] == :del) {
            doAction(:del_word, 0);
            return true;
        }
        doAction(hit[4], hit[5]);
        return true;
    }

    //! Actions shared by touch and physical buttons. Touch activations move
    //! the button cursor to the same control, so a later START (or the next
    //! button session) continues from where the user last interacted.
    function doAction(action, param) as Void {
        if (action == :save) {
            mCursor = CTRL_SAVE;
            save();
        } else if (action == :del) {
            mCursor = CTRL_DEL;
            deleteLast();
        } else if (action == :del_word) {
            deleteWord();
        } else if (action == :space) {
            mCursor = CTRL_SPACE;
            appendText(" ");
        } else if (action == :group) {
            openGroup(param);
        } else if (action == :char) {
            appendGroupChar(param);
        } else if (action == :groups) {
            backToGroups();
        } else if (action == :back_list) {
            requestBack();
        } else if (action == :confirm_discard) {
            // Abandon the draft (nothing was saved) and return to the list.
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (action == :confirm_keep) {
            mConfirming = false;
            mCursorOn = true;
            WatchUi.requestUpdate();
        } else if (action == :cursor) {
            moveCursor(param);
        }
    }

    //! START button: activate the control the button cursor is on.
    function selectFocused() as Void {
        if (mConfirming) {
            doAction((mConfirmSel == 1) ? :confirm_discard : :confirm_keep, 0);
            return;
        }
        if (mStep == STEP_GROUPS) {
            if (mCursor == CTRL_SAVE) {
                save();
            } else if (mCursor == CTRL_DEL) {
                deleteLast();
            } else if (mCursor == CTRL_SPACE) {
                appendText(" ");
            } else if (mCursor >= 1 && mCursor <= 8) {
                openGroup(mCursor - 1);
            }
        } else {
            doAction(:char, mCursor);
        }
    }

    function moveCursor(delta) as Void {
        if (mConfirming) {
            // UP / DOWN toggle the DISCARD / KEEP focus while confirming.
            mConfirmSel = (mConfirmSel == 0) ? 1 : 0;
            WatchUi.requestUpdate();
            return;
        }
        var size = (mStep == STEP_GROUPS) ? CTRL_COUNT : KeyGroups.chars(mGroup).size();
        if (size == 0) {
            return;
        }
        mCursor += delta;
        if (mCursor < 0) {
            mCursor = size - 1;
        }
        if (mCursor > size - 1) {
            mCursor = 0;
        }
        WatchUi.requestUpdate();
    }

    private function openGroup(g) as Void {
        UiKit.dbg("openGroup g=" + g);
        mGroup = g;
        mCursor = 0;
        mStep = STEP_CHARS;
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    private function backToGroups() as Void {
        mStep = STEP_GROUPS;
        mCursor = mGroup + 1;  // control index of the group we came from
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    private function appendGroupChar(ci) as Void {
        var chars = KeyGroups.chars(mGroup) as Array;
        if (ci >= 0 && ci < chars.size()) {
            appendText(chars[ci] as String);
        }
        backToGroups();
    }

    function appendText(str) as Void {
        if (mText.length() >= MAX_CHARS) {
            showFeedback(Lang.format(UiKit.str(Rez.Strings.MsgMax), [MAX_CHARS]));
            return;
        }
        mText = mText + str;
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    private function deleteLast() as Void {
        var len = mText.length();
        if (len == 0) {
            return;
        }
        mText = mText.substring(0, len - 1);
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    //! Remove the trailing word (and any trailing spaces) in one tap-hold.
    private function deleteWord() as Void {
        var len = mText.length();
        if (len == 0) {
            return;
        }
        var i = len - 1;
        while (i >= 0 && mText.substring(i, i + 1).equals(" ")) {
            i--;
        }
        var j = i;
        while (j >= 0 && !mText.substring(j, j + 1).equals(" ")) {
            j--;
        }
        mText = mText.substring(0, j + 1);
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    //! BACK intent (touch circle or hardware key): with text in the box,
    //! confirm the discard first so a stray press can't lose a draft;
    //! an empty box just returns to the list.
    function requestBack() as Void {
        if (UiKit.trim(mText).length() > 0) {
            mConfirming = true;
            mConfirmSel = 0;  // safe default: KEEP
            WatchUi.requestUpdate();
        } else {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        }
    }

    //! Inline save (green check): rejects whitespace-only text, persists to
    //! NoteStore and pops back to the notes list.
    function save() as Void {
        var t = UiKit.trim(mText);
        if (t.length() == 0) {
            showFeedback(UiKit.str(Rez.Strings.MsgEmpty));
            return;
        }
        if (!NoteStore.addNote(t)) {
            showFeedback(UiKit.str(Rez.Strings.MsgFull));
            return;
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }

    function onUpdate(dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        mHits = [];

        dc.setFill(UiKit.opaque(Palette.BG));
        dc.fillRectangle(0, 0, w, h);

        if (mConfirming) {
            drawDiscardConfirm(dc, cx);
            return;
        }

        drawEditorTop(dc, cx, mStep == STEP_GROUPS);
        if (mStep == STEP_GROUPS) {
            drawGroups(dc, cx);
        } else {
            drawChars(dc, cx);
        }
        if (UiKit.DEBUG) {
            var dump = "CREATE RECTS n=" + mHits.size() + " step=" + mStep + " group=" + mGroup + ":";
            for (var i = 0; i < mHits.size(); i++) {
                var r = mHits[i] as Array;
                dump += " [" + r[0] + "," + r[1] + "," + r[2] + "," + r[3] + "]";
            }
            UiKit.dbg(dump);
        }
    }

    //! Shared top: header (NEW NOTE / transient feedback) and the text
    //! box card with blinking cursor. The green inline floppy SAVE lives
    //! inside the right end of the box (step 1 only, per the design).
    private function drawEditorTop(dc, cx, withSave as Boolean) as Void {
        if (mFeedback != null) {
            UiKit.textCentered(dc, cx, 30, Graphics.FONT_XTINY, mFeedback, Palette.AMBER);
        } else {
            UiKit.headerFit(dc, cx, 30, UiKit.str(Rez.Strings.CreateTitle), null, Palette.TEXT_DIM, true);
        }

        // Text box card (y 68..118).
        var boxY = 68;
        var boxH = 50;
        var boxW = 300;
        var boxX = cx - boxW / 2;
        UiKit.card(dc, boxX, boxY, boxW, boxH, Palette.CARD, Palette.BORDER);

        var textR = boxX + boxW - 14;
        if (withSave) {
            // Icon-only save (floppy) inside the box's right end — no
            // label, so the note text keeps the room. Green marks the
            // primary action; the cyan ring marks the button focus.
            var saveSel = (mCursor == CTRL_SAVE);
            var sw = 44;
            var sh = 42;
            var sx = boxX + boxW - sw - 6;
            var sy = boxY + (boxH - sh) / 2;
            if (saveSel) {
                UiKit.glowPill(dc, sx, sy, sw, sh, Palette.GREEN_FILL, Palette.CYAN, Palette.CYAN_GLOW);
            } else {
                UiKit.pill(dc, sx, sy, sw, sh, Palette.GREEN_FILL, Palette.GREEN);
            }
            UiKit.floppyIcon(dc, sx + sw / 2, sy + sh / 2, 20, Palette.GREEN);
            addHit(sx, sy, sw, sh, :save, 0);
            textR = sx - 8;
        }

        // Text with a blinking cursor, auto-scrolled to keep the tail visible.
        var font = Graphics.FONT_XTINY;
        var fontH = dc.getFontHeight(font);
        var textL = boxX + 14;
        var innerW = textR - textL;
        var cursorStr = mCursorOn ? "|" : " ";
        var shown = mText;
        var prefix = "";
        while (dc.getTextWidthInPixels(prefix + shown + cursorStr, font) > innerW && shown.length() > 0) {
            shown = shown.substring(1, shown.length());
            prefix = "...";
        }
        var textY = boxY + (boxH - fontH) / 2;
        UiKit.text(dc, textL, textY, font, prefix + shown + cursorStr, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
    }

    //! Step 1: 4x2 group grid (labels = the characters) + utility keys.
    //! The old prompt band is gone — its vertical space went to the keys.
    private function drawGroups(dc, cx) as Void {
        var labelFont = Graphics.FONT_XTINY;
        var pillH = 52;
        var gap = 4;
        var top = 132;
        var colGap = 14;

        // Uniform key width: the font isn't monospace and the groups have
        // different character counts, so measure the widest label and use
        // one width for all eight keys. The bottom row has the least chord
        // room, so it sets the cap; keys stay mirrored around the centre
        // (equal outer margins, fixed centre gap), characters centred.
        var maxLabelW = 0;
        for (var g = 0; g < KeyGroups.size(); g++) {
            var w = dc.getTextWidthInPixels(KeyGroups.label(g), labelFont);
            if (w > maxLabelW) {
                maxLabelW = w;
            }
        }
        var keyW = maxLabelW + 44;
        if (keyW > 170) {
            keyW = 170;
        }
        var bottomCenter = top + 3 * (pillH + gap) + pillH / 2;
        var minAvail = UiKit.availW(dc, bottomCenter, 10) - colGap;
        if (keyW * 2 > minAvail) {
            keyW = minAvail / 2;
        }

        for (var g = 0; g < KeyGroups.size(); g++) {
            var row = (g >= 6) ? 3 : (g >= 4) ? 2 : (g >= 2) ? 1 : 0;
            var col = g % 2;
            var y = top + row * (pillH + gap);
            var x = (col == 0) ? cx - keyW - colGap / 2 : cx + colGap / 2;
            var sel = (mCursor == g + 1);  // groups occupy cursor stops 1..8
            var fill = sel ? Palette.CARD_HI : Palette.CARD;
            // Focus is the only color on the screen; resting pills are gray.
            var border = sel ? Palette.CYAN : Palette.BORDER;
            if (sel) {
                UiKit.glowPill(dc, x, y, keyW, pillH, fill, border, Palette.CYAN_GLOW);
            } else {
                UiKit.pill(dc, x, y, keyW, pillH, fill, border);
            }
            UiKit.textCentered(dc, x + keyW / 2, UiKit.labelY(y, pillH, dc, labelFont), labelFont, KeyGroups.label(g), Palette.TEXT);
            addHit(x, y, keyW, pillH, :group, g);
        }

        // EXPERIMENTAL: back-to-list circle floating in the left margin
        // beside the grid — centred on the grid's vertical middle, in the
        // gap between the chord edge and the first key column. Scrappy
        // placement test; revert by deleting this block (and the
        // :back_list branch in doAction).
        var gridCy = top + (4 * (pillH + gap) - gap) / 2;
        var keyL = cx - keyW - colGap / 2;
        var edgeX = cx - UiKit.chordHalf(dc, gridCy);
        var bD = 52;
        var bCx = (edgeX + keyL) / 2;
        var bCy = gridCy;
        if (bCx + bD / 2 > keyL - 4) {
            bCx = keyL - 4 - bD / 2;  // keep clear of the key column
        }
        dc.setFill(UiKit.opaque(Palette.CARD));
        dc.setStroke(UiKit.opaque(Palette.BORDER));
        dc.fillCircle(bCx, bCy, bD / 2);
        dc.drawCircle(bCx, bCy, bD / 2);
        UiKit.backArrowIcon(dc, bCx, bCy, 22, Palette.TEXT);
        addHit(bCx - bD / 2, bCy - bD / 2, bD, bD, :back_list, 0);

        drawUtilityBar(dc, cx);
    }

    //! DEL / SPACE utility keys: icon-only (backspace / spacebar glyphs),
    //! sized like real keys so they're easy to hit at the bottom of the
    //! circle where the chord narrows.
    private function drawUtilityBar(dc, cx) as Void {
        var pillH = 40;
        var keyW = 64;
        var y = 356;
        var cy = y + pillH / 2;
        var delX = cx - keyW - 6;
        var spaceX = cx + 6;

        if (mCursor == CTRL_DEL) {
            UiKit.glowPill(dc, delX, y, keyW, pillH, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, delX, y, keyW, pillH, Palette.CARD, Palette.BORDER);
        }
        UiKit.backspaceIcon(dc, delX + keyW / 2, cy, 26, Palette.TEXT);
        addHit(delX, y, keyW, pillH, :del, 0);

        if (mCursor == CTRL_SPACE) {
            UiKit.glowPill(dc, spaceX, y, keyW, pillH, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, spaceX, y, keyW, pillH, Palette.CARD, Palette.BORDER);
        }
        UiKit.spaceBarIcon(dc, spaceX + keyW / 2, cy, 26, Palette.TEXT);
        addHit(spaceX, y, keyW, pillH, :space, 0);
    }

    //! Step 2: expanded character pills of the active group. No prompt
    //! line — the pills are the group's characters, enlarged with the
    //! space the prompt used to take.
    private function drawChars(dc, cx) as Void {
        var chars = KeyGroups.chars(mGroup) as Array;
        var n = chars.size();

        var perRow = (n <= 5) ? 2 : 3;
        var rowCount = (n + perRow - 1) / perRow;
        var pillH = 56;
        var gap = 6;
        var top = 140;
        var colGap = 12;
        var font = Graphics.FONT_TINY;

        for (var r = 0; r < rowCount; r++) {
            var inRow = n - r * perRow;
            if (inRow > perRow) {
                inRow = perRow;
            }
            var y = top + r * (pillH + gap);
            var center = y + pillH / 2;
            var avail = UiKit.availW(dc, center, 10);
            var pw = 170;
            if (pw * inRow + (inRow - 1) * colGap > avail) {
                pw = (avail - (inRow - 1) * colGap) / inRow;
            }
            if (inRow == 1 && pw > 170) {
                pw = 170;
            }
            var rowW = inRow * pw + (inRow - 1) * colGap;
            var x0 = cx - rowW / 2;
            for (var c = 0; c < inRow; c++) {
                var idx = r * perRow + c;
                var x = x0 + c * (pw + colGap);
                var sel = (idx == mCursor);
                if (sel) {
                    UiKit.glowPill(dc, x, y, pw, pillH, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
                } else {
                    UiKit.pill(dc, x, y, pw, pillH, Palette.CARD, Palette.BORDER);
                }
                UiKit.textCentered(dc, x + pw / 2, UiKit.labelY(y, pillH, dc, font), font, chars[idx] as String, Palette.TEXT);
                addHit(x, y, pw, pillH, :char, idx);
            }
        }

        // Icon-only back button: the same circular arrow as the note
        // detail screen, centred under the character pills.
        var d = 64;
        var backY = 330;
        dc.setFill(UiKit.opaque(Palette.CARD));
        dc.setStroke(UiKit.opaque(Palette.BORDER));
        dc.fillCircle(cx, backY + d / 2, d / 2);
        dc.drawCircle(cx, backY + d / 2, d / 2);
        UiKit.backArrowIcon(dc, cx, backY + d / 2, 24, Palette.TEXT);
        addHit(cx - d / 2, backY, d, d, :groups, 0);
    }

    //! Discard confirmation overlay: "Discard note?" -> DISCARD / KEEP.
    //! Only reachable when the box has text; KEEP is the safe default
    //! (button cursor + tap focus), mirroring the delete confirmation.
    private function drawDiscardConfirm(dc, cx) as Void {
        UiKit.textCentered(dc, cx, 96, Graphics.FONT_TINY, UiKit.str(Rez.Strings.DiscardTitle), Palette.TEXT);

        var lines = UiKit.wrapLines(dc, UiKit.str(Rez.Strings.DiscardHint), Graphics.FONT_XTINY, UiKit.availW(dc, 148, 14));
        var fh = dc.getFontHeight(Graphics.FONT_XTINY);
        var y = 150;
        for (var i = 0; i < lines.size(); i++) {
            var line = lines[i] as String;
            UiKit.textCentered(dc, cx, y, Graphics.FONT_XTINY, line, Palette.TEXT_DIM);
            y += fh + 3;
        }

        // DISCARD / KEEP pills, width from measured labels, default focus
        // on KEEP (the cyan ring marks it, as everywhere in the app).
        var discardLabel = UiKit.str(Rez.Strings.BtnDiscard);
        var keepLabel = UiKit.str(Rez.Strings.BtnKeep);
        var discardW = dc.getTextWidthInPixels(discardLabel, Graphics.FONT_XTINY) + 40;
        var keepW = dc.getTextWidthInPixels(keepLabel, Graphics.FONT_XTINY) + 40;
        var ph = 46;
        var py = 252;
        var gap = 20;
        var total = discardW + keepW + gap;
        var avail = UiKit.availW(dc, py + ph / 2, 10);
        if (total > avail) {
            var scale = avail * 1.0 / total;
            discardW = (discardW * scale) as Number;
            keepW = (keepW * scale) as Number;
        }
        var discardX = cx - total / 2;
        var keepX = discardX + discardW + gap;

        if (mConfirmSel == 1) {
            UiKit.glowPill(dc, discardX, py, discardW, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, discardX, py, discardW, ph, Palette.CARD, Palette.BORDER);
        }
        UiKit.textCentered(dc, discardX + discardW / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, discardLabel, mConfirmSel == 1 ? Palette.CYAN : Palette.TEXT);
        addHit(discardX, py, discardW, ph, :confirm_discard, 0);

        if (mConfirmSel == 0) {
            UiKit.glowPill(dc, keepX, py, keepW, ph, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, keepX, py, keepW, ph, Palette.CARD, Palette.BORDER);
        }
        UiKit.textCentered(dc, keepX + keepW / 2, UiKit.labelY(py, ph, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, keepLabel, mConfirmSel == 0 ? Palette.CYAN : Palette.TEXT);
        addHit(keepX, py, keepW, ph, :confirm_keep, 0);
    }
}
