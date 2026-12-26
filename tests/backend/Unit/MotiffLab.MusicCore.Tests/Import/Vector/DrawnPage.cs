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

    /// <summary>A page of one staff with two bars, their lines at 170 and 300.</summary>
    public static DrawnPage TwoBars()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(170, 300);
        return page;
    }

    /// <summary>A page of one bar with rests from its second beat on.</summary>
    public static DrawnPage WithRests()
    {
        var page = new DrawnPage(right: 340);
        page.BarLine(340);
        page.Glyph(MusicGlyph.RestQuarter, 180, 4);
        page.Glyph(MusicGlyph.RestHalf, 240, 4);
        return page;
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

    /// <summary>Notes under one beam, or more, all stems reaching one height.</summary>
    public void Beamed(double x, double apart, int[] steps, bool up = true, int beams = 1, int staff = 0, double size = 1)
    {
        double tip = up ? steps.Max() + 7 : steps.Min() - 7;
        Stroke[] stems = [.. steps.Select((step, index) => Note(x + (index * apart), up, [step], staff: staff, size: size, tip: tip))];
        for (int beam = 0; beam < beams; beam++)
        {
            double y = Y(tip, staff) + (beam * 0.75 * Space * (up ? 1 : -1));
            Page.Quads.Add(new Quad(stems[0].X0, stems[^1].X0, y - (0.25 * Space), y + (0.25 * Space), y - (0.25 * Space), y + (0.25 * Space)));
        }
    }

    public void Quarters(double x, double apart, int[] steps, int staff = 0)
    {
        for (int index = 0; index < steps.Length; index++)
        {
            Note(x + (index * apart), up: true, [steps[index]], staff: staff);
        }
    }

    public void Whole(double x, int step, int staff = 0) => Glyph(MusicGlyph.NoteheadWhole, x, step, staff);

    /// <summary>A tie or a slur whose two ends stand at one height; <paramref name="rise"/> is how far it bows, in spaces.</summary>
    public void Curve(double left, double right, double step, int staff = 0, double rise = 0.6) =>
        Page.Curves.Add(new Curve(left, right, Y(step, staff), Y(step, staff) + (rise * Space), Y(step, staff), rise * Space));

    /// <summary>A figure printed in a text font, its middle at a height.</summary>
    public void Figure(string digits, double x, double step, string font = "Times", int staff = 0, bool octaveSign = false)
    {
        for (int index = 0; index < digits.Length; index++)
        {
            Page.Numbers.Add(new PlacedNumber(digits[index] - '0', x + (index * 4), x + (index * 4) + 4, Y(step, staff) + (0.35 * 8), 8, font, octaveSign));
        }
    }

    /// <summary>A line of words printed in a text font, its digits among the page's numbers as a page keeps them.</summary>
    public void Words(string words, double x, double step)
    {
        for (int index = 0; index < words.Length; index++)
        {
            double at = x + (index * 4);
            if (char.IsAsciiDigit(words[index]))
            {
                Page.Numbers.Add(new PlacedNumber(words[index] - '0', at, at + 4, Y(step), 8, "Times"));
            }
            else if (words[index] != ' ')
            {
                Page.Text.Add(new PlacedLetter(words[index], at, Y(step), 8, at + 4));
            }
        }
    }

    /// <summary>
    /// An octave line: its 8, the letters after it and its dashes, up to <paramref name="to"/>; <paramref name="hook"/> is
    /// where the hook at its end points, 1 down and -1 up, 0 for none.
    /// </summary>
    public void OctaveLine(string letters, double from, double to, double step, int staff = 0, int hook = 0)
    {
        Figure("8", from, step, staff: staff, octaveSign: letters.Length == 0);
        Page.Text.AddRange(letters.Select((letter, index) => new PlacedLetter(letter, from + 4 + (index * 3), Y(step, staff))));
        for (double x = from + 14; x < to; x += 6)
        {
            Page.Horizontal.Add(new Stroke(x, Y(step, staff), x + 3, Y(step, staff)));
        }

        if (hook != 0)
        {
            double end = Page.Horizontal[^1].X1, y = Y(step, staff);
            Page.Vertical.Add(new Stroke(end, Math.Min(y, y + (hook * 0.8 * Space)), end, Math.Max(y, y + (hook * 0.8 * Space))));
        }
    }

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