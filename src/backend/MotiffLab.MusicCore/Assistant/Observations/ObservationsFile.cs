using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.File;

namespace MotiffLab.MusicCore.Assistant.Observations;

/// <summary>
/// The file of the musician's own observations (docs/observations-file.md; decision record 0045, section 7): the envelope
/// every file of the library has (<see cref="LibraryFile"/>) and "observations", each with "id", "text", "createdAt" and
/// "updatedAt". A field this build does not know, at the top or in an observation, is kept and written back after its own.
/// </summary>
internal static class ObservationsFile
{
    private static readonly LibraryFile s_file = new("motiff-lab-observations", "observations", "наблюдения", Version: 1, MinReader: 1);
    private static readonly HashSet<string> s_rootFields = new(StringComparer.Ordinal) { "format", "version", "minReader", "observations" };
    private static readonly HashSet<string> s_fields = new(StringComparer.Ordinal) { "id", "text", "createdAt", "updatedAt" };

    /// <summary>The observations as a file; ones read from a later version keep its "version" and "minReader" and are never kept (<see cref="Save"/>).</summary>
    public static byte[] Write(OwnObservations observations)
    {
        ArgumentNullException.ThrowIfNull(observations);
        return s_file.Write(observations.Newer, json =>
        {
            json.WriteStartArray("observations");
            foreach (OwnObservation observation in observations.All)
            {
                WriteEntry(json, observation);
            }

            json.WriteEndArray();
            UnknownEntities.WriteUnknownFields(json, observations.Unknown);
        });
    }

    /// <summary>The file the observations are kept in; ones read from a later version are never kept (0026 S6).</summary>
    /// <exception cref="ProjectFileException">They are read-only (<see cref="ProjectFileException.ReadOnly"/>).</exception>
    public static byte[] Save(OwnObservations observations)
    {
        ArgumentNullException.ThrowIfNull(observations);
        return observations.IsReadOnly ? throw s_file.NotSaved() : Write(observations);
    }

    /// <exception cref="ProjectFileException">Not an observations file, of a later version this build may not read, or damaged.</exception>
    public static OwnObservations Read(ReadOnlySpan<byte> data)
    {
        using JsonDocument document = s_file.Parse(data);
        JsonElement root = document.RootElement;
        NewerFile? newer = s_file.Opened(root);
        return new OwnObservations
        {
            All = s_file.Entries(root, "observations", ReadEntry, static observation => observation.Id),
            Unknown = UnknownEntities.UnknownFieldsOf(root, s_rootFields),
            Newer = newer,
        };
    }

    /// <summary>One observation as the file holds it, and as the facade hands a deleted one over to be put back.</summary>
    public static void WriteEntry(Utf8JsonWriter json, OwnObservation observation)
    {
        json.WriteStartObject();
        json.WriteString("id", observation.Id);
        json.WriteString("text", observation.Text);
        json.WriteString("createdAt", observation.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
        json.WriteString("updatedAt", observation.UpdatedAt.ToString("O", CultureInfo.InvariantCulture));
        UnknownEntities.WriteUnknownFields(json, observation.Unknown);
        json.WriteEndObject();
    }

    /// <exception cref="ProjectFileException">It cannot be read.</exception>
    public static OwnObservation ReadEntry(JsonElement entry) =>
        new(s_file.Id(entry), OwnObservations.Clean(s_file.Text(entry, "text")) ?? throw s_file.Damaged("texts"), Time(entry, "createdAt"), Time(entry, "updatedAt"))
        {
            Unknown = UnknownEntities.UnknownFieldsOf(entry, s_fields),
        };

    private static DateTimeOffset Time(JsonElement entry, string name) =>
        DateTimeOffset.TryParse(s_file.Text(entry, name), CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out DateTimeOffset time) ? time : throw s_file.Damaged(name);
}