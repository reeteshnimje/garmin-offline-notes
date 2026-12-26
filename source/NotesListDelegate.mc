import Toybox.Lang;
import Toybox.WatchUi;

//! Button + touch routing for the notes list.
//!   UP / DOWN — move the selection (auto-scrolling the window)
//!   START     — open the selected note (or + New Note when empty)
//!   BACK      — root view: default system behavior (exit prompt)
//!   tap       — open a note / + New Note / scroll chevrons
//!   swipe     — scroll the list
//!
//! NOTE: onSelect() is deliberately NOT implemented — on touch devices a
//! screen tap is translated into the SELECT behavior before onTap() runs,
//! so an onSelect() override would swallow every tap (see
//! CreateNoteDelegate). Physical START arrives at onKey() as KEY_ENTER.
class NotesListDelegate extends WatchUi.BehaviorDelegate {
    var mView as NotesListView;

    function initialize(view as NotesListView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    //! START button (physical).
    function onKey(evt as KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            mView.selectAction();
            return true;
        }
        return false;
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

    //! Tap: hit-test the painted controls. Always consumed so a miss can
    //! never fall through to the system's SELECT fallback.
    function onTap(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        if (c != null && c.size() >= 2) {
            mView.handleTap(c[0] as Number, c[1] as Number);
        }
        return true;
    }

    //! A hold must never fall through to SELECT — treat it as a tap.
    function onHold(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        if (c != null && c.size() >= 2) {
            mView.handleHold(c[0] as Number, c[1] as Number);
        }
        return true;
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
