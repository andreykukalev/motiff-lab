using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Projects.File;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// The file of the labels' words (docs/labels-file.md; decision record 0044): the envelope every file of the library has
/// (<see cref="LibraryFile"/>) and "labels", each with "name" and "at". A field this build does not know, at the top or in a
/// word, is kept and written back after its own.
/// </summary>
internal static class LabelWordsFile
{
    private static readonly LibraryFile s_file = new("motiff-lab-labels", "labels", "метки", Version: 1, MinReader: 1);
    private static readonly HashSet<string> s_rootFields = new(StringComparer.Ordinal) { "format", "version", "minReader", "labels" };
    private static readonly HashSet<string> s_fields = new(StringComparer.Ordinal) { "name", "at" };

    /// <summary>The words as a file; ones read from a later version keep its "version" and "minReader" and are never kept (<see cref="Save"/>).</summary>
    public static byte[] Write(LabelWords words)
    {
        ArgumentNullException.ThrowIfNull(words);
        return s_file.Write(words.Newer, json =>
        {
            json.WriteStartArray("labels");
            foreach (LabelWord word in words.All)
            {
                json.WriteStartObject();
                json.WriteString("name", word.Name);
                json.WriteString("at", word.At.ToString("O", CultureInfo.InvariantCulture));
                UnknownEntities.WriteUnknownFields(json, word.Unknown);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            UnknownEntities.WriteUnknownFields(json, words.Unknown);
        });
    }

    /// <summary>The file the words are kept in; ones read from a later version are never kept (0026 S6).</summary>
    /// <exception cref="ProjectFileException">They are read-only (<see cref="ProjectFileException.ReadOnly"/>).</exception>
    public static byte[] Save(LabelWords words)
    {
        ArgumentNullException.ThrowIfNull(words);
        return words.IsReadOnly ? throw s_file.NotSaved() : Write(words);
    }

    /// <exception cref="ProjectFileException">Not a file of labels, of a later version this build may not read, or damaged.</exception>
    public static LabelWords Read(ReadOnlySpan<byte> data)
    {
        using JsonDocument document = s_file.Parse(data);
        JsonElement root = document.RootElement;
        NewerFile? newer = s_file.Opened(root);
        return new LabelWords
        {
            All = s_file.Entries(root, "labels", ReadEntry, static word => word.Key),
            Unknown = UnknownEntities.UnknownFieldsOf(root, s_rootFields),
            Newer = newer,
        };
    }

    private static LabelWord ReadEntry(JsonElement entry) =>
        new(PlaceLabels.Clean(s_file.Text(entry, "name")) ?? throw s_file.Damaged("names"), s_file.Time(entry, "at"))
        {
            Unknown = UnknownEntities.UnknownFieldsOf(entry, s_fields),
        };
}