namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>A clef as MusicXML writes it: its sign, the staff line it sits on counted from the bottom, and an octave shift.</summary>
internal readonly record struct VectorClef(char Sign, int Line, int Octave)
{
    public static readonly VectorClef Treble = new('G', 2, 0);

    public static readonly VectorClef Bass = new('F', 4, 0);

    /// <summary>The diatonic step (C0 = 0, seven an octave) of the note on the clef's own line: G4, F3 or C4, shifted by its octave.</summary>
    public int Reference => StaffPitch.Reference(Sign, Octave);

    /// <summary>The clef a glyph prints, on the staff line nearest its origin.</summary>
    public static VectorClef Of(MusicGlyph glyph, VectorStaff staff, double y)
    {
        int nearest = Enumerable.Range(0, 5).MinBy(index => Math.Abs(staff.Lines[index] - y));
        int line = 5 - nearest;
        return glyph switch
        {
            MusicGlyph.ClefG8vb => new('G', line, -1),
            MusicGlyph.ClefG8va => new('G', line, 1),
            MusicGlyph.ClefF => new('F', line, 0),
            MusicGlyph.ClefF8vb => new('F', line, -1),
            MusicGlyph.ClefC => new('C', line, 0),
            _ => new('G', line, 0),
        };
    }

    /// <summary>The y of the clef's line on a staff.</summary>
    public double LineY(VectorStaff staff) => staff.Lines[5 - Line];
}

/// <summary>A written pitch: step letter, alteration in semitones, octave, and whether a tie joins it to the next note or the one before.</summary>
internal readonly record struct VectorPitch(char Step, int Alter, int Octave, bool TieStart = false, bool TieStop = false);

/// <summary>A note, chord or rest read from one staff, placed in its bar by <see cref="BarTiming"/>.</summary>
internal sealed class VectorEvent
{
    /// <summary>Where it stands: the left edge of its leftmost notehead or of the rest.</summary>
    public required double X { get; init; }

    /// <summary>The staff of the system it stands on, from 0 at the top.</summary>
    public required int Staff { get; init; }

    public bool Rest { get; init; }

    /// <summary>The notehead or rest glyph.</summary>
    public required MusicGlyph Glyph { get; init; }

    /// <summary>Beams or flags on its stem.</summary>
    public int Beams { get; set; }

    /// <summary>
    /// Where its column is: the left edge a notehead has beside its stem when not pushed aside by a second, or the left
    /// edge of a stemless note or a rest. Notes that start together on any staff share it.
    /// </summary>
    public double Anchor { get; init; }

    /// <summary>The right edge of its rightmost notehead or of the rest, where its dots start.</summary>
    public required double Right { get; init; }

    /// <summary>The y of the rest glyph; a note's heights are its heads'.</summary>
    public double RestY { get; init; }

    public int Dots { get; set; }

    /// <summary>The right edge of its last dot, where a tie from it starts; null when it has none.</summary>
    public double? DotsRight { get; set; }

    /// <summary>The tuplet it is in, as actual notes in the time of normal ones (3 in the time of 2); 1 and 1 outside one.</summary>
    public (int Actual, int Normal) Tuplet { get; set; } = (1, 1);

    public bool Grace { get; set; }

    public bool? StemUp { get; init; }

    /// <summary>The x of its stem; null for a stemless note or a rest.</summary>
    public double? StemX { get; init; }

    /// <summary>The y of its stem's tip, where beams and flags are.</summary>
    public double? Tip { get; init; }

    /// <summary>The beam nearest its stem's tip, by its place in the page's filled shapes; -1 when unbeamed.</summary>
    public int Beam { get; set; } = -1;

    /// <summary>The fermatas printed over it and under it.</summary>
    public List<MusicGlyph> Fermatas { get; init; } = [];

    /// <summary>A whole rest alone in the bar: it lasts the bar, whatever the meter.</summary>
    public bool WholeBar => Rest && Glyph == MusicGlyph.RestWhole;

    /// <summary>The noteheads of a note or chord, lowest first; of a rest, those it was printed as (<see cref="BarCheck"/>).</summary>
    public List<PlacedGlyph> Heads { get; init; } = [];

    /// <summary>The pitches of the heads, spelled with the clef, key signature and accidentals in force.</summary>
    public List<VectorPitch> Pitches { get; } = [];

    /// <summary>How long it lasts, in ticks (480 a quarter); 0 for a grace note.</summary>
    public int Ticks { get; set; }

    /// <summary>Where it starts in its bar, in ticks.</summary>
    public int Onset { get; set; }

    /// <summary>The voice it is written in, numbered from 1 for the whole part.</summary>
    public int Voice { get; set; }

    /// <summary>Ticks before dots: what its type is written as.</summary>
    public int Written => Rest ? Glyph.RestTicks() : Glyph == MusicGlyph.NoteheadBlack ? 480 >> Beams : Glyph.HeadTicks();
}

/// <summary>A meter as printed: beats over beat type.</summary>
internal readonly record struct VectorMeter(int Beats, int BeatType)
{
    public int Ticks => Beats * 1920 / BeatType;

    /// <summary>Whether its beats are of three (3/8, 6/8, 12/8): there a group of three with no number is no triplet.</summary>
    public bool IsCompound => BeatType >= 8 && Beats % 3 == 0;
}

/// <summary>A clef printed in a bar: on which staff, where, and which.</summary>
/// <param name="Before">The note or rest it stands before where its place on the line does not tell (<see cref="TornBars"/>); null elsewhere.</param>
internal readonly record struct ClefChange(int Staff, double X, VectorClef Clef, VectorEvent? Before = null)
{
    /// <summary>The first note or rest of its staff after it; null when it stands after them all.</summary>
    public VectorEvent? Next(VectorBar bar)
    {
        double x = X;
        return Before ?? bar.Staves[Staff].Where(item => item.X >= x).OrderBy(item => item.X).ThenBy(item => item.Voice).FirstOrDefault();
    }
}

/// <summary>One bar of a system, every staff of it: what it holds and what is printed at its start.</summary>
internal sealed class VectorBar
{
    public required List<VectorEvent>[] Staves { get; init; }

    /// <summary>Whether it is the first bar of its line.</summary>
    public bool StartsLine { get; set; }

    /// <summary>Whether it is the last bar of its line, which ends with no bar line: the bar may go on in the next line (<see cref="TornBars"/>).</summary>
    public bool IsOpen { get; set; }

    /// <summary>A meter printed at the bar's start.</summary>
    public VectorMeter? Meter { get; set; }

    /// <summary>A key signature printed at the bar's start, in fifths.</summary>
    public int? Fifths { get; set; }

    /// <summary>Clefs printed in the bar.</summary>
    public List<ClefChange> Clefs { get; } = [];

    /// <summary>Metronome marks printed over the bar, each with the note or rest it stands at.</summary>
    public List<(VectorEvent At, PrintedTempo Tempo)> Tempos { get; } = [];

    /// <summary>The meter in force: the printed one or the last before it.</summary>
    public VectorMeter? InForce { get; set; }

    /// <summary>
    /// Whether it may be read wrong: it does not add up, a staff is silent for a part of it with no rest printed, or
    /// something in it could not be placed or may not be what it was read as.
    /// </summary>
    public bool Doubtful { get; set; }

    /// <summary>Whether it has grace notes.</summary>
    public bool HasGraceNotes => Staves.Any(events => events.Any(item => item.Grace));

    /// <summary>
    /// Whether notes read as grace notes, being small, may be notes in time printed small, a solo part's or a cue's: grace
    /// notes have a flag or a beam, a main note on their staff, no rest over or under them, as a cue has the player's, and
    /// stand close together before a beat, the first not where a main note of any staff starts.
    /// </summary>
    public bool HasSmallNotesOfTheirOwn => Staves.Any(events => events.Where(item => item.Grace).GroupBy(item => (item.Beam, item.Beam < 0 ? item.X : 0))
        .Any(group => group.Any(item => item.Beams == 0) || AreSpacedInTime([.. group]) || !events.Exists(item => !item.Grace && !item.Rest)
            || events.Exists(rest => rest.Rest && rest.Right > group.Min(item => item.X) && rest.X < group.Max(item => item.Right))));

    /// <summary>
    /// Whether small notes on one beam stand further apart than grace notes with accidentals, or as main notes do: both of
    /// two where one starts, or the first of more, not set close as a run of grace notes is. The first of a pair may stand
    /// so by chance, as the two that end a trill run in under the other hand's notes.
    /// </summary>
    private bool AreSpacedInTime(VectorEvent[] notes)
    {
        if (notes.Length < 2)
        {
            return false;
        }

        notes = [.. notes.OrderBy(item => item.X)];
        double head = notes.Min(item => item.Right - item.X);
        double closest = notes.Zip(notes.Skip(1), (one, next) => next.X - one.X).Min();
        return notes[^1].X - notes[0].X > 2.6 * (notes.Length - 1) * head
            || (notes.Length == 2 ? notes.All(note => IsWithAMainNote(note, head)) : closest > 1.65 * head && IsWithAMainNote(notes[0], head));
    }

    /// <summary>Whether a main note of any staff starts where a small one does.</summary>
    private bool IsWithAMainNote(VectorEvent note, double head) =>
        Staves.Any(events => events.Exists(main => !main.Grace && !main.Rest && Math.Abs(note.Anchor - main.Anchor) < 0.3 * head));
}