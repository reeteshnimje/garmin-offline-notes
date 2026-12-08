import Toybox.Lang;
import Toybox.WatchUi;

//! Button + touch routing for the note detail / delete confirmation.
//!   START — open the delete confirmation (or confirm it)
//!   BACK  — cancel confirmation if showing, otherwise pop to the list
//!   tap   — hit-test against the painted controls
class NoteDetailDelegate extends WatchUi.BehaviorDelegate {
    var mView as NoteDetailView;

    function initialize(view as NoteDetailView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    function onSelect() as Boolean {
        mView.selectAction();
        return true;
    }

    function onBack() as Boolean {
        return mView.cancelAction();
    }

    // UP / DOWN have no function on the detail screen — swallow them.
    function onPreviousPage() as Boolean {
        return true;
    }

    function onNextPage() as Boolean {
        return true;
    }

    function onTap(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        return mView.handleTap(c[0] as Number, c[1] as Number);
    }
}
