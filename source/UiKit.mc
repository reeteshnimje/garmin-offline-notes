import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

//! Layout math + drawing helpers for the circular FR265 display (416x416).
//!
//! Round-display strategy (measured, not assumed):
//!  - Real font metrics on fr265 are LARGE: XTINY=34, TINY=43, SMALL=50,
//!    MEDIUM=58, LARGE=67 px. XTINY is the smallest font that exists, so the
//!    layout treats XTINY as the "small text" size everywhere.
//!  - Every control's width is derived from its measured text content and
//!    then clamped to the usable chord width at its vertical position
//!    (chord math: sqrt(R^2 - dy^2) with a bezel inset), so nothing extends
//!    past the circular safe area.
//!  - Hosts a small vector icon set (document, plus, trash, ...) so no font
//!    glyphs or bitmaps are needed.
class UiKit {
    //! Inset kept clear of the circular bezel (generous safe margin).
    static const BEZEL_INSET = 18;
    //! Corner radius for card-style rounded rectangles.
    static const CARD_RADIUS = 14;

    //! Temporary diagnostics (stdout via System.println in the simulator).
    //! Keep false for store/release builds.
    static const DEBUG = false;
    static var mDumped = false;

    static function dbg(msg) as Void {
        if (DEBUG) {
            System.println(msg);
        }
    }

    //! One-shot dump of the real font metrics + sample widths.
    static function dumpMetrics(dc) as Void {
        if (mDumped) {
            return;
        }
        mDumped = true;
        var f = [Graphics.FONT_XTINY, Graphics.FONT_TINY, Graphics.FONT_SMALL, Graphics.FONT_MEDIUM, Graphics.FONT_LARGE];
        var names = ["XTINY", "TINY", "SMALL", "MEDIUM", "LARGE"];
        System.println("METRICS dc=" + dc.getWidth() + "x" + dc.getHeight());
        for (var i = 0; i < f.size(); i++) {
            System.println("METRICS " + names[i] + " h=" + dc.getFontHeight(f[i]));
        }
    }

    //! Half-width of the usable chord at vertical position y (or 0 when the
    //! row falls outside the safe circle).
    static function chordHalf(dc, y) {
        return chordHalfR(dc, y, dc.getWidth() / 2 - BEZEL_INSET);
    }

    //! Chord half-width for an arbitrary usable radius r (allows slightly
    //! tighter budgets for bottom-edge utility rows).
    static function chordHalfR(dc, y, r) {
        var dy = y - dc.getHeight() / 2;
        var d = r * r - dy * dy;
        if (d <= 0) {
            return 0;
        }
        return Math.sqrt(d);
    }

    //! Total width available for a control centered at vertical position yc.
    static function availW(dc, yc, pad) {
        var half = chordHalf(dc, yc) - pad;
        return (half > 0) ? half * 2 : 0;
    }

    //! Palette colors are 24-bit RGB (0xRRGGBB) — the format setColor()
    //! expects. But the modern setFill()/setStroke() take 32-bit 0xAARRGGBB,
    //! so a raw 24-bit value reads as alpha 0x00 = fully transparent
    //! (fills silently paint nothing). Force full opacity for shape colors.
    static function opaque(color) {
        return 0xFF000000 | color;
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

    //! Centered header with measured fit. Tries [icon + title + dot +
    //! suffix] down to [title + suffix]; everything at FONT_XTINY (the
    //! smallest font on the device). Pass dot=false for headers like
    //! "NOTES (3)" that read better without the separator bullet.
    //! @return the height consumed (one line of XTINY).
    static function headerFit(dc, cx, y, title, suffix, suffixColor, dot as Boolean) as Number {
        var font = Graphics.FONT_XTINY;
        var fh = dc.getFontHeight(font);
        var titleW = dc.getTextWidthInPixels(title, font);
        var suffixW = (suffix == null) ? 0 : dc.getTextWidthInPixels(suffix, font);
        var maxW = availW(dc, y + fh, 6);
        // [useIcon, useDot] cascade, widest first.
        var useIcon = [true, true, false, false];
        var useDot = [true, false, true, false];
        var iconW = 15 + 6;
        var dotW = 8 + 10;
        for (var m = 0; m < 4; m++) {
            var w = (useIcon[m] ? iconW : 0) + titleW;
            if (suffix != null && useDot[m] && dot) {
                w += dotW;
            }
            w += suffixW;
            if (w <= maxW) {
                var x = cx - w / 2;
                if (useIcon[m]) {
                    docIcon(dc, x, y + (fh - 17) / 2, 15);
                    x += iconW;
                }
                text(dc, x, y, font, title, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
                x += titleW;
                if (suffix != null && useDot[m] && dot) {
                    x += 8;
                    dc.setFill(opaque(Palette.TEXT_DIM));
                    dc.fillCircle(x, y + fh / 2 - 1, 2);
                    x += 10;
                }
                if (suffix != null) {
                    text(dc, x, y, font, suffix, Graphics.TEXT_JUSTIFY_LEFT, suffixColor);
                }
                return fh;
            }
        }
        // Nothing fits on one line: title above, suffix below.
        textCentered(dc, cx, y, font, title, Palette.TEXT);
        if (suffix != null) {
            textCentered(dc, cx, y + fh + 2, font, suffix, suffixColor);
            return fh * 2 + 2;
        }
        return fh;
    }

    //! Centered prompt line, first candidate that fits the chord.
    static function promptFit(dc, cx, y, candidates as Array, color) as Void {
        var font = Graphics.FONT_XTINY;
        var maxW = availW(dc, y + dc.getFontHeight(font), 8);
        var chosen = null;
        for (var i = 0; i < candidates.size(); i++) {
            var c = candidates[i] as String;
            if (dc.getTextWidthInPixels(c, font) <= maxW) {
                chosen = c;
                break;
            }
        }
        if (chosen == null) {
            chosen = candidates[candidates.size() - 1] as String;
        }
        textCentered(dc, cx, y, font, chosen, color);
    }

    //! Capsule "back" pill: left arrow + label, width from measured content,
    //! clamped to the chord. Label should already be fit-selected by caller.
    //! @return the pill width actually used (for the hit rect).
    static function backPill(dc, cx, y, h, label) as Number {
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        var content = 14 + 5 + labelW;
        var w = content + 24;
        var maxW = availW(dc, y + h / 2, 6);
        if (w > maxW) {
            w = maxW;
        }
        pill(dc, cx - w / 2, y, w, h, Palette.CARD, Palette.BORDER);
        var x0 = cx - content / 2;
        var cy = y + h / 2;
        leftArrow(dc, x0 + 7, cy, Palette.TEXT);
        text(dc, x0 + 19, labelY(y, h, dc, Graphics.FONT_XTINY), Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT, Palette.TEXT);
        return w;
    }

    // ------------------------------------------------------------------
    // Vector icons
    // ------------------------------------------------------------------

    //! Small filled document icon with a folded corner and text lines.
    static function docIcon(dc, x, y, s) {
        dc.setFill(opaque(Palette.ICON));
        dc.fillRoundedRectangle(x, y, s, s + 2, 2);
        var f = s * 38 / 100;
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
