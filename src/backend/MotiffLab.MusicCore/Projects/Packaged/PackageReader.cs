using System.IO.Compression;

using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// Reads a package from a stream the app gives (docs/package-file.md): what it holds at once, then each piece and each file
/// when it is asked for. It trusts nothing the file says of itself: every size is a limit, every file is checked against its
/// fingerprint, and a piece for another musician is cleaned of what never goes, whoever wrote the package.
/// </summary>
internal sealed class PackageReader : IDisposable
{
    /// <summary>The most the list of a package, and a piece of it without its files, may unpack to: far above any real one.</summary>
    private const long MostManifest = 16L * 1024 * 1024;

    private const long MostPiece = 200L * 1024 * 1024;

    private readonly ZipArchive _archive;

    private PackageReader(ZipArchive archive, PackageManifest manifest) => (_archive, Manifest) = (archive, manifest);

    public PackageManifest Manifest { get; }

    /// <summary>Opens the package <paramref name="from"/> holds, a stream that can seek, which stays the caller's.</summary>
    /// <exception cref="PackageException">Why it does not open.</exception>
    public static PackageReader Open(Stream from)
    {
        ArgumentNullException.ThrowIfNull(from);
        byte[] start = new byte[128];
        int read = from.ReadAtLeast(start, start.Length, throwOnEndOfStream: false);
        if (!PackageArchive.IsPackage(start.AsSpan(0, read)))
        {
            throw new PackageException(PackageFailure.NotAPackage, "This is not a package.");
        }

        from.Position = 0;
        return Whole("end", () =>
        {
            var archive = new ZipArchive(from, ZipArchiveMode.Read, leaveOpen: true);
            try
            {
                PackageManifest manifest = PackageManifestFile.Read(PackageArchive.Bytes(Entry(archive, PackageArchive.Manifest), MostManifest));
                return new PackageReader(archive, HasAll(archive, manifest) ? manifest : throw PackageException.Damaged("files"));
            }
            catch
            {
                archive.Dispose();
                throw;
            }
        });
    }

    /// <summary>The piece at <paramref name="index"/> of <see cref="PackageManifest.Pieces"/>, without the bytes of its files.</summary>
    /// <exception cref="PackageException">It is damaged, or a later version made it.</exception>
    public Project Piece(int index) => Whole("piece", () =>
    {
        Project piece = ProjectFile.Read(PackageArchive.Bytes(Entry(_archive, PackageArchive.PieceEntry(index)), MostPiece));
        if (piece.IsReadOnly)
        {
            throw new PackageException(PackageFailure.Newer, "The piece was saved by a later version of the app.") { App = Manifest.Header.App };
        }

        return Manifest.Header.For == PackageFor.Self ? piece
            : SharedPiece.Received(piece, Manifest.Pieces[index].Marks, Manifest.Header.CreatedAt);
    });

    /// <summary>
    /// Writes the file <paramref name="sha256"/> names into <paramref name="to"/>. Only after it returns are the bytes the ones
    /// that were sent: the app writes them aside and puts them in their place then.
    /// </summary>
    /// <exception cref="PackageException">The file is damaged.</exception>
    /// <exception cref="OperationCanceledException">The musician stopped it.</exception>
    public void CopyFile(string sha256, Stream to, Action<long>? copied = null, CancellationToken stop = default)
    {
        int index = Manifest.Files.Select(static file => file.Sha256).ToList().IndexOf(sha256);
        PackagedFile file = index >= 0 ? Manifest.Files[index] : throw new KeyNotFoundException($"The package has no file {sha256}.");
        (string Sha256, long Bytes) written = Whole("file", () =>
        {
            using Stream from = Entry(_archive, PackageArchive.FileEntry(index)).Open();
            return PackageArchive.Copy(from, to, file.Bytes, copied, stop);
        });
        if (written != (file.Sha256, file.Bytes))
        {
            throw PackageException.Damaged("file");
        }
    }

    public void Dispose() => _archive.Dispose();

    private static ZipArchiveEntry Entry(ZipArchive archive, string name) => archive.GetEntry(name) ?? throw PackageException.Damaged(name);

    /// <summary>Whether every piece and file the package lists is in it, each file of the size listed: seen at once, before anything is added.</summary>
    private static bool HasAll(ZipArchive archive, PackageManifest manifest) =>
        manifest.Pieces.Select((_, index) => archive.GetEntry(PackageArchive.PieceEntry(index))).All(static entry => entry is not null)
        && manifest.Files.Select((file, index) => archive.GetEntry(PackageArchive.FileEntry(index))?.Length == file.Bytes).All(static there => there);

    /// <summary>What <paramref name="read"/> reads, any fault of the archive or of a piece in it told as the package's own.</summary>
    private static T Whole<T>(string what, Func<T> read)
    {
        try
        {
            return read();
        }
        catch (Exception reason) when (reason is InvalidDataException or ProjectFileException or EndOfStreamException)
        {
            throw PackageException.Damaged(what, reason);
        }
    }
}