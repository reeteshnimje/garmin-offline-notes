import Toybox.Lang;
import Toybox.WatchUi;

//! Button + touch routing for the note detail / delete confirmation.
//!   START — open the delete confirmation (or confirm it)
//!   BACK  — cancel confirmation if showing, otherwise pop to the list
//!   tap   — hit-test against the painted controls
//!
//! NOTE: onSelect() is deliberately NOT implemented — on touch devices a
//! screen tap is translated into the SELECT behavior before onTap() runs,
//! so an onSelect() override would swallow every tap (see
//! CreateNoteDelegate). Physical START arrives at onKey() as KEY_ENTER.
class NoteDetailDelegate extends WatchUi.BehaviorDelegate {
    var mView as NoteDetailView;

    function initialize(view as NoteDetailView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    //! START button (physical): open confirmation or activate YES / NO.
    function onKey(evt as KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            mView.selectAction();
            return true;
        }
        return false;
    }

    function onBack() as Boolean {
        return mView.cancelAction();
    }

    // UP / DOWN: toggle the YES/NO focus while confirming; otherwise move
    // the button cursor over the 2x2 grid (short notes) or scroll (long).
    function onPreviousPage() as Boolean {
        if (mView.mConfirming) {
            mView.moveConfirmSel(-1);
        } else {
            mView.moveFocus(-1);
        }
        return true;
    }

    function onNextPage() as Boolean {
        if (mView.mConfirming) {
            mView.moveConfirmSel(1);
        } else {
            mView.moveFocus(1);
        }
        return true;
    }

    //! Tap: hit-test the painted controls. Always consumed so a miss can
    //! never fall through to the system's SELECT fallback (which would open
    //! the delete confirmation on a tap meant for empty space).
    function onTap(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        if (c != null && c.size() >= 2) {
            mView.handleTap(c[0] as Number, c[1] as Number);
        }
        return true;
    }

    function onHold(evt as ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        if (c != null && c.size() >= 2) {
            mView.handleHold(c[0] as Number, c[1] as Number);
        }
        return true;
    }
}
