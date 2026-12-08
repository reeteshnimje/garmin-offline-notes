import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Storage layer — 100% offline. Notes persist locally on the watch in
//! Toybox.Application.Storage across app restarts. Notes are kept newest
//! first as two parallel arrays (text, timestamp) which are the only value
//! shapes this storage reliably round-trips on all devices.
class NoteStore {
    static const KEY_NOTES = "notes.v1";
    static const KEY_TIMES = "times.v1";
    static const MAX_NOTES = 50;

    static var mNotes as Array = [];
    static var mTimes as Array = [];

    //! Read persisted state; guards against null / missing / partial values.
    static function load() {
        var notes = Application.Storage.getValue(KEY_NOTES);
        var times = Application.Storage.getValue(KEY_TIMES);
        mNotes = (notes == null) ? [] : notes;
        mTimes = (times == null) ? [] : times;
        // Keep the parallel arrays consistent even if storage was partial.
        while (mTimes.size() < mNotes.size()) {
            mTimes.add(0);
        }
        if (mTimes.size() > mNotes.size()) {
            mTimes = mTimes.slice(0, mNotes.size());
        }
        System.println("NoteStore.load: " + mNotes.size() + " note(s)");
    }

    static function getCount() {
        return (mNotes == null) ? 0 : mNotes.size();
    }

    //! @return Note at index i (newest first).
    static function getNote(i) as Note {
        var text = mNotes[i] as String;
        var time = mTimes[i] as Number;
        return new Note(text, time);
    }

    //! Prepend a note (newest first).
    //! @return true when stored, false when the note log is full.
    static function addNote(text) {
        if (mNotes.size() >= MAX_NOTES) {
            return false;
        }
        var notes = [text];
        var times = [Time.now().value()];
        notes.addAll(mNotes);
        times.addAll(mTimes);
        mNotes = notes;
        mTimes = times;
        save();
        System.println("NoteStore: saved note (" + mNotes.size() + "/" + MAX_NOTES + ")");
        return true;
    }

    //! Remove the note at index i.
    static function deleteNote(i) {
        var notes = [];
        var times = [];
        for (var k = 0; k < mNotes.size(); k++) {
            if (k != i) {
                var keepText = mNotes[k] as String;
                var keepTime = mTimes[k] as Number;
                notes.add(keepText);
                times.add(keepTime);
            }
        }
        mNotes = notes;
        mTimes = times;
        save();
        System.println("NoteStore: deleted note " + i);
    }

    static function save() {
        Application.Storage.setValue(KEY_NOTES, mNotes);
        Application.Storage.setValue(KEY_TIMES, mTimes);
    }

    //! "12/8 2:05 PM" style stamp for list rows / detail header.
    //! (day_of_week is not used because its type varies across devices.)
    static function formatTime(epoch) as String {
        var moment = new Time.Moment(epoch);
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        var hour = info.hour;
        var am = "AM";
        if (hour >= 12) {
            am = "PM";
        }
        hour = hour % 12;
        if (hour == 0) {
            hour = 12;
        }
        var minStr = (info.min < 10) ? "0" + info.min : "" + info.min;
        return info.month + "/" + info.day + " " + hour + ":" + minStr + " " + am;
    }
}
