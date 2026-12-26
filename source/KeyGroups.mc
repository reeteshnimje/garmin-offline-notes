import Toybox.Lang;

//! Two-tap keyboard model: six LETTER groups laid out as a 3x2 grid.
//! Tapping a group opens the expanded character view (step 2) for that set.
//! Each label IS the group's character list, so step 1 already shows
//! exactly what a tap will expand to. Digits are deliberately NOT here —
//! numbers come from the single-tap numeric keypad (NumPad) behind the
//! "123" margin circle.
//!
//!   Row 1:  QWERT | YUIOP
//!   Row 2:  ASDFG | HJKL
//!   Row 3:  ZXCV  | BNM (symbol tail: . , ? ! ' -)
class KeyGroups {
    static const GROUPS = [
        ["QWERT", ["Q", "W", "E", "R", "T"]],
        ["YUIOP", ["Y", "U", "I", "O", "P"]],
        ["ASDFG", ["A", "S", "D", "F", "G"]],
        ["HJKL", ["H", "J", "K", "L"]],
        ["ZXCV", ["Z", "X", "C", "V"]],
        ["BNM.", ["B", "N", "M", ".", ",", "?", "!", "'", "-"]]
    ];

    static function size() {
        return GROUPS.size();
    }

    static function label(g) as String {
        var entry = GROUPS[g] as Array;
        return entry[0] as String;
    }

    static function chars(g) as Array {
        var entry = GROUPS[g] as Array;
        return entry[1] as Array;
    }
}
