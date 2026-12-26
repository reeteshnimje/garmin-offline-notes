import Toybox.Lang;

//! Single-tap numeric keypad for number-heavy notes (phone numbers, times,
//! amounts): a 4x3 dialpad layout where every character costs one tap,
//! instead of two through the letter groups. Tapped from the editor's
//! "123" margin circle; "ABC" switches back to the letter groups.
//!
//!   Row 1:  1 2 3
//!   Row 2:  4 5 6
//!   Row 3:  7 8 9
//!   Row 4:  0 . -
class NumPad {
    static const CHARS = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".", "-"];
    static const COLS = 3;

    static function size() {
        return CHARS.size();
    }

    static function label(i) as String {
        return CHARS[i] as String;
    }
}