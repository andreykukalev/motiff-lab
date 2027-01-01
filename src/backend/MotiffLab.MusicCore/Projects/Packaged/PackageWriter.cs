using System.IO.Compression;
using System.Text;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.File;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// Writes a package into a stream the app gives (docs/package-file.md), a piece at a time, so a library of any size needs the
/// memory of one piece. <see cref="Finish"/> ends it; a stream left without it is no package, and the app deletes the file.
/// </summary>
/// <param name="open">Opens the bytes of an original the project file does not hold: a recording kept beside it, a PDF in the musician's folder.</param>
/// <param name="copied">Told the bytes of each step of a file copied, for the progress the musician sees.</param>
/// <param name="stop">Stops between two steps (<see cref="OperationCanceledException"/>).</param>
internal sealed class PackageWriter(Stream to, PackageHeader header, Func<Project, PieceOriginal, Stream> open, Action<long>? copied = null, CancellationToken stop = default) : IDisposable
{
    private readonly ZipArchive _archive = Started(to, header.CreatedAt);
    private readonly List<PackagedPiece> _pieces = [];
    private readonly List<PackagedFile> _files = [];
    private int _pieceVersion = ProjectFile.Version;

    /// <summary>
    /// Adds a piece with the files of the originals <paramref name="originals"/> names: to another musician a copy of the music
    /// (<see cref="SharedPiece"/>), with the sender's marks when <paramref name="marks"/>; to the musician's own iPad the piece
    /// whole, as it is saved online.
    /// </summary>
    /// <exception cref="ArgumentException">Nothing of the piece would go: it has no notes, and no PDF, photos or recording of it are chosen; or the piece is larger than any app reads.</exception>
    /// <exception cref="InvalidOperationException">A later version of the app saved it: this one does not know all that is in it.</exception>
    public void Add(Project project, IReadOnlySet<string> originals, bool marks)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(originals);
        bool whole = header.For == PackageFor.Self;
        if (project.IsReadOnly)
        {
            throw new InvalidOperationException("A piece saved by a later version of the app is not put into a package.");
        }

        if (!project.HasNotes && !whole && !project.Originals.Any(original => original.Kind is OriginalKind.Pdf or OriginalKind.Images or OriginalKind.Audio && originals.Contains(original.Id)))
        {
            throw new ArgumentException("Nothing of the piece would go into the package.", nameof(originals));
        }

        (Project described, List<string> files) = WithFiles(project, originals);
        Project copy = whole ? described.ForOnline()! : SharedPiece.Of(described, originals, marks, header.CreatedAt);
        byte[] piece = ProjectFile.Write(copy);
        if (piece.Length > PackageArchive.MostPiece)
        {
            throw new ArgumentException("The piece is too large for a package.", nameof(project));
        }

        using (Stream entry = Entry(PackageArchive.PieceEntry(_pieces.Count), CompressionLevel.Optimal))
        {
            entry.Write(piece);
        }

        _pieceVersion = Math.Max(_pieceVersion, FileVersion.Of(copy));
        PieceDetails details = copy.Details;
        _pieces.Add(new PackagedPiece(details.Title.Value, details.Composer?.Value, copy.HasNotes, SharedPiece.HasMarks(copy), files) { Pages = originals.Contains(PieceOriginal.DocumentId) && copy.HasNotes ? project.DocumentPages : null });
    }

    /// <summary>Adds only the files of a piece that comes to the musician's other iPad by itself, saved online («Файлы для моего iPad»).</summary>
    /// <exception cref="InvalidOperationException">The package is for another musician.</exception>
    public void AddFiles(Project project, IReadOnlySet<string> originals)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(originals);
        _ = header.For == PackageFor.Self ? WithFiles(project, originals) : throw new InvalidOperationException("Files without their piece go only to the musician's own iPad.");
    }

    /// <summary>Ends the package with what is in it. The signature stays only with marks it signs.</summary>
    public PackageManifest Finish()
    {
        bool signed = header.For == PackageFor.Another && _pieces.Any(static piece => piece.Marks);
        var manifest = new PackageManifest(signed ? header : header with { Signature = null }, _pieces, _files) { PieceVersion = _pieceVersion };
        using (Stream entry = Entry(PackageArchive.Manifest, CompressionLevel.Optimal))
        {
            entry.Write(PackageManifestFile.Write(manifest));
        }

        _archive.Dispose();
        return manifest;
    }

    public void Dispose() => _archive.Dispose();

    private static ZipArchive Started(Stream to, DateTimeOffset at)
    {
        var archive = new ZipArchive(to, ZipArchiveMode.Create, leaveOpen: true);
        ZipArchiveEntry first = archive.CreateEntry(PackageArchive.MediaTypeEntry, CompressionLevel.NoCompression);
        first.LastWriteTime = at;
        using Stream entry = first.Open();
        entry.Write(Encoding.ASCII.GetBytes(PackageArchive.MediaType));
        return archive;
    }

    private Stream Entry(string name, CompressionLevel level)
    {
        ZipArchiveEntry entry = _archive.CreateEntry(name, level);
        entry.LastWriteTime = header.CreatedAt;
        return entry.Open();
    }

    /// <summary>The files of the originals chosen copied in, each once however many pieces name it, and the piece with their fingerprints as they are.</summary>
    private (Project Project, List<string> Files) WithFiles(Project project, IReadOnlySet<string> originals)
    {
        List<string> files = [];
        foreach (PieceOriginal original in project.Originals.Where(original => originals.Contains(original.Id)))
        {
            PackagedFile file = Packed(project, original);
            if (!files.Contains(file.Sha256))
            {
                files.Add(file.Sha256);
            }

            project = project.WithOriginal(original with { Sha256 = file.Sha256, Bytes = file.Bytes });
        }

        return (project, files);
    }

    /// <summary>
    /// The original's file in the package: the one there already when an earlier piece brought the same bytes, else copied in,
    /// stored as it is, since a PDF and a recording are packed already. The bytes are fingerprinted first, whatever the
    /// description says: a large recording has no fingerprint, and a file in the musician's folder may have changed since.
    /// </summary>
    /// <exception cref="IOException">The file changed while it was copied.</exception>
    private PackagedFile Packed(Project project, PieceOriginal original)
    {
        string sha;
        using (Stream from = BytesOf(project, original))
        {
            sha = PackageArchive.Copy(from, Stream.Null, long.MaxValue, null, stop).Sha256;
        }

        if (_files.Find(each => each.Sha256 == sha) is { } there)
        {
            return there;
        }

        using Stream again = BytesOf(project, original);
        using Stream entry = Entry(PackageArchive.FileEntry(_files.Count), CompressionLevel.NoCompression);
        (string copiedSha, long bytes) = PackageArchive.Copy(again, entry, long.MaxValue, copied, stop);
        if (copiedSha != sha)
        {
            throw new IOException($"\"{original.FileName}\" changed while it was put into the package.");
        }

        var file = new PackagedFile(sha, bytes, original.Kind, original.FileName);
        _files.Add(file);
        return file;
    }

    private Stream BytesOf(Project project, PieceOriginal original) =>
        InFile(project, original) is { } bytes ? new MemoryStream(bytes, writable: false) : open(project, original);

    /// <summary>The bytes of an original the project file holds (<see cref="Project.HasInFile"/>); null for one kept outside it. A linked PDF the app has open is there too.</summary>
    private static byte[]? InFile(Project project, PieceOriginal original) => original.Id switch
    {
        PieceOriginal.DocumentId => project.Document,
        PieceOriginal.SourceFileId when project.HasNotes => project.Source,
        _ => project.FindPerformance(original.Id) is { Source: Performance.PerformanceSource.Midi } midi ? midi.Midi : project.Sources.Data.GetValueOrDefault(original.Id),
    };
}