using System.Collections.Frozen;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>The signs of octave lines that a font prints as glyphs, not as a text's figures and letters.</summary>
internal static class OctaveSigns
{
    /// <summary>What an octave line's sign drawn as a glyph of a music font, or of its text companion, says ("8", "va", "8vb"); null for any other glyph.</summary>
    /// <param name="family">The font's family.</param>
    /// <param name="codePoint">The character.</param>
    /// <param name="macRoman">Whether the font's characters are Mac Roman's letters (<see cref="LegacyCharacters.IsMacRoman"/>).</param>
    public static string? Of(MusicFonts.Family family, int codePoint, bool macRoman) =>
        family == MusicFonts.Family.LegacySpecial ? s_legacyOctaves.GetValueOrDefault(LegacyCharacters.Code(codePoint, macRoman)) : s_smuflOctaves.GetValueOrDefault(codePoint);

    // Sibelius draws an octave line's sign in two: the 8, then the raised letters.
    private static readonly FrozenDictionary<int, string> s_legacyOctaves = new Dictionary<int, string> { [0xD2] = "8", [0xD3] = "va" }.ToFrozenDictionary();

    private static readonly FrozenDictionary<int, string> s_smuflOctaves = new Dictionary<int, string>
    {
        [0xE510] = "8",
        [0xE511] = "8va",
        [0xE512] = "8vb",
        [0xE513] = "8vb",
        [0xE514] = "15",
        [0xE515] = "15ma",
        [0xE516] = "15mb",
        [0xE51C] = "8vb",
        [0xE51D] = "15mb",
    }.ToFrozenDictionary();
}