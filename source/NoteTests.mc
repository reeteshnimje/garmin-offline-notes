import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;

//! Run No Evil unit tests for the offline logic layers (storage, keyboard
//! model, text utils). Build with `monkeyc -t ...` and run with
//! `monkeydo bin/OfflineNotes.prg fr265 -t`. Test code is stripped from
//! normal release builds automatically.
class NoteTests {

    //! Restore the store to its pre-test size (deletes the test notes).
    static function cleanup(added as Number) as Void {
        for (var i = 0; i < added; i++) {
            NoteStore.deleteNote(0);
        }
    }

    (:test)
    static function testKeyGroupsGrid(logger as Logger) as Boolean {
        logger.debug("groups = " + KeyGroups.size());
        return KeyGroups.size() == 6;
    }

    (:test)
    static function testKeyGroupsNoDigits(logger as Logger) as Boolean {
        // Digits were removed from the letter grid — numbers come only
        // from the single-tap numeric keypad.
        var ok = true;
        for (var g = 0; g < KeyGroups.size(); g++) {
            var chars = KeyGroups.chars(g);
            for (var i = 0; i < chars.size(); i++) {
                var ch = chars[i] as String;
                if (ch.equals("0") || ch.equals("1") || ch.equals("2")
                    || ch.equals("3") || ch.equals("4") || ch.equals("5")
                    || ch.equals("6") || ch.equals("7") || ch.equals("8")
                    || ch.equals("9")) {
                    logger.error("digit '" + ch + "' in letter group " + g);
                    ok = false;
                }
            }
        }
        return ok;
    }

    (:test)
    static function testKeyGroupsLabelsMatchChars(logger as Logger) as Boolean {
        var ok = true;
        for (var g = 0; g < KeyGroups.size(); g++) {
            var label = KeyGroups.label(g);
            var chars = KeyGroups.chars(g);
            // The label's first char must start the group...
            if (!(chars[0] as String).equals(label.substring(0, 1))) {
                logger.error("label/char start mismatch in group " + g);
                ok = false;
            }
            // ...and the label's last char must exist in the group.
            var lastCh = label.substring(label.length() - 1, label.length());
            var found = false;
            for (var c = 0; c < chars.size(); c++) {
                if ((chars[c] as String).equals(lastCh)) {
                    found = true;
                }
            }
            if (!found) {
                logger.error("label/char end mismatch in group " + g);
                ok = false;
            }
        }
        return ok;
    }

    (:test)
    static function testKeyGroupsUniqueChars(logger as Logger) as Boolean {
        var ok = true;
        for (var g = 0; g < KeyGroups.size(); g++) {
            var chars = KeyGroups.chars(g);
            for (var i = 0; i < chars.size(); i++) {
                var ci = chars[i] as String;
                if (ci.length() != 1) {
                    logger.error("bad char in group " + g);
                    ok = false;
                }
                for (var j = i + 1; j < chars.size(); j++) {
                    if (ci.equals(chars[j])) {
                        logger.error("duplicate char in group " + g);
                        ok = false;
                    }
                }
            }
        }
        return ok;
    }

    (:test)
    static function testAddNoteNewestFirst(logger as Logger) as Boolean {
        var before = NoteStore.getCount();
        NoteStore.addNote("alpha");
        NoteStore.addNote("beta");
        var ok = NoteStore.getCount() == before + 2;
        ok = ok && NoteStore.getNote(0).mText.equals("beta");
        ok = ok && NoteStore.getNote(1).mText.equals("alpha");
        logger.debug("count " + before + " -> " + NoteStore.getCount());
        cleanup(2);
        return ok && NoteStore.getCount() == before;
    }

    (:test)
    static function testDeleteNoteKeepsOrder(logger as Logger) as Boolean {
        var before = NoteStore.getCount();
        NoteStore.addNote("one");
        NoteStore.addNote("two");
        NoteStore.addNote("three");
        NoteStore.deleteNote(1); // removes "two"
        var ok = NoteStore.getCount() == before + 2;
        ok = ok && NoteStore.getNote(0).mText.equals("three");
        ok = ok && NoteStore.getNote(1).mText.equals("one");
        cleanup(2);
        return ok && NoteStore.getCount() == before;
    }

    (:test)
    static function testStorageRoundTrip(logger as Logger) as Boolean {
        var key = "unittest.marker";
        Application.Storage.setValue(key, ["a", "b"]);
        var v = Application.Storage.getValue(key);
        var ok = (v != null);
        if (ok) {
            var arr = v as Array;
            ok = (arr.size() == 2) && (arr[0] as String).equals("a");
        }
        Application.Storage.deleteValue(key);
        ok = ok && (Application.Storage.getValue(key) == null);
        return ok;
    }

    (:test)
    static function testFormatStamp(logger as Logger) as Boolean {
        var stamp = NoteStore.formatStamp(Time.now().value());
        logger.debug("stamp = " + stamp);
        var yest = NoteStore.formatStamp(Time.now().value() - 86400);
        logger.debug("yesterday = " + yest);
        return stamp.length() > 8 && yest.length() > 8;
    }

    (:test)
    static function testHitRoutingGroupParam(logger as Logger) as Boolean {
        // Register rects like drawGroups would, then tap the second one.
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.addHit(51, 180, 150, 36, :group, 0);
        view.addHit(215, 180, 150, 36, :group, 1);
        view.addHit(51, 223, 150, 36, :group, 2);
        var handled = view.handleTap(280, 198); // inside group 1's rect
        logger.debug("handled=" + handled + " group=" + view.mGroup + " step=" + view.mStep);
        return handled && view.mGroup == 1 && view.mStep == CreateNoteView.STEP_CHARS;
    }

    (:test)
    static function testHitRoutingCharParam(logger as Logger) as Boolean {
        // In group 2 (A-G), tapping the 5th pill must append 'G'.
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mGroup = 2;
        view.addHit(0, 180, 150, 50, :char, 4);
        view.handleTap(75, 200);
        logger.debug("text=" + view.mText + " step=" + view.mStep);
        return view.mText.equals("G") && view.mStep == CreateNoteView.STEP_GROUPS;
    }

    (:test)
    static function testMaxCharsEnforced(logger as Logger) as Boolean {
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        var longText = "";
        for (var i = 0; i < 140; i++) {
            longText += "x";
        }
        view.mText = longText;
        view.appendText("y"); // over the limit — must be ignored
        var ok = view.mText.length() == 140;
        view.doAction(:space, 0); // space also blocked at the limit
        ok = ok && (view.mText.length() == 140);
        return ok;
    }

    (:test)
    static function testSaveRejectsBlank(logger as Logger) as Boolean {
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mText = "   ";
        var before = NoteStore.getCount();
        view.save();
        var ok = NoteStore.getCount() == before; // blank note not stored
        view.mText = "  hello  ";
        view.save();
        ok = ok && (NoteStore.getCount() == before + 1);
        ok = ok && NoteStore.getNote(0).mText.equals("hello"); // trimmed
        NoteStore.deleteNote(0);
        return ok && NoteStore.getCount() == before;
    }

    (:test)
    static function testButtonCycleReachesUtility(logger as Logger) as Boolean {
        // The step-1 button cycle must cover SAVE + 6 letter groups + DEL
        // + SPACE + the 123 mode toggle.
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mCursor = 6;  // last letter group ("B - .")
        view.moveCursor(1);
        var ok = view.mCursor == CreateNoteView.CTRL_DEL;
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_SPACE;
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_NUM;  // "123" toggle
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_SAVE; // wraps to top
        view.moveCursor(-1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_NUM;
        return ok;
    }

    (:test)
    static function testNumPadModel(logger as Logger) as Boolean {
        var ok = NumPad.size() == 12;
        ok = ok && NumPad.label(0).equals("1") && NumPad.label(8).equals("9");
        ok = ok && NumPad.label(9).equals("0") && NumPad.label(10).equals(".")
            && NumPad.label(11).equals("-");
        for (var i = 0; i < NumPad.size(); i++) {
            var ch = NumPad.label(i);
            if (ch.length() != 1) {
                logger.error("bad keypad char '" + ch + "'");
                ok = false;
            }
            for (var j = i + 1; j < NumPad.size(); j++) {
                if (ch.equals(NumPad.label(j))) {
                    logger.error("duplicate keypad char '" + ch + "'");
                    ok = false;
                }
            }
        }
        return ok;
    }

    (:test)
    static function testNumericToggleAndSingleTap(logger as Logger) as Boolean {
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.doAction(:toggle_mode, 0);
        var ok = view.mStep == CreateNoteView.STEP_NUMPAD && view.mCursor == CreateNoteView.CTRL_SAVE;
        // Keypad taps append one character each and STAY in keypad mode
        // (multi-digit entry must not bounce back to the letter grid).
        view.doAction(:num_key, 5);
        ok = ok && view.mText.equals("6") && view.mStep == CreateNoteView.STEP_NUMPAD;
        ok = ok && view.mCursor == 6;  // touch moved the cursor to the key
        view.doAction(:num_key, 9);
        view.doAction(:num_key, 11);
        ok = ok && view.mText.equals("60-");
        // Back to letters: the draft survives the switch.
        view.doAction(:toggle_mode, 0);
        ok = ok && view.mStep == CreateNoteView.STEP_GROUPS && view.mText.equals("60-");
        return ok;
    }

    (:test)
    static function testNumericButtonCycleAndTyping(logger as Logger) as Boolean {
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mStep = CreateNoteView.STEP_NUMPAD;
        view.mCursor = 12;  // last keypad key ("-")
        view.moveCursor(1);
        var ok = view.mCursor == CreateNoteView.NUM_CTRL_DEL;
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.NUM_CTRL_SPACE;
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.NUM_CTRL_ABC;  // "ABC" toggle
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_SAVE;     // wraps to top
        view.moveCursor(-1);
        ok = ok && view.mCursor == CreateNoteView.NUM_CTRL_ABC;
        // START on a keypad key appends its character.
        view.mCursor = 3;  // key 3 = "3"
        view.selectFocused();
        ok = ok && view.mText.equals("3") && view.mStep == CreateNoteView.STEP_NUMPAD;
        // START on the ABC toggle returns to the letter grid.
        view.mCursor = CreateNoteView.NUM_CTRL_ABC;
        view.selectFocused();
        ok = ok && view.mStep == CreateNoteView.STEP_GROUPS;
        return ok;
    }

    (:test)
    static function testNumericTapDoesNotHighlightUtility(logger as Logger) as Boolean {
        // Regression: tapping keypad "7" / "8" used to light up the utility
        // bar — the keys' cursor stops (7, 8) collided with the letter-mode
        // DEL/SPACE values that drawUtilityBar checked unconditionally.
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.doAction(:toggle_mode, 0);
        view.doAction(:num_key, 6);  // "7" -> stop 7
        var ok = view.mCursor == 7 && view.mCursor != view.delStop();
        view.doAction(:num_key, 7);  // "8" -> stop 8
        ok = ok && view.mCursor == 8 && view.mCursor != view.spaceStop();
        // Back in letters mode the stops are the letter-mode values again.
        view.doAction(:toggle_mode, 0);
        ok = ok && view.delStop() == CreateNoteView.CTRL_DEL
            && view.spaceStop() == CreateNoteView.CTRL_SPACE;
        return ok;
    }

    (:test)
    static function testUtilityStopsFollowMode(logger as Logger) as Boolean {
        // DEL/SPACE taps sync the button cursor to the right stop per mode
        // (the stop values differ between letters and keypad).
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mText = "A";
        view.doAction(:del, 0);
        var ok = view.mCursor == CreateNoteView.CTRL_DEL && view.mText.equals("");
        view.doAction(:toggle_mode, 0);
        view.mText = "12";
        view.doAction(:del, 0);
        ok = ok && view.mCursor == CreateNoteView.NUM_CTRL_DEL && view.mText.equals("1");
        view.doAction(:space, 0);
        ok = ok && view.mCursor == CreateNoteView.NUM_CTRL_SPACE && view.mText.equals("1 ");
        return ok;
    }

    (:test)
    static function testButtonDeleteAndSpace(logger as Logger) as Boolean {
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mText = "AB";
        view.mCursor = CreateNoteView.CTRL_DEL;
        view.selectFocused();
        var ok = view.mText.equals("A");
        view.mCursor = CreateNoteView.CTRL_SPACE;
        view.selectFocused();
        ok = ok && view.mText.equals("A ");
        return ok;
    }

    (:test)
    static function testButtonSave(logger as Logger) as Boolean {
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mText = "from buttons";
        view.mCursor = CreateNoteView.CTRL_SAVE;
        view.selectFocused();  // saves + pops back to the list
        var ok = NoteStore.getCount() > 0 && NoteStore.getNote(0).mText.equals("from buttons");
        NoteStore.deleteNote(0);
        return ok;
    }

    (:test)
    static function testBackDiscardGuard(logger as Logger) as Boolean {
        var before = NoteStore.getCount();
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.requestBack();  // empty box -> straight to the list
        var ok = !view.mConfirming;
        view.mText = "draft";
        view.requestBack();  // text -> confirmation, safe default KEEP
        ok = ok && view.mConfirming && view.mConfirmSel == 0;
        view.doAction(:confirm_keep, 0);
        ok = ok && !view.mConfirming && view.mText.equals("draft");
        view.requestBack();  // into the confirmation again
        view.moveCursor(1);  // UP/DOWN toggles the pill focus
        ok = ok && view.mConfirmSel == 1;
        view.selectFocused();  // DISCARD -> pops, nothing saved
        ok = ok && NoteStore.getCount() == before;
        return ok;
    }

    (:test)
    static function testButtonOpensFocusedGroup(logger as Logger) as Boolean {
        var view = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
        view.mCursor = 4;  // control 4 = group 3 ("H - L")
        view.selectFocused();
        var ok = view.mStep == CreateNoteView.STEP_CHARS && view.mGroup == 3;
        // coming back through the real action path lands on that group's stop
        view.doAction(:groups, 0);
        ok = ok && view.mCursor == 4;
        return ok;
    }

    (:test)
    static function testListCtaFocusable(logger as Logger) as Boolean {
        NoteStore.addNote("n1");
        var view = new NotesListView();
        view.mSelected = 0;
        view.moveSelection(-1);
        var ok = view.mSelected == -1;
        view.moveSelection(-1);
        ok = ok && view.mSelected == -1;  // clamped at the CTA
        view.moveSelection(1);
        ok = ok && view.mSelected == 0;
        NoteStore.deleteNote(0);
        return ok;
    }

    (:test)
    static function testHoldActsAsTapOnConfirmYes(logger as Logger) as Boolean {
        // Regression: a slow press ("hold") on YES used to fall through to
        // the system SELECT fallback (focused pill = NO) and cancel instead
        // of deleting. A hold must act as a tap on the same control.
        NoteStore.addNote("held yes");
        var view = new NoteDetailView(0);
        var before = NoteStore.getCount();
        view.doAction(:delete, 0);  // enter confirmation
        // Rects as drawConfirm would register them for the YES pill.
        view.addHit(70, 183, 146, 46, :confirm_yes, 0);
        view.addHit(236, 183, 110, 46, :confirm_no, 0);
        var ok = view.handleHold(140, 205);  // held press inside YES
        ok = ok && NoteStore.getCount() == before - 1;
        return ok;
    }

    (:test)
    static function testConfirmSafeDefault(logger as Logger) as Boolean {
        NoteStore.addNote("doomed");
        var view = new NoteDetailView(0);
        var before = NoteStore.getCount();
        view.doAction(:delete, 0);   // enter confirmation
        var ok = view.mConfirming && view.mConfirmSel == 0;
        view.selectAction();         // default focus NO -> cancels + exits
        ok = ok && NoteStore.getCount() == before && !view.mConfirming;
        view.doAction(:delete, 0);   // re-enter confirmation
        view.moveConfirmSel(1);      // focus YES
        view.selectAction();         // deletes + pops
        ok = ok && NoteStore.getCount() == before - 1;
        return ok;
    }

    (:test)
    static function testTrim(logger as Logger) as Boolean {
        var ok = UiKit.trim("  hello  ").equals("hello");
        ok = ok && UiKit.trim("   ").equals("");
        ok = ok && UiKit.trim("word").equals("word");
        return ok;
    }

    (:test)
    static function testSplitWords(logger as Logger) as Boolean {
        var ok = UiKit.splitWords("a b  c").size() == 3;
        ok = ok && UiKit.splitWords("").size() == 0;
        ok = ok && UiKit.splitWords("single").size() == 1;
        return ok;
    }

    (:test)
    static function testUpdateNoteOverwritesInPlace(logger as Logger) as Boolean {
        var before = NoteStore.getCount();
        NoteStore.addNote("first");
        NoteStore.addNote("second");
        var stamp = NoteStore.mTimes[1] as Number;
        NoteStore.updateNote(1, "first edited");
        var ok = NoteStore.getCount() == before + 2;
        ok = ok && NoteStore.getNote(1).mText.equals("first edited");
        ok = ok && NoteStore.getNote(0).mText.equals("second");  // untouched
        ok = ok && (NoteStore.mTimes[1] as Number) == stamp;     // stamp kept
        cleanup(2);
        return ok && NoteStore.getCount() == before;
    }

    (:test)
    static function testEditSaveOverwritesOriginal(logger as Logger) as Boolean {
        NoteStore.addNote("original");
        var before = NoteStore.getCount();
        var view = new CreateNoteView(CreateNoteView.MODE_EDIT, "original", 0);
        view.mText = "original edited";
        view.save();  // overwrites note 0 (the pop is a no-op in tests)
        var ok = NoteStore.getCount() == before;
        ok = ok && NoteStore.getNote(0).mText.equals("original edited");
        NoteStore.deleteNote(0);
        return ok && NoteStore.getCount() == before - 1;
    }

    (:test)
    static function testCopySavePrependsKeepsOriginal(logger as Logger) as Boolean {
        NoteStore.addNote("src");
        var before = NoteStore.getCount();
        var view = new CreateNoteView(CreateNoteView.MODE_COPY, "src", -1);
        view.mText = "src copy";
        view.save();  // prepends the copy (pop is a no-op in tests)
        var ok = NoteStore.getCount() == before + 1;
        ok = ok && NoteStore.getNote(0).mText.equals("src copy");
        ok = ok && NoteStore.getNote(1).mText.equals("src");  // untouched
        cleanup(2);
        return ok && NoteStore.getCount() == before - 1;
    }

    (:test)
    static function testDetailCursorCyclesShortNotes(logger as Logger) as Boolean {
        NoteStore.addNote("tiny");
        var view = new NoteDetailView(0);
        var ok = !view.mCursorActive;  // resting screen has no focus ring
        view.moveFocus(-1);            // UP wakes the cursor (default: delete)
        ok = ok && view.mCursorActive && view.mCursor == NoteDetailView.CUR_BACK;
        view.moveFocus(-1);
        ok = ok && view.mCursor == NoteDetailView.CUR_COPY;
        view.moveFocus(-1);
        ok = ok && view.mCursor == NoteDetailView.CUR_EDIT;
        view.moveFocus(-1);
        ok = ok && view.mCursor == NoteDetailView.CUR_DEL;  // wraps
        view.moveFocus(1);
        ok = ok && view.mCursor == NoteDetailView.CUR_EDIT;
        NoteStore.deleteNote(0);
        return ok;
    }

    (:test)
    static function testDetailStartDefaultStillDeletes(logger as Logger) as Boolean {
        // Legacy behavior kept: with no cursor movement, START opens the
        // delete confirmation (safe default NO).
        NoteStore.addNote("doomed");
        var view = new NoteDetailView(0);
        var before = NoteStore.getCount();
        var ok = !view.mCursorActive;
        view.selectAction();
        ok = ok && view.mConfirming && view.mConfirmSel == 0;
        // The action also parks the cursor on delete (the app-wide
        // convention: the cursor follows the last interaction).
        ok = ok && view.mCursorActive && view.mCursor == NoteDetailView.CUR_DEL;
        view.doAction(:confirm_no, 0);
        ok = ok && NoteStore.getCount() == before;
        // ...and with the cursor live, START activates the focused button.
        view.moveFocus(-1);  // -> back
        view.selectAction(); // back pops (the store is untouched)
        ok = ok && NoteStore.getCount() == before;
        NoteStore.deleteNote(0);
        return ok && NoteStore.getCount() == before - 1;
    }
}
