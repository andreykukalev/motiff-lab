namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// How a page draws its slurs: where the curves that run from one note to another of a different pitch start and end over
/// their heads. A program places its ties elsewhere, if only by a little, so a curve between two notes of one pitch that
/// stands as these do may be a slur too.
/// </summary>
internal sealed class SlurStyle(VectorPage page)
{
    private readonly List<(End Start, End End)> _slurs = Of(page);

    /// <summary>Whether a curve stands over the two heads of the tie it was read as just as a slur of the page stands over its own.</summary>
    public bool Draws(Curve curve, Tie tie) => tie is { From: { } from, To: { } to }
        && _slurs.Exists(slur => new End(from, curve.Left).IsLike(slur.Start) && new End(to, curve.Right).IsLike(slur.End));

    private static List<(End Start, End End)> Of(VectorPage page)
    {
        List<PlacedGlyph> heads = [.. page.Glyphs.Where(glyph => glyph.Glyph.IsNotehead())];
        var slurs = new List<(End Start, End End)>();
        foreach (Curve curve in page.Curves)
        {
            List<End> starts = By(curve, curve.Left), ends = By(curve, curve.Right);
            if (starts.Count > 0 && ends.Count > 0 && !WithNeighbours(starts).Exists(from => WithNeighbours(ends).Exists(to => Math.Abs(from.Y - to.Y) < 0.2 * Width(from))))
            {
                slurs.Add((starts.MinBy(end => Math.Abs(end.FromMiddle))!, ends.MinBy(end => Math.Abs(end.FromMiddle))!));
            }
        }

        return slurs;

        List<End> By(Curve curve, double x) => [.. heads.Where(head => head.Y > curve.Top - (1.5 * Width(head)) && head.Y < curve.Bottom + (1.5 * Width(head)))
            .Select(head => new End(head, x)).Where(end => Math.Abs(end.FromMiddle) < 1.1 * Width(end.Head))];

        // A second's other head stands aside in its chord, too far from the end of a tie of its own that starts in line with the chord's others.
        List<PlacedGlyph> WithNeighbours(List<End> ends) => [.. heads.Where(head => ends.Exists(end =>
            Math.Abs(head.X - end.Head.X) < 1.3 * Width(head) && Math.Abs(head.Y - end.Head.Y) < 3 * Width(head)))];
    }

    private static double Width(PlacedGlyph head) => head.Right - head.X;

    /// <summary>Where an end of a curve stands by a notehead.</summary>
    private sealed record End(PlacedGlyph Head, double X)
    {
        public double FromMiddle => X - ((Head.X + Head.Right) / 2);

        /// <summary>
        /// Whether another end stands by its head alike: as far from its left edge, its middle or its right edge, since a
        /// program measures from one of them and a half note's head is wider than a crotchet's. One that stands at the middle
        /// is measured from there: from the edges of a wider head, MuseScore's tie between whole notes stands as far.
        /// </summary>
        public bool IsLike(End other)
        {
            double within = 0.01 * Width(Head);
            return Math.Abs(FromMiddle - other.FromMiddle) < within
                || (Math.Abs(other.FromMiddle) > within
                    && (Math.Abs(X - Head.X - other.X + other.Head.X) < within || Math.Abs(X - Head.Right - other.X + other.Head.Right) < within));
        }
    }
}