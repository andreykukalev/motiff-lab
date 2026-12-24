namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>Signs that may be a key: naturals cancelling the one before, then sharps or flats in a key's order.</summary>
/// <param name="Direction">1 for sharps, -1 for flats, 0 for naturals alone.</param>
/// <param name="InPlace">How many of the signs, from the first, stand just where the key's would.</param>
internal sealed record KeySigns(List<PlacedGlyph> Naturals, List<PlacedGlyph> Signs, int Direction, int InPlace);

/// <summary>The key signatures and meters a staff prints, read from its accidental and digit glyphs.</summary>
internal static class Signatures
{
    private const string SharpOrder = "FCGDAEB";

    private const string FlatOrder = "BEADGCF";

    /// <summary>
    /// A key signature printed from <paramref name="start"/> on: a run of accidentals a space or so apart, the first close to
    /// the start, in the order sharps or flats are written (F C G D A E B, or B E A D G C F), naturals cancelling the old key
    /// before them. None of them touches a notehead, as a note's own accidental does. A third or later sign a step off its
    /// place still counts: Musicnotes prints the A flat of three flats on the B line. Null when no such run is there.
    /// </summary>
    public static KeySigns? Key(IEnumerable<PlacedGlyph> accidentals, IReadOnlyList<PlacedGlyph> heads, VectorStaff staff, VectorClef clef, double start)
    {
        double space = staff.Space;
        var run = new List<PlacedGlyph>();
        foreach (PlacedGlyph glyph in accidentals.Where(glyph => glyph.X > start - (0.2 * space) && glyph.Y > staff.Top - space && glyph.Y < staff.Bottom + space).OrderBy(glyph => glyph.X))
        {
            double previous = run.Count == 0 ? start : run[^1].Right;
            if (glyph.X - previous > (run.Count == 0 ? 5 : 1.2) * space || Touches(glyph, heads, space))
            {
                break;
            }

            run.Add(glyph);
        }

        List<PlacedGlyph> naturals = [.. run.TakeWhile(glyph => glyph.Glyph == MusicGlyph.AccidentalNatural)];
        MusicGlyph? kind = run.Skip(naturals.Count).Select(glyph => (MusicGlyph?)glyph.Glyph).FirstOrDefault();
        if (run.Count == 0 || kind is not (null or MusicGlyph.AccidentalSharp or MusicGlyph.AccidentalFlat))
        {
            return null;
        }

        if (kind is null)
        {
            return new KeySigns(naturals, [], 0, 0);
        }

        List<PlacedGlyph> signs = [.. run.Skip(naturals.Count).TakeWhile(glyph => glyph.Glyph == kind)];
        string order = kind == MusicGlyph.AccidentalSharp ? SharpOrder : FlatOrder;
        List<int> off = [.. signs.Zip(order).Select(pair => StepsOff(StepOf(pair.First, staff, clef), pair.Second))];
        int matched = off.TakeWhile((steps, index) => steps <= (index < 2 ? 0 : 1)).Count();
        return matched == 0 ? null
            : new KeySigns(naturals, [.. signs.Take(matched)], kind == MusicGlyph.AccidentalSharp ? 1 : -1, off.TakeWhile(steps => steps == 0).Count());
    }

    /// <summary>How many steps apart two step letters are, the shorter way round the octave.</summary>
    private static int StepsOff(char step, char expected)
    {
        int apart = Math.Abs(StaffPitch.Diatonic(step, 0) - StaffPitch.Diatonic(expected, 0));
        return Math.Min(apart, 7 - apart);
    }

    /// <summary>The step letter at a glyph's height under a clef.</summary>
    public static char StepOf(PlacedGlyph glyph, VectorStaff staff, VectorClef clef) =>
        StaffPitch.StepOf(clef.Reference + staff.StepsAbove(glyph.Y, clef.LineY(staff)));

    /// <summary>
    /// The meters a staff prints, each where it stands: a column of digits, the upper number above the lower one (each may
    /// have two digits), or a common or cut time sign.
    /// </summary>
    public static List<(double X, VectorMeter Meter)> Meters(IReadOnlyList<PlacedGlyph> glyphs, VectorStaff staff, double normalSize)
    {
        double space = staff.Space;
        var meters = new List<(double X, VectorMeter Meter)>();
        foreach (PlacedGlyph sign in glyphs.Where(glyph => glyph.Glyph is MusicGlyph.TimeSigCommon or MusicGlyph.TimeSigCut))
        {
            meters.Add((sign.X, sign.Glyph == MusicGlyph.TimeSigCommon ? new VectorMeter(4, 4) : new VectorMeter(2, 2)));
        }

        // Digits of a meter stand inside the staff at the music's size; a fingering or a tuplet number is smaller or outside.
        List<PlacedGlyph> digits = [.. glyphs.Where(glyph => glyph.Glyph.IsDigit() && glyph.Size > 0.85 * normalSize
            && glyph.Y >= staff.Top - (0.3 * space) && glyph.Y <= staff.Bottom + (0.3 * space)).OrderBy(glyph => glyph.X)];
        var column = new List<PlacedGlyph>();
        foreach (PlacedGlyph digit in digits)
        {
            if (column.Count > 0 && digit.X > column.Max(glyph => glyph.Right) + (0.3 * space))
            {
                AddMeter(meters, column, space);
                column = [];
            }

            column.Add(digit);
        }

        AddMeter(meters, column, space);
        return [.. meters.OrderBy(meter => meter.X)];
    }

    private static void AddMeter(List<(double X, VectorMeter Meter)> meters, List<PlacedGlyph> column, double space)
    {
        if (column.Count < 2)
        {
            return;
        }

        double top = column.Min(glyph => glyph.Y), bottom = column.Max(glyph => glyph.Y);
        if (bottom - top < 1.5 * space)
        {
            return;
        }

        int upper = Number(column.Where(glyph => glyph.Y - top < 0.5 * space));
        int lower = Number(column.Where(glyph => bottom - glyph.Y < 0.5 * space));
        if (upper > 0 && lower is 1 or 2 or 4 or 8 or 16 or 32)
        {
            meters.Add((column.Min(glyph => glyph.X), new VectorMeter(upper, lower)));
        }
    }

    private static int Number(IEnumerable<PlacedGlyph> digits) => digits.OrderBy(glyph => glyph.X).Aggregate(0, (number, glyph) => (number * 10) + glyph.Glyph.Digit());

    /// <summary>Whether an accidental stands just left of a notehead at its height, as a note's own accidental does.</summary>
    private static bool Touches(PlacedGlyph accidental, IReadOnlyList<PlacedGlyph> heads, double space) =>
        heads.Any(head => Math.Abs(head.Y - accidental.Y) < 0.3 * space && head.X - accidental.Right > -0.3 * space && head.X - accidental.Right < 0.6 * space);
}