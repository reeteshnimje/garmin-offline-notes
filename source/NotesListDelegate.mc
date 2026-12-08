import Toybox.Lang;
import Toybox.WatchUi;

//! Button + touch routing for the notes list.
//!   UP / DOWN — move the selection (auto-scrolling the window)
//!   START     — open the selected note (or + New Note when empty)
//!   BACK      — root view: default system behavior (exit prompt)
//!   tap       — open a note / + New Note / scroll chevrons
//!   swipe     — scroll the list
class NotesListDelegate extends WatchUi.BehaviorDelegate {
    var mView as NotesListView;

    function initialize(view as NotesListView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    //! START button.
    function onSelect() as Boolean {
        mView.selectAction();
        return true;
    }

    //! UP button.
    function onPreviousPage() as Boolean {
        mView.doAction(:up, 0);
        return true;
    }

    //! DOWN button.
    function onNextPage() as Boolean {
        mView.doAction(:down, 0);
        return true;
    }

    //! BACK at the root view: fall through to the system exit prompt.
    function onBack() as Boolean {
        return false;
    }

    function onTap(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        return mView.handleTap(c[0] as Number, c[1] as Number);
    }

    //! A hold must never fall through to SELECT — treat it as a tap.
    function onHold(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        return mView.handleHold(c[0] as Number, c[1] as Number);
    }

    function onSwipe(evt as SwipeEvent) as Boolean {
        var d = evt.getDirection();
        if (d == WatchUi.SWIPE_UP) {
            mView.doAction(:page_down, 0);
        } else if (d == WatchUi.SWIPE_DOWN) {
            mView.doAction(:page_up, 0);
        }
        return true;
    }
}
