using MotiffLab.MusicCore.Projects.Stacks;

namespace MotiffLab.MusicCore.Tests.Projects.Stacks;

/// <summary>
/// An iPad with a stack of its own, as the app keeps it (docs/stack-file.md, "On the iPad"): each change of the musician is
/// written down as the actions it is, and a sync takes the copy online, merges and sends.
/// </summary>
internal sealed class Ipad(params string[] pieces)
{
    /// <summary>The stack file online, one for all the iPads; null while there is none.</summary>
    internal sealed class Server
    {
        public byte[]? File { get; set; }

        public int Saves { get; set; }

        public SharedStack Stack => File is null ? SharedStack.None : StackFile.Read(File);
    }

    private bool _known;

    public SharedStack Stack { get; private set; } = new() { Pieces = [.. pieces.Select(static id => new StackAction(id, DateTimeOffset.UnixEpoch))] };

    public IEnumerable<string> Ids => Stack.Pieces.Select(static piece => piece.Id);

    /// <summary>A minute of the day the tests happen on.</summary>
    public static DateTimeOffset At(int minute) => new DateTimeOffset(2027, 1, 2, 10, 0, 0, TimeSpan.Zero).AddMinutes(minute);

    /// <summary>The musician's change: the pieces that lie on the stack after it, in order.</summary>
    public void Change(int minute, params string[] after)
    {
        string[] before = [.. Ids];
        string[] came = [.. after.Except(before)], left = [.. before.Except(after)], stayed = [.. before.Intersect(after)];
        bool arranged = !after.SequenceEqual([.. stayed, .. came]);
        Dictionary<string, StackAction> was = Stack.Pieces.ToDictionary(static piece => piece.Id);
        Stack = (Stack with
        {
            Pieces = [.. after.Select(id => was.GetValueOrDefault(id, new StackAction(id, At(minute))))],
            Removed = [.. Stack.Removed, .. left.Select(id => new StackAction(id, At(minute)))],
            Arranged = arranged ? At(minute) : Stack.Arranged,
        }).Settled();
    }

    public void Link(int minute, string? playlist) => Stack = Stack with { Playlist = playlist, Linked = At(minute) };

    public void Sync(Server server, int minute)
    {
        StackResolution resolved = StackMerge.Resolve(Stack, server.File is null ? null : server.Stack, _known, At(minute), new Dictionary<string, string>());
        Stack = resolved.Kept;
        _known = true;
        if (resolved.Upload)
        {
            server.File = StackFile.Write(resolved.Kept);
            server.Saves++;
        }
    }
}