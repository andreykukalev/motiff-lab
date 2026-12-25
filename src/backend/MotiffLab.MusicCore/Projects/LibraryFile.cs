using System.Globalization;
using System.Text.Json;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// What the files the library keeps beside the project files share (the playlists, docs/playlists-file.md; the musician's
/// own observations, docs/observations-file.md; the labels' words, docs/labels-file.md): the envelope "format", "version" and "minReader", written and read by one
/// rule, a file of a later version read-only when its "minReader" is met and refused when it is not (0026 S6), and how a
/// file that is not one, or is damaged, is refused. What stands in the envelope is each file's own.
/// </summary>
/// <param name="Format">The file's "format".</param>
/// <param name="Name">What it holds, in the messages: "playlists".</param>
/// <param name="RussianName">The same in Russian, in the plural: «плейлисты».</param>
/// <param name="Version">The version this build writes.</param>
/// <param name="MinReader">The oldest build version that reads a file this build writes.</param>
internal sealed record LibraryFile(string Format, string Name, string RussianName, int Version, int MinReader)
{
    /// <summary>
    /// The file with its envelope and what <paramref name="content"/> writes after it. One read from a later version
    /// (<paramref name="newer"/>) keeps its "version" and "minReader", the larger of its own and this build's, so it reads
    /// back read-only.
    /// </summary>
    public byte[] Write(NewerFile? newer, Action<Utf8JsonWriter> content)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer, new JsonWriterOptions { Indented = true }))
        {
            json.WriteStartObject();
            json.WriteString("format", Format);
            json.WriteNumber("version", Math.Max(newer?.Version ?? Version, Version));
            json.WriteNumber("minReader", Math.Max(newer?.MinReader ?? MinReader, MinReader));
            content(json);
            json.WriteEndObject();
        }

        return buffer.ToArray();
    }

    /// <summary>The refusal to keep a file read from a later version.</summary>
    public ProjectFileException NotSaved() => new($"These {Name} were saved by a newer version of Motiff Lab: they are read-only here and are not saved. Update the app to change them.")
    {
        RussianMessage = $"Эти {RussianName} сохранены более новой версией Motiff Lab: здесь они только для чтения и не сохраняются. Обновите приложение, чтобы менять их.",
        ReadOnly = true,
    };

    /// <exception cref="ProjectFileException">It is not JSON.</exception>
    public JsonDocument Parse(ReadOnlySpan<byte> data)
    {
        try
        {
            return JsonDocument.Parse(data.ToArray());
        }
        catch (JsonException)
        {
            throw new ProjectFileException($"This is not a Motiff Lab {Name} file: it is not valid JSON.");
        }
    }

    /// <summary>The "version" and "minReader" of a file, whatever build wrote it.</summary>
    /// <exception cref="ProjectFileException">Not a file of this format, or its "version" or "minReader" is not a whole number of 1 or more.</exception>
    public (int Version, int MinReader) Envelope(JsonElement root) =>
        root.ValueKind != JsonValueKind.Object || !root.TryGetProperty("format", out JsonElement format) || format.ValueKind != JsonValueKind.String || format.GetString() != Format
            ? throw new ProjectFileException($"This is not a Motiff Lab {Name} file.")
            : (Whole(root, "version"), Whole(root, "minReader"));

    /// <summary>The envelope of a file about to be read: what a later version's says of it, null for one of this build.</summary>
    /// <exception cref="ProjectFileException">As <see cref="Envelope"/>, or of a later version this build may not read.</exception>
    public NewerFile? Opened(JsonElement root)
    {
        (int version, int minReader) = Envelope(root);
        return minReader > Version
            ? throw new ProjectFileException($"These {Name} were saved by a newer version of Motiff Lab. Update the app and try again.")
            {
                RussianMessage = $"Эти {RussianName} сохранены более новой версией Motiff Lab. Обновите приложение и попробуйте ещё раз.",
            }
            : version > Version ? new NewerFile(version, minReader) : null;
    }

    /// <summary>The file's one list, each entry an object read by <paramref name="read"/>, no two with one id.</summary>
    /// <exception cref="ProjectFileException">There is no such list, an entry is no object, or two have one id.</exception>
    public List<T> Entries<T>(JsonElement root, string name, Func<JsonElement, T> read, Func<T, string> id)
    {
        if (!root.TryGetProperty(name, out JsonElement list) || list.ValueKind != JsonValueKind.Array
            || list.EnumerateArray().Any(static entry => entry.ValueKind != JsonValueKind.Object))
        {
            throw Damaged(name);
        }

        List<T> all = [.. list.EnumerateArray().Select(read)];
        return all.DistinctBy(id, StringComparer.Ordinal).Count() == all.Count ? all : throw Damaged("ids");
    }

    /// <summary>An entry's "id", not empty.</summary>
    public string Id(JsonElement entry) => Text(entry, "id") is { Length: > 0 } id ? id : throw Damaged("ids");

    public string Text(JsonElement parent, string name) =>
        parent.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? value.GetString()! : throw Damaged(name);

    /// <summary>A time as the files write it, ISO 8601.</summary>
    public DateTimeOffset Time(JsonElement entry, string name) =>
        DateTimeOffset.TryParse(Text(entry, name), CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out DateTimeOffset time) ? time : throw Damaged(name);

    public ProjectFileException Damaged(string what) => new($"This {Name} file is damaged: its {what} cannot be read.");

    /// <summary>A whole number of 1 or more, as "version" and "minReader" are.</summary>
    private int Whole(JsonElement parent, string name) =>
        parent.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Number && value.TryGetInt32(out int number) && number >= 1
            ? number
            : throw Damaged(name);
}