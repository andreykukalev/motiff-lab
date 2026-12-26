using System.Collections.Frozen;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// The note of a metronome mark, as SMuFL has it ("metNoteQuarterUp"): a text font made for SMuFL prints it so; the legacy fonts
/// of Sibelius and Finale, their text companions and Musicnotes' Doremi print it as a letter, "q" for a quarter. It is kept
/// among a page's letters, and is a metronome mark's only where "=" and a number follow it (<see cref="PrintedTempos"/>).
/// </summary>
internal static class MetronomeNotes
{
    private static readonly FrozenDictionary<int, char> s_letters = new Dictionary<int, char>
    {
        ['h'] = '\uECA3',
        ['H'] = '\uECA3',
        ['q'] = '\uECA5',
        ['Q'] = '\uECA5',
        ['e'] = '\uECA7',
        ['E'] = '\uECA7',
    }.ToFrozenDictionary();

    // What MusicXML calls each note, and how many quarters it lasts.
    private static readonly FrozenDictionary<char, (string Name, decimal Quarters)> s_units = new Dictionary<char, (string, decimal)>
    {
        ['\uECA2'] = ("whole", 4),
        ['\uECA3'] = ("half", 2),
        ['\uECA4'] = ("half", 2),
        ['\uECA5'] = ("quarter", 1),
        ['\uECA6'] = ("quarter", 1),
        ['\uECA7'] = ("eighth", 0.5m),
        ['\uECA8'] = ("eighth", 0.5m),
        ['\uECA9'] = ("16th", 0.25m),
        ['\uECAA'] = ("16th", 0.25m),
    }.ToFrozenDictionary();

    /// <summary>The note a letter of a legacy font may be; null for any other character.</summary>
    public static char? Of(string fontName, MusicFonts.Family family, int codePoint) =>
        (family is MusicFonts.Family.Legacy or MusicFonts.Family.Doremi || MusicFonts.IsLegacyText(fontName))
            && s_letters.TryGetValue(LegacyCharacters.Code(codePoint, macRoman: false), out char note) ? note : null;

    /// <summary>What MusicXML calls the note and how many quarters it lasts; null for a character that is no such note.</summary>
    public static (string Name, decimal Quarters)? Unit(char sign) => s_units.TryGetValue(sign, out (string, decimal) unit) ? unit : null;
}