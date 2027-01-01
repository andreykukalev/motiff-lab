namespace MotiffLab.MusicCore.Projects.Stacks;

/// <summary>What an iPad's stack and the one online come to.</summary>
/// <param name="Kept">The stack to keep on this iPad.</param>
/// <param name="Upload">True when <paramref name="Kept"/> goes online: the copy there does not say the same.</param>
/// <param name="ReadOnly">True when a later build saved the copy online: this iPad's stack stays as it is, and nothing is sent.</param>
internal sealed record StackResolution(SharedStack Kept, bool Upload, bool ReadOnly);

/// <summary>
/// The stacks of two iPads made one (decision record 0054; the designer's behaviour, part 11, «Стопка на всех iPad»). Each
/// piece goes by the last action on it, wherever it was made; the order is the one changed last, and the pieces the other
/// side put since stand at the end. Two stacks that meet for the first time are united, as «Объединить» does: nothing leaves
/// either. Pure and deterministic; merging again what was merged changes nothing, so a pass cut short is only repeated.
/// </summary>
internal static class StackMerge
{
    /// <summary>A time further ahead of the server's clock than this is a wrong clock's.</summary>
    private static readonly TimeSpan s_ahead = TimeSpan.FromMinutes(1);

    /// <param name="here">This iPad's stack.</param>
    /// <param name="online">The copy online; null when there is none.</param>
    /// <param name="known">False when this iPad has not synced its stack with this account yet.</param>
    /// <param name="now">The time by the server's clock.</param>
    /// <param name="current">The pieces' ids now by the ids they had before (<see cref="SharedStack.Rekeyed"/>).</param>
    public static StackResolution Resolve(SharedStack here, SharedStack? online, bool known, DateTimeOffset now, IReadOnlyDictionary<string, string> current)
    {
        ArgumentNullException.ThrowIfNull(here);
        ArgumentNullException.ThrowIfNull(current);
        if (online is { IsReadOnly: true })
        {
            return new StackResolution(here, Upload: false, ReadOnly: true);
        }

        SharedStack mine = NoneAhead(here.Rekeyed(current), now), theirs = (online ?? SharedStack.None).Rekeyed(current);
        SharedStack kept = known ? Merged(mine, theirs) : United(mine, theirs, now);
        bool upload = online is null ? kept.Pieces.Count > 0 : !StackFile.Write(kept).AsSpan().SequenceEqual(StackFile.Write(online));
        return new StackResolution(kept, upload, ReadOnly: false);
    }

    /// <summary>The later action on each piece; the order changed later, the other's for one of the same moment.</summary>
    private static SharedStack Merged(SharedStack mine, SharedStack theirs)
    {
        (SharedStack first, SharedStack then) = IsLater(mine.Arranged, theirs.Arranged) ? (mine, theirs) : (theirs, mine);
        Dictionary<string, DateTimeOffset> putThen = then.Pieces.ToDictionary(static piece => piece.Id, static piece => piece.At, StringComparer.Ordinal);
        // A piece the other side put again later stands where that put it, at the end.
        IEnumerable<StackAction> standing = first.Pieces.Where(piece => !putThen.TryGetValue(piece.Id, out DateTimeOffset at) || at <= piece.At);
        SharedStack linked = IsLater(mine.Linked, theirs.Linked) ? mine : theirs;
        return (theirs with
        {
            Pieces = [.. standing, .. then.Pieces],
            Removed = [.. theirs.Removed, .. mine.Removed],
            Arranged = first.Arranged,
            Playlist = linked.Playlist,
            Linked = linked.Linked,
        }).Settled();
    }

    /// <summary>
    /// Two stacks that never met: the one online, and this iPad's pieces it does not hold at the end, put now. One taken off
    /// online stays too, as the musician still sees it here. A stack made of two is no playlist's.
    /// </summary>
    private static SharedStack United(SharedStack mine, SharedStack theirs, DateTimeOffset now)
    {
        HashSet<string> there = [.. theirs.Pieces.Select(static piece => piece.Id)];
        List<StackAction> own = [.. mine.Pieces.Where(piece => !there.Contains(piece.Id))
            .Select(piece => piece with { At = After(now, theirs.Removed.FirstOrDefault(off => off.Id == piece.Id)?.At) })];
        if (own.Count == 0)
        {
            return theirs;
        }

        string? playlist = there.Count == 0 || mine.Playlist == theirs.Playlist ? mine.Playlist : null;
        return (theirs with
        {
            Pieces = [.. theirs.Pieces, .. own],
            Playlist = playlist,
            Linked = playlist == theirs.Playlist ? theirs.Linked : After(now, theirs.Linked),
        }).Settled();
    }

    /// <summary>This iPad's stack with the times its clock set ahead brought back to now, so they do not outdo every later action.</summary>
    private static SharedStack NoneAhead(SharedStack stack, DateTimeOffset now)
    {
        DateTimeOffset limit = now + s_ahead;
        StackAction Held(StackAction action) => action.At > limit ? action with { At = now } : action;
        return stack with
        {
            Pieces = [.. stack.Pieces.Select(Held)],
            Removed = [.. stack.Removed.Select(Held)],
            Arranged = stack.Arranged > limit ? now : stack.Arranged,
            Linked = stack.Linked > limit ? now : stack.Linked,
        };
    }

    private static bool IsLater(DateTimeOffset? one, DateTimeOffset? other) => one is { } at && (other is null || at > other);

    /// <summary>Now, or just after <paramref name="seen"/> when that is not before it.</summary>
    private static DateTimeOffset After(DateTimeOffset now, DateTimeOffset? seen) => seen >= now ? seen.Value.AddMilliseconds(1) : now;
}