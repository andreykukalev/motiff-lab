using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File.Legacy;

/// <summary>
/// The phrasing of a file before version 25, when the app found the phrases itself and the musician changed its
/// boundaries at three levels (decision record 0043, which takes the found phrases away): "phrases" held {added, removed}
/// with the same in "short" and "sentences" (version 12) and the phrase anchors (version 18), which an idea and a resume
/// point named in "anchor". Read into the musician's own phrases:
/// <list type="bullet">
/// <item>a boundary the musician set or moved at the phrase level ("added"; a boundary moved is one taken away and one set), and a phrase boundary they ended a sentence at, is a phrase boundary of their own;</item>
/// <item>a cut they set at the short level inside one of those phrases divides it into parts;</item>
/// <item>the found boundaries, and so the ones taken away, are gone, and the anchors with them: an idea and a resume point keep their own passage.</item>
/// </list>
/// What the file held is kept beside them as it was ("before25": its "phrases", and the anchor each idea and resume point
/// named), for a way back; nothing reads it.
/// </summary>
internal static class PhrasesBefore25
{
    private const string What = "phrase boundaries";

    /// <summary>The project with the phrases of <paramref name="work"/>, a workspace before version 25, read as the musician's own, and what it held kept.</summary>
    internal static Project Migrated(Project project, JsonElement work, int version)
    {
        if (version < 5)
        {
            return project;
        }

        JsonElement phrases = Property(work, "phrases", JsonValueKind.Object);
        Tick[] ends = [.. Ticks(phrases, "added"), .. Level(phrases, "sentences", version)];
        Tick last = ends.Length > 0 ? ends.Max() : Tick.Zero;
        IEnumerable<Tick> cuts = Level(phrases, "short", version).Where(cut => cut < last && !ends.Contains(cut));
        Ticks(phrases, "removed");
        return project with
        {
            Phrases = OwnPhrases.Of(OwnPhrases.InRow(ends), cuts, [], [], null),
            PhrasesBefore25 = Kept(work, phrases),
        };
    }

    /// <summary>The boundaries set at the Short or the Sentence level (version 12); none when the file has none.</summary>
    private static Tick[] Level(JsonElement phrases, string name, int version) =>
        version >= 12 && phrases.TryGetProperty(name, out JsonElement level) && level.ValueKind == JsonValueKind.Object ? Ticks(level, "added") : [];

    /// <summary>The ticks of a list of boundaries as those versions wrote it: after the piece's start, each once, in time order.</summary>
    private static Tick[] Ticks(JsonElement phrases, string name)
    {
        Tick[] ticks = [.. Property(phrases, name, JsonValueKind.Array)
            .EnumerateArray()
            .Select(tick => tick.ValueKind == JsonValueKind.Number && tick.TryGetInt64(out long value) && value > 0 ? new Tick(value) : throw Damaged(What))];
        return ticks.Distinct().Order().SequenceEqual(ticks) ? ticks : throw Damaged(What);
    }

    /// <summary>
    /// What the file held, {"phrases": its phrases as they were, "anchored": {"observations": {id: anchor}, "resumePoints":
    /// {id: anchor}}}; null when the musician had changed no boundary and nothing named an anchor, so there is nothing to go back to.
    /// </summary>
    private static string? Kept(JsonElement work, JsonElement phrases)
    {
        (string List, (string Id, string Anchor)[] Named)[] anchored = [.. new[] { "observations", "resumePoints" }.Select(list => (list, Anchored(work, list)))];
        bool changed = phrases.EnumerateObject().Any(static field => field.Value.ValueKind == JsonValueKind.Array
            ? field.Value.GetArrayLength() > 0
            : field.Value.ValueKind == JsonValueKind.Object && field.Value.EnumerateObject().Any(static inner => inner.Value.ValueKind == JsonValueKind.Array && inner.Value.GetArrayLength() > 0));
        if (!changed && anchored.All(static list => list.Named.Length == 0))
        {
            return null;
        }

        using var stream = new MemoryStream();
        using (var json = new Utf8JsonWriter(stream))
        {
            json.WriteStartObject();
            json.WritePropertyName("phrases");
            phrases.WriteTo(json);
            json.WriteStartObject("anchored");
            foreach ((string list, (string Id, string Anchor)[] named) in anchored)
            {
                json.WriteStartObject(list);
                foreach ((string id, string anchor) in named)
                {
                    json.WriteString(id, anchor);
                }

                json.WriteEndObject();
            }

            json.WriteEndObject();
            json.WriteEndObject();
        }

        return Encoding.UTF8.GetString(stream.ToArray());
    }

    /// <summary>The entries of a list of the workspace that named a phrase anchor, each id once, with the anchor.</summary>
    private static (string Id, string Anchor)[] Anchored(JsonElement work, string list) =>
        work.TryGetProperty(list, out JsonElement entries) && entries.ValueKind == JsonValueKind.Array
            ? [.. entries.EnumerateArray()
                .Where(static entry => entry.ValueKind == JsonValueKind.Object
                    && entry.TryGetProperty("id", out JsonElement id) && id.ValueKind == JsonValueKind.String
                    && entry.TryGetProperty("anchor", out JsonElement anchor) && anchor.ValueKind == JsonValueKind.String)
                .Select(static entry => (entry.GetProperty("id").GetString()!, entry.GetProperty("anchor").GetString()!))
                .DistinctBy(static entry => entry.Item1)]
            : [];
}