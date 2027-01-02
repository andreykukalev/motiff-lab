using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// The marks of a piece that came in a package, as the layer they become here (decision record 0051, section 6): the sender's
/// pencil, notes, fingering, phrases and bookmarks stand on the same notes of the piece here, the marks on a PDF's pages on
/// the same PDF, found by its fingerprint.
/// </summary>
internal static class SenderMarks
{
    /// <summary>
    /// What the sender of <paramref name="arriving"/> marked, as a layer of <paramref name="mine"/>; null when nothing of it has
    /// its place there. Marks on the pages of a PDF <paramref name="mine"/> never had have none.
    /// </summary>
    /// <param name="notes">The Notes of <paramref name="mine"/> that are the sender's; null when the package has none.</param>
    public static ReceivedMarks? On(Project mine, string? notes, Project arriving, PackageHeader from, IdSource ids)
    {
        Dictionary<string, DocumentMarks> pages = new(StringComparer.Ordinal);
        foreach ((PieceOriginal original, DocumentMarks marks) in PagesOf(arriving))
        {
            if (!marks.IsEmpty && IdIn(mine, original) is { } id)
            {
                pages[id] = marks;
            }
        }

        bool onNotes = notes is not null && (!arriving.Marks.IsEmpty || !arriving.Phrases.IsEmpty || arriving.Bookmarks.Count > 0);
        if (!onNotes && pages.Count == 0)
        {
            return null;
        }

        ReceivedMarks layer = new(ids.Next("rm_", mine.Received.Select(static each => each.Id)), from.Signature, from.CreatedAt, onNotes ? notes : null) { Pages = pages };
        return onNotes ? layer with { Marks = arriving.Marks, Phrases = arriving.Phrases, Categories = arriving.Categories, Bookmarks = arriving.Bookmarks } : layer;
    }

    /// <summary>The piece with none of the marks a package can bring: they are a layer of it instead.</summary>
    public static Project Without(Project piece) => piece with
    {
        Marks = Marks.Empty,
        Phrases = OwnPhrases.None,
        Categories = BookmarkCategory.BuiltIn,
        Bookmarks = [],
        DocumentMarks = DocumentMarks.Empty,
        Sources = piece.Sources with
        {
            Marks = SourcesLayer.None.Marks,
            Removed = [.. piece.Sources.Removed.Select(static removed => removed with { Marks = DocumentMarks.Empty })],
        },
    };

    /// <summary>Every original of the piece, those that stayed with the sender too, with the marks on its pages.</summary>
    private static IEnumerable<(PieceOriginal Original, DocumentMarks Marks)> PagesOf(Project piece) =>
        [.. piece.Originals.Select(original => (original, piece.PageMarksOf(original.Id))), .. piece.Sources.Removed.Select(static removed => (removed.Original, removed.Marks))];

    /// <summary>The id the same file has in <paramref name="mine"/>, one removed there too: its marks wait for it. One with no fingerprint is known only to the piece it came with.</summary>
    private static string? IdIn(Project mine, PieceOriginal original) =>
        mine.Fingerprinted().Originals.Concat(mine.Sources.Removed.Select(static removed => removed.Original))
            .FirstOrDefault(each => original.Sha256 is { } sha ? each.Matches(sha) : each == original)?.Id;
}