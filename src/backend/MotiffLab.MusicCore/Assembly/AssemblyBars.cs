using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assembly;

/// <summary>
/// One bar of a source or of the player's notes in an assembly (decision record 0024): where it is and the time
/// signature it is written in. A bar shorter than its signature is a short bar: a pickup, the last bar, or a bar at the
/// seam of a carry. A bar may also be printed longer than its signature (decision record 0004).
/// </summary>
public readonly record struct AssemblyBar(TickSpan Span, TimeSignature Signature)
{
    public bool IsShort => Span.Duration < Signature.BarTicks;

    public bool IsLong => Span.Duration > Signature.BarTicks;

    /// <summary>The signature the bar is written with: one of its own length when it is not whole, but for a short bar that ends the piece.</summary>
    internal TimeSignature Written(bool last) => IsLong || (IsShort && !last) ? TimeSignature.OfLength(Span.Duration, Signature) : Signature;
}

/// <summary>
/// Bars as a list, so a carry can cut them at its seams and splice the source's bars in (decision record 0024,
/// section 3): the bars before the carry stay, the source's bars come in as they are, and the bars after it move
/// with the music, so their downbeats stay downbeats. Two short bars meeting at a seam become one bar.
/// </summary>
internal static class AssemblyBars
{
    /// <summary>The grid seams are put on: a 32nd note, the grid notation is written on.</summary>
    public const long Grid = Notation.NotationGenerator.Grid;

    /// <summary>The bars of a meter up to <paramref name="end"/>, the last one whole.</summary>
    public static IReadOnlyList<AssemblyBar> FromMeter(MeterMap meter, Tick end)
    {
        ArgumentNullException.ThrowIfNull(meter);
        Tick last = end.Value > 0 ? end : new Tick(1);
        return [.. meter.BarsBefore(last).Select(bar => new AssemblyBar(bar.Span, bar.Signature))];
    }

    /// <summary>A position put on the grid: the nearest 32nd.</summary>
    public static Tick Snap(Tick position) => new(Math.Max(0, (position.Value + (Grid / 2)) / Grid * Grid));

    /// <summary>
    /// The bars with <c>[start, end)</c> replaced by <paramref name="fragment"/> (already moved to start at
    /// <paramref name="start"/>); <paramref name="end"/> equal to <paramref name="start"/> inserts. The bars after
    /// <paramref name="end"/> move by the difference in length; short bars meeting at a seam are joined.
    /// </summary>
    public static IReadOnlyList<AssemblyBar> Splice(IReadOnlyList<AssemblyBar> bars, Tick start, Tick end, IReadOnlyList<AssemblyBar> fragment)
    {
        ArgumentNullException.ThrowIfNull(bars);
        ArgumentNullException.ThrowIfNull(fragment);
        if (end < start)
        {
            throw new ArgumentException("A carry ends after it starts.", nameof(end));
        }

        long fragmentLength = fragment.Sum(bar => bar.Span.Duration);
        long delta = fragmentLength - (end.Value - start.Value);
        // Inside a bar longer than its signature what is left of it could pass for a whole one: it stays one bar, of its new length.
        return fragment is [{ IsShort: true }] && bars.Any(bar => bar.IsLong && IsPart(bar.Span, start, end))
            ? [.. bars.Select(bar => bar.Span.End <= start ? bar
                : bar.Span.Onset >= end ? Moved([bar], delta)[0]
                : bar with { Span = new TickSpan(bar.Span.Onset, bar.Span.Duration + delta) })]
            : Spliced(bars, start, end, fragment, delta);
    }

    /// <summary>Whether [<paramref name="start"/>, <paramref name="end"/>) lies in a bar and leaves some of it, a place to insert at strictly inside.</summary>
    private static bool IsPart(TickSpan bar, Tick start, Tick end) => bar.Onset <= start && end <= bar.End
        && (start == end ? bar.Onset < start && end < bar.End : bar.Onset < start || end < bar.End);

    /// <summary><see cref="Splice"/>, the bars after the carry <paramref name="delta"/> ticks later.</summary>
    private static IReadOnlyList<AssemblyBar> Spliced(IReadOnlyList<AssemblyBar> bars, Tick start, Tick end, IReadOnlyList<AssemblyBar> fragment, long delta)
    {
        List<AssemblyBar> before = [];
        List<AssemblyBar> after = [];
        foreach (AssemblyBar bar in bars)
        {
            if (bar.Span.End <= start)
            {
                before.Add(bar);
                continue;
            }

            if (bar.Span.Onset < start)
            {
                before.Add(bar with { Span = TickSpan.FromBounds(bar.Span.Onset, start) });
            }

            if (bar.Span.End > end)
            {
                Tick from = bar.Span.Onset > end ? bar.Span.Onset : end;
                after.Add(bar with { Span = new TickSpan(from.Offset(delta), bar.Span.End.Value - from.Value) });
            }
        }

        if (before.Count == 0 && after.Count == 0 && fragment.Count == 0)
        {
            return bars;
        }

        // A bar printed longer than its signature is whole, the fragment's or one the carry did not cut: nothing joins it.
        bool Joins(IEnumerable<AssemblyBar> beside, long moved) => !Moved(beside, -moved).Any(bar => bar.IsLong && bars.Contains(bar));
        bool joinsBefore = Joins(before.TakeLast(1), 0) && !fragment.Take(1).Any(static bar => bar.IsLong);
        bool joinsAfter = Joins(after.Take(1), delta) && !fragment.TakeLast(1).Any(static bar => bar.IsLong);
        return Joined(before, joinsBefore, fragment, after, joinsAfter);
    }

    /// <summary>The bars before the carry, its own and those after it as one list, joined at its two seams, one when it brings no bar.</summary>
    private static List<AssemblyBar> Joined(List<AssemblyBar> before, bool joinsBefore, IReadOnlyList<AssemblyBar> fragment, List<AssemblyBar> after, bool joinsAfter)
    {
        List<AssemblyBar> joined = [.. before, .. fragment, .. after];
        bool oneSeam = fragment.Count == 0;

        // The seam after the fragment first, so the index of the first seam stays right.
        if (joinsAfter && !oneSeam)
        {
            JoinAt(joined, before.Count + fragment.Count);
        }

        if (joinsBefore && (joinsAfter || !oneSeam))
        {
            JoinAt(joined, before.Count);
        }

        return joined;
    }

    /// <summary>The bars moved by <paramref name="offset"/> ticks.</summary>
    public static IReadOnlyList<AssemblyBar> Moved(IEnumerable<AssemblyBar> bars, long offset) =>
        [.. bars.Select(bar => bar with { Span = new TickSpan(bar.Span.Onset.Offset(offset), bar.Span.Duration) })];

    /// <summary>The bars of <c>[start, end)</c>, cut at both ends.</summary>
    public static IReadOnlyList<AssemblyBar> Cut(IReadOnlyList<AssemblyBar> bars, Tick start, Tick end)
    {
        ArgumentNullException.ThrowIfNull(bars);
        List<AssemblyBar> cut = [];
        foreach (AssemblyBar bar in bars)
        {
            if (bar.Span.End <= start || bar.Span.Onset >= end)
            {
                continue;
            }

            Tick from = bar.Span.Onset < start ? start : bar.Span.Onset;
            Tick to = bar.Span.End > end ? end : bar.Span.End;
            cut.Add(bar with { Span = TickSpan.FromBounds(from, to) });
        }

        if (cut.Count == 0 && end > start)
        {
            TimeSignature signature = bars.Count > 0 ? bars[^1].Signature : TimeSignature.CommonTime;
            cut.Add(new AssemblyBar(TickSpan.FromBounds(start, end), signature));
        }

        return cut;
    }

    /// <summary>
    /// The meter the bars make: a time signature change wherever a bar does not continue the one before, a short bar
    /// in the middle and a long one anywhere written with a signature of its own length ("5/16"), a short first bar as a
    /// pickup, and a short last bar left as the end of the piece.
    /// </summary>
    public static MeterMap ToMeter(IReadOnlyList<AssemblyBar> bars)
    {
        ArgumentNullException.ThrowIfNull(bars);
        if (bars.Count == 0)
        {
            return MeterMap.Default;
        }

        long pickup = 0;
        int first = 0;
        if (bars.Count > 1 && bars[0].IsShort && bars[0].Span.Duration < bars[1].Signature.BarTicks && !bars[1].IsShort)
        {
            pickup = bars[0].Span.Duration;
            first = 1;
        }

        List<MeterChange> changes = [];
        TimeSignature segment = default;
        long segmentStart = 0;
        for (int i = first; i < bars.Count; i++)
        {
            AssemblyBar bar = bars[i];
            bool last = i == bars.Count - 1;
            TimeSignature written = bar.Written(last);
            bool continues = changes.Count > 0 && written == segment
                && (bar.Span.Onset.Value - segmentStart) % segment.BarTicks == 0
                && (bar.Span.Duration == segment.BarTicks || last);
            if (continues)
            {
                continue;
            }

            Tick at = changes.Count == 0 ? Tick.Zero : bar.Span.Onset;
            changes.Add(new MeterChange(at, written));
            segment = written;
            segmentStart = changes.Count == 1 ? pickup : bar.Span.Onset.Value;
        }

        return new MeterMap(changes, pickup);
    }

    /// <summary>
    /// Joins the two bars on either side of <paramref name="seam"/> when neither is whole. A joined bar that is still not
    /// as long as a bar of either side stays short, in the signature of its left part, so a carry inside one bar joins
    /// with both of its cut halves again; <see cref="ToMeter"/> writes it with a signature of its own length.
    /// </summary>
    private static void JoinAt(List<AssemblyBar> bars, int seam)
    {
        if (seam <= 0 || seam >= bars.Count || IsWhole(bars[seam - 1]) || IsWhole(bars[seam]))
        {
            return;
        }

        AssemblyBar left = bars[seam - 1];
        AssemblyBar right = bars[seam];
        long length = left.Span.Duration + right.Span.Duration;
        TimeSignature signature = length == right.Signature.BarTicks && length != left.Signature.BarTicks ? right.Signature : left.Signature;
        bars[seam - 1] = new AssemblyBar(new TickSpan(left.Span.Onset, length), signature);
        bars.RemoveAt(seam);
    }

    private static bool IsWhole(AssemblyBar bar) => !bar.IsShort && !bar.IsLong;
}