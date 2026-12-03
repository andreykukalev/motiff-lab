namespace MotiffLab.MusicCore.Guitar;

/// <summary>Where a note is played: a string, from 1 (the highest) down, and a fret counted from the capo, 0 for the open string.</summary>
internal readonly record struct FretPosition(int String, int Fret);

/// <summary>
/// A fretted instrument as data (decision record 0038): its open strings, the highest first, and the frets the hand reaches.
/// Only the six-string guitar in standard tuning is offered now (the 1.9 plan, lead decision 3); another tuning or
/// instrument is another value of this record, not another engine.
/// </summary>
/// <param name="Strings">The open strings' MIDI numbers, from the 1st string (the highest) to the last.</param>
/// <param name="Frets">The highest fret played, from the nut.</param>
internal sealed record GuitarInstrument(IReadOnlyList<int> Strings, int Frets)
{
    /// <summary>The highest fret the capo goes on, in the search and in a request.</summary>
    public const int MaxCapo = 7;

    /// <summary>A steel-string acoustic in standard tuning, E A D G B E, with 20 frets (Andrei's guitar, 2026-12-02).</summary>
    public static GuitarInstrument Standard { get; } = new([64, 59, 55, 50, 45, 40], 20);

    /// <summary>The pitch of a string played open with the capo on <paramref name="capo"/>.</summary>
    public int Open(int @string, int capo) => Strings[@string - 1] + capo;

    /// <summary>The lowest pitch the instrument plays with the capo: its last string open.</summary>
    public int Lowest(int capo) => Open(Strings.Count, capo);

    /// <summary>The pitch a position sounds with the capo.</summary>
    public int PitchAt(FretPosition position, int capo) => Open(position.String, capo) + position.Fret;

    /// <summary>Every place the pitch is played with the capo, from the 1st string down: frets from 0 to the last above the capo.</summary>
    public IReadOnlyList<FretPosition> Positions(int pitch, int capo) =>
        [.. Enumerable.Range(1, Strings.Count)
            .Select(@string => new FretPosition(@string, pitch - Open(@string, capo)))
            .Where(position => position.Fret >= 0 && position.Fret <= Frets - capo)];
}

/// <summary>How much of the piece the guitar version keeps (decision record 0038, the 1.9 plan's levels).</summary>
internal enum GuitarLevel
{
    /// <summary>«Мелодия»: the melody alone, free.</summary>
    Melody,

    /// <summary>«Мелодия и бас»: the melody over one bass note a chord, Pro.</summary>
    MelodyAndBass,

    /// <summary>«Мелодия и аккорды»: the melody with chord symbols over it and their shapes, Pro.</summary>
    MelodyAndChords,
}

/// <summary>How the notes are laid on the fretboard.</summary>
internal enum FingeringStrategy
{
    /// <summary>«Удобно»: few shifts of the hand, open strings where they help.</summary>
    Comfortable,

    /// <summary>«Внизу грифа»: as near the nut as the notes allow, shifts weigh less (Pro).</summary>
    Low,
}

/// <summary>How the guitar version is written: notes over tablature, or either alone.</summary>
internal enum GuitarDisplay
{
    /// <summary>The notes in the treble clef an octave down, the tablature under them.</summary>
    Both,

    /// <summary>The notes alone.</summary>
    Notes,

    /// <summary>The tablature alone, with the note values drawn.</summary>
    Tab,
}

/// <summary>What a guitar version asks for: the level, the capo (null to choose it) and the fingering.</summary>
internal sealed record GuitarRequest(GuitarLevel Level, int? Capo, FingeringStrategy Strategy)
{
    /// <summary>The free view: the melody, no capo, comfortable.</summary>
    public static GuitarRequest Melody { get; } = new(GuitarLevel.Melody, null, FingeringStrategy.Comfortable);
}