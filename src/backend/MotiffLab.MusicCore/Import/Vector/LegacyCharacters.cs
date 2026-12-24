using System.Collections.Frozen;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// The characters of a legacy font of Sibelius or Finale, told whichever way the PDF names them: by the font's own codes,
/// by a symbol font's at 0xF000 and up, or by the letters Mac Roman has at them.
/// </summary>
internal static class LegacyCharacters
{
    /// <summary>Whether a legacy font that prints this character names its characters by Mac Roman's letters: Latin-1 does not have it.</summary>
    public static bool IsMacRoman(int codePoint) => codePoint > 0xFF && s_macRoman.ContainsKey(codePoint);

    /// <summary>A legacy font's own code of a character: its place in the font, whichever way the PDF names it; -1 for a Mac Roman letter of no symbol read.</summary>
    public static int Code(int codePoint, bool macRoman) =>
        codePoint is >= 0xF020 and <= 0xF0FF ? codePoint - 0xF000
        : macRoman || codePoint > 0xFF ? s_macRoman.GetValueOrDefault(codePoint, codePoint > 0x7F ? -1 : codePoint)
        : codePoint;

    // The letters Mac Roman has at the codes of the symbols read: a PDF Sibelius or Finale made on a Mac names a legacy
    // font's characters by them.
    private static readonly FrozenDictionary<int, int> s_macRoman = new Dictionary<int, int>
    {
        ['®'] = 0xA8,
        ['™'] = 0xAA,
        ['∑'] = 0xB7,
        ['∫'] = 0xBA,
        ['≈'] = 0xC5,
        ['Œ'] = 0xCE,
        ['œ'] = 0xCF,
        ['“'] = 0xD2,
        ['”'] = 0xD3,
        ['‹'] = 0xDC,
        ['›'] = 0xDD,
        ['„'] = 0xE3,
        ['‰'] = 0xE4,
        ['Ó'] = 0xEE,
        ['˙'] = 0xFA,
    }.ToFrozenDictionary();
}