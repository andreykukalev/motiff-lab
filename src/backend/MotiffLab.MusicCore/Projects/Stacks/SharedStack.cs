using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects.Stacks;

/// <summary>A piece and when the musician last put it on the stack, or took it off.</summary>
/// <param name="Id">The piece's project id.</param>
/// <param name="At">When, in milliseconds since 1970 by the server's clock (docs/stack-file.md, "Times").</param>
internal sealed record StackAction(string Id, long At)
{
    /// <summary>The fields a later version wrote with it, kept (0026 S6).</summary>
    public IReadOnlyList<UnknownField> Unknown { get; init; } = [];
}

/// <summary>
/// The musician's stack of pieces as it goes between their iPads (decision record 0054, docs/stack-file.md): not its
/// content alone but the last action on each piece, so the changes of two iPads come together and none is lost
/// (<see cref="StackMerge"/>). What an iPad shows of it (the piece open, the steps of undo) stays on that iPad.
/// </summary>
internal sealed record SharedStack
{
    public static readonly SharedStack None = new();

    /// <summary>The pieces on the stack in the musician's order, each once.</summary>
    public IReadOnlyList<StackAction> Pieces { get; init; } = [];

    /// <summary>The pieces taken off, the latest first, none of them on the stack: one entry a piece, so they never outgrow the library.</summary>
    public IReadOnlyList<StackAction> Removed { get; init; } = [];

    /// <summary>When the musician last changed the order of the pieces; 0 when they never did.</summary>
    public long Arranged { get; init; }

    /// <summary>The playlist the stack was taken from or saved as last; none for an empty stack.</summary>
    public string? Playlist { get; init; }

    /// <summary>When <see cref="Playlist"/> was last changed, to none too; 0 when never.</summary>
    public long Linked { get; init; }

    /// <summary>The top-level fields this build does not know, kept (0026 S6).</summary>
    public IReadOnlyList<UnknownField> Unknown { get; init; } = [];

    /// <summary>Set when a later build saved it: it is never merged nor written over.</summary>
    public NewerFile? Newer { get; init; }

    public bool IsReadOnly => Newer is not null;

    /// <summary>
    /// The stack by the rules: of all the actions on a piece the last one counts, a put before a removal of the same
    /// moment; a piece stands at its first place; an empty stack is no playlist's.
    /// </summary>
    public SharedStack Settled()
    {
        Dictionary<string, StackAction> put = Last(Pieces), removed = Last(Removed);
        List<StackAction> pieces = [.. Pieces.Select(static piece => piece.Id).Distinct(StringComparer.Ordinal).Select(id => put[id])
            .Where(piece => !removed.TryGetValue(piece.Id, out StackAction? off) || off.At <= piece.At)];
        HashSet<string> held = [.. pieces.Select(static piece => piece.Id)];
        return this with
        {
            Pieces = pieces,
            Removed = [.. removed.Values.Where(off => !held.Contains(off.Id))
                .OrderByDescending(static off => off.At).ThenBy(static off => off.Id, StringComparer.Ordinal)],
            Playlist = pieces.Count == 0 ? null : Playlist,
        };
    }

    /// <summary>The pieces known by an id they had before (<paramref name="current"/>: that id to the one now) under their id now.</summary>
    public SharedStack Rekeyed(IReadOnlyDictionary<string, string> current)
    {
        StackAction Now(StackAction action) => action with { Id = current.GetValueOrDefault(action.Id, action.Id) };
        return (this with { Pieces = [.. Pieces.Select(Now)], Removed = [.. Removed.Select(Now)] }).Settled();
    }

    /// <summary>The last action on each piece, with the fields a later version wrote with any of them.</summary>
    private static Dictionary<string, StackAction> Last(IEnumerable<StackAction> actions) =>
        actions.GroupBy(static action => action.Id, StringComparer.Ordinal).ToDictionary(
            static each => each.Key,
            static each => each.MaxBy(static action => action.At)! with { Unknown = each.FirstOrDefault(static action => action.Unknown.Count > 0)?.Unknown ?? [] },
            StringComparer.Ordinal);
}