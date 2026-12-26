import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Offline Notes — a 100% on-device note-taking watch app for the
//! Garmin Forerunner 265 (416x416 circular AMOLED).
//!
//! Create, read and delete short notes (max 140 characters) entirely offline.
//! Notes persist across app restarts in Toybox.Application.Storage — no
//! phone or network is ever involved.
//!
//! Flow: Notes List (Read) -> Create Note (two-tap input) / Note Detail
//! (Read + Delete with confirmation).
class OfflineNotesApp extends Application.AppBase {
    static const DIAG = false;  // diagnostic: boot straight into the editor

    function initialize() {
        AppBase.initialize();
        NoteStore.load();
    }

    //! @return [view, delegate] — the app starts on the notes list.
    function getInitialView() {
        if (OfflineNotesApp.DIAG) {
            var editor = new CreateNoteView(CreateNoteView.MODE_NEW, "", -1);
            // diagnostic: straight into group "5 - 9" (no requestUpdate yet)
            editor.mGroup = 1;
            editor.mStep = CreateNoteView.STEP_CHARS;
            return [editor, new CreateNoteDelegate(editor)] as Array;
        }
        var view = new NotesListView();
        return [view, new NotesListDelegate(view)] as Array;
    }
}
