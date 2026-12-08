import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Layout math + drawing helpers for the circular FR265 display (416x416).
//! Every row/column is positioned from dc dimensions using chord math
//! (half-width of the circle at a given y), so controls sit comfortably
//! inside the circular safe area instead of a rectangular bounding box.
//! Also hosts the small vector icon set (document, plus, trash, ...) so no
//! bitmap glyphs are needed.
class UiKit {
    //! Inset kept clear of the circular bezel (generous safe margin).
    static const BEZEL_INSET = 18;
    //! Corner radius for card-style rounded rectangles.
    static const CARD_RADIUS = 14;

    //! Palette colors are 24-bit RGB (0xRRGGBB) — the format setColor()
    //! expects. But the modern setFill()/setStroke() take 32-bit 0xAARRGGBB,
    //! so a raw 24-bit value reads as alpha 0x00 = fully transparent
    //! (fills silently paint nothing). Force full opacity for shape colors.
    static function opaque(color) {
        return 0xFF000000 | color;
    }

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

    //! Stadium pill: fill + border, fully rounded ends.
    static function pill(dc, x, y, w, h, fill, stroke) {
        var r = h / 2;
        dc.setFill(opaque(fill));
        dc.setStroke(opaque(stroke));
        dc.fillRoundedRectangle(x, y, w, h, r);
        dc.drawRoundedRectangle(x, y, w, h, r);
    }

    //! Stadium pill with a soft outer glow (dark tint halo) for primary
    //! actions: cyan CTAs, selection highlight, delete.
    static function glowPill(dc, x, y, w, h, fill, stroke, glowFill) {
        var r = h / 2;
        dc.setFill(opaque(glowFill));
        dc.fillRoundedRectangle(x - 3, y - 3, w + 6, h + 6, r + 3);
        pill(dc, x, y, w, h, fill, stroke);
    }

    //! Card-style rounded rectangle (fixed radius, like the note rows).
    static function card(dc, x, y, w, h, fill, stroke) {
        dc.setFill(opaque(fill));
        dc.setStroke(opaque(stroke));
        dc.fillRoundedRectangle(x, y, w, h, CARD_RADIUS);
        dc.drawRoundedRectangle(x, y, w, h, CARD_RADIUS);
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

    //! Centered header: document icon + title [ + bullet + suffix ].
    //! All on one baseline, centered as a unit around cx.
    static function header(dc, cx, y, title, suffix, suffixColor) {
        var font = Graphics.FONT_SMALL;
        var fh = dc.getFontHeight(font);
        var titleW = dc.getTextWidthInPixels(title, font);
        var iconS = 15;
        var gap = 6;
        var suffixW = (suffix == null) ? 0 : dc.getTextWidthInPixels(suffix, font);
        var dotW = (suffix == null) ? 0 : 20;
        var total = iconS + gap + titleW + dotW + suffixW;
        var x = cx - total / 2;
        docIcon(dc, x, y + (fh - iconS - 2) / 2, iconS);
        x += iconS + gap;
        text(dc, x, y, font, title, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
        x += titleW;
        if (suffix != null) {
            x += 9;
            dc.setFill(opaque(Palette.TEXT_DIM));
            dc.fillCircle(x, y + fh / 2 - 1, 2);
            x += 11;
            text(dc, x, y, font, suffix, Graphics.TEXT_JUSTIFY_LEFT, suffixColor);
        }
    }

    //! Capsule "back" pill: left arrow + label (detail + create step 2).
    static function backPill(dc, cx, y, w, h, label) {
        pill(dc, cx - w / 2, y, w, h, Palette.CARD, Palette.BORDER);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_TINY);
        var unit = 18 + 5 + labelW;
        var x0 = cx - unit / 2;
        var cy = y + h / 2;
        leftArrow(dc, x0 + 9, cy, Palette.TEXT);
        text(dc, x0 + 18 + 5, labelY(y, h, dc, Graphics.FONT_TINY), Graphics.FONT_TINY, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
    }

    // ------------------------------------------------------------------
    // Vector icons
    // ------------------------------------------------------------------

    //! Small filled document icon with a folded corner and text lines.
    static function docIcon(dc, x, y, s) {
        dc.setFill(opaque(Palette.ICON));
        dc.fillRoundedRectangle(x, y, s, s + 2, 2);
        var f = s * 0.38;
        dc.setFill(opaque(Palette.BG));
        dc.fillPolygon([[x + s - f, y], [x + s, y], [x + s, y + f]]);
        dc.setFill(opaque(Palette.ICON_FOLD));
        dc.fillPolygon([[x + s - f, y], [x + s, y + f], [x + s - f, y + f]]);
        dc.setFill(opaque(Palette.BG));
        var h = s + 2;
        dc.fillRectangle(x + 3, y + h * 55 / 100, s - 6, 2);
        dc.fillRectangle(x + 3, y + h * 74 / 100, s - 6, 2);
    }

    //! Plus sign (for the NEW NOTE action).
    static function plusIcon(dc, cx, cy, size, color) {
        var a = size / 2;
        dc.setStroke(opaque(color));
        dc.setPenWidth(3);
        dc.drawLine(cx - a, cy, cx + a, cy);
        dc.drawLine(cx, cy - a, cx, cy + a);
        dc.setPenWidth(1);
    }

    //! Vector checkmark — drawn with strokes so no font glyph is needed.
    static function checkMark(dc, cx, cy, size, color) {
        var a = size / 3;
        dc.setStroke(opaque(color));
        dc.setPenWidth(4);
        dc.drawLine(cx - a, cy, cx - a / 3, cy + a);
        dc.drawLine(cx - a / 3, cy + a, cx + a, cy - a);
        dc.setPenWidth(1);
    }

    //! Trash can (delete action).
    static function trashIcon(dc, cx, cy, size, color) {
        var w = size / 2;
        dc.setStroke(opaque(color));
        dc.setPenWidth(2);
        dc.drawLine(cx - w - 1, cy - size * 28 / 100, cx + w + 1, cy - size * 28 / 100);
        dc.drawLine(cx - w, cy - size * 16 / 100, cx - w + 2, cy + size * 36 / 100);
        dc.drawLine(cx + w, cy - size * 16 / 100, cx + w - 2, cy + size * 36 / 100);
        dc.drawLine(cx - w + 2, cy + size * 36 / 100, cx + w - 2, cy + size * 36 / 100);
        dc.drawLine(cx - 2, cy - size * 8 / 100, cx - 1, cy + size * 26 / 100);
        dc.drawLine(cx + 2, cy - size * 8 / 100, cx + 1, cy + size * 26 / 100);
        dc.setPenWidth(1);
    }

    //! Circle with an X (DEL utility button).
    static function circleXIcon(dc, cx, cy, r, color) {
        dc.setStroke(opaque(color));
        dc.setPenWidth(2);
        dc.drawCircle(cx, cy, r);
        var d = r * 45 / 100;
        dc.drawLine(cx - d, cy - d, cx + d, cy + d);
        dc.drawLine(cx - d, cy + d, cx + d, cy - d);
        dc.setPenWidth(1);
    }

    //! Spacebar glyph (SPACE utility button).
    static function spaceBarIcon(dc, cx, cy, color) {
        dc.setStroke(opaque(color));
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(cx - 8, cy - 2, 16, 5, 2);
        dc.setPenWidth(1);
    }

    //! Left arrow: filled head + short shaft.
    static function leftArrow(dc, cx, cy, color) {
        dc.setStroke(opaque(color));
        dc.setPenWidth(2);
        dc.drawLine(cx + 5, cy, cx + 9, cy);
        dc.setFill(opaque(color));
        dc.fillPolygon([[cx - 7, cy], [cx + 5, cy - 6], [cx + 5, cy + 6]]);
        dc.setPenWidth(1);
    }

    //! Scroll affordance triangle (up / down).
    static function chevron(dc, cx, cy, up) {
        var s = 10;
        var baseY = up ? cy + 4 : cy - 4;
        var tipY = up ? cy - 5 : cy + 5;
        dc.setFill(opaque(Palette.TEXT_DIM));
        dc.fillPolygon([[cx - s, baseY], [cx + s, baseY], [cx, tipY]]);
    }

    // ------------------------------------------------------------------
    // Text utilities
    // ------------------------------------------------------------------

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
    static function fitLine(dc, str, font, maxW) as String {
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
    static function trim(str) as String {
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

    //! Load a localized string resource.
    static function str(id) {
        return WatchUi.loadResource(id);
    }
}
