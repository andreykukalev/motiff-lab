namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// How a page draws its slurs: where the curves that run from one note to another of a different pitch start and end over
/// their heads. A program places its ties elsewhere, if only by a little, so a curve between two notes of one pitch that
/// stands as these do may be a slur too.
/// </summary>
internal sealed class SlurStyle(VectorPage page)
{
    private readonly List<(double Start, double End)> _slurs = Of(page);

    /// <summary>Whether a curve stands over the two heads of the tie it was read as just as a slur of the page stands over its own.</summary>
    public bool Draws(Curve curve, Tie tie) => tie is { From: { } from, To: { } to }
        && _slurs.Exists(slur => Math.Abs(slur.Start - Along(from, curve.Left)) < 0.01 && Math.Abs(slur.End - Along(to, curve.Right)) < 0.01);

    private static List<(double Start, double End)> Of(VectorPage page)
    {
        List<PlacedGlyph> heads = [.. page.Glyphs.Where(glyph => glyph.Glyph.IsNotehead())];
        var slurs = new List<(double Start, double End)>();
        foreach (Curve curve in page.Curves)
        {
            List<PlacedGlyph> starts = By(curve, curve.Left), ends = By(curve, curve.Right);
            if (starts.Count > 0 && ends.Count > 0 && !starts.Exists(from => ends.Exists(to => Math.Abs(from.Y - to.Y) < 0.2 * (from.Right - from.X))))
            {
                slurs.Add((Nearest(starts, curve.Left), Nearest(ends, curve.Right)));
            }
        }

        return slurs;

        List<PlacedGlyph> By(Curve curve, double end) => [.. heads.Where(head => Math.Abs(Along(head, end)) < 1.1
            && head.Y > curve.Top - (1.5 * (head.Right - head.X)) && head.Y < curve.Bottom + (1.5 * (head.Right - head.X)))];
    }

    private static double Nearest(List<PlacedGlyph> heads, double x) => heads.Select(head => Along(head, x)).MinBy(Math.Abs);

    /// <summary>Where a point stands along a notehead: 0 at its middle, a half at its right edge.</summary>
    private static double Along(PlacedGlyph head, double x) => (x - ((head.X + head.Right) / 2)) / (head.Right - head.X);
}