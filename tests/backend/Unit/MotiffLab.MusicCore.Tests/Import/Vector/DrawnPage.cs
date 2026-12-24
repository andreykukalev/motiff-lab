using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>
/// A page of music drawn for a test, glyph by glyph and stroke by stroke, as a notation program prints one: staves five
/// points a space, the first from y 100, every staff treble but the second, which is bass. Heights are steps above a staff's
/// bottom line (0 is E4 in treble, G2 in bass).
/// </summary>
internal sealed class DrawnPage
{
    public const double Space = 5;

    private const double Left = 40, HeadWidth = 6, StemLength = 3.5 * Space, Size = 4 * Space;

    private readonly int _staves;

    private readonly double _right;

    private int _system;

    public DrawnPage(double right, int staves = 1)
    {
        (_right, _staves) = (right, staves);
        System();
    }

    public VectorPage Page { get; } = new() { Number = 1, Width = 595, Height = 842, MusicGlyphs = 1 };

    /// <summary>Starts the page's first system, or the next one under it.</summary>
    public void System()
    {
        _system = Page.Horizontal.Count == 0 ? 0 : _system + 1;
        for (int staff = 0; staff < _staves; staff++)
        {
            Page.Horizontal.AddRange(Enumerable.Range(0, 5).Select(line => new Stroke(Left, Y(8 - (2 * line), staff), _right, Y(8 - (2 * line), staff))));
        }

        BarLine(Left);
    }

    /// <summary>The y of a height on a staff of the system being drawn.</summary>
    public double Y(double step, int staff = 0) => 120 + (_system * 200) + (staff * 80) - (step * Space / 2);

    public void BarLine(params double[] at) => Page.Vertical.AddRange(at.Select(x => new Stroke(x, Y(8), x, Y(0, _staves - 1))));

    public PlacedGlyph Glyph(MusicGlyph glyph, double x, double step, int staff = 0, double size = 1)
    {
        double width = glyph == MusicGlyph.AugmentationDot ? 0.4 * Space : glyph.IsAccidental() ? 0.9 * Space : HeadWidth;
        var placed = new PlacedGlyph(glyph, x, Y(step, staff), size * Size, x + (size * width));
        Page.Glyphs.Add(placed);
        return placed;
    }

    /// <summary>A note or chord on one stem; <paramref name="tip"/> is the height its stem reaches, 3.5 spaces from the heads by default.</summary>
    /// <returns>Its stem.</returns>
    public Stroke Note(double x, bool up, int[] steps, MusicGlyph head = MusicGlyph.NoteheadBlack, int staff = 0, double size = 1, double? tip = null)
    {
        foreach (int step in steps)
        {
            Glyph(head, x, step, staff, size);
        }

        double end = tip is { } reached ? Y(reached, staff) : up ? Y(steps.Max(), staff) - (size * StemLength) : Y(steps.Min(), staff) + (size * StemLength);
        double at = up ? x + (size * HeadWidth) : x;
        Stroke stem = up ? new(at, end, at, Y(steps.Min(), staff)) : new(at, Y(steps.Max(), staff), at, end);
        Page.Vertical.Add(stem);
        return stem;
    }

    public void Quarters(double x, double apart, int[] steps, int staff = 0)
    {
        for (int index = 0; index < steps.Length; index++)
        {
            Note(x + (index * apart), up: true, [steps[index]], staff: staff);
        }
    }

    public void Whole(double x, int step, int staff = 0) => Glyph(MusicGlyph.NoteheadWhole, x, step, staff);

    public VectorPageReading Read() => VectorReader.ReadPage(Page, new ReadingState());

    /// <summary>The page read as a piece, as the app opens it.</summary>
    public ImportedPiece Piece()
    {
        VectorPageReading read = Read();
        Assert.Equal(VectorPageKind.Read, read.Kind);
        return PieceImporter.Import("scan.musicxml", ScanJoin.Join([read.MusicXml!])).Piece!;
    }

    /// <summary>The notes of the piece read: "onset:pitch/length", in ticks, in order, the lowest of a chord first.</summary>
    public string Notes() => string.Join(" ", Piece().Notes.OrderBy(note => note.Span.Onset).ThenBy(note => note.Pitch.MidiNumber).ThenBy(note => note.Span.Duration)
        .Select(note => $"{note.Span.Onset.Value}:{note.Pitch}/{note.Span.Duration}"));
}