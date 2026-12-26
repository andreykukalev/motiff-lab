using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// The time a printed voice skips beside its own tuplet (<see cref="PrintedBars"/>): a triplet whose first note stands in
/// another voice begins, for this one, with a gap the length of that note. The gap's part in the tuplet's beat is written
/// as a space of the tuplet, the rest of it as plain spaces.
/// </summary>
internal static class PrintedGaps
{
    /// <summary>
    /// The items with each such gap cut at the beats; a score that writes its tuplets' brackets says itself where they
    /// begin, so its gaps stay as they are, as do one that plain values fill and one no value fits.
    /// </summary>
    public static List<PrintedItem> Split(List<PrintedItem> items, Bar bar)
    {
        if (items.Any(static item => item.Writing?.TupletStart == true))
        {
            return items;
        }

        long pulse = FeltPulse.Ticks(bar.Signature);
        return [.. items.SelectMany((item, index) => item.Kind == PrintedKind.Space
            ? Parts(item, items.ElementAtOrDefault(index - 1)?.Writing?.Tuplet, items.ElementAtOrDefault(index + 1)?.Writing?.Tuplet, bar, pulse) : [item])];
    }

    /// <summary>The gap: in the tuplet before it to the end of that beat, plain, and in the tuplet after it from the start of that beat.</summary>
    private static PrintedItem[] Parts(PrintedItem gap, MusicXmlTuplet? before, MusicXmlTuplet? after, Bar bar, long pulse)
    {
        bool OnGrid(long at) => PrintedBars.Fillable(at, at, bar);
        long from = before is null || OnGrid(gap.Start) ? gap.Start : Math.Min(gap.End, gap.Start - Beyond(gap.Start - bar.Origin, pulse) + pulse);
        long to = after is null || OnGrid(gap.End) ? gap.End : Math.Max(from, gap.End - Beyond(gap.End - bar.Origin, pulse));
        PrintedItem?[] parts =
        [
            from > gap.Start ? InTuplet(gap.Start, from, before!) : gap with { End = from },
            gap with { Start = from, End = to },
            to < gap.End ? InTuplet(to, gap.End, after!) : gap with { Start = to },
        ];
        return parts.Contains(null) ? [gap] : [.. parts.OfType<PrintedItem>().Where(static part => part.End > part.Start)];
    }

    /// <summary>A space in a tuplet, with the value that makes its length there; null when none does.</summary>
    private static PrintedItem? InTuplet(long start, long end, MusicXmlTuplet tuplet)
    {
        var writing = new MusicXmlWriting(null, 0, tuplet);
        return PrintedBars.Value(writing, new QuarterFraction(end - start, CanonicalTime.TicksPerQuarter)) is { } value
            ? new PrintedItem(PrintedKind.Space, start, end) { Dur = value.Dur, Dots = value.Dots, Writing = writing } : null;
    }

    /// <summary>How far past a beat the place is.</summary>
    private static long Beyond(long at, long pulse) => ((at % pulse) + pulse) % pulse;
}