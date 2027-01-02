using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// A piece of a package put into the library (decision record 0051, section 6): whether it is there already, the piece there
/// with the sender's marks beside the musician's own, or a new piece with its files. Pure: nothing is written here.
/// </summary>
internal static class PieceArrival
{
    /// <summary>
    /// Whether <paramref name="arriving"/> is the piece <paramref name="mine"/>: with notes, when the same notes are in it, so
    /// every mark finds its place; without, when they are of the same file (<see cref="SamePiece.Keys"/>). To the musician's own
    /// iPad a piece comes with its id, which says it alone.
    /// </summary>
    public static bool IsHere(Project arriving, Project mine, PackageFor whom)
    {
        ArgumentNullException.ThrowIfNull(arriving);
        ArgumentNullException.ThrowIfNull(mine);
        if (whom == PackageFor.Self)
        {
            return arriving.Id == mine.Id || mine.FormerIds.Contains(arriving.Id) || arriving.FormerIds.Contains(mine.Id);
        }

        return arriving.HasNotes ? NotesIn(mine, arriving) is not null : SamePiece.Keys(arriving).Intersect(SamePiece.Keys(mine, fromBytes: true), StringComparer.Ordinal).Any();
    }

    /// <summary>
    /// The piece here with the sender's marks as a layer of its own; nothing of the musician's changes. The same piece when the
    /// package has no marks for it, and always when it came from the musician's other iPad: nothing in it is someone else's.
    /// </summary>
    public static Project Beside(Project mine, Project arriving, PackageHeader from, IdSource ids)
    {
        ArgumentNullException.ThrowIfNull(mine);
        ArgumentNullException.ThrowIfNull(from);
        return from.For == PackageFor.Another && SenderMarks.On(mine, NotesIn(mine, arriving), arriving, from, ids) is { } layer
            ? mine with { Received = [.. mine.Received, layer] }
            : mine;
    }

    /// <summary>
    /// The piece as it is added beside the library's others: from another musician under an id of its own, their marks a layer
    /// of it; from the musician's other iPad as it is, under its own id unless <paramref name="taken"/> has it. The files that
    /// came with it are in it, but for the recordings, whose sound the app keeps beside the piece.
    /// </summary>
    /// <param name="row">The piece in the package's list, which names its files.</param>
    /// <param name="bytes">A file of the package by its fingerprint; null for one the musician chose to leave.</param>
    /// <param name="taken">The ids of the library's pieces.</param>
    public static Project AsNew(Project arriving, PackagedPiece row, PackageHeader from, Func<string, byte[]?> bytes, IReadOnlySet<string> taken, IdSource ids, DateTimeOffset now)
    {
        ArgumentNullException.ThrowIfNull(arriving);
        ArgumentNullException.ThrowIfNull(row);
        ArgumentNullException.ThrowIfNull(from);
        ArgumentNullException.ThrowIfNull(bytes);
        ArgumentNullException.ThrowIfNull(taken);
        Project piece = WithFiles(arriving, row.Files, row.Pages, bytes);
        if (from.For == PackageFor.Self)
        {
            return taken.Contains(piece.Id) ? piece with { Id = ids.Next("p_", taken), FormerIds = [] } : piece;
        }

        ReceivedMarks? layer = SenderMarks.On(piece, piece.HasNotes ? piece.NotesId : null, arriving, from, ids);
        return SenderMarks.Without(piece) with { Id = ids.Next("p_", taken), FormerIds = [], CreatedAt = now, LastOpened = now, Received = layer is null ? [] : [layer] };
    }

    /// <summary>The Notes of <paramref name="mine"/> that are the working notes of <paramref name="arriving"/>, whatever each musician corrected in them since; null when it has none such.</summary>
    private static string? NotesIn(Project mine, Project arriving) =>
        !arriving.HasNotes ? null
            : mine.HasNotes && mine.Source.AsSpan().SequenceEqual(arriving.Source) ? mine.NotesId
            : mine.Sources.Notes.FirstOrDefault(notes => notes.Music.AsSpan().SequenceEqual(arriving.Source))?.Id;

    /// <summary>
    /// The piece with those of <paramref name="files"/>, named by their fingerprints, that are its PDFs and photos and are not in
    /// it yet; the recordings' sounds are the app's to keep. The same piece when none is.
    /// </summary>
    /// <param name="pages">Where the PDF's pages start in the notes, when it is known; else they are spread over the notes.</param>
    /// <param name="bytes">A file by its fingerprint; null for one that is not to come.</param>
    /// <exception cref="PackageException">A file is not what it is said to be.</exception>
    public static Project WithFiles(Project piece, IReadOnlyCollection<string> files, PageMap? pages, Func<string, byte[]?> bytes)
    {
        ArgumentNullException.ThrowIfNull(piece);
        ArgumentNullException.ThrowIfNull(files);
        ArgumentNullException.ThrowIfNull(bytes);
        Dictionary<string, byte[]> data = new(piece.Sources.Data, StringComparer.Ordinal);
        foreach (PieceOriginal original in piece.Originals.Where(original => original.Kind != OriginalKind.Audio && original.Sha256 is { } sha && files.Contains(sha) && !piece.HasInFile(original)).ToList())
        {
            if (bytes(original.Sha256!) is not { } file)
            {
                continue;
            }

            // A PDF the sender reads in a folder of theirs is in the piece here: that folder is not.
            piece = piece.WithOriginal(original with { Kept = OriginalKept.File, Folder = null });
            if (original.Id == PieceOriginal.DocumentId)
            {
                piece = SamePiece.Pages(piece, piece with { DocumentPages = pages ?? piece.DocumentPages }, file) is { } starts && piece.RelinkDocument(file, starts) is { } whole
                    ? whole : throw PackageException.Damaged("PDF");
            }
            else
            {
                data[original.Id] = file;
            }
        }

        return data.Count == piece.Sources.Data.Count ? piece : piece with { Sources = piece.Sources with { Data = data } };
    }
}