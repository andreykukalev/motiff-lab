using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>
/// The guitar version with notes at the places a guitar draft keeps (decision record 0038, section 8; project file 21):
/// the positions the engine chose when the draft was made, and the player's «другая струна» over them.
/// </summary>
internal sealed partial record GuitarVersion
{
    /// <summary>The ids of the notes at the place the player chose; null in the engine's own version (<c>guitar.view</c>).</summary>
    public IReadOnlySet<string>? Chosen { get; init; }

    /// <summary>
    /// The version with each note that <paramref name="placed"/> names at that position, where the position sounds the note's
    /// pitch with the capo, and every other note where the engine laid it. A note sounding with one placed elsewhere than the
    /// engine laid it has its other places found again with every note sounding at its onset where it is now
    /// (<see cref="Fretboard.Alternatives(IReadOnlyList{GuitarNote}, IReadOnlyList{FretPosition}, int, GuitarInstrument, int)"/>),
    /// and the highest fret and the bars hard for the hand are counted again from the notes as placed; the rest is as the
    /// engine counted it. <paramref name="chosen"/> are the notes the player placed: those at their place are
    /// <see cref="Chosen"/>.
    /// </summary>
    public GuitarVersion Placed(IReadOnlyDictionary<string, FretPosition> placed, IReadOnlySet<string> chosen, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(placed);
        ArgumentNullException.ThrowIfNull(chosen);
        ArgumentNullException.ThrowIfNull(meter);
        FrettedNote[] notes = [.. Notes.Select(note => placed.TryGetValue(note.Note.Id, out FretPosition at) && Instrument.Positions(note.Line.Pitch, Capo).Contains(at)
            ? note with { Position = at }
            : note)];
        HashSet<string> moved = [.. notes.Where((note, index) => note.Position != Notes[index].Position).Select(static note => note.Note.Id)];
        HashSet<string> kept = [.. notes.Where(note => chosen.Contains(note.Note.Id) && placed[note.Note.Id] == note.Position).Select(static note => note.Note.Id)];
        if (moved.Count == 0)
        {
            return this with { Chosen = kept };
        }

        notes = [.. notes.Select(note =>
        {
            FrettedNote[] sounding = Sounding(notes, note.Note.Span.Onset);
            return sounding.Any(other => moved.Contains(other.Note.Id))
                ? note with { Alternatives = Fretboard.Alternatives([.. sounding.Select(static each => each.Line)], [.. sounding.Select(static each => each.Position)], Array.IndexOf(sounding, note), Instrument, Capo) }
                : note;
        })];
        FrettedNote highest = notes.MaxBy(static note => note.Position.Fret)!;
        IReadOnlyList<int> hard = HardBars([.. notes.Select(static note => note.Note.Span.Onset).Distinct().Select(at => (at, (IReadOnlyList<FretPosition>)[.. Sounding(notes, at).Select(static note => note.Position)]))], meter);
        return this with
        {
            Notes = notes,
            Counts = Counts with { HighestFret = highest.Position.Fret, HighestAt = highest, HardBars = hard },
            Chosen = kept,
        };
    }

    /// <summary>The notes sounding at <paramref name="at"/>: struck there or held over it, in the version's order.</summary>
    private static FrettedNote[] Sounding(FrettedNote[] notes, Tick at) =>
        [.. notes.Where(note => note.Note.Span.Onset <= at && at < note.Note.Span.End)];
}
