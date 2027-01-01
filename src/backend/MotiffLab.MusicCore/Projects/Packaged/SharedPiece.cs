using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// A piece as it goes to another musician (decision record 0051, section 3): its notes as the sender sees them, what it is
/// called, the descriptions of the originals that go with it, and the sender's marks when they chose so. It is made anew
/// from what may go, never by taking away what may not: a field the project file gains later stays home until it is put here.
/// </summary>
internal static class SharedPiece
{
    /// <summary>
    /// The copy of <paramref name="project"/> with the originals <paramref name="originals"/> names, their bytes apart from it,
    /// and, with <paramref name="marks"/>, the pencil, notes, fingering, phrases and bookmarks of the sender. An original that
    /// stays home is a removed one of the copy: the notes still say what they were read from, and the same file added there
    /// takes its place.
    /// </summary>
    /// <param name="at">When the package is made: the copy counts as made and opened then, not when the sender worked at it.</param>
    public static Project Of(Project project, IReadOnlySet<string> originals, bool marks, DateTimeOffset at)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(originals);
        if (!project.HasNotes)
        {
            (project, originals) = PdfFirst(project, originals);
        }

        HashSet<string> named = [.. project.WorkingProvenance.From.Select(static source => source.Original)];
        // What the sender removed is told only where the notes were made from it, and its marks are gone for them too.
        IEnumerable<RemovedOriginal> removed = project.Sources.Removed.Where(removed => named.Contains(removed.Original.Id)).Select(removed => new RemovedOriginal(Described(removed.Original), at));
        return Copy(project, originals, [.. StaysHome(project, originals, marks, at), .. removed], marks, at);
    }

    /// <summary>
    /// The piece of a package someone else made, by the same rule: whoever wrote the package, nothing comes in that this app
    /// would not send. The originals that stayed with the sender keep their marks when <paramref name="marks"/> came.
    /// </summary>
    public static Project Received(Project piece, bool marks, DateTimeOffset at)
    {
        ArgumentNullException.ThrowIfNull(piece);
        HashSet<string> originals = [.. piece.Originals.Select(static original => original.Id)];
        return Copy(piece, originals, [.. piece.Sources.Removed.Select(removed => new RemovedOriginal(Described(removed.Original), at) { Marks = marks ? PageMarks(removed.Marks) : DocumentMarks.Empty })], marks, at);
    }

    private static Project Copy(Project project, IReadOnlySet<string> originals, IReadOnlyList<RemovedOriginal> away, bool marks, DateTimeOffset at)
    {
        var sent = SentNotes.Of(project);
        Project music = Music(project, sent, at) with
        {
            KeptOriginals = [.. project.Originals.Where(original => Goes(original, originals)).Select(Described)],
        };
        music = Named(music with { Sources = SourcesLayer.None with { Removed = away } }, project.Details);
        return marks ? Marked(music, project, sent) : music;
    }

    /// <summary>Whether any of the marks a sender can add are in the piece.</summary>
    public static bool HasMarks(Project project) =>
        !project.Marks.IsEmpty || project.Bookmarks.Count > 0 || !project.Phrases.IsEmpty || !project.DocumentMarks.IsEmpty
        || project.Sources.Marks.Values.Any(static marks => !marks.IsEmpty) || project.Sources.Removed.Any(static removed => !removed.Marks.IsEmpty);

    /// <summary>The notes the sender sees, with where they came from; corrections they turned off are not seen and stay home.</summary>
    private static Project Music(Project project, SentNotes sent, DateTimeOffset at) =>
        new(project.Id, project.FileName, project.Source, at, at, [], [])
        {
            NotesId = project.NotesId,
            KeptProvenance = project.HasNotes ? project.WorkingProvenance : null,
            Edits = sent.Edits,
            Check = project.Check is null ? null : [.. project.Check.Where(static flag => flag.Source != CheckSource.Performance)],
            Scan = project.Scan is { } scan ? scan with { Marks = [], UnknownMarks = [] } : null,
            Transcription = project.Transcription,
            Layout = project.Layout,
            PlayerTempo = project.PlayerTempo,
            PartOf = project.PartOf,
            // Notes put together from several sources are the notes themselves.
            Assembly = project.Assembly.Applied is null ? PieceAssembly.Empty : project.Assembly,
        };

    /// <summary>The copy called as the sender's library calls the piece; their tags are their own.</summary>
    private static Project Named(Project copy, PieceDetails details)
    {
        PieceDetails own = copy.Details;
        string? title = details.Title.Value == own.Title.Value ? null : details.Title.Value;
        string? composer = details.Composer?.Value == own.Composer?.Value ? null : details.Composer?.Value;
        return copy with { Metadata = new PieceMetadata(title, composer, null, null) };
    }

    private static Project Marked(Project music, Project project, SentNotes sent) => music with
    {
        Marks = project.Marks with { Unknown = [], Fingering = [.. project.Marks.Fingering.Select(finger => sent.Ids.GetValueOrDefault(finger.NoteId) is { } id ? new Fingering(id, finger.Finger) : finger)] },
        // Where the sender stopped is their work, not a mark.
        Phrases = OwnPhrases.Of(project.Phrases.Spans, project.Phrases.Cuts, project.Phrases.Names, project.Phrases.PartNames, remembered: null, project.Phrases.ToEnd),
        Categories = project.Categories,
        Bookmarks = project.Bookmarks,
        DocumentMarks = music.FindOriginal(PieceOriginal.DocumentId) is null ? DocumentMarks.Empty : PageMarks(project.DocumentMarks),
        Sources = music.Sources with
        {
            Marks = project.Sources.Marks.Where(pages => music.FindOriginal(pages.Key) is not null).ToDictionary(static pages => pages.Key, static pages => PageMarks(pages.Value), StringComparer.Ordinal),
        },
    };

    /// <summary>
    /// A piece with no notes is its PDF or photos, <see cref="PieceOriginal.DocumentId"/>. When the sender keeps those home and
    /// sends others, the two change places in the copy, each with the marks on its pages; else the piece and the ids as they are.
    /// </summary>
    private static (Project Project, IReadOnlySet<string> Originals) PdfFirst(Project project, IReadOnlySet<string> originals)
    {
        if (originals.Contains(PieceOriginal.DocumentId) || project.FindOriginal(PieceOriginal.DocumentId) is not { } home
            || project.Originals.FirstOrDefault(original => original.Kind is OriginalKind.Pdf or OriginalKind.Images && originals.Contains(original.Id)) is not { } goes)
        {
            return (project, originals);
        }

        DocumentMarks homes = project.DocumentMarks;
        PartOf? part = project.PartOf is not { } place ? null
            : place.Original == home.Id ? place.Under(goes.Id)
            : place.Original == goes.Id ? place.Under(home.Id)
            : place;
        Project swapped = (project with { Document = null, DocumentMarks = project.PageMarksOf(goes.Id), PartOf = part })
            .WithOriginal(PieceOriginals.Renamed(goes, home.Id)).WithOriginal(PieceOriginals.Renamed(home, goes.Id)).WithPageMarks(goes.Id, homes);
        return (swapped, new HashSet<string>(originals.Where(id => id != goes.Id)) { home.Id });
    }

    private static DocumentMarks PageMarks(DocumentMarks marks) => marks with { Unknown = [] };

    /// <summary>The file the notes were imported from is the notes themselves; any other original goes only when chosen.</summary>
    private static bool Goes(PieceOriginal original, IReadOnlySet<string> originals) => original.Id == PieceOriginal.SourceFileId || originals.Contains(original.Id);

    /// <summary>The description without where the file lay and which of the sender's devices has it.</summary>
    private static PieceOriginal Described(PieceOriginal original) =>
        new(original.Id, original.Kind, original.FileName, original.Kind == OriginalKind.Audio ? OriginalKept.Device : OriginalKept.File, original.AddedAt)
        {
            Name = original.Name,
            Sha256 = original.Sha256,
            Bytes = original.Bytes,
            Pages = original.Pages,
            DurationMs = original.DurationMs,
        };

    /// <summary>The originals left out, with the marks on their pages when marks go: the recipient may have the same file.</summary>
    private static IEnumerable<RemovedOriginal> StaysHome(Project project, IReadOnlySet<string> originals, bool marks, DateTimeOffset at) =>
        project.Originals.Where(original => !Goes(original, originals))
            .Select(original => new RemovedOriginal(Described(original), at) { Marks = marks ? PageMarks(project.PageMarksOf(original.Id)) : DocumentMarks.Empty });
}