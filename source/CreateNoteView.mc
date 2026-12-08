import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

//! Create view (Create): two-step text entry built for the circular display.
//!
//!   Step 1 — "TAP 1: CHOOSE GROUP": 4x2 grid of accent-colored character
//!            groups + DEL / SPACE utility bar. The green inline ✓ SAVE
//!            button sits inside the right end of the text box card.
//!   Step 2 — "TAP 2: SELECT LETTER (Q - T)": the expanded characters of the
//!            active group as large pills (2/2/1 for five chars, 2/2 for
//!            four, 3/3/3 for the symbol group); tapping a character appends
//!            it and returns to step 1.
//!
//! Both steps share the NEW NOTE header with a live character counter and
//! the auto-scrolling text box with a blinking cursor.
class CreateNoteView extends WatchUi.View {
    static const MAX_CHARS = 140;

    static const STEP_GROUPS = 1;
    static const STEP_CHARS = 2;

    var mStep = STEP_GROUPS;
    var mGroup = 0;    // active group (step 2)
    var mCursor = 0;   // highlighted group / character (button navigation)
    var mText = "";
    var mCursorOn = true;
    var mFeedback = null;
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

    //! Long-press support: holding DEL removes the last word.
    function handleHold(x, y) as Boolean {
        for (var i = 0; i < mHits.size(); i++) {
            var r = mHits[i] as Array;
            if (x >= r[0] && x < r[0] + r[2] && y >= r[1] && y < r[1] + r[3]) {
                if (r[4] == :del) {
                    doAction(:del_word, 0);
                    return true;
                }
                return false;
            }
        }
        return false;
    }

    //! Actions shared by touch and physical buttons.
    function doAction(action, param) as Void {
        if (action == :save) {
            save();
        } else if (action == :del) {
            deleteLast();
        } else if (action == :del_word) {
            deleteWord();
        } else if (action == :space) {
            appendText(" ");
        } else if (action == :group) {
            openGroup(param);
        } else if (action == :char) {
            appendGroupChar(param);
        } else if (action == :groups) {
            backToGroups();
        } else if (action == :cursor) {
            moveCursor(param);
        }
    }

    function moveCursor(delta) as Void {
        var size = (mStep == STEP_GROUPS) ? KeyGroups.size() : KeyGroups.chars(mGroup).size();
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
        mGroup = g;
        mCursor = 0;
        mStep = STEP_CHARS;
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    private function backToGroups() as Void {
        mStep = STEP_GROUPS;
        mCursor = mGroup;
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

        drawEditorTop(dc, cx, mStep == STEP_GROUPS);
        if (mStep == STEP_GROUPS) {
            drawGroups(dc, cx);
        } else {
            drawChars(dc, cx);
        }
    }

    //! Shared top area: header (doc icon + NEW NOTE • counter / feedback) and
    //! the text box card with blinking cursor. The green inline ✓ SAVE button
    //! lives inside the right end of the box (step 1 only, per the design).
    private function drawEditorTop(dc, cx, withSave as Boolean) as Void {
        var counterStr = Lang.format(UiKit.str(Rez.Strings.CounterFmt), [mText.length(), MAX_CHARS]);
        var counterColor = Palette.TEXT_DIM;
        if (mText.length() >= MAX_CHARS) {
            counterColor = Palette.RED;
        } else if (mText.length() >= MAX_CHARS - 10) {
            counterColor = Palette.AMBER;
        }

        if (mFeedback != null) {
            UiKit.textCentered(dc, cx, 40, Graphics.FONT_SMALL, mFeedback, Palette.AMBER);
        } else {
            UiKit.header(dc, cx, 38, UiKit.str(Rez.Strings.CreateTitle), counterStr, counterColor);
        }

        // Text box card.
        var boxY = 90;
        var boxH = 54;
        var boxW = 300;
        var boxX = cx - boxW / 2;
        UiKit.card(dc, boxX, boxY, boxW, boxH, Palette.CARD, Palette.BORDER);

        var textR = boxX + boxW - 14;
        if (withSave) {
            var sw = 92;
            var sh = 38;
            var sx = boxX + boxW - sw - 8;
            var sy = boxY + (boxH - sh) / 2;
            UiKit.pill(dc, sx, sy, sw, sh, Palette.GREEN_FILL, Palette.GREEN);
            var saveLabel = UiKit.str(Rez.Strings.BtnSave);
            var saveW = dc.getTextWidthInPixels(saveLabel, Graphics.FONT_TINY);
            var ux = sx + (sw - (14 + 4 + saveW)) / 2;
            var ucy = sy + sh / 2;
            UiKit.checkMark(dc, ux + 7, ucy, 12, Palette.GREEN);
            UiKit.text(dc, ux + 18, UiKit.labelY(sy, sh, dc, Graphics.FONT_TINY), Graphics.FONT_TINY, saveLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            addHit(sx, sy, sw, sh, :save, 0);
            textR = sx - 10;
        }

        // Text with a blinking cursor, auto-scrolled to keep the tail visible.
        var font = Graphics.FONT_MEDIUM;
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

    //! Step 1: "TAP 1: CHOOSE GROUP", 4x2 accent grid, DEL / SPACE bar.
    private function drawGroups(dc, cx) as Void {
        UiKit.textCentered(dc, cx, 156, Graphics.FONT_TINY, UiKit.str(Rez.Strings.Tap1Prompt), Palette.CYAN);

        var pillH = 36;
        var gap = 7;
        var top = 180;
        var colGap = 14;
        for (var g = 0; g < KeyGroups.size(); g++) {
            var row = (g >= 6) ? 3 : (g >= 4) ? 2 : (g >= 2) ? 1 : 0;
            var col = g % 2;
            var y = top + row * (pillH + gap);
            var center = y + pillH / 2;
            var half = UiKit.chordHalf(dc, center) - 4;
            var avail = half * 2 - colGap;
            var pillW = 150;
            if (pillW * 2 > avail) {
                pillW = avail / 2;
            }
            var x = (col == 0) ? cx - pillW - colGap / 2 : cx + colGap / 2;
            var accent = KeyGroups.rowAccent(row);
            var sel = (g == mCursor);
            var fill = sel ? Palette.CARD_HI : Palette.CARD;
            var border = sel ? Palette.CYAN : accent;
            if (sel) {
                UiKit.glowPill(dc, x, y, pillW, pillH, fill, border, Palette.CYAN_GLOW);
            } else {
                UiKit.pill(dc, x, y, pillW, pillH, fill, border);
            }
            UiKit.textCentered(dc, x + pillW / 2, UiKit.labelY(y, pillH, dc, Graphics.FONT_SMALL), Graphics.FONT_SMALL, KeyGroups.label(g), Palette.TEXT);
            addHit(x, y, pillW, pillH, :group, g);
        }
        drawUtilityBar(dc, cx);
    }

    private function drawUtilityBar(dc, cx) as Void {
        var pillH = 36;
        var y = 352;
        var center = y + pillH / 2;
        var half = UiKit.chordHalf(dc, center) - 4;
        var avail = half * 2 - 10;
        var delW = 86;
        var spaceW = 102;
        if (delW + spaceW > avail) {
            var innerAvail = avail - 10;
            delW = innerAvail * 86 / 188;
            spaceW = innerAvail * 102 / 188;
        }
        var delX = cx - delW - 5;
        var spaceX = cx + 5;

        // DEL: circle-X icon + label.
        UiKit.pill(dc, delX, y, delW, pillH, Palette.CARD, Palette.BORDER);
        var delLabel = UiKit.str(Rez.Strings.BtnDel);
        var delTextW = dc.getTextWidthInPixels(delLabel, Graphics.FONT_TINY);
        var dx0 = delX + (delW - (16 + 5 + delTextW)) / 2;
        var dcy = y + pillH / 2;
        UiKit.circleXIcon(dc, dx0 + 8, dcy, 7, Palette.TEXT);
        UiKit.text(dc, dx0 + 21, UiKit.labelY(y, pillH, dc, Graphics.FONT_TINY), Graphics.FONT_TINY, delLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
        addHit(delX, y, delW, pillH, :del, 0);

        // SPACE: label + spacebar glyph.
        UiKit.pill(dc, spaceX, y, spaceW, pillH, Palette.CARD, Palette.BORDER);
        var spaceLabel = UiKit.str(Rez.Strings.BtnSpace);
        var spaceTextW = dc.getTextWidthInPixels(spaceLabel, Graphics.FONT_TINY);
        var sx0 = spaceX + (spaceW - (spaceTextW + 5 + 16)) / 2;
        UiKit.text(dc, sx0, UiKit.labelY(y, pillH, dc, Graphics.FONT_TINY), Graphics.FONT_TINY, spaceLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
        UiKit.spaceBarIcon(dc, sx0 + spaceTextW + 13, dcy, Palette.TEXT);
        addHit(spaceX, y, spaceW, pillH, :space, 0);
    }

    //! Step 2: "TAP 2: SELECT LETTER (Q - T)" + expanded character pills.
    private function drawChars(dc, cx) as Void {
        var chars = KeyGroups.chars(mGroup) as Array;
        var n = chars.size();

        var prompt = Lang.format(UiKit.str(Rez.Strings.Tap2Fmt), [KeyGroups.typeLabel(mGroup), KeyGroups.label(mGroup)]);
        UiKit.textCentered(dc, cx, 156, Graphics.FONT_TINY, prompt, Palette.CYAN);

        var perRow = (n <= 5) ? 2 : 3;
        var rowCount = (n + perRow - 1) / perRow;
        var pillH = (perRow == 2) ? ((rowCount == 3) ? 50 : 62) : 48;
        var gap = (pillH == 62) ? 10 : 6;
        var top = 180;
        var colGap = 12;

        var font = Graphics.FONT_LARGE;
        if (dc.getFontHeight(font) > pillH - 10) {
            font = Graphics.FONT_MEDIUM;
        }

        for (var r = 0; r < rowCount; r++) {
            var inRow = n - r * perRow;
            if (inRow > perRow) {
                inRow = perRow;
            }
            var y = top + r * (pillH + gap);
            var center = y + pillH / 2;
            var half = UiKit.chordHalf(dc, center) - 4;
            var avail = half * 2 - colGap;
            var pw = (perRow == 2) ? 150 : 96;
            if (pw * inRow + (inRow - 1) * colGap > avail) {
                pw = (avail - (inRow - 1) * colGap) / inRow;
            }
            if (inRow == 1) {
                pw = (avail < 170) ? avail : 170;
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

        // "← Back to Groups" pill at the bottom.
        var by = 352;
        var bh = 38;
        var bw = 190;
        var halfB = UiKit.chordHalf(dc, by + bh / 2) - 4;
        if (bw > halfB * 2) {
            bw = halfB * 2;
        }
        UiKit.backPill(dc, cx, by, bw, bh, UiKit.str(Rez.Strings.BtnGroups));
        addHit(cx - bw / 2, by, bw, bh, :groups, 0);
    }
}
