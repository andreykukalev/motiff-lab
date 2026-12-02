using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>
/// A chord of the lead sheet: the chord the harmony finder read, the chord named (its seventh left out where only short
/// passing and neighbour notes carry it), the chord the hand holds with the capo, and its shape. Inferred, as every chord the
/// finder reads; <see cref="ChordSpan.IsUncertain"/> says when the reading was close.
/// </summary>
internal sealed record GuitarChord(ChordSpan Found, ChordLabel Chord, ChordLabel Played, ChordShape Shape)
{
    /// <summary>True when the seventh the finder read was left out (<see cref="GuitarChords.Named"/>).</summary>
    public bool Simplified => Chord != Found.Chord;

    public TickSpan Span => Found.Span;
}

/// <summary>
/// The chords of a guitar version: the harmony finder's chords (<see cref="HarmonyAnalyzer.FindChords"/>, which reads no
/// chord where one line sounds alone, so a neighbour note of a bare melody names none) at the lead sheet's pace, one
/// a half bar in 4/4, 2/2 and 6/8 and one a bar otherwise (the prototype's), each named for the lead sheet and shaped for
/// the hand with the capo.
/// </summary>
internal static class GuitarChords
{
    /// <summary>The longest note that is heard as passing: an eighth.</summary>
    private const long PassingLength = CanonicalTime.TicksPerQuarter / 2;

    /// <summary>
    /// The chords at the lead sheet's pace: in each half bar (4/4, 2/2, 6/8) or bar, the chord the finder reads for the
    /// longest part of it, the earlier on a tie; none where the finder reads none; the same chord in a row joined.
    /// </summary>
    public static IReadOnlyList<ChordSpan> AtLeadSheetPace(IReadOnlyList<ChordSpan> found, MeterMap meter)
    {
        var paced = new List<ChordSpan>();
        foreach (TickSpan span in Spans(found, meter))
        {
            ChordSpan? main = found
                .Where(chord => chord.Span.Overlaps(span))
                .OrderByDescending(chord => Math.Min(chord.Span.End.Value, span.End.Value) - Math.Max(chord.Span.Onset.Value, span.Onset.Value))
                .FirstOrDefault();
            if (main is null)
            {
                continue;
            }

            if (paced.Count > 0 && paced[^1].Chord == main.Chord && paced[^1].Span.End == span.Onset)
            {
                paced[^1] = paced[^1] with { Span = TickSpan.FromBounds(paced[^1].Span.Onset, span.End) };
            }
            else
            {
                paced.Add(main with { Span = span });
            }
        }

        return paced;
    }

    public static IReadOnlyList<GuitarChord> Of(IReadOnlyList<ChordSpan> paced, IReadOnlyList<Note> notes, int capo) =>
        [.. paced.Select(chord =>
        {
            ChordLabel named = Named(chord, notes);
            ChordLabel played = ChordShapes.Played(named, capo);
            return new GuitarChord(chord, named, played, ChordShapes.Of(played));
        })];

    /// <summary>
    /// The chord as the lead sheet names it: a seventh chord whose seventh sounds only in neighbour or passing notes (an
    /// eighth or shorter, with a note a step away within an eighth before it and another within an eighth after it, in
    /// any hand) is named as its triad, as a guitarist plays it (the prototype's Emaj7 over E and a neighbour D♯); any other
    /// chord as the finder read it.
    /// </summary>
    public static ChordLabel Named(ChordSpan chord, IReadOnlyList<Note> notes)
    {
        if (!chord.Chord.IsSeventh)
        {
            return chord.Chord;
        }

        int seventh = chord.Chord.PitchClasses[3];
        Note[] carrying = [.. notes.Where(note => note.Span.Overlaps(chord.Span) && note.Pitch.PitchClass == seventh)];
        return carrying.Length > 0 && carrying.All(note => Passing(note, notes)) ? Triad(chord.Chord) : chord.Chord;
    }

    /// <summary>The lead sheet's spans over the bars the chords touch: halves of a 4/4, 2/2 or 6/8 bar, other bars whole.</summary>
    private static IEnumerable<TickSpan> Spans(IReadOnlyList<ChordSpan> found, MeterMap meter)
    {
        if (found.Count == 0)
        {
            yield break;
        }

        Tick at = meter.BarAt(found[0].Span.Onset).Span.Onset;
        while (at < found[^1].Span.End)
        {
            Bar bar = meter.BarAt(at);
            TimeSignature signature = bar.Signature;
            bool halves = (signature.Numerator, signature.Denominator) is (4, 4) or (2, 2) or (6, 8);
            Tick middle = new(bar.Origin + (signature.BarTicks / 2));
            foreach (TickSpan part in halves && middle > bar.Span.Onset ? [TickSpan.FromBounds(bar.Span.Onset, middle), TickSpan.FromBounds(middle, bar.Span.End)] : new[] { bar.Span })
            {
                yield return part;
            }

            at = bar.Span.End;
        }
    }

    /// <summary>A note an eighth or shorter with a note a step away starting within an eighth before it and another within an eighth after it.</summary>
    private static bool Passing(Note note, IReadOnlyList<Note> notes)
    {
        bool Step(Note other) => Math.Abs(other.Pitch.MidiNumber - note.Pitch.MidiNumber) is 1 or 2;
        long onset = note.Span.Onset.Value;
        return note.Span.Duration <= PassingLength
            && notes.Any(other => Step(other) && other.Span.Onset.Value < onset && other.Span.Onset.Value >= onset - PassingLength)
            && notes.Any(other => Step(other) && other.Span.Onset.Value > onset && other.Span.Onset.Value <= note.Span.End.Value + PassingLength);
    }

    private static ChordLabel Triad(ChordLabel chord) => chord with
    {
        Quality = chord.Quality switch
        {
            ChordQuality.Dominant7 or ChordQuality.Major7 => ChordQuality.Major,
            ChordQuality.Minor7 => ChordQuality.Minor,
            _ => ChordQuality.Diminished,
        },
    };
}