using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.File;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// "package.json" of a package (docs/package-file.md), written and read by hand as the library's other files are
/// (<see cref="LibraryFile"/>). "format", "version", "minReader" and "app" keep their place and meaning in every later
/// version, so an older app can always say which version it needs.
/// </summary>
internal static class PackageManifestFile
{
    public const string FormatName = "motiff-lab-package";

    public const int Version = 1;

    public const int MinReader = 1;

    private const string PieceVersion = "pieceVersion";

    private static readonly LibraryFile s_file = new(FormatName, "package", "пакеты", Version, MinReader);

    public static byte[] Write(PackageManifest manifest)
    {
        ArgumentNullException.ThrowIfNull(manifest);
        return s_file.Write(null, json =>
        {
            PackageHeader header = manifest.Header;
            json.WriteNumber(PieceVersion, ProjectFile.Version);
            json.WriteString("app", header.App);
            json.WriteString("createdAt", header.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
            json.WriteString("for", JsonWrite.Name(header.For));
            WriteIfAny(json, "playlist", header.Playlist);
            WriteIfAny(json, "signature", header.Signature);
            json.WriteStartArray("pieces");
            foreach (PackagedPiece piece in manifest.Pieces)
            {
                WritePiece(json, piece);
            }

            json.WriteEndArray();
            json.WriteStartArray("files");
            foreach (PackagedFile file in manifest.Files)
            {
                json.WriteStartObject();
                json.WriteString("sha256", file.Sha256);
                json.WriteNumber("bytes", file.Bytes);
                json.WriteString("kind", JsonWrite.Name(file.Kind));
                json.WriteString("name", file.Name);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        });
    }

    /// <exception cref="PackageException">Made by a later version this one may not read, or damaged.</exception>
    public static PackageManifest Read(byte[] data)
    {
        try
        {
            using JsonDocument document = s_file.Parse(data);
            JsonElement root = document.RootElement;
            (_, int minReader) = s_file.Envelope(root);
            if (minReader > Version || JsonRead.Integer(root, PieceVersion) > ProjectFile.Version)
            {
                throw new PackageException(PackageFailure.Newer, "The package was made by a later version of the app.") { App = OptionalText(root, "app") };
            }

            var manifest = new PackageManifest(ReadHeader(root), [.. Objects(root, "pieces").Select(ReadPiece)], [.. Objects(root, "files").Select(ReadFile)]);
            return Consistent(manifest) ? manifest : throw PackageException.Damaged("list of files");
        }
        catch (Exception reason) when (reason is ProjectFileException or ArgumentException)
        {
            throw PackageException.Damaged("manifest", reason);
        }
    }

    private static void WritePiece(Utf8JsonWriter json, PackagedPiece piece)
    {
        json.WriteStartObject();
        json.WriteString("title", piece.Title);
        WriteIfAny(json, "composer", piece.Composer);
        json.WriteBoolean("notes", piece.HasNotes);
        json.WriteBoolean("marks", piece.Marks);
        JsonWrite.Texts(json, "files", piece.Files);
        json.WriteEndObject();
    }

    private static void WriteIfAny(Utf8JsonWriter json, string name, string? text)
    {
        if (text is not null)
        {
            json.WriteString(name, text);
        }
    }

    private static PackageHeader ReadHeader(JsonElement root) => new(JsonRead.Text(root, "app"), JsonRead.Time(root, "createdAt"), JsonRead.LowerName<PackageFor>(root, "for"))
    {
        Playlist = OptionalText(root, "playlist"),
        Signature = OptionalText(root, "signature"),
    };

    private static PackagedPiece ReadPiece(JsonElement piece) => new(
        JsonRead.Text(piece, "title"),
        OptionalText(piece, "composer"),
        JsonRead.Boolean(piece, "notes"),
        JsonRead.Boolean(piece, "marks"),
        [.. JsonRead.Property(piece, "files", JsonValueKind.Array).EnumerateArray().Select(static sha => sha.ValueKind == JsonValueKind.String ? sha.GetString()! : throw JsonRead.Damaged("files"))]);

    private static PackagedFile ReadFile(JsonElement file) =>
        new(JsonRead.Text(file, "sha256"), JsonRead.Long(file, "bytes"), JsonRead.LowerName<OriginalKind>(file, "kind"), JsonRead.Text(file, "name"));

    /// <summary>Each file once and of a size, and every file a piece names there.</summary>
    private static bool Consistent(PackageManifest manifest)
    {
        HashSet<string> files = [.. manifest.Files.Select(static file => file.Sha256)];
        return files.Count == manifest.Files.Count && manifest.Files.All(static file => file.Bytes >= 0) && manifest.Pieces.All(piece => piece.Files.All(files.Contains));
    }

    private static IEnumerable<JsonElement> Objects(JsonElement root, string name) =>
        JsonRead.Elements(JsonRead.Property(root, name, JsonValueKind.Array), name).Select(element => JsonRead.Expected(element, name));

    private static string? OptionalText(JsonElement parent, string name) =>
        parent.TryGetProperty(name, out _) ? JsonRead.Text(parent, name) : null;
}