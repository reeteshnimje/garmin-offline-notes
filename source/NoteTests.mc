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
