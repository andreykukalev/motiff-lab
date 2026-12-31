using System.Text.Json;

using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>The recording that lies beside a draft, in the draft's entry of the piece file (<see cref="DraftsCodec"/>).</summary>
internal static class DraftBesideCodec
{
    /// <summary>"recording" (build 1.37): {"original", "ms" [from, to] (when the musician set the stretch), "notes": true (when the recognised notes are shown)}; a build that does not know it keeps it.</summary>
    public static void Write(Utf8JsonWriter json, DraftBeside beside)
    {
        json.WriteStartObject("recording");
        json.WriteString("original", beside.Original);
        if (beside.Milliseconds is var (from, to))
        {
            json.WriteStartArray("ms");
            json.WriteNumberValue(from);
            json.WriteNumberValue(to);
            json.WriteEndArray();
        }

        if (beside.Notes)
        {
            json.WriteBoolean("notes", true);
        }

        json.WriteEndObject();
    }

    public static DraftBeside Read(JsonElement beside) => new(Text(beside, "original"))
    {
        Milliseconds = !beside.TryGetProperty("ms", out JsonElement ms) ? null
            : ms.ValueKind == JsonValueKind.Array && ms.GetArrayLength() == 2 ? (ms[0].GetInt64(), ms[1].GetInt64()) : throw Damaged("drafts"),
        Notes = beside.TryGetProperty("notes", out _) && Boolean(beside, "notes"),
    };
}
