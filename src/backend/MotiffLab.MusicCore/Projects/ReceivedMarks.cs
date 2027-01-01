using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// What another musician marked on the piece and sent in a package, kept as a layer of its own (project file 29, decision
/// record 0051, section 6): shown or hidden apart from the musician's own marks, never changed here, removed whole.
/// </summary>
/// <param name="Id">The layer's id, random: two packages of one sender are two layers.</param>
/// <param name="Signature">How the sender signed them, as they wrote it; null when they did not.</param>
/// <param name="At">When the package was made.</param>
/// <param name="Notes">
/// The Notes of this piece the marks stand on, in their ticks and on their notes' ids: while others are the working ones, the
/// marks wait with these, as the musician's own pencil does. Null for a piece that had no notes: only its pages are marked.
/// </param>
public sealed record ReceivedMarks(string Id, string? Signature, DateTimeOffset At, string? Notes)
{
    public string Id { get; } = !string.IsNullOrWhiteSpace(Id) ? Id : throw new ArgumentException("A layer of marks has an id.", nameof(Id));

    public Marks Marks { get; init; } = Marks.Empty;

    public OwnPhrases Phrases { get; init; } = OwnPhrases.None;

    /// <summary>The sender's categories of bookmarks, by the ids <see cref="Bookmarks"/> name them with.</summary>
    public IReadOnlyList<BookmarkCategory> Categories { get; init; } = BookmarkCategory.BuiltIn;

    public IReadOnlyList<Bookmark> Bookmarks { get; init; } = [];

    /// <summary>The marks on the pages of this piece's PDFs, by the original's id.</summary>
    public IReadOnlyDictionary<string, DocumentMarks> Pages { get; init; } = new Dictionary<string, DocumentMarks>(StringComparer.Ordinal);

    /// <summary>The layer once the Notes it stands on are deleted: the marks on the pages; null when it has none.</summary>
    internal ReceivedMarks? WithoutNotes() =>
        Pages.Count == 0 ? null : new ReceivedMarks(Id, Signature, At, null) { Pages = Pages };
}