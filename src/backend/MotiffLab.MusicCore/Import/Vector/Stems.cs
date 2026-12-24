namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>Which stem each notehead of a staff hangs on; a head two voices share hangs on the stem of each.</summary>
internal sealed class Stems(VectorPage page, VectorStaff staff, IReadOnlyList<double> barLines, double normalSize)
{
    private readonly double _space = staff.Space;

    /// <summary>The heads on each stem, and the heads that have none.</summary>
    public (Dictionary<Stroke, List<PlacedGlyph>> OnStem, List<PlacedGlyph> Without) Join(IReadOnlyList<PlacedGlyph> heads)
    {
        var onStem = new Dictionary<Stroke, List<PlacedGlyph>>();
        var without = new List<PlacedGlyph>();
        foreach (PlacedGlyph head in heads)
        {
            Stroke[] stems = StemsOf(head, heads);
            if (stems.Length == 0)
            {
                without.Add(head);
            }

            foreach (Stroke stem in stems)
            {
                onStem.TryAdd(stem, []);
                onStem[stem].Add(head);
            }
        }

        return (onStem, without);
    }

    /// <summary>
    /// The stem of a head: one that ends at it, up from its right edge or down from its left, before the nearest that passes
    /// it, as two voices' heads in unison may stand side by side with both stems between them. Where one stem goes up from
    /// its right edge and another down from its left, two voices meet in unison: one head printed for both hangs on both, and
    /// of two heads printed in one place each voice has one.
    /// </summary>
    private Stroke[] StemsOf(PlacedGlyph head, IReadOnlyList<PlacedGlyph> heads)
    {
        Stroke[] near = [.. page.Vertical.Where(line => Gap(line, head) < 0.35 * _space && line.Y1 - line.Y0 > 1.5 * _space * Math.Min(1, head.Size / normalSize)
                && head.Y >= line.Y0 - (0.6 * _space) && head.Y <= line.Y1 + (0.6 * _space)
                && !barLines.Any(x => Math.Abs(x - line.X0) < 0.3 * _space && line.Y1 - line.Y0 > 3.5 * _space))
            .OrderBy(line => Gap(line, head))];
        Stroke[] up = [.. near.Where(line => Math.Abs(line.X0 - head.Right) < 0.2 * _space && Math.Abs(line.Y1 - head.Y) < 0.5 * _space).Take(1)];
        Stroke[] down = [.. near.Where(line => Math.Abs(line.X0 - head.X) < 0.2 * _space && Math.Abs(line.Y0 - head.Y) < 0.5 * _space).Take(1)];
        if (up.Length == 0 || down.Length == 0)
        {
            return [.. up.Concat(down).Concat(near).Take(1)];
        }

        PlacedGlyph[] together = [.. heads.Where(other => other.IsAt(head, 0.2 * _space))];
        return together.Length == 1 ? [.. up, .. down] : ReferenceEquals(together[0], head) ? up : down;
    }

    private static double Gap(Stroke line, PlacedGlyph head) => Math.Min(Math.Abs(line.X0 - head.X), Math.Abs(line.X0 - head.Right));
}