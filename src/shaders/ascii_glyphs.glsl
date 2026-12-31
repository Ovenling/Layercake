// 5x7 bitmaps of printable ASCII, ordered by ink coverage.
const int asciiGlyphCount = 8;
const uint asciiGlyphRows[56] = uint[56](
    0u, 0u, 0u, 0u, 0u, 0u, 0u,       // space
    0u, 0u, 0u, 0u, 0u, 4u, 4u,       // .
    0u, 4u, 4u, 0u, 4u, 4u, 0u,       // :
    0u, 0u, 0u, 31u, 0u, 0u, 0u,      // -
    0u, 4u, 4u, 31u, 4u, 4u, 0u,      // +
    0u, 0u, 31u, 0u, 31u, 0u, 0u,     // =
    10u, 10u, 31u, 10u, 31u, 10u, 10u, // #
    14u, 17u, 23u, 21u, 23u, 16u, 15u  // @
);

float asciiGlyphInk(int glyph, ivec2 pixel) {
    return float((asciiGlyphRows[glyph * 7 + pixel.y] >> uint(4 - pixel.x)) & 1u);
}
