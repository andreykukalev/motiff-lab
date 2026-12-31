using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A note by where it starts in its whole bar, its pitch and its length: all that <see cref="PlaceComparison"/> compares.</summary>
internal readonly record struct PlacedNote(long At, int Pitch, long Length, Note Note);

/// <summary>A bar of a compared place with the notes that start in it, in order.</summary>
internal sealed record PlacedBar(PlaceBar Bar, PlacedNote[] Notes)
{
    /// <summary>How many notes are the same in <paramref name="other"/>, <paramref name="semitones"/> higher there, and how many start together at the same pitch, however long.</summary>
    public (int Same, int Starts) Common(PlacedBar other, int semitones) => (Notes.Length - Left(other, semitones, static note => note.Length).Count, Notes.Length - Left(other, semitones, static _ => 0).Count);

    /// <summary>How alike the bars are, of <see cref="BarAlignment.Alike"/>; two bars of rest are.</summary>
    public int Alike(PlacedBar other, int semitones)
    {
        int most = Math.Max(Notes.Length, other.Notes.Length);
        (int same, int starts) = Common(other, semitones);
        return most == 0 ? BarAlignment.Alike : BarAlignment.Alike * (same + starts) / (2 * most);
    }

    /// <summary>The notes that <paramref name="other"/> has not, <paramref name="semitones"/> higher there; all where there is no other.</summary>
    public IReadOnlyList<PlacedNote> Without(PlacedBar? other, int semitones) => other is null ? Notes : Left(other, semitones, static note => note.Length);

    private List<PlacedNote> Left(PlacedBar other, int semitones, Func<PlacedNote, long> length)
    {
        var there = new Dictionary<(long, int, long), int>();
        foreach (PlacedNote note in other.Notes)
        {
            (long, int, long) key = (note.At, note.Pitch - semitones, length(note));
            there[key] = there.GetValueOrDefault(key) + 1;
        }

        List<PlacedNote> left = [];
        foreach (PlacedNote note in Notes)
        {
            (long, int, long) key = (note.At, note.Pitch, length(note));
            if (there.GetValueOrDefault(key) > 0)
            {
                there[key]--;
            }
            else
            {
                left.Add(note);
            }
        }

        return left;
    }
}

/// <summary>A place of the piece bar by bar, as <see cref="PlaceComparison"/> lines it up.</summary>
internal sealed class ComparedPlace
{
    private readonly IReadOnlyList<Note> _notes;
    private readonly MeterMap _meter;
    private readonly TickSpan _place;

    public ComparedPlace(IReadOnlyList<Note> notes, MeterMap meter, TickSpan place)
    {
        (_notes, _meter, _place) = (notes, meter, place);
        List<PlacedBar> bars = [];
        for (Bar bar = meter.BarAt(place.Onset); bar.Span.Onset < place.End; bar = meter.GetBar(bar.Number + 1))
        {
            bars.Add(Placed(bar, starts: bars.Count == 0, TickSpan.FromBounds(Later(bar.Span.Onset, place.Onset), Earlier(bar.Span.End, place.End)), before: false));
        }

        Bars = [.. bars];
    }

    private ComparedPlace(ComparedPlace place, PlacedBar before) =>
        (_notes, _meter, _place, Bars) = (place._notes, place._meter, place._place, [before, .. place.Bars]);

    public PlacedBar[] Bars { get; }

    /// <summary>The meter it is in: that of its first whole bar.</summary>
    public TimeSignature Meter => _meter.SignatureAt(Bars.FirstOrDefault(static bar => !bar.Bar.Upbeat, Bars[0]).Bar.Span.Onset);

    /// <summary>This place after the same upbeat <paramref name="other"/> starts with, <paramref name="semitones"/> higher here, where it has none of its own and the piece has it just before; else as it is.</summary>
    public ComparedPlace WithUpbeatOf(ComparedPlace other, int semitones)
    {
        if (Bars[0].Bar.Upbeat || other.Bars[0] is not { Bar.Upbeat: true } upbeat || upbeat.Bar.Before || _place.Onset.Value < upbeat.Bar.Span.Duration)
        {
            return this;
        }

        var span = TickSpan.FromBounds(new Tick(_place.Onset.Value - upbeat.Bar.Span.Duration), _place.Onset);
        Bar bar = _meter.BarAt(span.Onset);
        PlacedBar before = Placed(bar, starts: true, span, before: true);
        return bar.Span.End == _place.Onset && upbeat.Notes.Length > 0 && before.Notes.Length == upbeat.Notes.Length && upbeat.Common(before, semitones).Same == upbeat.Notes.Length
            ? new ComparedPlace(this, before)
            : this;
    }

    private PlacedBar Placed(Bar bar, bool starts, TickSpan span, bool before)
    {
        long whole = bar.Signature.BarTicks;
        // A short bar a place starts with is what a whole one ends with, as an upbeat is heard.
        long origin = starts && bar.Span.Duration < whole ? bar.Span.End.Value - whole : bar.Span.Onset.Value;
        long at = span.Onset.Value - origin;
        PlacedNote[] notes = [.. _notes.Where(note => span.Contains(note.Span.Onset))
            .Select(note => new PlacedNote(note.Span.Onset.Value - origin, note.Pitch.MidiNumber, note.Span.Duration, note))
            .OrderBy(static note => note.At).ThenBy(static note => note.Pitch).ThenBy(static note => note.Length)];
        return new PlacedBar(new PlaceBar(bar.Number, span, starts && at * 2 >= whole, before) { At = at }, notes);
    }

    private static Tick Later(Tick one, Tick other) => one > other ? one : other;

    private static Tick Earlier(Tick one, Tick other) => one < other ? one : other;
}