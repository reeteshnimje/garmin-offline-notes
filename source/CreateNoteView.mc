import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

//! Create view (Create): two-step text entry built for the circular display.
//! All sizes are measurement-driven (fr265's smallest font is 34px tall).
//!
//!   Step 1 — 3x2 grid of LETTER groups (each label IS the group's
//!            characters; digits live only on the numeric keypad) +
//!            icon-only DEL / SPACE utility keys. The green inline floppy
//!            SAVE sits inside the right end of the text box.
//!   Step 2 — the expanded characters of the active group as large pills,
//!            in dice-pip layouts that space the keys apart: 2/1/2 for
//!            five chars, 2/blank/2 for four (the 9-char BNM. symbol
//!            group keeps its packed 3/3/3 grid); tapping a character
//!            appends it and returns to step 1.
//!   NumPad — the "123" circle in the right margin swaps the letter grid
//!            for a single-tap 4x3 numeric keypad (phone numbers cost one
//!            tap per digit); "ABC" swaps back. Text, save, back, delete
//!            and space are shared by both modes.
//!
//! The editor serves three modes: NEW (blank draft, save prepends a note),
//! EDIT (opened from the detail screen with the note's text; save
//! overwrites that note in place) and COPY (a duplicate's text; save
//! prepends it as a new note and leaves the original untouched). All
//! three return to the notes list when saved.
//!
//! Both steps share the header (NEW NOTE / EDIT NOTE / COPY NOTE + a live
//! character counter) and the auto-scrolling text box with a blinking
//! cursor. No prompt lines: the keys themselves say what they do, and the
//! freed bands go to the controls.
class CreateNoteView extends WatchUi.View {
    static const MAX_CHARS = 140;

    static const MODE_NEW = 0;
    static const MODE_EDIT = 1;
    static const MODE_COPY = 2;

    static const STEP_GROUPS = 1;
    static const STEP_CHARS = 2;
    static const STEP_NUMPAD = 3;

    //! Button cursor stops, in visual (top-to-bottom) order. Letters mode
    //! (step 1): SAVE lives inside the text box, then the 6 letter-group
    //! pills (cursor values 1..6 = groups 0..5), then the utility bar and
    //! the right-margin "123" toggle. Keypad mode: SAVE, then the 12
    //! keypad keys (1..12 = NumPad 0..11), then its utility bar and "ABC"
    //! toggle. Every control on every mode is reachable with the buttons
    //! alone.
    static const CTRL_SAVE = 0;
    static const CTRL_DEL = 7;
    static const CTRL_SPACE = 8;
    static const CTRL_NUM = 9;
    static const CTRL_COUNT = 10;

    static const NUM_CTRL_DEL = 13;
    static const NUM_CTRL_SPACE = 14;
    static const NUM_CTRL_ABC = 15;
    static const NUM_CTRL_COUNT = 16;

    //! Editor key geometry shared by BOTH input modes: the letter grid's
    //! total row width equals the keypad's, so the key columns span the
    //! same x range and the back / mode-toggle circles hold perfectly
    //! still (same position, same size) when toggling.
    static const KEY_COL_GAP = 14;
    static const KEYPAD_KEY_W = 64;
    static const GROUP_ROW_W = 3 * KEYPAD_KEY_W + 2 * KEY_COL_GAP;  // 220

    var mStep = STEP_GROUPS;
    var mGroup = 0;    // active group (step 2)
    var mCursor = 0;   // highlighted group / character (button navigation)
    var mText = "";
    var mMode = MODE_NEW;
    var mEditIndex = -1;   // note being overwritten (MODE_EDIT only)
    var mCursorOn = true;
    var mFeedback = null;
    var mConfirming = false;  // discard confirmation overlay
    var mConfirmSel = 0;      // 0 = KEEP (safe default), 1 = DISCARD
    var mHits as Array = [];  // hit-test rects refreshed every paint
    var mBlinkTimer = null;
    var mFeedbackTimer = null;

    function initialize(mode as Number, initialText as String, editIndex as Number) {
        View.initialize();
        mMode = mode;
        mText = initialText;
        mEditIndex = editIndex;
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
            mCursor = delStop();
            deleteLast();
        } else if (action == :del_word) {
            deleteWord();
        } else if (action == :space) {
            mCursor = spaceStop();
            appendText(" ");
        } else if (action == :num_key) {
            mCursor = param + 1;  // keypad keys occupy stops 1..12
            appendText(NumPad.label(param));
        } else if (action == :toggle_mode) {
            toggleMode();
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
        if (mStep == STEP_CHARS) {
            doAction(:char, mCursor);
            return;
        }
        if (mCursor == CTRL_SAVE) {
            save();
        } else if (mStep == STEP_NUMPAD) {
            if (mCursor == NUM_CTRL_DEL) {
                deleteLast();
            } else if (mCursor == NUM_CTRL_SPACE) {
                appendText(" ");
            } else if (mCursor == NUM_CTRL_ABC) {
                toggleMode();
            } else if (mCursor >= 1 && mCursor <= NumPad.size()) {
                appendText(NumPad.label(mCursor - 1));
            }
        } else {
            if (mCursor == CTRL_DEL) {
                deleteLast();
            } else if (mCursor == CTRL_SPACE) {
                appendText(" ");
            } else if (mCursor == CTRL_NUM) {
                toggleMode();
            } else if (mCursor >= 1 && mCursor <= KeyGroups.size()) {
                openGroup(mCursor - 1);
            }
        }
    }

    //! Cursor stop count for the active step / mode.
    private function stopCount() as Number {
        if (mStep == STEP_CHARS) {
            return KeyGroups.chars(mGroup).size();
        }
        return (mStep == STEP_NUMPAD) ? NUM_CTRL_COUNT : CTRL_COUNT;
    }

    //! Utility-bar cursor stops, per input mode (the values differ between
    //! letters and keypad). Shared by touch routing AND drawing so the
    //! highlight can never drift out of sync with the stops — keypad key
    //! stops 7/8 used to collide with the letter-mode DEL/SPACE values and
    //! light up the utility bar when typing digits.
    function delStop() as Number {
        return (mStep == STEP_NUMPAD) ? NUM_CTRL_DEL : CTRL_DEL;
    }

    function spaceStop() as Number {
        return (mStep == STEP_NUMPAD) ? NUM_CTRL_SPACE : CTRL_SPACE;
    }

    function moveCursor(delta) as Void {
        if (mConfirming) {
            // UP / DOWN toggle the DISCARD / KEEP focus while confirming.
            mConfirmSel = (mConfirmSel == 0) ? 1 : 0;
            WatchUi.requestUpdate();
            return;
        }
        var size = stopCount();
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

    //! Swap the letter-group grid for the numeric keypad (and back). The
    //! text box is untouched by the switch; the button cursor restarts on
    //! SAVE, the shared top stop of both modes.
    private function toggleMode() as Void {
        mStep = (mStep == STEP_NUMPAD) ? STEP_GROUPS : STEP_NUMPAD;
        mCursor = CTRL_SAVE;
        mCursorOn = true;
        UiKit.dbg("mode -> step=" + mStep);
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

    //! Inline save (green check): rejects whitespace-only text, then
    //! persists per the editor mode and pops. EDIT overwrites the opened
    //! note in place; NEW / COPY prepend a fresh note (the original stays
    //! untouched in COPY mode). All three modes return to the notes list:
    //! the editor always sits directly above the list (NEW is pushed by
    //! the list; EDIT / COPY replace the detail screen via switchToView).
    function save() as Void {
        var t = UiKit.trim(mText);
        if (t.length() == 0) {
            showFeedback(UiKit.str(Rez.Strings.MsgEmpty));
            return;
        }
        if (mMode == MODE_EDIT) {
            NoteStore.updateNote(mEditIndex, t);
        } else {
            if (!NoteStore.addNote(t)) {
                showFeedback(UiKit.str(Rez.Strings.MsgFull));
                return;
            }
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

        drawEditorTop(dc, cx, mStep != STEP_CHARS);
        if (mStep == STEP_GROUPS) {
            drawGroups(dc, cx);
        } else if (mStep == STEP_NUMPAD) {
            drawNumPad(dc, cx);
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

    //! Header title per editor mode (NEW NOTE / EDIT NOTE / COPY NOTE).
    private function titleRes() {
        if (mMode == MODE_EDIT) {
            return Rez.Strings.EditTitle;
        }
        if (mMode == MODE_COPY) {
            return Rez.Strings.CopyTitle;
        }
        return Rez.Strings.CreateTitle;
    }

    //! Shared top: header (mode title / transient feedback) and the text
    //! box card with blinking cursor. The green inline floppy SAVE lives
    //! inside the right end of the box (step 1 only, per the design).
    private function drawEditorTop(dc, cx, withSave as Boolean) as Void {
        if (mFeedback != null) {
            UiKit.textCentered(dc, cx, 30, Graphics.FONT_XTINY, mFeedback, Palette.AMBER);
        } else {
            UiKit.headerFit(dc, cx, 30, UiKit.str(titleRes()), null, Palette.TEXT_DIM, true);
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

    //! Step 1: 3x2 letter-group grid (labels = the characters) + utility
    //! keys. Digits were removed from the grid (they live only on the
    //! numeric keypad); the freed row was distributed equally across the
    //! remaining groups — 3 rows of taller keys filling the same band, so
    //! the utility bar and the margin circles keep their positions.
    //!
    //! Keys are rounded rectangles (card radius, NOT full stadium pills):
    //! a stadium's widest point bulges at mid-height — exactly where the
    //! margin circles sit — and its needed end-padding pushed the "123"
    //! toggle out of the bezel. The rectangle's straight edges keep the
    //! key column slim (label + 30) and the toggle comfortably inside.
    private function drawGroups(dc, cx) as Void {
        var labelFont = Graphics.FONT_XTINY;
        var keyH = 70;
        var gap = 5;
        var top = 132;

        // Width is fixed by keypad parity, not derived from the labels:
        // both grids span the same 220px, so the margin circles never move
        // between modes. XTINY is the smallest font on the device and the
        // widest label ("QWERT", 80px) still clears the straight side
        // edges with ~11px margins (the text band sits between the corner
        // radii). The bottom row has the least chord room, so it sets the
        // cap; keys stay mirrored around the centre.
        var keyW = (GROUP_ROW_W - KEY_COL_GAP) / 2;
        var bottomCenter = top + 2 * (keyH + gap) + keyH / 2;
        var minAvail = UiKit.availW(dc, bottomCenter, 10) - KEY_COL_GAP;
        if (keyW * 2 > minAvail) {
            keyW = minAvail / 2;
        }

        for (var g = 0; g < KeyGroups.size(); g++) {
            var row = g / 2;
            var col = g % 2;
            var y = top + row * (keyH + gap);
            var x = (col == 0) ? cx - keyW - KEY_COL_GAP / 2 : cx + KEY_COL_GAP / 2;
            var sel = (mCursor == g + 1);  // groups occupy cursor stops 1..6
            var fill = sel ? Palette.CARD_HI : Palette.CARD;
            // Focus is the only color on the screen; resting keys are gray.
            var border = sel ? Palette.CYAN : Palette.BORDER;
            if (sel) {
                UiKit.glowCard(dc, x, y, keyW, keyH, fill, border, Palette.CYAN_GLOW);
            } else {
                UiKit.card(dc, x, y, keyW, keyH, fill, border);
            }
            UiKit.textCentered(dc, x + keyW / 2, UiKit.labelY(y, keyH, dc, labelFont), labelFont, KeyGroups.label(g), Palette.TEXT);
            addHit(x, y, keyW, keyH, :group, g);
        }

        var gridCy = top + (3 * (keyH + gap) - gap) / 2;
        drawBackCircle(dc, cx, gridCy, cx - keyW - KEY_COL_GAP / 2);
        drawModeToggle(dc, cx, gridCy, cx + keyW + KEY_COL_GAP / 2);

        drawUtilityBar(dc, cx);
    }

    //! EXPERIMENTAL: back-to-list circle floating in the left margin beside
    //! the grid — centred on the grid's vertical middle, in the gap between
    //! the chord edge and the first key column. Scrappy placement test;
    //! revert by deleting this helper (and the :back_list branch in
    //! doAction). Shared by the letter grid and the numeric keypad.
    private function drawBackCircle(dc, cx, gridCy, keyL) as Void {
        var edgeX = cx - UiKit.chordHalf(dc, gridCy);
        var bD = 52;
        var bCx = (edgeX + keyL) / 2;
        var bCy = gridCy;
        if (bCx + bD / 2 > keyL - 4) {
            bCx = keyL - 4 - bD / 2;  // keep clear of the key column
        }
        var minCx = cx - UiKit.chordHalf(dc, bCy) + bD / 2 + 2;
        if (bCx < minCx) {
            bCx = minCx;  // never cross the bezel chord
        }
        dc.setFill(UiKit.opaque(Palette.CARD));
        dc.setStroke(UiKit.opaque(Palette.BORDER));
        dc.fillCircle(bCx, bCy, bD / 2);
        dc.drawCircle(bCx, bCy, bD / 2);
        UiKit.backArrowIcon(dc, bCx, bCy, 22, Palette.TEXT);
        addHit(bCx - bD / 2, bCy - bD / 2, bD, bD, :back_list, 0);
    }

    //! Right-margin input-mode toggle, mirror of the back circle: "123"
    //! while the letter groups show, "ABC" while the keypad shows. One
    //! fixed circle for both modes (sized by the wider "ABC" label, an
    //! XTINY ~56px) so the button never changes when toggling — only its
    //! label does. Clamped first to keep clear of the key column, then
    //! hard-clamped to the bezel chord so it can never bleed off the
    //! watch edge. The cyan ring marks the button focus.
    private function drawModeToggle(dc, cx, gridCy, keyR) as Void {
        var toNum = (mStep == STEP_GROUPS);
        var font = Graphics.FONT_XTINY;
        var label = UiKit.str(toNum ? Rez.Strings.KbNum : Rez.Strings.KbAlpha);
        var d = dc.getTextWidthInPixels(UiKit.str(Rez.Strings.KbAlpha), font) + 12;
        var edgeX = cx + UiKit.chordHalf(dc, gridCy);
        var tCx = (edgeX + keyR) / 2;
        var tCy = gridCy;
        if (tCx - d / 2 < keyR + 4) {
            tCx = keyR + 4 + d / 2;  // keep clear of the key column
        }
        var maxCx = cx + UiKit.chordHalf(dc, tCy) - d / 2 - 2;
        if (tCx > maxCx) {
            tCx = maxCx;  // never cross the bezel chord
        }
        var sel = (mCursor == (toNum ? CTRL_NUM : NUM_CTRL_ABC));
        if (sel) {
            dc.setFill(UiKit.opaque(Palette.CYAN_GLOW));
            dc.fillCircle(tCx, tCy, d / 2 + 3);
        }
        dc.setFill(UiKit.opaque(sel ? Palette.CARD_HI : Palette.CARD));
        dc.setStroke(UiKit.opaque(sel ? Palette.CYAN : Palette.BORDER));
        dc.fillCircle(tCx, tCy, d / 2);
        dc.drawCircle(tCx, tCy, d / 2);
        UiKit.text(dc, tCx, tCy - dc.getFontHeight(font) / 2, font, label,
            Graphics.TEXT_JUSTIFY_CENTER, sel ? Palette.CYAN : Palette.TEXT);
        addHit(tCx - d / 2, tCy - d / 2, d, d, :toggle_mode, 0);
    }

    //! Numeric keypad: a 4x3 dialpad (1-9 / 0 . -), one tap per character
    //! for number-heavy notes like phone numbers. Same vertical rhythm and
    //! utility bar as the letter grid; keys are rounded rectangles (like
    //! the letter keys) and narrower than the groups' (single digits need
    //! less room) so the wide "ABC" toggle circle fits the right margin
    //! without touching the bezel.
    private function drawNumPad(dc, cx) as Void {
        var font = Graphics.FONT_TINY;
        var keyH = 52;
        var gap = 4;
        var top = 132;
        var cols = NumPad.COLS;

        // Keypad key width — the anchor of the shared editor geometry:
        // the letter grid's total row width is derived from this (see
        // GROUP_ROW_W), keeping both grids the same width. Still capped
        // by the bottom row's chord.
        var keyW = KEYPAD_KEY_W;
        var bottomCenter = top + 3 * (keyH + gap) + keyH / 2;
        var minAvail = UiKit.availW(dc, bottomCenter, 10) - (cols - 1) * KEY_COL_GAP;
        if (keyW * cols > minAvail) {
            keyW = minAvail / cols;
        }
        var rowW = cols * keyW + (cols - 1) * KEY_COL_GAP;

        for (var i = 0; i < NumPad.size(); i++) {
            var row = i / cols;
            var col = i % cols;
            var y = top + row * (keyH + gap);
            var x = cx - rowW / 2 + col * (keyW + KEY_COL_GAP);
            var sel = (mCursor == i + 1);  // keys occupy stops 1..12
            var fill = sel ? Palette.CARD_HI : Palette.CARD;
            var border = sel ? Palette.CYAN : Palette.BORDER;
            if (sel) {
                UiKit.glowCard(dc, x, y, keyW, keyH, fill, border, Palette.CYAN_GLOW);
            } else {
                UiKit.card(dc, x, y, keyW, keyH, fill, border);
            }
            UiKit.textCentered(dc, x + keyW / 2, UiKit.labelY(y, keyH, dc, font), font, NumPad.label(i), Palette.TEXT);
            addHit(x, y, keyW, keyH, :num_key, i);
        }

        var gridCy = top + (4 * (keyH + gap) - gap) / 2;
        drawBackCircle(dc, cx, gridCy, cx - rowW / 2);
        drawModeToggle(dc, cx, gridCy, cx + rowW / 2);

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

        if (mCursor == delStop()) {
            UiKit.glowPill(dc, delX, y, keyW, pillH, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, delX, y, keyW, pillH, Palette.CARD, Palette.BORDER);
        }
        UiKit.backspaceIcon(dc, delX + keyW / 2, cy, 26, Palette.TEXT);
        addHit(delX, y, keyW, pillH, :del, 0);

        if (mCursor == spaceStop()) {
            UiKit.glowPill(dc, spaceX, y, keyW, pillH, Palette.CARD_HI, Palette.CYAN, Palette.CYAN_GLOW);
        } else {
            UiKit.pill(dc, spaceX, y, keyW, pillH, Palette.CARD, Palette.BORDER);
        }
        UiKit.spaceBarIcon(dc, spaceX + keyW / 2, cy, 26, Palette.TEXT);
        addHit(spaceX, y, keyW, pillH, :space, 0);
    }

    //! Row plan for step 2, per the active group's char count. The packed
    //! grids cramp 4-5 keys into two rows and invite mis-taps on the small
    //! round display, so the letter groups use dice-pip layouts instead
    //! (user-specified): 5 chars → 2/1/2, 4 chars → 2/blank/2 (an empty
    //! middle row keeps the top/bottom pairs far apart). Same pill sizes
    //! and column rhythm as before — only the distribution changes. The
    //! 9-char BNM. symbol group keeps its packed 3/3/3 grid (nothing to
    //! space out), and the generic fallback preserves the old 2-per-row
    //! packing should the groups ever change.
    private function charRowPlan(n as Number) as Array {
        var rows = [];
        if (mGroup != KeyGroups.size() - 1 && n == 5) {
            rows.add(2);
            rows.add(1);
            rows.add(2);
        } else if (mGroup != KeyGroups.size() - 1 && n == 4) {
            rows.add(2);
            rows.add(0);  // blank middle row
            rows.add(2);
        } else {
            var perRow = (n <= 5) ? 2 : 3;
            var left = n;
            while (left > 0) {
                var inRow = (left > perRow) ? perRow : left;
                rows.add(inRow);
                left -= inRow;
            }
        }
        return rows;
    }

    //! Step 2: expanded character pills of the active group. No prompt
    //! line — the pills are the group's characters, enlarged with the
    //! space the prompt used to take. Rows follow charRowPlan; a 0-entry
    //! row is skipped visually (blank middle row) but still advances the
    //! vertical rhythm. Char indices stay in visual top-to-bottom order,
    //! so the button cursor (stop == char index) and the hit rects need
    //! no special casing.
    private function drawChars(dc, cx) as Void {
        var chars = KeyGroups.chars(mGroup) as Array;
        var n = chars.size();

        var rows = charRowPlan(n);
        var pillH = 56;
        var gap = 6;
        var top = 140;
        var colGap = 12;
        var font = Graphics.FONT_TINY;

        var ci = 0;  // first char index of the current row
        for (var r = 0; r < rows.size(); r++) {
            var inRow = rows[r] as Number;
            var y = top + r * (pillH + gap);
            if (inRow > 0) {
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
                    var idx = ci + c;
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
                ci += inRow;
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
