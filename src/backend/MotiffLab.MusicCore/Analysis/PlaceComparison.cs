using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// One pair of bars of two places laid side by side: the bar of the first place and the bar of the second that stand
/// in the same order from their place's start, and whether their notes are the same.
/// </summary>
/// <param name="First">The bar's number in the first place; null where the first place is the shorter and has none.</param>
/// <param name="Second">The bar's number in the second place; null where the second place has none.</param>
/// <param name="Same">The two bars hold the same notes: each at the same place in its bar, as long and at the same pitch.</param>
public readonly record struct ComparedBar(int? First, int? Second, bool Same);

/// <summary>
/// Two places of a piece side by side (brief 4.3.18, 4.6.8): which of their bars hold other notes. A fact of the notes
/// alone, with no reading of why they differ (rule 15). Pure: the same notes, meter and places give the same pairs.
/// </summary>
/// <remarks>
/// The bars are paired in order from each place's start, and of each bar only the notes that start inside its place
/// count. A note is placed by how far it starts from its bar's start. Where the two first bars are not as long as each
/// other (a pickup beside a whole bar), they are placed by how far they start before the bar's end instead, as an upbeat
/// is heard. A bar with no partner in the shorter place is not the same as anything.
/// </remarks>
public static class PlaceComparison
{
    /// <summary>The pairs of bars of <paramref name="first"/> and <paramref name="second"/> in order.</summary>
    public static IReadOnlyList<ComparedBar> Of(IReadOnlyList<Note> notes, MeterMap meter, TickSpan first, TickSpan second)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        Bar[] one = Bars(meter, first);
        Bar[] other = Bars(meter, second);
        var pairs = new ComparedBar[Math.Max(one.Length, other.Length)];
        for (int index = 0; index < pairs.Length; index++)
        {
            Bar? left = index < one.Length ? one[index] : null;
            Bar? right = index < other.Length ? other[index] : null;
            bool same = false;
            if (left is { } a && right is { } b)
            {
                bool fromEnd = index == 0 && a.Span.Duration != b.Span.Duration;
                same = (fromEnd || a.Span.Duration == b.Span.Duration)
                    && Written(notes, a, first, fromEnd).SequenceEqual(Written(notes, b, second, fromEnd));
            }

            pairs[index] = new ComparedBar(left?.Number, right?.Number, same);
        }

        return pairs;
    }

    /// <summary>The bars a place touches, in order.</summary>
    private static Bar[] Bars(MeterMap meter, TickSpan place)
    {
        var bars = new List<Bar>();
        for (Bar bar = meter.BarAt(place.Onset); bar.Span.Onset < place.End; bar = meter.GetBar(bar.Number + 1))
        {
            bars.Add(bar);
        }

        return [.. bars];
    }

    /// <summary>The notes of <paramref name="bar"/> that start inside <paramref name="place"/>: where in the bar, how long, which pitch; in one order.</summary>
    private static IEnumerable<(long At, long Length, int Pitch)> Written(IReadOnlyList<Note> notes, Bar bar, TickSpan place, bool fromEnd) =>
        notes.Where(note => note.Span.Onset >= bar.Span.Onset && note.Span.Onset < bar.Span.End && note.Span.Onset >= place.Onset && note.Span.Onset < place.End)
            .Select(note => (At: note.Span.Onset.Value - (fromEnd ? bar.Span.End : bar.Span.Onset).Value, Length: note.Span.Duration, Pitch: note.Pitch.MidiNumber))
            .Order();
}
