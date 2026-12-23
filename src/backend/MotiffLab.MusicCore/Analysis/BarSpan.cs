using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A position by its bar and beat, with the part of the beat before it where it lies between two beats: «4.2», «4.2½».</summary>
internal readonly record struct BeatPlace(int Bar, int Beat, BeatPart? Part = null)
{
    /// <summary>Where <paramref name="position"/> lies.</summary>
    public static BeatPlace Of(MeterMap meter, Tick position)
    {
        ArgumentNullException.ThrowIfNull(meter);
        MetricPosition at = meter.ToPosition(position);
        return new(at.Bar, at.Beat, BeatPart.At(at.BeatOffset, meter.SignatureAt(position).BeatTicks));
    }
}

/// <summary>
/// A stretch of the piece as its address names it (Andrei, 23.12.2026: «0.3–4.2», «4.3–8», «9–15.2»): its bars, and the
/// beats it starts and ends at where that is inside a bar. An end on a beat is the last beat inside the stretch, an end
/// between two beats that position itself (E-edge-1). <see cref="BarText.Span"/> writes and says it, <see cref="Ticks"/>
/// is the way back. Inside one bar both ends have their beats, unless it is the whole bar.
/// </summary>
/// <param name="From">Where it starts; null at the start of its first bar.</param>
/// <param name="To">Where it ends; null where it ends with its last bar, or with the piece.</param>
internal readonly record struct BarSpan(int First, int Last, BeatPlace? From = null, BeatPlace? To = null)
{
    /// <summary>The address of <paramref name="span"/> in a piece that ends at <paramref name="pieceEnd"/>.</summary>
    public static BarSpan Of(MeterMap meter, Tick pieceEnd, TickSpan span)
    {
        ArgumentNullException.ThrowIfNull(meter);
        var inside = new Tick(Math.Max(span.Onset.Value, span.End.Value - 1));
        Bar first = meter.BarAt(span.Onset), last = meter.BarAt(inside);
        bool starts = span.Onset == first.Span.Onset, ends = span.End >= last.Span.End || span.End >= pieceEnd;
        bool within = first.Number == last.Number && !(starts && ends);
        MetricPosition end = meter.ToPosition(inside);
        long beat = last.Signature.BeatTicks, passed = span.End.Value - inside.Value + end.BeatOffset;
        return new(
            first.Number,
            last.Number,
            starts && !within ? null : BeatPlace.Of(meter, span.Onset),
            ends && !within ? null : new BeatPlace(end.Bar, end.Beat, ends || passed >= beat ? null : BeatPart.At(passed, beat)));
    }

    /// <summary>The time the address names, no further than <paramref name="pieceEnd"/>; null where a bar has no such beat, or the end comes before the start.</summary>
    public TickSpan? Ticks(MeterMap meter, Tick pieceEnd)
    {
        ArgumentNullException.ThrowIfNull(meter);
        Bar first = meter.GetBar(First), last = meter.GetBar(Last);
        long start = From is { } from ? At(first, from) : first.Span.Onset.Value;
        long end = To switch
        {
            null => last.Span.End.Value,
            { Part: null } beat => At(last, beat) + last.Signature.BeatTicks,
            { } edge => At(last, edge),
        };
        // A beat the bar is too short for starts at its end or later; one before a pickup ends before it.
        bool holds = start >= first.Span.Onset.Value && start < first.Span.End.Value
            && end > last.Span.Onset.Value && (To is not { } to || At(last, to) < last.Span.End.Value);
        long stop = Math.Min(end, last.Span.End.Value);
        stop = pieceEnd.Value > start ? Math.Min(stop, pieceEnd.Value) : stop;
        return holds && stop > start ? TickSpan.FromBounds(new Tick(start), new Tick(stop)) : null;
    }

    private static long At(Bar bar, BeatPlace place) =>
        bar.Origin + ((place.Beat - 1) * bar.Signature.BeatTicks) + (place.Part?.Ticks(bar.Signature.BeatTicks) ?? 0);
}
