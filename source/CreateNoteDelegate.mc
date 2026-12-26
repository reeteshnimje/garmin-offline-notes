import Toybox.Lang;
import Toybox.WatchUi;

//! Button + touch routing for the create-note flow.
//!   UP / DOWN  — cycle the highlighted control (letter groups, keypad keys
//!                or step-2 characters); toggle DISCARD / KEEP while the
//!                confirm overlay shows
//!   START      — activate the highlighted control
//!   BACK       — keypad returns to the letter groups; step 2 returns to
//!                step 1; step 1 pops to the list, with a discard
//!                confirmation when the box has text (BACK while
//!                confirming = keep editing)
//!   tap / hold — hit-test against the painted controls (hold DEL = del word)
//!
//! NOTE: onSelect() is deliberately NOT implemented. On touch devices the
//! system translates a screen tap into the SELECT behavior *before* the raw
//! ClickEvent reaches onTap(), so an onSelect() override would swallow every
//! tap and activate the button-cursor item instead (the reported "touch
//! always selects the pre-selected option" bug). With no onSelect(), taps
//! fall through to onTap() with coordinates, while a physical START press
//! falls through to onKey() as KEY_ENTER (KEY_START on some devices).
class CreateNoteDelegate extends WatchUi.BehaviorDelegate {
    var mView as CreateNoteView;

    function initialize(view as CreateNoteView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    //! START button (physical): activate the control the cursor is on.
    function onKey(evt as KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            UiKit.dbg("DELEGATE onKey ENTER step=" + mView.mStep + " cursor=" + mView.mCursor);
            mView.selectFocused();
            return true;
        }
        return false;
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
        if (mView.mConfirming) {
            mView.doAction(:confirm_keep, 0);  // BACK cancels = keep editing
            return true;
        }
        if (mView.mStep == CreateNoteView.STEP_NUMPAD) {
            mView.doAction(:toggle_mode, 0);  // BACK = back to the letter groups
            return true;
        }
        if (mView.mStep == CreateNoteView.STEP_CHARS) {
            mView.doAction(:groups, 0);
            return true;
        }
        mView.requestBack();  // pops directly when the box is empty
        return true;
    }

    //! Tap: hit-test the painted controls. Always consumed — an unconsumed
    //! tap would fall through to the system's SELECT fallback (activate the
    //! button-cursor item), which is never what a tap on empty space means.
    function onTap(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        if (c == null || c.size() < 2) {
            UiKit.dbg("DELEGATE onTap no coordinates");
            return true;
        }
        UiKit.dbg("DELEGATE onTap " + c[0] + "," + c[1]);
        mView.handleTap(c[0] as Number, c[1] as Number);
        return true;
    }

    function onHold(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        if (c == null || c.size() < 2) {
            return true;
        }
        UiKit.dbg("DELEGATE onHold " + c[0] + "," + c[1]);
        mView.handleHold(c[0] as Number, c[1] as Number);
        return true;
    }
}
