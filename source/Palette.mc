import Toybox.Lang;

//! High-contrast AMOLED palette for the FR265 (416x416 circular display).
//! Near-black background, crisp white text, dark pill fills with distinct
//! accent borders: amber for number groups, cool tones for letter rows,
//! green for the inline save action, coral for delete.
class Palette {
    static const BG = 0x000000;
    static const SURFACE = 0x0D1119;     // resting pill / panel fill
    static const SURFACE_HI = 0x1A2230;  // highlighted pill fill
    static const BORDER = 0x232B3A;      // resting pill border
    static const BORDER_HI = 0x51607C;   // highlighted pill border
    static const TEXT = 0xFFFFFF;
    static const TEXT_DIM = 0x8A94A6;
    static const AMBER = 0xE8A33D;       // number groups (0-4 / 5-9)
    static const TEAL = 0x2FA8A0;        // letter row Q-T / Y-P
    static const INDIGO = 0x7986CB;      // letter row A-G / H-L
    static const VIOLET = 0x9575CD;      // letter row Z-V / B-.
    static const GREEN = 0x37C871;       // inline save checkmark
    static const RED = 0xE05561;         // delete / confirmation
}
