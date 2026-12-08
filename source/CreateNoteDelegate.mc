import Toybox.Lang;
import Toybox.WatchUi;

//! Button + touch routing for the create-note flow.
//!   UP / DOWN  — cycle the highlighted group (step 1) or character (step 2)
//!   START      — activate the highlighted group / append the highlighted char
//!   BACK       — step 2 returns to step 1; step 1 pops back to the list
//!   tap / hold — hit-test against the painted controls (hold DEL = del word)
class CreateNoteDelegate extends WatchUi.BehaviorDelegate {
    var mView as CreateNoteView;

    function initialize(view as CreateNoteView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    function onSelect() as Boolean {
        UiKit.dbg("DELEGATE onSelect step=" + mView.mStep + " cursor=" + mView.mCursor);
        if (mView.mStep == CreateNoteView.STEP_GROUPS) {
            mView.doAction(:group, mView.mCursor);
        } else {
            mView.doAction(:char, mView.mCursor);
        }
        return true;
    }

    //! UP button.
    function onPreviousPage() as Boolean {
        mView.doAction(:cursor, -1);
        return true;
    }

    //! DOWN button.
    function onNextPage() as Boolean {
        mView.doAction(:cursor, 1);
        return true;
    }

    function onBack() as Boolean {
        if (mView.mStep == CreateNoteView.STEP_CHARS) {
            mView.doAction(:groups, 0);
            return true;
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

    function onTap(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        UiKit.dbg("DELEGATE onTap " + c[0] + "," + c[1]);
        return mView.handleTap(c[0] as Number, c[1] as Number);
    }

    function onHold(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        UiKit.dbg("DELEGATE onHold " + c[0] + "," + c[1]);
        return mView.handleHold(c[0] as Number, c[1] as Number);
    }
}
