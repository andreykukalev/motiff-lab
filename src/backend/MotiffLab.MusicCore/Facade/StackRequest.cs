using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Projects.Stacks;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The stack of pieces on all the musician's iPads, on piece 0 (decision record 0054, docs/stack-file.md): this iPad's
/// stack, with the last action on each piece, made one with the copy online.
/// </summary>
internal static class StackRequest
{
    public static readonly FacadeCall<MusicCoreFacade>[] Calls =
    [
        new("stack.resolve", static (_, fields) => Resolve(fields)),
    ];

    /// <summary>
    /// {"here": {"pieces": [{"id", "at"}] in order, "removed": [{"id", "at"}], "arranged", "playlist" (or null), "linked"}, "online"?:
    /// the file online, "known": whether this iPad has synced its stack with this account, "now": the time by the server's clock,
    /// "pieces"?: [{"id", "formerIds"}], the library's re-keyed pieces} → {"stack": what to keep here, as "here", "file": what goes
    /// online, or null when the copy there says the same, "readOnly": true when a later build saved that copy: "stack" is then
    /// "here", and nothing is sent} (<see cref="StackMerge.Resolve"/>). Times are milliseconds since 1970.
    /// </summary>
    private static string Resolve(Request fields)
    {
        SharedStack here = StackFile.ReadContent(fields.Element("here") ?? throw FacadeException.BadRequest("The request needs \"here\"."));
        StackResolution resolved = StackMerge.Resolve(
            here, fields.Text("online") is { } online ? StackFile.Read(Encoding.UTF8.GetBytes(online)) : null,
            fields.Bool("known") ?? throw FacadeException.BadRequest("The request needs \"known\"."), fields.Long("now") ?? throw FacadeException.BadRequest("The request needs \"now\"."), PlaylistsRequest.Current(fields));
        return Answer.Write(json =>
        {
            json.WriteStartObject("stack");
            StackFile.WriteContent(json, resolved.Kept);
            json.WriteEndObject();
            json.WriteString("file", resolved.Upload ? Encoding.UTF8.GetString(StackFile.Write(resolved.Kept)) : null);
            json.WriteBoolean("readOnly", resolved.ReadOnly);
        });
    }
}