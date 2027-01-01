using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Packaged;

namespace MotiffLab.MusicCore.Facade.Packaged;

/// <summary>
/// "package.look", "package.add" and "package.unmark": a package before it is added, its pieces made ready for the library, and
/// the way back. Which piece is in the library already is <see cref="PieceArrival"/>'s to say; a library's piece is read only
/// when its row shares a file or the id with one that comes.
/// </summary>
internal static class PackageAdding
{
    /// <summary>A piece of the library, as its row tells it.</summary>
    /// <param name="Missing">The fingerprints of its files that are not on this iPad.</param>
    private sealed record Row(string Id, string File, IReadOnlyList<string> Keys, IReadOnlyList<string> Missing);

    /// <summary>
    /// {"file": the package, "library": [{"id", "file", "keys": [a summary's "pieceKeys"], "missing": [fingerprints of its
    /// files that are not here]}]} → its list, each piece with "here", the id of the library's piece it is, left out for a new one,
    /// and "fills", the ids of the pieces it has missing files for, when there are any. Nothing is written.
    /// </summary>
    public static string Look(Request fields, PackageFiles files)
    {
        List<Row> library = Library(fields);
        using Stream from = files.Read(fields.Required("file"));
        using PackageReader package = PackageReader.Open(from);
        string?[] here = [.. package.Manifest.Pieces.Select((_, index) => Here(package.Piece(index), package.Manifest.Header.For, library, files)?.Row.Id)];
        string[] fills = [.. Filled(package.Manifest, library, []).Select(static row => row.Id)];
        return Answer.Write(json =>
        {
            PackageManifestFile.WriteList(json, package.Manifest, index =>
            {
                if (here[index] is { } id)
                {
                    json.WriteString("here", id);
                }
            });
            if (fills.Length > 0)
            {
                JsonWrite.Texts(json, "fills", fills);
            }
        });
    }

    /// <summary>
    /// {"file", "library", "folder": where to write, "now", "copies": true to add pieces that are here once more, "leave":
    /// [fingerprints of files not to bring]} → {"playlist", "pieces": [{"id", "new", "title", "file": the project file to save,
    /// left out when the piece here does not change, "layer": the id of the marks that came, "sounds": [{"original", "file",
    /// "name"}]}]}, in the package's order; after them, from the musician's other iPad, the pieces here that get files they missed.
    /// The app saves what is in "folder"; until then nothing is added.
    /// </summary>
    public static string Add(Request fields, PackageFiles files, IdSource ids)
    {
        List<Row> library = Library(fields);
        HashSet<string> taken = [.. library.Select(static row => row.Id)], leave = [.. fields.Texts("leave")];
        bool copies = fields.Bool("copies") ?? false;
        DateTimeOffset now = fields.Now();
        using Stream from = files.Read(fields.Required("file"));
        using PackageReader package = PackageReader.Open(from);
        var folder = new Folder(fields.Required("folder"), package, files, leave);
        List<Ready> ready = [];
        // The pieces here as the package has changed them so far: two of its pieces may be one piece here.
        Dictionary<string, Project> here = new(StringComparer.Ordinal);
        for (int index = 0; index < package.Manifest.Pieces.Count; index++)
        {
            Project arriving = package.Piece(index);
            if (!copies && Here(arriving, package.Manifest.Header.For, library, files) is { } there)
            {
                ready.Add(folder.Beside(index, here.GetValueOrDefault(there.Row.Id, there.Project), arriving, ids));
                here[there.Row.Id] = ready[^1].Piece;
            }
            else
            {
                ready.Add(folder.New(index, arriving, taken, ids, now));
                taken.Add(ready[^1].Piece.Id);
            }

            files.PieceDone();
        }

        foreach (Row row in Filled(package.Manifest, library, leave))
        {
            ready.Add(folder.Filled(ready.Count, ProjectFile.Read(files.Bytes(row.File)), row.Missing));
        }

        return Answer.Write(json =>
        {
            json.WriteString("playlist", package.Manifest.Header.Playlist);
            json.WriteStartArray("pieces");
            foreach (Ready each in ready)
            {
                each.Write(json);
            }

            json.WriteEndArray();
        });
    }

    /// <summary>
    /// {"folder", "pieces": [{"file", "layer"}]} → {"files": [the file to save in the place of each, null when the layer is gone
    /// already]}: «Отменить» of marks that came, and «Убрать пометки». The musician's own work since then stays.
    /// </summary>
    public static string Unmark(Request fields, PackageFiles files)
    {
        string folder = fields.Required("folder");
        List<string?> changed = [];
        foreach (Request each in fields.Elements("pieces").Select(Request.Of))
        {
            string layer = each.Required("layer");
            Project project = ProjectFile.Read(files.Bytes(each.Required("file")));
            Project without = project with { Received = [.. project.Received.Where(received => received.Id != layer)] };
            string? path = without.Received.Count == project.Received.Count ? null : Folder.Named(folder, "piece", changed.Count);
            if (path is not null)
            {
                files.Write(path, ProjectFile.Save(without));
            }

            changed.Add(path);
        }

        return Answer.Write(json =>
        {
            json.WriteStartArray("files");
            foreach (string? path in changed)
            {
                json.WriteStringValue(path);
            }

            json.WriteEndArray();
        });
    }

    private static List<Row> Library(Request fields) =>
        [.. fields.Elements("library").Select(Request.Of).Select(static row => new Row(row.Required("id"), row.Required("file"), row.Texts("keys"), row.Texts("missing")))];

    /// <summary>The library's pieces that miss a file of the musician's own package; someone else's brings files only with its pieces.</summary>
    private static IEnumerable<Row> Filled(PackageManifest package, List<Row> library, HashSet<string> leave) =>
        package.Header.For == PackageFor.Self
            ? library.Where(row => row.Missing.Any(sha => !leave.Contains(sha) && package.Files.Any(file => file.Sha256 == sha)))
            : [];

    /// <summary>The library's piece <paramref name="arriving"/> is, the one with its id first; null for a new one.</summary>
    private static (Row Row, Project Project)? Here(Project arriving, PackageFor whom, List<Row> library, PackageFiles files)
    {
        IReadOnlyList<string> keys = SamePiece.Keys(arriving);
        foreach (Row row in library.Where(row => row.Id == arriving.Id || row.Keys.Intersect(keys, StringComparer.Ordinal).Any()).OrderByDescending(row => row.Id == arriving.Id))
        {
            Project mine = ProjectFile.Read(files.Bytes(row.File));
            if (PieceArrival.IsHere(arriving, mine, whom))
            {
                return (row, mine);
            }
        }

        return null;
    }

    /// <summary>A piece ready to be saved.</summary>
    /// <param name="File">Its project file, or null when the piece here does not change.</param>
    /// <param name="Layer">The sender's marks that came to it, or null.</param>
    private sealed record Ready(Project Piece, bool IsNew, string? File, string? Layer, IReadOnlyList<(string Original, string File, string Name)> Sounds)
    {
        public void Write(Utf8JsonWriter json)
        {
            json.WriteStartObject();
            json.WriteString("id", Piece.Id);
            json.WriteBoolean("new", IsNew);
            json.WriteString("title", Piece.Details.Title.Value);
            if (File is not null)
            {
                json.WriteString("file", File);
            }

            if (Layer is not null)
            {
                json.WriteString("layer", Layer);
            }

            json.WriteStartArray("sounds");
            foreach ((string original, string file, string name) in Sounds)
            {
                json.WriteStartObject();
                json.WriteString("original", original);
                json.WriteString("file", file);
                json.WriteString("name", name);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteEndObject();
        }
    }

    /// <summary>The folder the pieces of a package are made ready in, each file under a name of music-core's own.</summary>
    private sealed class Folder(string path, PackageReader package, PackageFiles files, HashSet<string> leave)
    {
        public static string Named(string folder, string kind, int index) => string.Create(CultureInfo.InvariantCulture, $"{folder.TrimEnd('/')}/{kind}-{index + 1}");

        public Ready Beside(int index, Project mine, Project arriving, IdSource ids)
        {
            // A piece a later build of the app saved is here and stays as it is: this one does not save it.
            Project beside = mine.IsReadOnly ? mine : PieceArrival.Beside(mine, arriving, package.Manifest.Header, ids);
            return ReferenceEquals(beside, mine) ? new Ready(mine, false, null, null, []) : new Ready(beside, false, Saved(index, beside), beside.Received[^1].Id, []);
        }

        public Ready New(int index, Project arriving, IReadOnlySet<string> taken, IdSource ids, DateTimeOffset now)
        {
            PackagedPiece row = package.Manifest.Pieces[index];
            Project piece = PieceArrival.AsNew(arriving, row, package.Manifest.Header, BytesOf, taken, ids, now);
            return new Ready(piece, true, Saved(index, piece), piece.Received.Count > 0 && package.Manifest.Header.For == PackageFor.Another ? piece.Received[^1].Id : null, Sounds(index, piece, row.Files));
        }

        /// <summary>A piece here with the files it missed; its own work stays as it is.</summary>
        public Ready Filled(int index, Project mine, IReadOnlyList<string> missing)
        {
            string[] coming = [.. missing.Where(sha => package.Manifest.Files.Any(file => file.Sha256 == sha))];
            Project filled = mine.IsReadOnly ? mine : PieceArrival.WithFiles(mine, coming, null, BytesOf);
            return new Ready(filled, false, ReferenceEquals(filled, mine) ? null : Saved(index, filled), null, Sounds(index, filled, coming));
        }

        private List<(string, string, string)> Sounds(int index, Project piece, IReadOnlyList<string> coming)
        {
            List<(string, string, string)> sounds = [];
            foreach (PieceOriginal original in piece.Originals.Where(original => original is { Kind: OriginalKind.Audio, Sha256: { } sha } && coming.Contains(sha) && !leave.Contains(sha)))
            {
                string to = Named(path, string.Create(CultureInfo.InvariantCulture, $"sound-{index + 1}"), sounds.Count);
                using (Stream sound = files.Write(to))
                {
                    package.CopyFile(original.Sha256!, sound, files.Copied);
                }

                sounds.Add((original.Id, to, original.FileName));
            }

            return sounds;
        }

        private string Saved(int index, Project piece)
        {
            string to = Named(path, "piece", index);
            files.Write(to, ProjectFile.Save(piece));
            return to;
        }

        private byte[]? BytesOf(string sha256)
        {
            if (leave.Contains(sha256))
            {
                return null;
            }

            using var to = new MemoryStream();
            package.CopyFile(sha256, to, files.Copied);
            return to.ToArray();
        }
    }
}