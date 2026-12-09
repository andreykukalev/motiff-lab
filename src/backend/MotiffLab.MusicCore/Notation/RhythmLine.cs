using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// The hint «Ритм» of «Сам» (v1.18, the lead's decision 14): a selection's rhythm without its pitches, a line of one staff
/// line for each hand, written by the notation's own rules (<see cref="NotationGenerator.Generate"/>, <see cref="Clef.Rhythm"/>):
/// the selection's bars with their numbers, time signatures and bar lines, rests, dots, ties across beats and bars, triplets,
/// and for notes heard in a recording the rules of writing them as heard. A hand's notes that start together are one stroke,
/// held as long as the longest of them but never past the hand's next onset. Not here: which hand the player closed (the
/// caller's) and the doubt of the notes (the facade's). Pure: the same notes give the same MEI.
/// </summary>
internal static class RhythmLine
{
    /// <summary>The pitch every stroke is written at: E4, which Verovio sets on the one line of a percussion clef.</summary>
    internal const int LinePitch = 64;

    /// <summary>The prefix of a stroke's id: the id of the stroke's first note after it.</summary>
    internal const string IdPrefix = "rhythm-";

    /// <summary>
    /// The rhythm of <paramref name="chosen"/> in the bars of <paramref name="span"/>: the hand asked for on one line, or
    /// with none asked each hand on its own line, the right above, where the notes carry both; else all the notes on one.
    /// </summary>
    /// <param name="chosen">The selection's notes (<c>MotifAnalyzer.Chosen</c>).</param>
    /// <param name="hand">The one hand whose rhythm is written; null for both.</param>
    /// <param name="heard">The notes were heard in a recording: written as heard, their chords joined as the score joins them.</param>
    public static GeneratedNotation Of(IReadOnlyList<Note> chosen, MeterMap meter, TickSpan span, Hand? hand, bool heard)
    {
        ArgumentNullException.ThrowIfNull(chosen);
        ArgumentNullException.ThrowIfNull(meter);
        BarRange bars = BarRange.Of(meter, span);
        Tick end = meter.GetBar(bars.LastBar).Span.End;
        HeardOnsets? together = heard ? HeardOnsets.Of(chosen) : null;
        // Notes within a 32nd of one another are one onset as written; heard ones as the score joins a chord's.
        long Onset(Note note) => together?.Onset(note) ?? NotationGenerator.Snap(note.Span.Onset.Value);
        IReadOnlyList<Note[]> lines = Lines(chosen, hand);
        Note[] strokes = [.. lines.SelectMany(line => Strokes(line, Onset, end, keepHand: lines.Count > 1))];
        return NotationGenerator.Generate(strokes, meter, [], end, string.Empty, asHeard: heard, bars: bars, rhythm: true);
    }

    /// <summary>The lines' notes: the hand asked for, where the selection holds it; both hands apart where it holds both; else all.</summary>
    private static IReadOnlyList<Note[]> Lines(IReadOnlyList<Note> chosen, Hand? hand)
    {
        Note[] right = [.. chosen.Where(SelectionFilter.ForHand(Hand.Right).Matches)];
        Note[] left = [.. chosen.Where(SelectionFilter.ForHand(Hand.Left).Matches)];
        if (hand is { } one && (one == Hand.Right ? right : left) is { Length: > 0 } alone)
        {
            return [alone];
        }

        return hand is null && right.Length > 0 && left.Length > 0 ? [right, left] : [[.. chosen]];
    }

    /// <summary>
    /// A line's strokes: one note at each onset at <see cref="LinePitch"/>, from the first note there to the end of the
    /// longest, cut at the next onset and at <paramref name="end"/>; its hand kept only where each hand has its own line.
    /// </summary>
    private static IEnumerable<Note> Strokes(Note[] line, Func<Note, long> onset, Tick end, bool keepHand)
    {
        Note[][] onsets = [.. line.GroupBy(onset).OrderBy(static group => group.Key).Select(static group => group.ToArray())];
        for (int index = 0; index < onsets.Length; index++)
        {
            Note[] struck = onsets[index];
            Note first = struck.MinBy(static note => note.Span.Onset)!;
            long next = index + 1 < onsets.Length ? onsets[index + 1].Min(static note => note.Span.Onset.Value) : end.Value;
            long last = Math.Min(Math.Min(struck.Max(static note => note.Span.End.Value), next), end.Value);
            yield return first with
            {
                Id = IdPrefix + first.Id,
                Pitch = new Pitch(LinePitch),
                Span = TickSpan.FromBounds(first.Span.Onset, new Tick(Math.Max(last, first.Span.Onset.Value + 1))),
                Track = 0,
                Voice = null,
                Hand = keepHand ? first.Hand : null,
            };
        }
    }
}
