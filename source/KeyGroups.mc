import Toybox.Lang;

//! Two-tap keyboard model: eight character groups laid out as a 4x2 grid.
//! Tapping a group opens the expanded character view (step 2) for that set.
//!
//!   Row 1 (numbers, amber):  0 - 4 | 5 - 9
//!   Row 2 (teal):            Q - T | Y - P
//!   Row 3 (indigo):          A - G | H - L
//!   Row 4 (violet):          Z - V | B - .
class KeyGroups {
    static const GROUPS = [
        ["0 - 4", ["0", "1", "2", "3", "4"]],
        ["5 - 9", ["5", "6", "7", "8", "9"]],
        ["Q - T", ["Q", "W", "E", "R", "T"]],
        ["Y - P", ["Y", "U", "I", "O", "P"]],
        ["A - G", ["A", "S", "D", "F", "G"]],
        ["H - L", ["H", "J", "K", "L"]],
        ["Z - V", ["Z", "X", "C", "V"]],
        ["B - .", ["B", "N", "M", ".", ",", "?", "!", "'", "-"]]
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

    //! Accent color for a grid row (amber digits, blue/teal/violet letters).
    static function rowAccent(row) {
        if (row == 0) {
            return Palette.AMBER;
        }
        if (row == 1) {
            return Palette.BLUE;
        }
        if (row == 2) {
            return Palette.TEAL;
        }
        return Palette.VIOLET;
    }

    //! Noun for the expanded view prompt: DIGIT / LETTER / SYMBOL.
    static function typeLabel(g) as String {
        if (g <= 1) {
            return "DIGIT";
        }
        if (g == 7) {
            return "SYMBOL";
        }
        return "LETTER";
    }
}
