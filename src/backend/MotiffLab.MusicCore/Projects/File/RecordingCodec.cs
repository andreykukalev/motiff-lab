using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;

using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.UnknownEntities;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// What the musician made on a recording, in its original's entry (project file version 24, decision record 0042;
/// docs/project-file.md, "A recording's segments and sound"): "segments", the saved segments and the marks at a point in
/// one list, and "sound", how it sounds, each field of it written only when it is not as recorded. Never under "marks":
/// builds 1.6 to 1.19 read "marks" of any original as the marks on a PDF's pages (<see cref="OriginalsCodec"/>).
/// </summary>
internal static class RecordingCodec
{
    internal const string Segments = "segments";

    internal const string Sound = "sound";

    /// <summary>
    /// The two fields, left out while there is nothing to say. What a later build's file held of them
    /// (<paramref name="kept"/>, <see cref="ProjectFile.RecordingsPath"/>) is written back as it came instead (0026 S6).
    /// </summary>
    internal static void WriteRecording(Utf8JsonWriter json, RecordingWork work, IReadOnlyList<UnknownField> kept)
    {
        if (kept.Count > 0)
        {
            WriteUnknownFields(json, kept);
            return;
        }

        if (work.Segments.Count > 0)
        {
            json.WriteStartArray(Segments);
            foreach (RecordingSegment segment in work.Segments)
            {
                json.WriteStartObject();
                json.WriteString("id", segment.Id);
                if (segment.Name is { } name)
                {
                    json.WriteString("name", name);
                }

                json.WriteNumber("startMs", segment.StartMs);
                if (segment.EndMs is { } end)
                {
                    json.WriteNumber("endMs", end);
                }

                json.WriteString("createdAt", segment.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
                json.WriteEndObject();
            }

            json.WriteEndArray();
        }

        if (work.Sound != RecordingSound.AsRecorded)
        {
            // Field by field, so two devices that changed different settings merge without a conflict (MergeRules).
            RecordingSound recorded = RecordingSound.AsRecorded;
            json.WriteStartObject(Sound);
            WriteUnless(json, "speedPercent", work.Sound.SpeedPercent, recorded.SpeedPercent);
            WriteUnless(json, "pauseMs", work.Sound.PauseMs, recorded.PauseMs);
            WriteUnless(json, "semitones", work.Sound.Semitones, recorded.Semitones);
            WriteUnless(json, "cents", work.Sound.Cents, recorded.Cents);
            json.WriteEndObject();
        }
    }

    private static void WriteUnless(Utf8JsonWriter json, string name, int value, int recorded)
    {
        if (value != recorded)
        {
            json.WriteNumber(name, value);
        }
    }

    /// <summary>
    /// The work an audio original's entry keeps; nothing when it has neither field, as in every file before version 24. A
    /// segment with no id, a start before 0, an end not after its start, a name that is no text or no time of making, two
    /// with one id, or a sound value that is no whole number is damage; a segment is not held to the recording's length
    /// (<see cref="RecordingSegment.IsWithin"/>), and a sound value outside its limits reads as the nearest. In a file of a
    /// later version (<paramref name="later"/>), opened read-only, both fields are also kept as the file held them
    /// (<paramref name="kept"/>), to be written back unchanged, and what this build cannot read of them is left out of what
    /// it shows rather than damage.
    /// </summary>
    internal static RecordingWork ReadRecording(JsonElement original, bool later, out IReadOnlyList<UnknownField> kept)
    {
        kept = later ? [.. original.EnumerateObject().Where(static field => field.Name is Segments or Sound).Select(static field => new UnknownField(field.Name, field.Value.GetRawText()))] : [];
        try
        {
            return new RecordingWork
            {
                Segments = original.TryGetProperty(Segments, out JsonElement segments) ? ReadSegments(segments, later) : [],
                Sound = original.TryGetProperty(Sound, out JsonElement sound) ? ReadSound(sound, later) : RecordingSound.AsRecorded,
            };
        }
        catch (ArgumentException)
        {
            throw Damaged(Segments);
        }
    }

    private static List<RecordingSegment> ReadSegments(JsonElement segments, bool later)
    {
        List<RecordingSegment> read = [];
        if (later && segments.ValueKind != JsonValueKind.Array)
        {
            return read;
        }

        foreach (JsonElement entry in Elements(segments, Segments))
        {
            try
            {
                RecordingSegment segment = ReadSegment(entry);
                if (!later || read.TrueForAll(each => each.Id != segment.Id))
                {
                    read.Add(segment);
                }
            }
            catch (ProjectFileException) when (later)
            {
                // A later build's entry this one cannot read: the file keeps it, this build does not show it.
            }
        }

        return read;
    }

    private static RecordingSegment ReadSegment(JsonElement entry)
    {
        Expect(entry, JsonValueKind.Object, Segments);
        try
        {
            return new RecordingSegment(
                Text(entry, "id"),
                entry.TryGetProperty("name", out _) ? Property(entry, "name", JsonValueKind.String).GetString() : null,
                Long(entry, "startMs"),
                entry.TryGetProperty("endMs", out _) ? Long(entry, "endMs") : null,
                JsonRead.Time(entry, "createdAt"));
        }
        catch (ArgumentException)
        {
            throw Damaged(Segments);
        }
    }

    private static RecordingSound ReadSound(JsonElement sound, bool later)
    {
        RecordingSound recorded = RecordingSound.AsRecorded;
        try
        {
            Expect(sound, JsonValueKind.Object, Sound);
            return RecordingSound.Clamped(
                Whole(sound, "speedPercent", recorded.SpeedPercent),
                Whole(sound, "pauseMs", recorded.PauseMs),
                Whole(sound, "semitones", recorded.Semitones),
                Whole(sound, "cents", recorded.Cents));
        }
        catch (ProjectFileException) when (later)
        {
            return recorded;
        }
    }

    private static int Whole(JsonElement sound, string name, int recorded) => sound.TryGetProperty(name, out _) ? Integer(sound, name) : recorded;
}
