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
    //! Touch tolerance (px) added around every hit rect: finger contact
    //! patches are much larger than the control's painted bounds.
    static const TAP_SLOP = 12;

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

    //! Nearest-control hit test with TAP_SLOP tolerance. Each rect is
    //! [x, y, w, h, action, param]; @return the best-matching rect or null
    //! on a miss. Distance is measured to the rect's edge, so taps slightly
    //! outside a control still land on it and overlapping expansions never
    //! steal a tap that is inside another control.
    static function hitTest(rects as Array, x as Number, y as Number) {
        var best = null;
        var bestD = -1;
        for (var i = 0; i < rects.size(); i++) {
            var r = rects[i] as Array;
            var dx = 0;
            if (x < r[0]) {
                dx = r[0] - x;
            } else if (x >= r[0] + r[2]) {
                dx = x - (r[0] + r[2]) + 1;
            }
            var dy = 0;
            if (y < r[1]) {
                dy = r[1] - y;
            } else if (y >= r[1] + r[3]) {
                dy = y - (r[1] + r[3]) + 1;
            }
            var d = dx + dy;
            if (d <= TAP_SLOP && (best == null || d < bestD)) {
                best = r;
                bestD = d;
            }
        }
        return best;
    }

    //! Palette colors are 24-bit RGB (0xRRGGBB) — the format setColor()
    //! expects. But the modern setFill()/setStroke() take 32-bit 0xAARRGGBB,
    //! so a raw 24-bit value reads as alpha 0x00 = fully transparent
    //! (fills silently paint nothing). Force full opacity for shape colors.
    //!
    //! GOTCHA: 0xFFFFFFFF is Graphics.COLOR_TRANSPARENT — opaque("pure
    //! white") would produce the transparent sentinel and silently draw
    //! NOTHING (the missing-icon bug). Nudge pure white to 0xFEFEFE;
    //! indistinguishable on AMOLED.
    static function opaque(color) {
        return (color == 0xFFFFFF) ? 0xFFFEFEFE : (0xFF000000 | color);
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

    //! Card-style rounded rectangle with a soft outer glow — the focused
    //! variant of card() (keyboard keys, list rows).
    static function glowCard(dc, x, y, w, h, fill, stroke, glowFill) {
        dc.setFill(opaque(glowFill));
        dc.fillRoundedRectangle(x - 3, y - 3, w + 6, h + 6, CARD_RADIUS + 3);
        card(dc, x, y, w, h, fill, stroke);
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

    //! Spacebar glyph: a bar with its two ends turned up — an open-top
    //! rectangle (the classic keyboard space key, not a capsule, which
    //! reads like a cable/plug).
    static function spaceBarIcon(dc, cx, cy, w, color) {
        var half = w / 2;
        var topY = cy - w / 5;
        var botY = cy + w / 5;
        dc.setStroke(opaque(color));
        dc.setPenWidth(2);
        dc.drawLine(cx - half, topY, cx - half, botY);
        dc.drawLine(cx + half, topY, cx + half, botY);
        dc.drawLine(cx - half, botY, cx + half, botY);
        dc.setPenWidth(1);
    }

    //! Backspace glyph: left-pointing key outline with an X inside.
    static function backspaceIcon(dc, cx, cy, w, color) {
        var h = w * 3 / 4;
        var notch = w * 3 / 10;
        var tipX = cx - w / 2;
        var topY = cy - h / 2;
        var botY = cy + h / 2;
        var elbowX = tipX + notch;
        var rightX = cx + w / 2;
        dc.setStroke(opaque(color));
        dc.setPenWidth(2);
        dc.drawLine(tipX, cy, elbowX, topY);
        dc.drawLine(elbowX, topY, rightX, topY);
        dc.drawLine(rightX, topY, rightX, botY);
        dc.drawLine(rightX, botY, elbowX, botY);
        dc.drawLine(elbowX, botY, tipX, cy);
        var d = w / 7;
        var x = cx + w / 7;
        dc.drawLine(x - d, cy - d, x + d, cy + d);
        dc.drawLine(x + d, cy - d, x - d, cy + d);
        dc.setPenWidth(1);
    }

    //! Floppy disk (save). Body + shutter window + label cutout, so it
    //! reads at 20-24px without a bitmap resource.
    static function floppyIcon(dc, cx, cy, s, color) {
        var h = s + s / 8;
        dc.setFill(opaque(color));
        dc.fillRoundedRectangle(cx - s / 2, cy - h / 2, s, h, 3);
        dc.setFill(opaque(Palette.BG));
        // Shutter: hole near the top with the metal window on its right.
        dc.fillRectangle(cx - s * 24 / 100, cy - h * 36 / 100, s * 48 / 100, h * 26 / 100);
        dc.setFill(opaque(color));
        dc.fillRectangle(cx + s * 6 / 100, cy - h * 36 / 100, s * 18 / 100, h * 26 / 100);
        // Label: hole near the bottom.
        dc.setFill(opaque(Palette.BG));
        dc.fillRectangle(cx - s * 28 / 100, cy + h * 10 / 100, s * 56 / 100, h * 30 / 100);
    }

    //! Pencil (edit action): a 45-degree pencil — filled body with a tip
    //! past its lower-left end and an eraser band (BG-colored line, like
    //! the floppy's cutouts) across the upper-right end.
    static function pencilIcon(dc, cx, cy, s, color) {
        var u = s * 36 / 100;  // eraser-end offset from centre (per axis)
        var v = s * 30 / 100;  // body end before the tip (per axis)
        var t = s * 12 / 100;  // tip extension past the body end
        var w = s * 30 / 100;  // body width across
        var a = w / 2;
        var ex = cx + u;
        var ey = cy - u;       // eraser end (top-right)
        var tx = cx - v;
        var ty = cy + v;       // body end at the tip (bottom-left)
        dc.setFill(opaque(color));
        // Body: a rectangle rotated 45 degrees (corners offset along (1,1)).
        dc.fillPolygon([
            [ex + a, ey + a],
            [tx + a, ty + a],
            [tx - a, ty - a],
            [ex - a, ey - a]
        ]);
        // Tip triangle, sharing the body's end edge.
        dc.fillPolygon([
            [tx + a, ty + a],
            [tx - a, ty - a],
            [tx - t, ty + t]
        ]);
        // Eraser band across the body near the top-right end.
        var d = w * 45 / 100;
        var b = a * 85 / 100;
        var bx = ex - d;
        var by = ey + d;
        dc.setStroke(opaque(Palette.BG));
        dc.setPenWidth(2);
        dc.drawLine(bx - b, by - b, bx + b, by + b);
        dc.setPenWidth(1);
    }

    //! Carbon copy (duplicate action): two overlapping pages — an outline
    //! page behind, offset down-left, and a filled page with a folded
    //! corner + text lines in front, offset up-right (the front page's
    //! fold sits clear of the outline page, echoing the doc icon).
    static function copyIcon(dc, cx, cy, s, color) {
        var w = s * 64 / 100;
        var h = s * 80 / 100;
        var off = s * 14 / 100;
        // Back page (outline), down-left; its top-right part hides behind
        // the filled front page.
        var bx = cx - w / 2 - off;
        var by = cy - h / 2 + off;
        dc.setStroke(opaque(color));
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(bx, by, w, h, 3);
        dc.setPenWidth(1);
        // Front page (filled), up-right.
        var fx = cx - w / 2 + off;
        var fy = cy - h / 2 - off;
        dc.setFill(opaque(color));
        dc.fillRoundedRectangle(fx, fy, w, h, 3);
        // Folded corner: cut the corner, then paint the flap back.
        var f = w * 38 / 100;
        dc.setFill(opaque(Palette.BG));
        dc.fillPolygon([[fx + w - f, fy], [fx + w, fy], [fx + w, fy + f]]);
        dc.setFill(opaque(color));
        dc.fillPolygon([[fx + w - f, fy], [fx + w, fy + f], [fx + w - f, fy + f]]);
        // Text lines, as on the doc icon.
        dc.setFill(opaque(Palette.BG));
        dc.fillRectangle(fx + 4, fy + h * 55 / 100, w - 8, 2);
        dc.fillRectangle(fx + 4, fy + h * 74 / 100, w - 8, 2);
    }

    //! Left arrow sized for large targets: filled head + thick shaft that
    //! meets the head's base (no gap).
    static function backArrowIcon(dc, cx, cy, s, color) {
        dc.setStroke(opaque(color));
        dc.setPenWidth(3);
        var baseX = cx - s / 2 + s * 45 / 100;
        dc.drawLine(baseX, cy, cx + s / 2, cy);
        dc.setFill(opaque(color));
        dc.fillPolygon([
            [cx - s / 2, cy],
            [baseX, cy - s * 35 / 100],
            [baseX, cy + s * 35 / 100]
        ]);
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

    //! Greedy word wrap within maxW pixels. Words wider than maxW (long
    //! unspaced runs — timestamps, codes, mashed keyboard) are hard-broken
    //! at the character boundary that fits, so a line never overflows.
    static function wrapLines(dc, str, font, maxW) as Array {
        var lines = [];
        var words = splitWords(str);
        var cur = "";
        for (var i = 0; i < words.size(); i++) {
            var word = words[i] as String;
            // Hard-break oversized words: flush the current line, then
            // emit the largest fitting prefixes until the remainder fits
            // (which rejoins the normal greedy flow below).
            while (dc.getTextWidthInPixels(word, font) > maxW) {
                if (cur.length() > 0) {
                    lines.add(cur);
                    cur = "";
                }
                var cut = fitPrefix(dc, word, font, maxW);
                lines.add(word.substring(0, cut));
                word = word.substring(cut, word.length());
            }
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

    //! Length of the largest prefix of str that fits maxW pixels. Binary
    //! search — glyph widths are non-negative, so width is monotonic in
    //! length. Always >= 1 so the caller can never stall on a width that
    //! fits nothing (a single glyph wider than maxW still gets emitted).
    static function fitPrefix(dc, str, font, maxW) as Number {
        var lo = 1;
        var hi = str.length() - 1;
        while (lo <= hi) {
            var mid = (lo + hi) / 2;
            if (dc.getTextWidthInPixels(str.substring(0, mid), font) <= maxW) {
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        return (hi < 1) ? 1 : hi;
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
