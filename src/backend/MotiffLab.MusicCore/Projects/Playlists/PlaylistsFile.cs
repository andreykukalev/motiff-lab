using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.File;

namespace MotiffLab.MusicCore.Projects.Playlists;

/// <summary>
/// The playlists file (docs/playlists-file.md; version 1.7, the 1.7 plan's lead decision 3), read and written by hand as
/// the project file is (<see cref="ProjectFile"/>), so the same playlists give the same bytes: the envelope every file of
/// the library has (<see cref="LibraryFile"/>) and "playlists", each with "id", "name" and "pieces". A field this build
/// does not know, at the top or in a playlist, is kept and written back after its own (0026 S6); a file of a later version
/// whose "minReader" this build meets reads read-only (<see cref="LibraryPlaylists.Newer"/>), one with a larger "minReader"
/// is refused.
/// </summary>
internal static class PlaylistsFile
{
    public const string FormatName = "motiff-lab-playlists";

    /// <summary>The version this build writes: 1 (version 1.7).</summary>
    public const int Version = 1;

    /// <summary>The oldest build version that reads a file this build writes.</summary>
    public const int MinReader = 1;

    private static readonly LibraryFile s_file = new(FormatName, "playlists", "плейлисты", Version, MinReader);
    private static readonly HashSet<string> s_rootFields = new(StringComparer.Ordinal) { "format", "version", "minReader", "playlists" };
    private static readonly HashSet<string> s_playlistFields = new(StringComparer.Ordinal) { "id", "name", "pieces" };

    /// <summary>
    /// The playlists as a file of <see cref="Version"/>; ones read from a later version keep its "version" and "minReader"
    /// (<see cref="LibraryFile.Write"/>). Such a file is never kept (<see cref="Save"/>).
    /// </summary>
    public static byte[] Write(LibraryPlaylists playlists)
    {
        ArgumentNullException.ThrowIfNull(playlists);
        return s_file.Write(playlists.Newer, json =>
        {
            json.WriteStartArray("playlists");
            foreach (Playlist playlist in playlists.All)
            {
                json.WriteStartObject();
                json.WriteString("id", playlist.Id);
                json.WriteString("name", playlist.Name);
                JsonWrite.Texts(json, "pieces", playlist.Pieces);
                UnknownEntities.WriteUnknownFields(json, playlist.Unknown);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            UnknownEntities.WriteUnknownFields(json, playlists.Unknown);
        });
    }

    /// <summary>The file the playlists are kept in, on the device or online; ones read from a later version are never kept (0026 S6).</summary>
    /// <exception cref="ProjectFileException">They are read-only (<see cref="ProjectFileException.ReadOnly"/>).</exception>
    public static byte[] Save(LibraryPlaylists playlists)
    {
        ArgumentNullException.ThrowIfNull(playlists);
        return playlists.IsReadOnly ? throw s_file.NotSaved() : Write(playlists);
    }

    /// <summary>
    /// The playlists a file holds: each name one line (<see cref="PieceMetadata.Clean"/>), each piece once on a playlist, and
    /// one playlist per name (<see cref="LibraryPlaylists.Joined"/>), so a file another writer made reads by the rules.
    /// </summary>
    /// <exception cref="ProjectFileException">Not a playlists file, of a later version this build may not read, or damaged.</exception>
    public static LibraryPlaylists Read(ReadOnlySpan<byte> data)
    {
        using JsonDocument document = s_file.Parse(data);
        JsonElement root = document.RootElement;
        NewerFile? newer = s_file.Opened(root);
        return new LibraryPlaylists
        {
            All = s_file.Entries(root, "playlists", ReadPlaylist, static playlist => playlist.Id),
            Unknown = UnknownEntities.UnknownFieldsOf(root, s_rootFields),
            Newer = newer,
        }.Joined();
    }

    /// <summary>The envelope only (<see cref="PlaylistsEnvelope.Read"/>): what the API checks before it keeps a file.</summary>
    /// <exception cref="ProjectFileException">Not a playlists file, or its "version" or "minReader" is not a whole number of 1 or more.</exception>
    internal static PlaylistsEnvelope ReadEnvelope(ReadOnlySpan<byte> data)
    {
        using JsonDocument document = s_file.Parse(data);
        (int version, int minReader) = s_file.Envelope(document.RootElement);
        return new PlaylistsEnvelope(version, minReader);
    }

    private static Playlist ReadPlaylist(JsonElement playlist)
    {
        string id = s_file.Id(playlist);
        string name = PieceMetadata.Clean(s_file.Text(playlist, "name")) ?? throw s_file.Damaged("names");
        if (!playlist.TryGetProperty("pieces", out JsonElement pieces) || pieces.ValueKind != JsonValueKind.Array
            || pieces.EnumerateArray().Any(static piece => piece.ValueKind != JsonValueKind.String))
        {
            throw s_file.Damaged("pieces");
        }

        return new Playlist(id, name, LibraryPlaylists.Distinct(pieces.EnumerateArray().Select(static piece => piece.GetString()!)))
        {
            Unknown = UnknownEntities.UnknownFieldsOf(playlist, s_playlistFields),
        };
    }
}