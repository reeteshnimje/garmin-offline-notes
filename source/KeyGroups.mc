import Toybox.Lang;

//! Two-tap keyboard model: eight character groups laid out as a 4x2 grid.
//! Tapping a group opens the expanded character view (step 2) for that set.
//! Each label IS the group's character list, so step 1 already shows
//! exactly what a tap will expand to.
//!
//!   Row 1:  01234 | 56789
//!   Row 2:  QWERT | YUIOP
//!   Row 3:  ASDFG | HJKL
//!   Row 4:  ZXCV  | BNM (symbol tail: . , ? ! ' -)
class KeyGroups {
    static const GROUPS = [
        ["01234", ["0", "1", "2", "3", "4"]],
        ["56789", ["5", "6", "7", "8", "9"]],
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
