using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// The lines and pages the notes stand on (decision record 0047): where in the piece each begins, by tick, never by a bar's
/// number, so that neither a later engine that counts the bars otherwise nor a later version of the app moves them. A place
/// that falls inside a bar (one torn across two lines, or counted otherwise since) leaves that bar whole on the line where
/// it began: the line starts with the next one (<see cref="In"/>).
/// </summary>
/// <remarks>Compares by value.</remarks>
/// <param name="Lines">Where each line begins, in increasing order; the first at the beginning.</param>
/// <param name="Pages">
/// Where each page begins: each the beginning of a line, the first at the beginning; none while the lines are known and the
/// pages are not told yet.
/// </param>
public sealed record ScoreLines(IReadOnlyList<Tick> Lines, IReadOnlyList<Tick> Pages)
{
    /// <summary>
    /// The most bars a line of a score from another program has: one with a longer line marks only some of its breaks, so its
    /// lines are not told. The app's own reading of a PDF marks the first line too, and is taken as it is.
    /// </summary>
    private const int MaxBarsInLine = 16;

    public IReadOnlyList<Tick> Lines { get; } = Lines is { Count: > 0 } ? Valid(Lines, nameof(Lines)) : throw new ArgumentException("There is a first line.", nameof(Lines));

    public IReadOnlyList<Tick> Pages { get; } = Valid(Pages, nameof(Pages)).All(Lines.Contains) ? [.. Pages] : throw new ArgumentException("A page begins with a line.", nameof(Pages));

    /// <summary>
    /// The lines and pages a MusicXML score marks: of the paper the notes were read from, or of the program that wrote the
    /// file. Null when it does not tell its lines: it marks none, or leaves out those of a page or a stretch.
    /// </summary>
    internal static ScoreLines? OfPrints(ScorePrints prints, MusicXmlImport import)
    {
        Tick[] measures = [.. import.Measures.Select(static measure => measure.Span.Onset)];
        int[] pages = [.. prints.Pages.Prepend(0).Where(index => index < measures.Length).Distinct()];
        int[] lines = [.. prints.Lines.Concat(pages).Where(index => index < measures.Length).Distinct().Order()];
        int[] bars = [.. lines.Select((first, line) => (line + 1 < lines.Length ? lines[line + 1] : measures.Length) - first)];
        // A page with no mark on it but its own beginning has one line, or an engine wrote none of its lines: twice the bars of any line told.
        bool Told(int line) => prints.Lines.Contains(lines[line]) || (line + 1 < lines.Length && !pages.Contains(lines[line + 1]));
        int longest = bars.Where((_, line) => Told(line)).DefaultIfEmpty(0).Max();
        bool untold = bars.Where((_, line) => !Told(line)).Any(count => count > 2 * longest);
        return prints.Lines.Count == 0 || untold || (!prints.Lines.Contains(0) && bars.Max() > MaxBarsInLine) ? null
            // Another program's file that marks no page leaves them to be told; the app's own reading of one page has one.
            : new ScoreLines(Ticks(lines), prints.Pages.Count == 0 && !prints.Lines.Contains(0) ? [] : Ticks(pages));

        // A measure with nothing in it takes no time: a line that begins with one begins with the next.
        Tick[] Ticks(int[] starts) => [.. starts.Select(index => measures[index]).Distinct()];
    }

    /// <summary>Lines of <paramref name="bars"/> bars each, a pickup before the first line's; their pages are not told.</summary>
    public static ScoreLines Of(MeterMap meter, Tick end, int bars)
    {
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentOutOfRangeException.ThrowIfLessThan(bars, 1);
        Tick[] starts = [.. meter.BarsBefore(end).Where(static bar => !bar.IsPickup).Where((_, index) => index % bars == 0).Select(static bar => bar.Span.Onset)];
        return new ScoreLines([Tick.Zero, .. starts.Skip(1)], []);
    }

    /// <summary>The lines and pages as the bars they begin with: each the bar at its place, or the next when the place is inside one.</summary>
    /// <returns>Each line's first bar in order, and whether a page begins with it.</returns>
    public IReadOnlyList<(int Bar, bool Page)> In(MeterMap meter, Tick end)
    {
        ArgumentNullException.ThrowIfNull(meter);
        List<(int Bar, bool Page)> starts = [];
        foreach (Tick at in Lines)
        {
            Bar bar = meter.BarAt(at);
            bar = bar.Span.Onset < at ? meter.GetBar(bar.Number + 1) : bar;
            bool page = Pages.Contains(at);
            if (starts.Count > 0 && starts[^1].Bar == bar.Number)
            {
                starts[^1] = (bar.Number, page || starts[^1].Page);
            }
            else if (bar.Span.Onset < end)
            {
                starts.Add((bar.Number, page));
            }
        }

        return starts;
    }

    /// <summary>The lines and pages that begin with the bars given by number, the first of each the piece's first bar.</summary>
    /// <exception cref="ArgumentException">The bars are not in increasing order from the first, not the piece's, or a page begins with no line.</exception>
    public static ScoreLines From(MeterMap meter, Tick end, IEnumerable<int> lines, IEnumerable<int> pages)
    {
        ArgumentNullException.ThrowIfNull(meter);
        Dictionary<int, Tick> bars = meter.BarsBefore(end).ToDictionary(static bar => bar.Number, static bar => bar.Span.Onset);
        Tick At(int bar) => bars.TryGetValue(bar, out Tick at) ? at : throw new ArgumentException($"The piece has no bar {bar}.", nameof(lines));
        return new ScoreLines([.. lines.Select(At)], [.. pages.Select(At)]);
    }

    /// <summary>These lines with their pages told; as they are when their pages are told already.</summary>
    /// <exception cref="ArgumentException">A page begins with no line.</exception>
    public ScoreLines WithPages(IReadOnlyList<Tick> pages) => Pages.Count > 0 ? this : new ScoreLines(Lines, pages);

    /// <summary>
    /// The lines with a stretch of <paramref name="length"/> put in at <paramref name="at"/>, where a page begins: those after it
    /// moved on, the stretch on its own <paramref name="lines"/>, the piece now ending at <paramref name="end"/>.
    /// </summary>
    public ScoreLines WithPage(Tick at, long length, IEnumerable<Tick> lines, Tick end)
    {
        Tick MovedOn(Tick start) => start < at ? start : start.Offset(length);
        // What follows begins a line, and a page where pages are told: the page before it is a sheet of its own.
        Tick[] Around(IEnumerable<Tick> starts) => [.. starts.Where(start => start != at).Select(MovedOn).Append(at).Append(at.Offset(length)).Where(start => start < end)];
        return new ScoreLines([.. Around(Lines).Concat(lines).Distinct().Order()], Pages.Count == 0 ? [] : [.. Around(Pages).Distinct().Order()]);
    }

    /// <summary>The lines of the notes at <paramref name="span"/> alone, from the beginning: a cut inside a line or a page begins with the rest of it.</summary>
    public ScoreLines Of(TickSpan span)
    {
        Tick[] Within(IReadOnlyList<Tick> starts) => [.. starts.Where(start => start > span.Onset && start < span.End).Select(start => start.Offset(-span.Onset.Value)).Prepend(Tick.Zero)];
        return new ScoreLines(Within(Lines), Pages.Count == 0 ? [] : Within(Pages));
    }

    private static IReadOnlyList<Tick> Valid(IReadOnlyList<Tick> starts, string name)
    {
        ArgumentNullException.ThrowIfNull(starts, name);
        bool inOrder = starts.Count == 0 || (starts[0] == Tick.Zero && starts.Skip(1).Zip(starts, static (next, start) => next > start).All(static after => after));
        return inOrder ? [.. starts] : throw new ArgumentException("The first begins with the piece, each other after the one before.", name);
    }

    public bool Equals(ScoreLines? other) => other is not null && Lines.SequenceEqual(other.Lines) && Pages.SequenceEqual(other.Pages);

    public override int GetHashCode() => Lines.Aggregate(Pages.Count, static (hash, start) => HashCode.Combine(hash, start));
}
