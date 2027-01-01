using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>Whom a package is made for; it decides what of a piece goes in.</summary>
internal enum PackageFor
{
    /// <summary>Another musician: a copy of the music, with the sender's marks only when they chose so (<see cref="SharedPiece"/>).</summary>
    Another,

    /// <summary>The musician's own other iPad: nothing in it is someone else's, so it has no signature.</summary>
    Self,
}

/// <summary>What the maker of a package says of it as a whole.</summary>
/// <param name="App">The app's version, as it calls itself ("1.39"): told to one whose app is too old to open it.</param>
/// <param name="CreatedAt">When the package was made.</param>
internal sealed record PackageHeader(string App, DateTimeOffset CreatedAt, PackageFor For)
{
    public string App { get; } = !string.IsNullOrWhiteSpace(App) ? App : throw new ArgumentException("A package names the app's version.", nameof(App));

    /// <summary>The playlist's name when the package is a playlist, its pieces in the playlist's order; null for a piece or several.</summary>
    public string? Playlist { get; init => field = PieceMetadata.Clean(value); }

    /// <summary>The name the sender signed their marks with, one line; null without one. Nobody checks it.</summary>
    public string? Signature { get; init => field = PieceMetadata.Clean(value); }
}

/// <summary>One file of a package: a PDF, photos or a recording, as it was added to the piece.</summary>
/// <param name="Sha256">The fingerprint of its bytes, by which an original finds its file and a file its piece.</param>
/// <param name="Name">The file's name, for the window and for the extension of a sound kept on the device.</param>
internal sealed record PackagedFile(string Sha256, long Bytes, OriginalKind Kind, string Name);

/// <summary>A piece of a package as the window shows it before anything is added, without reading the piece.</summary>
/// <param name="Marks">Whether marks of the sender are in it.</param>
/// <param name="Files">The fingerprints of its files, each in <see cref="PackageManifest.Files"/>.</param>
internal sealed record PackagedPiece(string Title, string? Composer, bool HasNotes, bool Marks, IReadOnlyList<string> Files)
{
    /// <summary>
    /// Where each page of the PDF that goes with the piece starts in its notes: its project file says it only beside the PDF's
    /// bytes. Null when no PDF goes, or the sender's piece does not say; the pages are then spread evenly.
    /// </summary>
    public PageMap? Pages { get; init; }
}

/// <summary>What a package holds (docs/package-file.md): who made it and for whom, its pieces in order and its files.</summary>
internal sealed record PackageManifest(PackageHeader Header, IReadOnlyList<PackagedPiece> Pieces, IReadOnlyList<PackagedFile> Files)
{
    /// <summary>The newest version among the project files of its pieces: an app that does not read it refuses the package.</summary>
    public int PieceVersion { get; init; } = ProjectFile.Version;
}