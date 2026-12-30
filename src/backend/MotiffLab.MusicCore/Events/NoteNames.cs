namespace MotiffLab.MusicCore.Events;

/// <summary>
/// The names the piano roll writes on its rows and notes (0018 section 4): spelled for the key in force, as the score spells
/// them (<see cref="PitchSpeller"/>), so a note reads F♯ in G major and G♭ in D♭ major on the roll and on the score alike.
/// </summary>
internal static class NoteNames
{
    private static readonly string[] s_letters = ["C", "D", "E", "F", "G", "A", "B"];

    private static readonly string[] s_syllables = ["до", "ре", "ми", "фа", "соль", "ля", "си"];

    private static readonly string[] s_latinSyllables = ["do", "re", "mi", "fa", "sol", "la", "si"];

    private static readonly string[] s_superscripts = ["", "¹", "²", "³", "⁴", "⁵", "⁶"];

    private static readonly string[] s_subscripts = ["", "₁", "₂", "₃"];

    private static readonly string[] s_russianOctaves =
    [
        "субсубконтроктава", "субконтроктава", "контроктава", "большая октава", "малая октава",
        "первая октава", "вторая октава", "третья октава", "четвёртая октава", "пятая октава", "шестая октава",
    ];

    /// <summary>A note's name spelled for a key signature: "F♯4" or "фа♯¹" with one sharp, "G♭4" or "соль♭¹" with six flats.</summary>
    /// <param name="fifths">Sharps (positive) or flats (negative) of the key signature in force, −7 to 7.</param>
    public static string Name(int midiNumber, int fifths, NoteNaming naming) => Name(midiNumber, fifths, naming, octave: true);

    /// <summary>
    /// A note's name spelled for a key signature, with its octave or without it: "F♯" or "фа♯" for the piano roll's notes, whose
    /// octave the roll shows once at its side rather than on every note (testing item 13).
    /// </summary>
    /// <param name="octave">Whether the name carries the octave: the number, or the Russian mark and capital.</param>
    public static string Name(int midiNumber, int fifths, NoteNaming naming, bool octave)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(midiNumber);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(midiNumber, 127);
        ArgumentOutOfRangeException.ThrowIfLessThan(fifths, -7);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(fifths, 7);
        return Name(PitchSpeller.Spell(midiNumber, fifths), naming, octave);
    }

    /// <summary>A written pitch's name, with its octave or without it: a note moved to another key as <see cref="TransposedSpelling"/> spells it (version 1.10), double sharps and flats too.</summary>
    public static string Name(SpelledPitch spelled, NoteNaming naming, bool octave)
    {
        string accidental = spelled.Alter switch
        {
            -2 => "𝄫",
            -1 => "♭",
            1 => "♯",
            2 => "𝄪",
            _ => "",
        };
        if (naming != NoteNaming.Syllables)
        {
            string name = $"{(naming == NoteNaming.Letters ? s_letters : s_latinSyllables)[spelled.Step]}{accidental}";
            return octave ? $"{name}{spelled.Octave}" : name;
        }

        // The written octave decides the mark, so C♭ in the first octave is до♭¹ though it sounds as the small octave's B.
        string syllable = s_syllables[spelled.Step];
        if (!octave)
        {
            return $"{syllable}{accidental}";
        }

        return spelled.Octave switch
        {
            >= 4 => $"{syllable}{accidental}{s_superscripts[Math.Min(spelled.Octave - 3, s_superscripts.Length - 1)]}",
            3 => $"{syllable}{accidental}",
            _ => $"{char.ToUpperInvariant(syllable[0])}{syllable[1..]}{accidental}{s_subscripts[Math.Min(2 - spelled.Octave, s_subscripts.Length - 1)]}",
        };
    }

    /// <summary>A note's name as <paramref name="words"/> name notes, where no key is at hand to spell it by: "C♯", "B♭"; «до♯».</summary>
    public static string Name(this Words words, Pitch pitch) => Name(pitch.MidiNumber, 0, words.Notes, octave: false);

    /// <summary>The octave a key is in, in words: "octave 4" or "первая октава" for middle C; for a row's or a key's spoken name.</summary>
    public static string OctaveOf(int midiNumber, Words words)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(midiNumber);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(midiNumber, 127);
        int octave = (midiNumber / 12) - 1;
        return words.IsRussian ? s_russianOctaves[octave + 1] : $"octave {octave}";
    }
}