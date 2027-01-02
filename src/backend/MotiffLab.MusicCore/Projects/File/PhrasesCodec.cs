using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.UnknownEntities;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// "phrases" of the workspace since version 25 (decision record 0043): the musician's own phrases and their parts.
/// "spans" (version 28, decision record 0048), [{onset, duration}] in time order, none over another, says where each
/// phrase lies, so music may lie between two that neither holds; "toEnd": true, only while the last phrase was closed at
/// the piece's end, goes on to it wherever it is now; "cuts" are the parts' boundaries, ticks after the piece's start in
/// time order; "names" and "partNames" hold {at, name} by the tick a phrase or part starts at; "remembered", the tick the
/// phrase or part the musician stopped at starts at, while there is one; and "before25", the phrasing of an earlier file
/// kept for a way back (<see cref="Legacy.PhrasesBefore25"/>), while the piece had any. A part's boundary or a name that no
/// phrase holds, as a merge of two copies can leave, is kept as it is and read as nothing (<see cref="OwnPhrases"/>).
/// Versions 25 to 27 had "ends", where each phrase of a row from the piece's start ends, in the place of "spans".
/// </summary>
internal static class PhrasesCodec
{
    private const string What = "phrases";

    internal static void WritePhrases(Utf8JsonWriter json, Project project)
    {
        if (project.IsReadOnly && project.UnknownFieldsAt(ProjectFile.PhrasesPath) is { Count: > 0 } kept)
        {
            WriteUnknownFields(json, kept);
            return;
        }

        Write(json, project.Phrases, project.PhrasesBefore25);
    }

    /// <param name="before25">The phrasing of an earlier file kept for a way back, as JSON.</param>
    internal static void Write(Utf8JsonWriter json, OwnPhrases phrases, string? before25 = null)
    {
        json.WriteStartObject("phrases");
        json.WriteStartArray("spans");
        foreach (TickSpan span in phrases.Spans)
        {
            json.WriteStartObject();
            SpanCodec.WriteSpan(json, span);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        if (phrases.ToEnd)
        {
            json.WriteBoolean("toEnd", true);
        }

        JsonWrite.Numbers(json, "cuts", phrases.Cuts.Select(static tick => tick.Value));
        WriteNames(json, "names", phrases.Names);
        WriteNames(json, "partNames", phrases.PartNames);
        if (phrases.Remembered is { } remembered)
        {
            json.WriteNumber("remembered", remembered.Value);
        }

        if (before25 is not null)
        {
            json.WritePropertyName("before25");
            using var copy = JsonDocument.Parse(before25);
            copy.RootElement.WriteTo(json);
        }

        json.WriteEndObject();
    }

    private static void WriteNames(Utf8JsonWriter json, string list, IReadOnlyList<PhraseName> names)
    {
        json.WriteStartArray(list);
        foreach (PhraseName name in names)
        {
            json.WriteStartObject();
            json.WriteNumber("at", name.At.Value);
            json.WriteString("name", name.Name);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// The project with the phrases <paramref name="work"/> holds: its own since version 25; of an earlier version, the
    /// boundaries the musician set, the found ones gone, with what the file held kept beside them
    /// (<see cref="Legacy.PhrasesBefore25.Migrated"/>).
    /// </summary>
    internal static Project WithPhrasesIn(this Project project, JsonElement work, int version, Unknowns unknowns)
    {
        if (version < 25)
        {
            return Legacy.PhrasesBefore25.Migrated(project, work, version);
        }

        JsonElement phrases = Property(work, "phrases", JsonValueKind.Object);
        OwnPhrases own = Read(phrases, version);
        if (version > ProjectFile.Newest)
        {
            unknowns.Fields[ProjectFile.PhrasesPath] = [new UnknownField(What, phrases.GetRawText())];
        }

        return project with
        {
            Phrases = own,
            PhrasesBefore25 = phrases.TryGetProperty("before25", out JsonElement before) ? Expected(before, What).GetRawText() : null,
        };
    }

    /// <summary>The phrases of an object <see cref="Write"/> wrote, or a file of version 25 or later did.</summary>
    internal static OwnPhrases Read(JsonElement phrases, int version = ProjectFile.Version)
    {
        Tick? remembered = phrases.TryGetProperty("remembered", out _) ? At(Long(phrases, "remembered"), 0) : null;
        TickSpan[] spans = version >= ProjectFile.PhrasesWithGaps
            ? [.. Elements(Property(phrases, "spans", JsonValueKind.Array), What).Select(static span => SpanCodec.ReadSpan(Expected(span, What), What))]
            : [.. OwnPhrases.InRow(Ticks(phrases, "ends"))];
        try
        {
            return OwnPhrases.Of(spans, Ticks(phrases, "cuts"), Names(phrases, "names"), Names(phrases, "partNames"), remembered, ToEnd(phrases));
        }
        catch (ArgumentException)
        {
            throw Damaged(What);
        }
    }

    /// <summary>"toEnd" where the file has it, true or false; false without it.</summary>
    private static bool ToEnd(JsonElement phrases) =>
        phrases.TryGetProperty("toEnd", out JsonElement toEnd) && (toEnd.ValueKind is JsonValueKind.True or JsonValueKind.False ? toEnd.GetBoolean() : throw Damaged(What));

    /// <summary>Boundaries after the piece's start, each once; any order, as a merge leaves them.</summary>
    private static Tick[] Ticks(JsonElement phrases, string name)
    {
        Tick[] ticks = [.. Elements(Property(phrases, name, JsonValueKind.Array), What)
            .Select(static tick => tick.ValueKind == JsonValueKind.Number && tick.TryGetInt64(out long value) ? At(value, 1) : throw Damaged(What))];
        return ticks.Distinct().Count() == ticks.Length ? ticks : throw Damaged(What);
    }

    private static PhraseName[] Names(JsonElement phrases, string list)
    {
        PhraseName[] names = [.. Elements(Property(phrases, list, JsonValueKind.Array), What)
            .Select(static name => new PhraseName(At(Long(Expected(name, What), "at"), 0), Text(name, "name")))];
        return names.DistinctBy(static name => name.At).Count() == names.Length ? names : throw Damaged(What);
    }

    private static Tick At(long value, long least) => value >= least ? new Tick(value) : throw Damaged(What);
}