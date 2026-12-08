import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Layout math + drawing helpers for the circular FR265 display (416x416).
//! Every row/column is positioned from dc dimensions using chord math
//! (half-width of the circle at a given y), so controls sit comfortably
//! inside the circular safe area instead of a rectangular bounding box.
class UiKit {
    //! Inset kept clear of the circular bezel (generous safe margin).
    static const BEZEL_INSET = 18;

    //! Half-width of the usable chord at vertical position y, or 0 when the
    //! row falls outside the safe circle.
    static function chordHalf(dc, y) {
        var r = dc.getWidth() / 2 - BEZEL_INSET;
        var dy = y - dc.getHeight() / 2;
        var d = r * r - dy * dy;
        if (d <= 0) {
            return 0;
        }
        return Math.sqrt(d);
    }

    //! Rounded pill control: fill + border, fully rounded ends.
    static function pill(dc, x, y, w, h, fill, stroke) {
        var r = h / 2;
        dc.setFill(fill);
        dc.setStroke(stroke);
        dc.fillRoundedRectangle(x, y, w, h, r);
        dc.drawRoundedRectangle(x, y, w, h, r);
    }

    static function text(dc, x, y, font, str, justify, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, str, justify);
    }

    static function textCentered(dc, cx, y, font, str, color) {
        text(dc, cx, y, font, str, Graphics.TEXT_JUSTIFY_CENTER, color);
    }

    //! Height of a vertically centered single-line label inside a control.
    static function labelY(y, h, dc, font) {
        return y + (h - dc.getFontHeight(font)) / 2;
    }

    //! Split on single spaces (no regex in Monkey C).
    static function splitWords(str) as Array {
        var words = [];
        var len = str.length();
        var start = 0;
        for (var i = 0; i < len; i++) {
            if (str.substring(i, i + 1).equals(" ")) {
                if (i > start) {
                    words.add(str.substring(start, i));
                }
                start = i + 1;
            }
        }
        if (start < len) {
            words.add(str.substring(start, len));
        }
        return words;
    }

    //! Greedy word wrap within maxW pixels.
    static function wrapLines(dc, str, font, maxW) as Array {
        var lines = [];
        var words = splitWords(str);
        var cur = "";
        for (var i = 0; i < words.size(); i++) {
            var word = words[i] as String;
            var test = (cur.length() == 0) ? word : cur + " " + word;
            if (dc.getTextWidthInPixels(test, font) <= maxW) {
                cur = test;
            } else {
                if (cur.length() > 0) {
                    lines.add(cur);
                }
                cur = word;
            }
        }
        lines.add(cur);
        return lines;
    }

    //! Truncate a single line with a trailing "..." to fit maxW pixels.
    static function fitLine(dc, str, font, maxW) {
        if (dc.getTextWidthInPixels(str, font) <= maxW) {
            return str;
        }
        var out = str;
        while (out.length() > 1 && dc.getTextWidthInPixels(out + "...", font) > maxW) {
            out = out.substring(0, out.length() - 1);
        }
        return out + "...";
    }

    //! Strip leading / trailing spaces.
    static function trim(str) {
        var len = str.length();
        var a = 0;
        while (a < len && str.substring(a, a + 1).equals(" ")) {
            a++;
        }
        var b = len;
        while (b > a && str.substring(b - 1, b).equals(" ")) {
            b--;
        }
        return str.substring(a, b);
    }

    //! Scroll affordance triangle (up / down).
    static function chevron(dc, cx, cy, up) {
        var s = 9;
        var baseY = up ? cy + 4 : cy - 4;
        var tipY = up ? cy - 5 : cy + 5;
        dc.setFill(Palette.TEXT_DIM);
        dc.fillPolygon([[cx - s, baseY], [cx + s, baseY], [cx, tipY]]);
    }

    //! Small left-pointing triangle (used next to the "Groups" label).
    static function leftArrow(dc, cx, cy) {
        dc.setFill(Palette.TEXT_DIM);
        dc.fillPolygon([[cx + 6, cy - 6], [cx + 6, cy + 6], [cx - 6, cy]]);
    }

    //! Vector checkmark — drawn with strokes so no font glyph is needed.
    static function checkMark(dc, cx, cy, size, color) {
        var a = size / 3;
        dc.setStroke(color);
        dc.setPenWidth(4);
        dc.drawLine(cx - a, cy, cx - a / 3, cy + a);
        dc.drawLine(cx - a / 3, cy + a, cx + a, cy - a);
        dc.setPenWidth(1);
    }

    //! Load a localized string resource.
    static function str(id) {
        return WatchUi.loadResource(id);
    }
}
