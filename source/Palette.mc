import Toybox.Lang;

//! High-contrast AMOLED palette matching the FR265 design mockups:
//! near-black background, dark cards with light borders, cyan for primary
//! actions / selection glow, per-row accents for the keyboard grid
//! (amber digits, blue / teal / violet letters), green save, coral delete.
class Palette {
    static const BG = 0x000000;
    static const CARD = 0x14181F;        // card / row / pill fill
    static const CARD_HI = 0x1E242E;     // selected fill
    static const BORDER = 0x333A46;      // resting border
    static const BORDER_HI = 0x5C6674;   // selected border
    static const TEXT = 0xFFFFFF;
    static const TEXT_DIM = 0x9AA3B0;
    static const ICON = 0xC9CED6;        // header document icon
    static const ICON_FOLD = 0x828A96;   // folded corner of the doc icon

    static const CYAN = 0x6CC8E8;        // primary CTA / selection / prompts
    static const CYAN_GLOW = 0x12333F;   // halo tint behind glowing controls

    static const AMBER = 0xC9A050;       // digit groups (0-4 / 5-9)
    static const BLUE = 0x4A8FE0;        // letter row Q-T / Y-P
    static const TEAL = 0x3D9B9B;        // letter row A-G / H-L
    static const VIOLET = 0x6B6BC8;      // letter row Z-V / B-.

    static const GREEN = 0x37C871;       // inline save
    static const GREEN_FILL = 0x0F2418;  // save button fill
    static const RED = 0xE05561;         // delete / confirmation
    static const RED_GLOW = 0x2A1014;    // halo behind delete
}
