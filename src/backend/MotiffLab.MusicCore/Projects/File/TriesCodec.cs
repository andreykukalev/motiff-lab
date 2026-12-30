using System.Text.Json;
using System.Text.Json.Nodes;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// "tries" of the workspace since version 28 (docs/project-file.md, "Version 28"): the trials left standing in the piece,
/// each at its {onset, duration}, kept whole (<see cref="PlaceTrial"/>); left out while there is none.
/// </summary>
internal static class TriesCodec
{
    internal const string TriesList = "tries";

    internal static void WriteTries(Utf8JsonWriter json, Project project)
    {
        if (project.Tries.Count == 0)
        {
            return;
        }

        json.WriteStartArray(TriesList);
        foreach (PlaceTrial trial in project.Tries)
        {
            using var kept = JsonDocument.Parse(trial.Raw);
            kept.RootElement.WriteTo(json);
        }

        json.WriteEndArray();
    }

    /// <summary>The trials <paramref name="work"/> holds, in time order; one with no place, or over another, is damage.</summary>
    internal static Project WithTriesIn(this Project project, JsonElement work, int version)
    {
        if (version < ProjectFile.PhrasesWithGaps || !work.TryGetProperty(TriesList, out _))
        {
            return project;
        }

        PlaceTrial[] tries = [.. Elements(Property(work, TriesList, JsonValueKind.Array), TriesList)
            .Select(static trial => new PlaceTrial(SpanCodec.ReadSpan(Expected(trial, TriesList), TriesList), JsonNode.Parse(trial.GetRawText())!.ToJsonString()))
            .OrderBy(static trial => trial.Span.Onset)];
        return tries.Zip(tries.Skip(1)).Any(static pair => pair.First.Span.Overlaps(pair.Second.Span)) ? throw Damaged(TriesList) : project with { Tries = tries };
    }
}
