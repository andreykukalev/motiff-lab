namespace MotiffLab.MusicCore.Projects;

/// <summary>The three-way merge of a list both copies key the same way (0026 S4): the path memory, the labels, the musician's own reading; what one on both sides becomes, and whether that is a conflict, is the caller's.</summary>
internal static class ThreeWay
{
    /// <summary>
    /// Two copies' entities merged against <paramref name="was"/>, those both last agreed on (empty: none kept, a union):
    /// one on a single side comes in, unless it was in the base as it is and the other side dropped it; one on both is
    /// what <paramref name="both"/> makes of mine, theirs and the base's.
    /// </summary>
    public static List<T> Merged<TKey, T>(Dictionary<TKey, T> ours, Dictionary<TKey, T> other, Dictionary<TKey, T> was, Func<T, T, T?, T> both)
        where TKey : notnull
        where T : class
    {
        List<T> merged = [];
        foreach (TKey key in ours.Keys.Union(other.Keys))
        {
            T? old = was.GetValueOrDefault(key);
            T? kept = (ours.GetValueOrDefault(key), other.GetValueOrDefault(key)) switch
            {
                ({ } a, { } b) => both(a, b, old),
                ({ } a, null) => a.Equals(old) ? null : a,
                (null, { } b) => b.Equals(old) ? null : b,
                _ => null,
            };
            if (kept is not null)
            {
                merged.Add(kept);
            }
        }

        return merged;
    }
}