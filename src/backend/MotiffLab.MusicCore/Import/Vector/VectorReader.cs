using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Import.Scan;

using UglyToad.PdfPig.Content;
using UglyToad.PdfPig.Core;

using PigDocument = UglyToad.PdfPig.PdfDocument;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>How a page of a PDF is read.</summary>
internal enum VectorPageKind
{
    /// <summary>A page a notation program drew, read here from its glyphs and lines.</summary>
    Read,

    /// <summary>A page for the scan server: a scanned image, music in a font the reader does not know, or a page that failed the checks.</summary>
    Scan,

    /// <summary>A page with no music: a title page, notes, a blank page.</summary>
    Blank,
}

/// <summary>Why a page is left to the scan server.</summary>
internal enum VectorPageReason
{
    /// <summary>The page is a scanned image.</summary>
    Image,

    /// <summary>Its music is printed in a font the reader does not know.</summary>
    Font,

    /// <summary>Its staves could not be told apart into systems alike.</summary>
    Layout,

    /// <summary>It was read, but with too many notes left out or bars that do not add up.</summary>
    Unsure,
}

/// <summary>One page of a PDF as the vector reader leaves it.</summary>
/// <param name="Number">The page number, from 1.</param>
/// <param name="Kind">How the page is read.</param>
/// <param name="MusicXml">The page's music for a page read here, in the scan server's shape; null otherwise.</param>
/// <param name="Notes">The notes read.</param>
/// <param name="Bars">The bars read.</param>
/// <param name="Issues">What could not be placed or does not add up, in English, for the page report.</param>
internal sealed record VectorPageReading(int Number, VectorPageKind Kind, byte[]? MusicXml, int Notes, int Bars, IReadOnlyList<string> Issues)
{
    /// <summary>The staves of each system.</summary>
    public int Staves { get; init; }

    /// <summary>Why the page is left to the scan server; null for one read here or with no music.</summary>
    public VectorPageReason? Reason { get; init; }

    /// <summary>The bars of a page read here that may be read wrong, as its MusicXML numbers them, in order.</summary>
    public IReadOnlyList<int> Doubtful { get; init; } = [];

    /// <summary>
    /// The page's report as the scan server writes one (<see cref="PageReport"/>), for a page read here: drawn, so nothing
    /// is turned, blurred or faint, and every bar was read.
    /// </summary>
    public PageReport Report => new(Number, 0, Sharpness: 1, Contrast: 255, Staves, Noteheads: Notes, BarLines: Bars, SpacePx: 0, Measures: Bars);
}

/// <summary>
/// Reads the music of a born-digital PDF on the device, with no image and no model (decision record 0029): a notation
/// program prints every symbol as a glyph of its music font and every staff line, stem, bar line and beam as a vector
/// path, so the notes, their lengths, the clefs, keys and meters are read exactly as printed. Each page is read on its own
/// and checked; a page that is an image, uses a font the reader does not know, or fails the checks is left to the scan
/// server. Pure and deterministic.
/// </summary>
internal static class VectorReader
{
    /// <summary>The engine name pages read here carry in their provenance.</summary>
    public const string Engine = "vector";

    /// <summary>The reader's version: raised when it reads the same page differently.</summary>
    public const string Version = "6";

    /// <summary>The engine and version, as a scan's provenance names them ("homr 0.7.1").</summary>
    public const string EngineAndVersion = Engine + " " + Version;

    /// <summary>A page with more noteheads left unread than this share goes to the scan server.</summary>
    private const double MostHeadsLeftOut = 0.02;

    /// <summary>A page with more bars that do not add up than this share goes to the scan server.</summary>
    private const double MostBarsWrong = 0.1;

    /// <summary>A page with more of its bars in doubt than this share goes to the scan server: notes to check bar by bar are no notes read.</summary>
    private const double MostBarsDoubtful = 0.5;

    /// <summary>So many doubtful bars at least: a last page of a line or less with one or two of them is read, and they are looked at.</summary>
    private const int FewestDoubtful = 4;

    /// <summary>A page with no staves is an image when pictures cover at least this share of it; a logo or a figure among words is less.</summary>
    private const double LeastPictured = 0.5;

    private const double MillimetresInPoint = 25.4 / 72;

    /// <summary>Each page of the PDF, read or left to the scan server.</summary>
    /// <exception cref="ArgumentException">The bytes are not a PDF the reader can open.</exception>
    public static IReadOnlyList<VectorPageReading> Read(byte[] pdf)
    {
        ArgumentNullException.ThrowIfNull(pdf);
        using PigDocument document = Open(pdf);
        var state = new ReadingState();
        var pages = new List<VectorPageReading>();
        foreach (Page page in document.GetPages())
        {
            pages.Add(ReadPage(VectorPage.Read(document, page), state));
        }

        return pages;
    }

    /// <summary>The PDF open to read its pages.</summary>
    /// <exception cref="ArgumentException">The bytes are not a PDF the reader can open.</exception>
    internal static PigDocument Open(byte[] pdf)
    {
        try
        {
            return PigDocument.Open(pdf);
        }
        catch (Exception exception) when (exception is PdfDocumentFormatException or InvalidOperationException or ArgumentException or IndexOutOfRangeException)
        {
            throw new ArgumentException("The file is not a PDF that can be read.", nameof(pdf), exception);
        }
    }

    /// <summary>One page, from what it draws; the tests draw their own.</summary>
    internal static VectorPageReading ReadPage(VectorPage page, ReadingState state)
    {
        List<VectorSystem> systems = Staves.Find(page);
        if (systems.Count == 0)
        {
            return WithoutStaves(page);
        }

        DrawnMetronomeNotes.MoveToText(page, [.. systems.SelectMany(static system => system.Staves)]);
        if (page.UnknownMusicGlyphs > page.MusicGlyphs || page.Glyphs.Count(glyph => glyph.Glyph.IsNotehead()) == 0)
        {
            return Left(page, VectorPageReason.Font, "the music is printed in a font the reader does not know");
        }

        int staves = systems[0].Staves.Count;
        if (systems.Any(system => system.Staves.Count != staves))
        {
            return Left(page, VectorPageReason.Layout, "the systems have different numbers of staves");
        }

        (IReadOnlyList<VectorClef> Clefs, int Fifths, VectorMeter? Meter) opening = ([.. Enumerable.Range(0, staves).Select(state.ClefOf)], state.FifthsOf(0), state.Meter);
        var issues = new List<string>();
        List<VectorBar> bars = ReadSystems(page, systems, state, issues);
        int wrong = BarCheck.Check(bars, issues, state, systems[0].Space);
        int heads = page.Glyphs.Count(glyph => glyph.Glyph.IsNotehead());
        int notes = bars.Sum(bar => bar.Staves.Sum(events => events.Sum(item => item.Pitches.Count)));
        // A head two voices share is a note of each, and one head.
        int left = heads - bars.SelectMany(bar => bar.Staves.SelectMany(events => events.SelectMany(item => item.Heads))).Distinct(ReferenceEqualityComparer.Instance).Count();
        int[] doubtful = [.. Enumerable.Range(1, bars.Count).Where(bar => bars[bar - 1].Doubtful)];
        bool failed = left > MostHeadsLeftOut * heads || wrong > MostBarsWrong * bars.Count || bars.Count == 0
            || (doubtful.Length >= FewestDoubtful && doubtful.Length > MostBarsDoubtful * bars.Count);
        if (failed)
        {
            issues.Insert(0, $"{left} of {heads} noteheads were left out, {wrong} of {bars.Count} bars do not add up and {doubtful.Length} are in doubt");
        }

        return new(page.Number, failed ? VectorPageKind.Scan : VectorPageKind.Read, failed ? null : VectorMusicXml.Write(bars, staves, opening, PaperOf(page, systems)), notes, bars.Count, issues)
        {
            Staves = staves,
            Reason = failed ? VectorPageReason.Unsure : null,
            Doubtful = failed ? [] : doubtful,
        };
    }

    /// <summary>A page with no staves: a picture of one, music not told apart, or no music.</summary>
    private static VectorPageReading WithoutStaves(VectorPage page) =>
        page.Pictured >= LeastPictured ? Left(page, VectorPageReason.Image, "the page is an image")
        : page.UnknownMusicGlyphs > 0 || page.Glyphs.Any(glyph => glyph.Glyph.IsNotehead()) ? Left(page, VectorPageReason.Layout, "no staves were found")
        : new(page.Number, VectorPageKind.Blank, null, 0, 0, ["no staves were found"]);

    /// <summary>The page's paper, its notes reaching as far as the longest of its lines does.</summary>
    private static PrintedPaper PaperOf(VectorPage page, List<VectorSystem> systems)
    {
        VectorSystem longest = systems.MaxBy(static system => system.Right - system.Left)!;
        return new PrintedPaper(page.Width, page.Height, systems[0].Space, MillimetresInPoint)
        {
            Margins = (longest.Left, page.Width - longest.Right, systems[0].Staves[0].Top, page.Height - systems[^1].Staves[^1].Bottom),
        };
    }

    /// <summary>A page left to the scan server unread.</summary>
    private static VectorPageReading Left(VectorPage page, VectorPageReason reason, string issue) =>
        new(page.Number, VectorPageKind.Scan, null, 0, 0, [issue]) { Reason = reason };

    private static List<VectorBar> ReadSystems(VectorPage page, List<VectorSystem> systems, ReadingState state, List<string> issues)
    {
        double normal = page.Glyphs.Where(glyph => glyph.Glyph.IsNotehead()).GroupBy(glyph => Math.Round(glyph.Size, 1))
            .OrderByDescending(group => group.Count()).Select(group => group.Key).FirstOrDefault();
        Dictionary<VectorStaff, List<PlacedGlyph>> glyphs = StaffAssignment.ByStaff(page, systems);
        var bars = new List<VectorBar>();
        for (int index = 0; index < systems.Count; index++)
        {
            var reading = new SystemReading(page, systems[index], state, normal, [.. systems.SelectMany(system => system.Staves)]);
            List<VectorBar> read = reading.Read([.. systems[index].Staves.Select(staff => glyphs[staff])]);
            issues.AddRange(reading.Issues.Select(issue => $"system {index + 1}, {issue}"));
            foreach (VectorBar bar in read)
            {
                state.Meter = bar.Meter ?? state.Meter;
                bar.InForce = state.Meter;
                bars.Add(bar);
            }
        }

        return bars;
    }
}