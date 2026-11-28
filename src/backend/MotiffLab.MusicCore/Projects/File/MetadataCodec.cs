using System.Text.Json;

using MotiffLab.MusicCore.Pieces;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// The piece's title, composer, tags and playlists as the player set them in the library (version 0.2, within version 15).
/// Since version 1.7 (item p-4, within version 19) the playlists are the library's playlists file
/// (<c>Projects.Playlists.PlaylistsFile</c>): "playlists" is read, for the move into that file (<c>playlists.migrate</c>),
/// and never written.
/// </summary>
internal static class MetadataCodec
{
    /// <summary>"metadata": {"title", "composer", "tags"}, each only when set; nothing at all while none is. The playlists a file
    /// of an earlier build named are not written again (the 1.7 lead's decision 11).</summary>
    internal static void WriteMetadata(Utf8JsonWriter json, PieceMetadata metadata)
    {
        if (metadata.Title is null && metadata.Composer is null && metadata.Tags.Count == 0)
        {
            return;
        }

        json.WriteStartObject("metadata");
        if (metadata.Title is { } title)
        {
            json.WriteString("title", title);
        }

        if (metadata.Composer is { } composer)
        {
            json.WriteString("composer", composer);
        }

        JsonWrite.TextsIfAny(json, "tags", metadata.Tags);
        json.WriteEndObject();
    }

    /// <summary>The metadata a file keeps; none when it has no "metadata", as every file written before it was kept.</summary>
    internal static PieceMetadata ReadMetadata(JsonElement root)
    {
        if (!root.TryGetProperty("metadata", out JsonElement metadata))
        {
            return PieceMetadata.None;
        }

        Expect(metadata, JsonValueKind.Object, "metadata");
        return new PieceMetadata(OptionalText(metadata, "title"), OptionalText(metadata, "composer"), Names(metadata, "tags"), Names(metadata, "playlists"));
    }

    /// <summary>A list of names, or none when the field is left out.</summary>
    private static string?[] Names(JsonElement parent, string name) =>
        !parent.TryGetProperty(name, out JsonElement list) ? []
        : list.ValueKind == JsonValueKind.Array
            ? [.. list.EnumerateArray().Select(each => each.ValueKind == JsonValueKind.String ? each.GetString() : throw Damaged($"metadata {name}"))]
            : throw Damaged($"metadata {name}");

    private static string? OptionalText(JsonElement parent, string name) =>
        !parent.TryGetProperty(name, out JsonElement value) ? null
        : value.ValueKind == JsonValueKind.String ? value.GetString()
        : throw Damaged($"metadata {name}");
}