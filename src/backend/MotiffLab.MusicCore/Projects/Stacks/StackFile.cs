using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Projects.File;

namespace MotiffLab.MusicCore.Projects.Stacks;

/// <summary>
/// The stack file (docs/stack-file.md; decision record 0054), kept online, one per player, written by hand as the other
/// files of the library are (<see cref="LibraryFile"/>), so the same stack gives the same bytes. A field this build does not
/// know, at the top or at a piece, is kept and written back after its own (0026 S6).
/// </summary>
internal static class StackFile
{
    public const string FormatName = "motiff-lab-stack";

    /// <summary>The version this build writes, and the oldest that reads it.</summary>
    public const int Version = 1;

    /// <summary>A time to the millisecond, UTC, as the iPad reads it.</summary>
    private const string TimeFormat = "yyyy-MM-dd'T'HH:mm:ss.fff'Z'";

    private static readonly LibraryFile s_file = new(FormatName, "stack", "сведения о стопке", Version, MinReader: 1);
    private static readonly HashSet<string> s_rootFields = new(StringComparer.Ordinal) { "format", "version", "minReader", "pieces", "removed", "arranged", "playlist", "linked" };
    private static readonly HashSet<string> s_pieceFields = new(StringComparer.Ordinal) { "id", "at" };

    public static byte[] Write(SharedStack stack)
    {
        ArgumentNullException.ThrowIfNull(stack);
        return s_file.Write(stack.Newer, json => WriteContent(json, stack));
    }

    /// <summary>The stack's own fields, in the object open in <paramref name="json"/>; what is not set is left out.</summary>
    public static void WriteContent(Utf8JsonWriter json, SharedStack stack)
    {
        WriteActions(json, "pieces", stack.Pieces);
        WriteActions(json, "removed", stack.Removed);
        WriteTime(json, "arranged", stack.Arranged);
        if (stack.Playlist is { } playlist)
        {
            json.WriteString("playlist", playlist);
        }

        WriteTime(json, "linked", stack.Linked);
        UnknownEntities.WriteUnknownFields(json, stack.Unknown);
    }

    /// <exception cref="ProjectFileException">Not a stack file, of a later version this build may not read, or damaged.</exception>
    public static SharedStack Read(ReadOnlySpan<byte> data)
    {
        using JsonDocument document = s_file.Parse(data);
        NewerFile? newer = s_file.Opened(document.RootElement);
        return ReadContent(document.RootElement) with { Newer = newer };
    }

    /// <summary>The stack an object's own fields hold (<see cref="WriteContent"/>), by the rules (<see cref="SharedStack.Settled"/>).</summary>
    /// <exception cref="ProjectFileException">A field cannot be read.</exception>
    public static SharedStack ReadContent(JsonElement root) => new SharedStack
    {
        Pieces = s_file.Entries(root, "pieces", ReadAction, static piece => piece.Id),
        Removed = s_file.Entries(root, "removed", ReadAction, static piece => piece.Id),
        Arranged = ReadTime(root, "arranged"),
        Playlist = Holds(root, "playlist") ? s_file.Text(root, "playlist") : null,
        Linked = ReadTime(root, "linked"),
        Unknown = UnknownEntities.UnknownFieldsOf(root, s_rootFields),
    }.Settled();

    /// <summary>The envelope only (<see cref="StackEnvelope.Read"/>): what the API checks before it keeps a file.</summary>
    internal static StackEnvelope ReadEnvelope(ReadOnlySpan<byte> data)
    {
        using JsonDocument document = s_file.Parse(data);
        (int version, int minReader) = s_file.Envelope(document.RootElement);
        return new StackEnvelope(version, minReader);
    }

    private static void WriteActions(Utf8JsonWriter json, string name, IReadOnlyList<StackAction> actions)
    {
        json.WriteStartArray(name);
        foreach (StackAction action in actions)
        {
            json.WriteStartObject();
            json.WriteString("id", action.Id);
            WriteTime(json, "at", action.At);
            UnknownEntities.WriteUnknownFields(json, action.Unknown);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    private static void WriteTime(Utf8JsonWriter json, string name, DateTimeOffset? time)
    {
        if (time is { } at)
        {
            json.WriteString(name, at.UtcDateTime.ToString(TimeFormat, CultureInfo.InvariantCulture));
        }
    }

    private static StackAction ReadAction(JsonElement action) => new(s_file.Id(action), s_file.Time(action, "at"))
    {
        Unknown = UnknownEntities.UnknownFieldsOf(action, s_pieceFields),
    };

    private static DateTimeOffset? ReadTime(JsonElement root, string name) => Holds(root, name) ? s_file.Time(root, name) : null;

    private static bool Holds(JsonElement root, string name) => root.TryGetProperty(name, out JsonElement value) && value.ValueKind != JsonValueKind.Null;
}