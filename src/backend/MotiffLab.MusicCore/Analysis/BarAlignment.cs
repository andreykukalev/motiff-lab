namespace MotiffLab.MusicCore.Analysis;

/// <summary>Two bars one under the other, or one opposite nothing.</summary>
internal readonly record struct BarPair(PlacedBar? First, PlacedBar? Second);

/// <summary>
/// Which bar of one place stands under which of the other (canvas F-21, F-24): in order, the likest under each other, a bar
/// one place has more opposite nothing. Where what they hold does not say, they stand in order from the start.
/// </summary>
internal static class BarAlignment
{
    /// <summary>How alike two bars with the same notes are.</summary>
    public const int Alike = 1000;

    /// <summary>
    /// What a bar opposite nothing costs: one in each place is taken only where it brings more likeness than most of a
    /// bar, so a bar changed throughout still stands beside the one it was.
    /// </summary>
    private const int Alone = 350;

    /// <summary>The bars in pairs, by <paramref name="alike"/> from 0 to <see cref="Alike"/>. An upbeat stands only beside an upbeat.</summary>
    public static List<BarPair> Of(IReadOnlyList<PlacedBar> first, IReadOnlyList<PlacedBar> second, Func<PlacedBar, PlacedBar, int> alike)
    {
        (int n, int m) = (first.Count, second.Count);
        // The best of what is left from each two bars on; so equal choices leave the lone bars at the end.
        int[,] best = new int[n + 1, m + 1];
        int[,] pairs = new int[n, m];
        for (int i = n; i >= 0; i--)
        {
            for (int j = m; j >= 0; j--)
            {
                if (i == n || j == m)
                {
                    best[i, j] = -Alone * (n - i + m - j);
                    continue;
                }

                pairs[i, j] = first[i].Bar.Upbeat == second[j].Bar.Upbeat ? alike(first[i], second[j]) + best[i + 1, j + 1] : int.MinValue;
                best[i, j] = Math.Max(pairs[i, j], Math.Max(best[i + 1, j], best[i, j + 1]) - Alone);
            }
        }

        List<BarPair> lined = [];
        for ((int i, int j) = (0, 0); i < n || j < m;)
        {
            bool both = i < n && j < m;
            if (both && best[i, j] == pairs[i, j])
            {
                lined.Add(new(first[i++], second[j++]));
            }
            else if (j == m || (both && best[i, j] == best[i + 1, j] - Alone))
            {
                lined.Add(new(first[i++], null));
            }
            else
            {
                lined.Add(new(null, second[j++]));
            }
        }

        return lined;
    }
}