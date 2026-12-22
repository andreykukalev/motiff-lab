using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// A place where one hand jumps (<see cref="HandLeaps"/>): the hand, its bars, how many jumps and the widest, whether the
/// hands are the app's guess, and the notes of every jump in time order, then by pitch.
/// </summary>
/// <param name="Largest">The widest jump in semitones: how far the hand's middle moves, a half rounded up.</param>
/// <param name="Inferred">Some note's hand is the app's guess (<see cref="StaffHands.IsInferred"/>), not the file's or the player's.</param>
/// <param name="Span">From the first jump's first onset to the end of the last one's notes.</param>
public sealed record LeapPlace(Hand Hand, int FirstBar, int LastBar, int Count, int Largest, bool Inferred, TickSpan Span, IReadOnlyList<string> NoteIds)
{
    public bool Equals(LeapPlace? other) =>
        other is not null && (Hand, FirstBar, LastBar, Count, Largest, Inferred, Span) == (other.Hand, other.FirstBar, other.LastBar, other.Count, other.Largest, other.Inferred, other.Span)
        && NoteIds.SequenceEqual(other.NoteIds, StringComparer.Ordinal);

    public override int GetHashCode() => HashCode.Combine(Hand, FirstBar, LastBar, Count, Largest, Span);
}

/// <summary>
/// Where a hand jumps (v1.15, Andrei 2026-12-07 19:36Z: in a passage the hand stays in one position or moves by passing
/// fingers, but sometimes it has to jump, and that is hard). Within one hand, from one onset to the next (a note or a
/// chord; the hand's position is its lowest to its highest key), the hand jumps when its middle moves an octave or more,
/// the two positions do not lie within one octave together, and the next onset comes within a beat (the felt one,
/// <see cref="FeltPulse"/>: a dotted quarter in 6/8). So an octave passage by step, a broken chord or an Alberti bass within an octave and an
/// octave struck in turn stay under the palm; a stride bass, the low note then the chord above it, jumps; a jump with a
/// bar to make it does not. The hands are the ones the staves show (<see cref="StaffHands"/>), the app's guess where the
/// file gives none, and say so. One rule for the places of work (<see cref="WorkPlaces"/>), the map's strip and the selection's «Где трудно».
/// Pure.
/// </summary>
internal static class HandLeaps
{
    /// <summary>What lies under the palm: an octave.</summary>
    public const int Reach = 12;

    /// <summary>A jump within this many bars after a place's last bar joins it: one bar without a jump between (also how
    /// <see cref="WorkPlaces"/> joins its places).</summary>
    internal const int JoinBars = 2;

    /// <summary>One jump: the hand, the notes struck it leaves and lands on, and how far its middle moves.</summary>
    private sealed record Leap(Hand Hand, Note[] From, Note[] To, int Semitones);

    /// <summary>
    /// The places where <paramref name="notes"/> make a hand jump, in time order, each hand's jumps joined while they come
    /// within <see cref="JoinBars"/> bars of each other. <paramref name="hands"/> holds each note's hand by id (a note
    /// without one is left out).
    /// </summary>
    public static IReadOnlyList<LeapPlace> Places(IReadOnlyList<Note> notes, IReadOnlyDictionary<string, Hand> hands, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(hands);
        ArgumentNullException.ThrowIfNull(meter);
        var places = new List<LeapPlace>();
        foreach (Hand hand in new[] { Hand.Left, Hand.Right })
        {
            places.AddRange(Joined(
                Leaps(notes.Where(note => hands.TryGetValue(note.Id, out Hand its) && its == hand), hand, meter),
                leap => meter.BarAt(leap.From[0].Span.Onset).Number,
                leap => meter.BarAt(leap.To[0].Span.Onset).Number).Select(run => Place(run, meter)));
        }

        return [.. places.OrderBy(static place => place.Span.Onset).ThenBy(static place => place.Hand)];
    }

    /// <summary>
    /// <paramref name="items"/> in time order as runs: the next joins a run while its first bar comes within
    /// <see cref="JoinBars"/> bars of the run's last (the latest bar any of its items reaches); one rule for the jumps and
    /// for <see cref="WorkPlaces"/>' places and runs.
    /// </summary>
    internal static List<List<T>> Joined<T>(IEnumerable<T> items, Func<T, int> firstBar, Func<T, int> lastBar)
    {
        var runs = new List<List<T>>();
        int last = 0;
        foreach (T item in items)
        {
            if (runs.Count > 0 && firstBar(item) <= last + JoinBars)
            {
                runs[^1].Add(item);
                last = Math.Max(last, lastBar(item));
            }
            else
            {
                runs.Add([item]);
                last = lastBar(item);
            }
        }

        return runs;
    }

    /// <summary>Items that each lie in one bar (<paramref name="barOf"/>), in time order, as runs (<see cref="Joined{T}(IEnumerable{T}, Func{T, int}, Func{T, int})"/>).</summary>
    internal static List<List<T>> Joined<T>(IEnumerable<T> items, Func<T, int> barOf) => Joined(items, barOf, barOf);

    /// <summary>
    /// The notes each hand lands on after a jump among <paramref name="notes"/>, a group of those struck together for
    /// each jump, the left hand's first: the same rule as <see cref="Places"/>, for the reading's reference notes
    /// (<see cref="ReadingAnchors"/>).
    /// </summary>
    internal static IEnumerable<Note[]> Landings(IReadOnlyList<Note> notes, IReadOnlyDictionary<string, Hand> hands, MeterMap meter) =>
        new[] { Hand.Left, Hand.Right }.SelectMany(hand =>
            Leaps(notes.Where(note => hands.TryGetValue(note.Id, out Hand its) && its == hand), hand, meter).Select(static leap => leap.To));

    /// <summary>Each jump of one hand's <paramref name="notes"/>, in time order.</summary>
    private static IEnumerable<Leap> Leaps(IEnumerable<Note> notes, Hand hand, MeterMap meter)
    {
        Note[][] struck = Struck(notes);
        for (int i = 1; i < struck.Length; i++)
        {
            Note[] from = struck[i - 1];
            Note[] to = struck[i];
            long beat = FeltPulse.Ticks(meter.BarAt(from[0].Span.Onset).Signature);
            if (to[0].Span.Onset.Value - from[0].Span.Onset.Value <= beat && Jump(from, to) is { } semitones)
            {
                yield return new Leap(hand, from, to, semitones);
            }
        }
    }

    /// <summary>
    /// How far the hand moves from one position to the next, in semitones (its middle's move, a half rounded up), when it
    /// jumps; null when the next lies under the palm: within one octave of the first together, or its middle less than an
    /// octave away.
    /// </summary>
    private static int? Jump(Note[] from, Note[] to)
    {
        (int low, int high) a = (from.Min(static note => note.Pitch.MidiNumber), from.Max(static note => note.Pitch.MidiNumber));
        (int low, int high) b = (to.Min(static note => note.Pitch.MidiNumber), to.Max(static note => note.Pitch.MidiNumber));
        int together = Math.Max(a.high, b.high) - Math.Min(a.low, b.low);
        int twice = Math.Abs(b.low + b.high - a.low - a.high);
        return together > Reach && twice >= 2 * Reach ? (twice + 1) / 2 : null;
    }

    /// <summary>The notes struck together (within <see cref="HandInference.ChordWindow"/> of the first), by onset.</summary>
    internal static Note[][] Struck(IEnumerable<Note> notes)
    {
        var groups = new List<Note[]>();
        var group = new List<Note>();
        foreach (Note note in notes.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal))
        {
            if (group.Count > 0 && note.Span.Onset.Value - group[0].Span.Onset.Value > HandInference.ChordWindow)
            {
                groups.Add([.. group]);
                group.Clear();
            }

            group.Add(note);
        }

        if (group.Count > 0)
        {
            groups.Add([.. group]);
        }

        return [.. groups];
    }

    /// <summary>A run of one hand's jumps as a place.</summary>
    private static LeapPlace Place(List<Leap> run, MeterMap meter)
    {
        Note[] notes = [.. run.SelectMany(static leap => leap.From.Concat(leap.To)).DistinctBy(static note => note.Id)
            .OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)];
        int first = meter.BarAt(run[0].From[0].Span.Onset).Number;
        int last = meter.BarAt(run[^1].To[0].Span.Onset).Number;
        int largest = run.Max(static leap => leap.Semitones);
        return new LeapPlace(run[0].Hand, first, last, run.Count, largest, notes.Any(StaffHands.IsInferred), TickSpan.FromBounds(notes[0].Span.Onset, notes.Max(static note => note.Span.End)), [.. notes.Select(static note => note.Id)]);
    }

    /// <summary>"4 jumps, the widest an octave and a minor 6th", "a jump of an octave"; "4 прыжка, самый большой — на октаву и малую сексту".</summary>
    internal static string What(int count, int largest, Words w) => count == 1
        ? w.T($"a jump of {w.IntervalBy(largest)}", $"прыжок на {w.IntervalBy(largest)}")
        : w.T(
            $"{count} jumps, the widest {w.IntervalBy(largest)}",
            $"{w.Count(count, "", "", "прыжок", "прыжка", "прыжков")}, самый большой — на {w.IntervalBy(largest)}");
}