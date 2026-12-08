import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

//! Create view (Create): two-step text entry built for the circular display.
//! All sizes are measurement-driven (fr265's smallest font is 34px tall).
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
                UiKit.dbg("CREATE tap(" + x + "," + y + ") -> rect " + i + " action=" + r[4] + " param=" + r[5]);
                doAction(r[4], r[5]);
                return true;
            }
        }
        UiKit.dbg("CREATE tap(" + x + "," + y + ") MISS n=" + mHits.size() + " step=" + mStep);
        return false;
    }

    //! Long-press support: holding DEL removes the last word. Holding any
    //! other control is forgiven and treated as a tap on it.
    function handleHold(x, y) as Boolean {
        for (var i = 0; i < mHits.size(); i++) {
            var r = mHits[i] as Array;
            if (x >= r[0] && x < r[0] + r[2] && y >= r[1] && y < r[1] + r[3]) {
                if (r[4] == :del) {
                    doAction(:del_word, 0);
                    return true;
                }
                doAction(r[4], r[5]);
                return true;
            }
        }
        return false;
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
        } else if (action == :cursor) {
            moveCursor(param);
        }
    }

    //! START button: activate the control the button cursor is on.
    function selectFocused() as Void {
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
        if (UiKit.DEBUG) {
            var dump = "CREATE RECTS n=" + mHits.size() + " step=" + mStep + " group=" + mGroup + ":";
            for (var i = 0; i < mHits.size(); i++) {
                var r = mHits[i] as Array;
                dump += " [" + r[0] + "," + r[1] + "," + r[2] + "," + r[3] + "]";
            }
            UiKit.dbg(dump);
        }
    }

    //! Shared top: header (NEW NOTE + live counter / feedback) and the text
    //! box card with blinking cursor. The green inline ✓ SAVE button lives
    //! inside the right end of the box (step 1 only, per the design).
    private function drawEditorTop(dc, cx, withSave as Boolean) as Void {
        var counterStr = Lang.format(UiKit.str(Rez.Strings.CounterFmt), [mText.length(), MAX_CHARS]);
        var counterColor = Palette.TEXT_DIM;
        if (mText.length() >= MAX_CHARS) {
            counterColor = Palette.RED;
        } else if (mText.length() >= MAX_CHARS - 10) {
            counterColor = Palette.AMBER;
        }

        if (mFeedback != null) {
            UiKit.textCentered(dc, cx, 30, Graphics.FONT_XTINY, mFeedback, Palette.AMBER);
        } else {
            UiKit.headerFit(dc, cx, 30, UiKit.str(Rez.Strings.CreateTitle), counterStr, counterColor, true);
        }

        // Text box card (y 68..118).
        var boxY = 68;
        var boxH = 50;
        var boxW = 300;
        var boxX = cx - boxW / 2;
        UiKit.card(dc, boxX, boxY, boxW, boxH, Palette.CARD, Palette.BORDER);

        var textR = boxX + boxW - 14;
        if (withSave) {
            // Green inline save, sized from its content, inside the box.
            // Focused (button cursor) = cyan focus ring + glow, like every
            // other control in the app's selection language.
            var saveSel = (mCursor == CTRL_SAVE);
            var saveLabel = UiKit.str(Rez.Strings.BtnSave);
            var saveW = dc.getTextWidthInPixels(saveLabel, Graphics.FONT_XTINY);
            var content = 12 + 4 + saveW;
            var sw = content + 20;
            var sh = 42;
            var sx = boxX + boxW - sw - 6;
            var sy = boxY + (boxH - sh) / 2;
            if (saveSel) {
                UiKit.glowPill(dc, sx, sy, sw, sh, Palette.GREEN_FILL, Palette.CYAN, Palette.CYAN_GLOW);
            } else {
                UiKit.pill(dc, sx, sy, sw, sh, Palette.GREEN_FILL, Palette.GREEN);
            }
            var ux = sx + (sw - content) / 2;
            var ucy = sy + sh / 2;
            UiKit.checkMark(dc, ux + 6, ucy, 12, Palette.GREEN);
            UiKit.text(dc, ux + 16, UiKit.labelY(sy, sh, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, saveLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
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

    //! Step 1: "TAP 1: CHOOSE GROUP", 4x2 accent grid, DEL / SPACE bar.
    private function drawGroups(dc, cx) as Void {
        UiKit.promptFit(dc, cx, 122, [UiKit.str(Rez.Strings.Tap1Prompt)], Palette.CYAN);

        var labelFont = Graphics.FONT_XTINY;
        var pillH = 44;
        var gap = 3;
        var top = 160;
        var colGap = 14;
        for (var g = 0; g < KeyGroups.size(); g++) {
            var row = (g >= 6) ? 3 : (g >= 4) ? 2 : (g >= 2) ? 1 : 0;
            var col = g % 2;
            var y = top + row * (pillH + gap);
            var center = y + pillH / 2;
            var label = KeyGroups.label(g);
            var labelW = dc.getTextWidthInPixels(label, labelFont);
            var avail = UiKit.availW(dc, center, 10) - colGap;
            var pw = labelW + 56;
            if (pw > 170) {
                pw = 170;
            }
            if (pw * 2 > avail) {
                pw = avail / 2;
            }
            var x = (col == 0) ? cx - pw - colGap / 2 : cx + colGap / 2;
            var accent = KeyGroups.rowAccent(row);
            var sel = (mCursor == g + 1);  // groups occupy cursor stops 1..8
            var fill = sel ? Palette.CARD_HI : Palette.CARD;
            var border = sel ? Palette.CYAN : accent;
            if (sel) {
                UiKit.glowPill(dc, x, y, pw, pillH, fill, border, Palette.CYAN_GLOW);
            } else {
                UiKit.pill(dc, x, y, pw, pillH, fill, border);
            }
            UiKit.textCentered(dc, x + pw / 2, UiKit.labelY(y, pillH, dc, labelFont), labelFont, label, Palette.TEXT);
            addHit(x, y, pw, pillH, :group, g);
        }
        drawUtilityBar(dc, cx);
    }

    //! DEL / SPACE pills, width from measured content; icons dropped when
    //! the pair would not fit the chord near the bottom of the circle.
    private function drawUtilityBar(dc, cx) as Void {
        var pillH = 38;
        var y = 347;
        var center = y + pillH / 2;
        var avail = UiKit.availW(dc, center, 6) - 10;

        var delLabel = UiKit.str(Rez.Strings.BtnDel);
        var spaceLabel = UiKit.str(Rez.Strings.BtnSpace);
        var delTextW = dc.getTextWidthInPixels(delLabel, Graphics.FONT_XTINY);
        var spaceTextW = dc.getTextWidthInPixels(spaceLabel, Graphics.FONT_XTINY);

        // With icons first; fall back to text-only pills.
        var delContent = 16 + 5 + delTextW;
        var spaceContent = spaceTextW + 5 + 16;
        var useIcons = (delContent + 24 + spaceContent + 24) <= avail;
        if (!useIcons) {
            delContent = delTextW;
            spaceContent = spaceTextW;
        }
        var delW = delContent + 24;
        var spaceW = spaceContent + 24;
        if (delW + spaceW > avail) {
            var scale = avail * 1.0 / (delW + spaceW);
            delW = (delW * scale) as Number;
            spaceW = (spaceW * scale) as Number;
        }
        var delX = cx - delW - 5;
        var spaceX = cx + 5;
        var cy = y + pillH / 2;

        if (mCursor == CTRL_DEL) {
            UiKit.glowPill(dc, delX, y, delW, pillH, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, delX, y, delW, pillH, Palette.CARD, Palette.BORDER);
        }
        var dx0 = delX + (delW - delContent) / 2;
        if (useIcons) {
            UiKit.circleXIcon(dc, dx0 + 8, cy, 8, Palette.TEXT);
            UiKit.text(dc, dx0 + 21, UiKit.labelY(y, pillH, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, delLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
        } else {
            UiKit.textCentered(dc, delX + delW / 2, UiKit.labelY(y, pillH, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, delLabel, Palette.TEXT);
        }
        addHit(delX, y, delW, pillH, :del, 0);

        if (mCursor == CTRL_SPACE) {
            UiKit.glowPill(dc, spaceX, y, spaceW, pillH, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, spaceX, y, spaceW, pillH, Palette.CARD, Palette.BORDER);
        }
        var sx0 = spaceX + (spaceW - spaceContent) / 2;
        if (useIcons) {
            UiKit.text(dc, sx0, UiKit.labelY(y, pillH, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, spaceLabel, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
            UiKit.spaceBarIcon(dc, sx0 + spaceTextW + 13, cy, Palette.TEXT);
        } else {
            UiKit.textCentered(dc, spaceX + spaceW / 2, UiKit.labelY(y, pillH, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, spaceLabel, Palette.TEXT);
        }
        addHit(spaceX, y, spaceW, pillH, :space, 0);
    }

    //! Step 2: "TAP 2: SELECT ..." + expanded character pills.
    private function drawChars(dc, cx) as Void {
        var chars = KeyGroups.chars(mGroup) as Array;
        var n = chars.size();
        var typeLabel = KeyGroups.typeLabel(mGroup);
        var groupLabel = KeyGroups.label(mGroup);
        UiKit.promptFit(dc, cx, 122, [
            Lang.format(UiKit.str(Rez.Strings.Tap2Fmt), [typeLabel, groupLabel]),
            "SELECT " + typeLabel + " (" + groupLabel + ")",
            "SELECT (" + groupLabel + ")"
        ], Palette.CYAN);

        var perRow = (n <= 5) ? 2 : 3;
        var rowCount = (n + perRow - 1) / perRow;
        var pillH = 54;
        var gap = 4;
        var top = 160;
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

        // "← Back to Groups" pill (label falls back to "Groups" if tight).
        var backY = 336;
        var backH = 42;
        var backLabel = UiKit.str(Rez.Strings.BtnGroups);
        var fullW = 14 + 5 + dc.getTextWidthInPixels(backLabel, Graphics.FONT_XTINY) + 24;
        if (fullW > UiKit.availW(dc, backY + backH / 2, 6)) {
            backLabel = "Groups";
        }
        var backW = UiKit.backPill(dc, cx, backY, backH, backLabel);
        addHit(cx - backW / 2, backY, backW, backH, :groups, 0);
    }
}
