using System.Xml;

using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// The rough link between a PDF's pages and the notes recognised from them (0023; Andrei, 2026-11-04): where in the piece
/// each page starts, so switching between the "PDF" and "Notes" views lands on the same stretch of music. It is rough by
/// design: a page starts at the bar the scan began it with, and a bar is on the last page that starts at or before it.
/// A page the notes have nothing of (a title page, a page not read) is one tick long, so that every page still starts after
/// the one before: no place is on it, and it starts where the next page with notes does.
/// </summary>
/// <remarks>Compares by value.</remarks>
/// <param name="Starts">Where each page starts, from page 1, in increasing order; page 1 starts at the beginning.</param>
public sealed record PageMap(IReadOnlyList<Tick> Starts)
{
    public IReadOnlyList<Tick> Starts { get; } = Valid(Starts);

    /// <summary>How many pages the map covers.</summary>
    public int Pages => Starts.Count;

    /// <summary>Where a page starts; a page past the last starts where the last does.</summary>
    public Tick StartOf(int page)
    {
        int shown = WithNotes(Math.Clamp(page, 1, Pages));
        // The pages before it, if any, take the piece's first ticks: its notes start with the piece.
        return Starts[shown - 1].Value == shown - 1 ? Tick.Zero : Starts[shown - 1];
    }

    /// <summary>The notes of the pages <paramref name="first"/> to <paramref name="last"/>, in a piece that ends at <paramref name="end"/>.</summary>
    /// <exception cref="ArgumentException">The notes have nothing of those pages.</exception>
    public TickSpan NotesOf(int first, int last, Tick end)
    {
        Tick start = StartOf(first), next = last < Pages ? StartOf(last + 1) : end;
        // The pages after the last with notes take the piece's last ticks.
        Tick until = end.Value - next.Value <= Pages - last ? end : next;
        return until > start ? TickSpan.FromBounds(start, until) : throw new ArgumentException($"The notes have nothing of the pages {first}–{last}.", nameof(first));
    }

    /// <summary>The map of the pages <paramref name="first"/> to <paramref name="last"/> alone, for the notes at <paramref name="span"/> alone, both from the beginning.</summary>
    public PageMap Of(int first, int last, TickSpan span)
    {
        int[] withNotes = [.. Enumerable.Range(first, last - first + 1).Where(page => WithNotes(page) == page)];
        // The first may begin before the span: a part by bars begins inside a page.
        Tick[] starts = [.. withNotes.Select(page => new Tick(Math.Max(0, StartOf(page).Value - span.Onset.Value)))];
        return Spread(starts, [.. withNotes.Select(page => page - first + 1)], last - first + 1, new Tick(span.Duration));
    }

    /// <summary>The page a place in the piece is on, from 1.</summary>
    public int PageOf(Tick position)
    {
        int page = 1;
        while (page < Pages && Starts[page] <= position)
        {
            page++;
        }

        return WithNotes(page);
    }

    /// <summary>The first and the last page the notes at <paramref name="span"/> are on.</summary>
    public (int First, int Last) PagesOf(TickSpan span) =>
        // The pages with no notes before the next one take at most a tick each at the span's end.
        (PageOf(span.Onset), PageOf(new Tick(Math.Max(span.Onset.Value, span.End.Value - Pages))));

    /// <summary>The page itself, or the next with notes for one the notes have nothing of.</summary>
    private int WithNotes(int page)
    {
        while (page < Pages && Starts[page].Value - Starts[page - 1].Value == 1)
        {
            page++;
        }

        return page;
    }

    /// <summary>
    /// The map for notes the scan read from a PDF of <paramref name="pages"/> pages: each page from the bar the scan server
    /// marked as starting it (<c>&lt;print new-page="yes"&gt;</c> in the first part, as src/backend/omr writes it), or, when the
    /// marks are missing or do not match the pages, the bars shared evenly between the pages.
    /// </summary>
    /// <exception cref="ArgumentException">The piece is not MusicXML.</exception>
    public static PageMap Of(ImportedPiece piece, int pages) => OfPdf(piece, pages, []);

    /// <summary>As <see cref="Of"/>, for a PDF with pages the notes have nothing of: <paramref name="without"/>, each from 1.</summary>
    /// <exception cref="ArgumentException">The piece is not MusicXML.</exception>
    public static PageMap OfPdf(ImportedPiece piece, int pages, IReadOnlyCollection<int> without)
    {
        ArgumentNullException.ThrowIfNull(piece);
        ArgumentOutOfRangeException.ThrowIfLessThan(pages, 1);
        if (piece.MusicXml is not { } import || piece.ScoreXml is not { } xml)
        {
            throw new ArgumentException("A page map is made from MusicXML.", nameof(piece));
        }

        IReadOnlyList<Tick> measures = [.. import.Measures.Select(measure => measure.Span.Onset)];
        if (measures.Count == 0)
        {
            return new PageMap([Tick.Zero]);
        }

        IReadOnlyList<int> marked = NewPages(xml);
        int[] withNotes = [.. Enumerable.Range(1, pages).Except(without)];
        if (marked.Count + 1 == withNotes.Length && marked.All(index => index > 0 && index < measures.Count))
        {
            return Spread([Tick.Zero, .. marked.Select(index => measures[index])], withNotes, pages, import.End);
        }

        int shared = Math.Min(pages, measures.Count);
        return new PageMap([.. Enumerable.Range(0, shared).Select(page => page == 0 ? Tick.Zero : measures[page * measures.Count / shared]).Distinct()]);
    }

    /// <summary>
    /// The map of all <paramref name="pages"/> when only <paramref name="withNotes"/> have notes, each from its of
    /// <paramref name="starts"/>: the pages between them take a tick each, the last before the next page with notes (or
    /// before <paramref name="end"/>); those before the first take the first ticks of the piece.
    /// </summary>
    private static PageMap Spread(IReadOnlyList<Tick> starts, int[] withNotes, int pages, Tick end)
    {
        var all = new List<Tick>(pages);
        for (int page = 1; page <= pages; page++)
        {
            int next = Array.FindIndex(withNotes, number => number >= page);
            all.Add(next == 0 ? new Tick(page - 1)
                : next > 0 ? new Tick(starts[next].Value - (withNotes[next] - page))
                : new Tick(end.Value - (pages + 1 - page)));
        }

        return new PageMap(all);
    }

    /// <summary>
    /// The map for a PDF of <paramref name="pages"/> pages added beside notes it was not read into (testing item 16): the
    /// bars before <paramref name="end"/> shared evenly between the pages.
    /// </summary>
    public static PageMap Even(MeterMap meter, Tick end, int pages)
    {
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentOutOfRangeException.ThrowIfLessThan(pages, 1);
        Tick[] bars = [.. meter.BarsBefore(end).Select(bar => bar.Span.Onset)];
        if (bars.Length == 0)
        {
            return new PageMap([Tick.Zero]);
        }

        int shared = Math.Min(pages, bars.Length);
        return new PageMap([.. Enumerable.Range(0, shared).Select(page => page == 0 ? Tick.Zero : bars[page * bars.Length / shared]).Distinct()]);
    }

    /// <summary>
    /// The map carried from notes read from the PDF over to other notes of the same piece by bar numbers (testing item 16):
    /// a page that starts at bar 9 of the notes read starts at bar 9 of these. A page past the last bar of these notes, or
    /// starting no later than the page before, is left out.
    /// </summary>
    public PageMap Through(MeterMap read, MeterMap to, Tick end)
    {
        ArgumentNullException.ThrowIfNull(read);
        ArgumentNullException.ThrowIfNull(to);
        List<Tick> starts = [Tick.Zero];
        foreach (Tick start in Starts.Skip(1))
        {
            int number = read.ToPosition(start).Bar;
            Bar bar;
            try
            {
                bar = to.GetBar(number);
            }
            catch (ArgumentOutOfRangeException)
            {
                break;
            }

            if (bar.Span.Onset >= end)
            {
                break;
            }

            if (bar.Span.Onset > starts[^1])
            {
                starts.Add(bar.Span.Onset);
            }
        }

        return new PageMap(starts);
    }

    /// <summary>The measures of the first part that begin a new page, by index from 0, in order.</summary>
    private static List<int> NewPages(byte[] xml)
    {
        var found = new List<int>();
        var settings = new XmlReaderSettings { DtdProcessing = DtdProcessing.Ignore, XmlResolver = null, IgnoreComments = true };
        try
        {
            using var stream = new MemoryStream(xml, writable: false);
            using var reader = XmlReader.Create(stream, settings);
            int measure = -1;
            int depth = -1;
            while (reader.Read())
            {
                if (reader.NodeType == XmlNodeType.EndElement && reader.LocalName == "part")
                {
                    break;
                }

                if (reader.NodeType != XmlNodeType.Element)
                {
                    continue;
                }

                if (reader.LocalName == "measure")
                {
                    measure++;
                    depth = reader.Depth;
                }
                else if (reader.LocalName == "print" && measure >= 0 && reader.Depth == depth + 1
                    && reader.GetAttribute("new-page") == "yes" && (found.Count == 0 || found[^1] != measure))
                {
                    found.Add(measure);
                }
            }
        }
        catch (XmlException)
        {
            return [];
        }

        return found;
    }

    private static IReadOnlyList<Tick> Valid(IReadOnlyList<Tick> starts)
    {
        ArgumentNullException.ThrowIfNull(starts);
        if (starts.Count == 0 || starts[0] != Tick.Zero)
        {
            throw new ArgumentException("Page 1 starts at the beginning of the piece.", nameof(starts));
        }

        for (int i = 1; i < starts.Count; i++)
        {
            if (starts[i] <= starts[i - 1])
            {
                throw new ArgumentException("Each page starts after the one before.", nameof(starts));
            }
        }

        return [.. starts];
    }

    public bool Equals(PageMap? other) => other is not null && Starts.SequenceEqual(other.Starts);

    public override int GetHashCode() => Starts.Aggregate(0, (hash, start) => HashCode.Combine(hash, start));
}