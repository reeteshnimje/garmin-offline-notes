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
        return KeyGroups.size() == 8;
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
        var view = new CreateNoteView();
        view.addHit(51, 180, 150, 36, :group, 0);
        view.addHit(215, 180, 150, 36, :group, 1);
        view.addHit(51, 223, 150, 36, :group, 2);
        var handled = view.handleTap(280, 198); // inside group 1's rect
        logger.debug("handled=" + handled + " group=" + view.mGroup + " step=" + view.mStep);
        return handled && view.mGroup == 1 && view.mStep == CreateNoteView.STEP_CHARS;
    }

    (:test)
    static function testHitRoutingCharParam(logger as Logger) as Boolean {
        // In group 2 (Q-T), tapping the 5th pill must append 'T'.
        var view = new CreateNoteView();
        view.mGroup = 2;
        view.addHit(0, 180, 150, 50, :char, 4);
        view.handleTap(75, 200);
        logger.debug("text=" + view.mText + " step=" + view.mStep);
        return view.mText.equals("T") && view.mStep == CreateNoteView.STEP_GROUPS;
    }

    (:test)
    static function testMaxCharsEnforced(logger as Logger) as Boolean {
        var view = new CreateNoteView();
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
        var view = new CreateNoteView();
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
        // The step-1 button cycle must cover SAVE + 8 groups + DEL + SPACE.
        var view = new CreateNoteView();
        view.mCursor = 8;  // last group ("B - .")
        view.moveCursor(1);
        var ok = view.mCursor == CreateNoteView.CTRL_DEL;
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_SPACE;
        view.moveCursor(1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_SAVE; // wraps to top
        view.moveCursor(-1);
        ok = ok && view.mCursor == CreateNoteView.CTRL_SPACE;
        return ok;
    }

    (:test)
    static function testButtonDeleteAndSpace(logger as Logger) as Boolean {
        var view = new CreateNoteView();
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
        var view = new CreateNoteView();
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
        var view = new CreateNoteView();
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
        var view = new CreateNoteView();
        view.mCursor = 4;  // control 4 = group 3 ("Y - P")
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
}
