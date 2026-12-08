import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

//! Create view (Create): two-step text entry built for the circular display.
//!
//!   Step 1 — 4x2 grid of character groups + bottom utility bar (DEL / SPACE).
//!            The green inline save check lives on the right edge of the text
//!            box, so saving is always one tap away.
//!   Step 2 — expanded character view for the active group; tapping a
//!            character appends it and returns to step 1.
//!
//! Both steps share the NEW NOTE header with a live character counter and the
//! auto-scrolling text box with a blinking cursor.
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

    private function openGroup(g) {
        mGroup = g;
        mCursor = 0;
        mStep = STEP_CHARS;
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    private function backToGroups() {
        mStep = STEP_GROUPS;
        mCursor = mGroup;
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    private function appendGroupChar(ci) {
        var chars = KeyGroups.chars(mGroup) as Array;
        if (ci >= 0 && ci < chars.size()) {
            appendText(chars[ci]);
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

    private function deleteLast() {
        var len = mText.length();
        if (len == 0) {
            return;
        }
        mText = mText.substring(0, len - 1);
        mCursorOn = true;
        WatchUi.requestUpdate();
    }

    //! Remove the trailing word (and any trailing spaces) in one tap-hold.
    private function deleteWord() {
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

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        mHits = [];

        dc.setFill(Palette.BG);
        dc.fillRectangle(0, 0, w, h);

        drawEditorTop(dc, cx);
        if (mStep == STEP_GROUPS) {
            drawGroups(dc, cx);
        } else {
            drawChars(dc, cx);
        }
    }

    //! Shared top area: header (title + live counter / feedback) and the text
    //! box with inline green save check on the right edge.
    private function drawEditorTop(dc, cx) {
        var counterStr = Lang.format(UiKit.str(Rez.Strings.CounterFmt), [mText.length(), MAX_CHARS]);

        if (mFeedback != null) {
            UiKit.textCentered(dc, cx, 44, Graphics.FONT_SMALL, mFeedback, Palette.AMBER);
        } else {
            var title = UiKit.str(Rez.Strings.CreateTitle);
            var titleW = dc.getTextWidthInPixels(title, Graphics.FONT_SMALL);
            var counterW = dc.getTextWidthInPixels(counterStr, Graphics.FONT_SMALL);
            var span = titleW + 18 + counterW;
            var leftX = cx - span / 2;
            var rightX = leftX + span;
            UiKit.text(dc, leftX, 44, Graphics.FONT_SMALL, title, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            var counterColor = (mText.length() >= MAX_CHARS - 10) ? Palette.AMBER : Palette.TEXT_DIM;
            UiKit.text(dc, rightX, 44, Graphics.FONT_SMALL, counterStr, Graphics.TEXT_JUSTIFY_RIGHT, counterColor);
        }

        var boxY = 92;
        var boxH = 56;
        var boxW = 300;
        var boxX = cx - boxW / 2;
        UiKit.pill(dc, boxX, boxY, boxW, boxH, Palette.SURFACE, Palette.BORDER);

        // Green inline save button attached to the right edge of the box.
        var btnR = 24;
        var btnX = boxX + boxW - btnR / 2;
        var btnY = boxY + boxH / 2;
        dc.setFill(Palette.GREEN);
        dc.fillCircle(btnX, btnY, btnR);
        UiKit.checkMark(dc, btnX, btnY, 22, Palette.TEXT);
        addHit(btnX - btnR, btnY - btnR, btnR * 2, btnR * 2, :save, 0);

        // Text with a blinking cursor, auto-scrolled to keep the tail visible.
        var font = Graphics.FONT_MEDIUM;
        var fontH = dc.getFontHeight(font);
        var textL = boxX + 16;
        var innerW = (btnX - btnR - 10) - textL;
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

    //! Step 1: 4x2 group grid + DEL / SPACE utility bar.
    private function drawGroups(dc, cx) {
        var pillH = 38;
        var gap = 5;
        var top = 168;
        var colGap = 20;
        for (var g = 0; g < KeyGroups.size(); g++) {
            var row = (g >= 6) ? 3 : (g >= 4) ? 2 : (g >= 2) ? 1 : 0;
            var col = g % 2;
            var y = top + row * (pillH + gap);
            var center = y + pillH / 2;
            var half = UiKit.chordHalf(dc, center) - 4;
            var avail = half * 2 - colGap;
            var pillW = 170;
            if (pillW * 2 > avail) {
                pillW = avail / 2;
            }
            var x = (col == 0) ? cx - pillW - colGap / 2 : cx + colGap / 2;
            var accent = KeyGroups.rowAccent(row);
            var sel = (g == mCursor);
            var fill = sel ? Palette.SURFACE_HI : Palette.SURFACE;
            var border = sel ? accent : Palette.BORDER;
            var labelColor = sel ? accent : Palette.TEXT_DIM;
            UiKit.pill(dc, x, y, pillW, pillH, fill, border);
            UiKit.textCentered(dc, x + pillW / 2, UiKit.labelY(y, pillH, dc, Graphics.FONT_SMALL), Graphics.FONT_SMALL, KeyGroups.label(g), labelColor);
            addHit(x, y, pillW, pillH, :group, g);
        }
        drawUtilityBar(dc, cx);
    }

    private function drawUtilityBar(dc, cx) {
        var pillH = 40;
        var y = 344;
        var center = y + pillH / 2;
        var half = UiKit.chordHalf(dc, center) - 4;
        var avail = half * 2 - 10;
        var delW = 74;
        var spaceW = 98;
        if (delW + spaceW > avail) {
            delW = avail * 74 / 172;
            spaceW = avail * 98 / 172;
        }
        var delX = cx - delW - 5;
        var spaceX = cx + 5;

        UiKit.pill(dc, delX, y, delW, pillH, Palette.SURFACE, Palette.BORDER);
        UiKit.textCentered(dc, delX + delW / 2, UiKit.labelY(y, pillH, dc, Graphics.FONT_SMALL), Graphics.FONT_SMALL, UiKit.str(Rez.Strings.BtnDel), Palette.TEXT);
        addHit(delX, y, delW, pillH, :del, 0);

        UiKit.pill(dc, spaceX, y, spaceW, pillH, Palette.SURFACE, Palette.BORDER);
        UiKit.textCentered(dc, spaceX + spaceW / 2, UiKit.labelY(y, pillH, dc, Graphics.FONT_SMALL), Graphics.FONT_SMALL, UiKit.str(Rez.Strings.BtnSpace), Palette.TEXT);
        addHit(spaceX, y, spaceW, pillH, :space, 0);
    }

    //! Step 2: expanded character view for the active group.
    private function drawChars(dc, cx) {
        var chars = KeyGroups.chars(mGroup) as Array;
        var accent = KeyGroups.rowAccent((mGroup >= 6) ? 3 : (mGroup >= 4) ? 2 : (mGroup >= 2) ? 1 : 0);
        var n = chars.size();
        var rows = (n > 6) ? 3 : (n > 3) ? 2 : 1;
        var pillH = (rows == 3) ? 50 : 64;
        var gap = (rows == 3) ? 6 : 10;
        var top = (rows == 3) ? 182 : 186;
        var font = (rows == 3) ? Graphics.FONT_MEDIUM : Graphics.FONT_LARGE;

        // Label for the active group.
        var label = KeyGroups.label(mGroup);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_SMALL);
        var unitW = 14 + 6 + labelW;
        var startX = cx - unitW / 2;
        UiKit.leftArrow(dc, startX + 7, 154 + dc.getFontHeight(Graphics.FONT_SMALL) / 2);
        UiKit.text(dc, startX + 20, 154, Graphics.FONT_SMALL, label, Graphics.TEXT_JUSTIFY_LEFT, accent);

        for (var r = 0; r < rows; r++) {
            var inRow = n - r * 3;
            if (inRow > 3) {
                inRow = 3;
            }
            var y = top + r * (pillH + gap);
            var center = y + pillH / 2;
            var half = UiKit.chordHalf(dc, center) - 4;
            var avail = half * 2 - 16;
            var pw = 110;
            if (pw * inRow + (inRow - 1) * gap > avail) {
                pw = (avail - (inRow - 1) * gap) / inRow;
            }
            var rowW = inRow * pw + (inRow - 1) * gap;
            var x0 = cx - rowW / 2;
            for (var c = 0; c < inRow; c++) {
                var idx = r * 3 + c;
                var x = x0 + c * (pw + gap);
                var sel = (idx == mCursor);
                var fill = sel ? Palette.SURFACE_HI : Palette.SURFACE;
                var border = sel ? accent : Palette.BORDER;
                var labelColor = sel ? Palette.TEXT : Palette.TEXT_DIM;
                UiKit.pill(dc, x, y, pw, pillH, fill, border);
                UiKit.textCentered(dc, x + pw / 2, UiKit.labelY(y, pillH, dc, font), font, chars[idx], labelColor);
                addHit(x, y, pw, pillH, :char, idx);
            }
        }

        // "← Groups" back button at the bottom.
        var by = 352;
        var bh = 38;
        var bw = 140;
        var halfB = UiKit.chordHalf(dc, by + bh / 2) - 4;
        if (bw > halfB * 2) {
            bw = halfB * 2;
        }
        UiKit.pill(dc, cx - bw / 2, by, bw, bh, Palette.SURFACE, Palette.BORDER);
        var backLabel = UiKit.str(Rez.Strings.BtnGroups);
        var backW = dc.getTextWidthInPixels(backLabel, Graphics.FONT_SMALL);
        var backUnit = 14 + 6 + backW;
        var backX = cx - backUnit / 2;
        UiKit.leftArrow(dc, backX + 7, by + bh / 2);
        UiKit.text(dc, backX + 20, UiKit.labelY(by, bh, dc, Graphics.FONT_SMALL), Graphics.FONT_SMALL, backLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT_DIM);
        addHit(cx - bw / 2, by, bw, bh, :groups, 0);
    }
}
