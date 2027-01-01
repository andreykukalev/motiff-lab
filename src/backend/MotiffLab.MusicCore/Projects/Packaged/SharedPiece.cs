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
        Project music = Music(project, at) with
        {
            KeptOriginals = [.. project.Originals.Where(original => Goes(original, originals)).Select(Described)],
        };
        music = Named(music with { Sources = SourcesLayer.None with { Removed = away } }, project.Details);
        return marks ? Marked(music, project) : music;
    }

    /// <summary>Whether any of the marks a sender can add are in the piece.</summary>
    public static bool HasMarks(Project project) =>
        !project.Marks.IsEmpty || project.Bookmarks.Count > 0 || !project.Phrases.IsEmpty || !project.DocumentMarks.IsEmpty
        || project.Sources.Marks.Values.Any(static marks => !marks.IsEmpty) || project.Sources.Removed.Any(static removed => !removed.Marks.IsEmpty);

    /// <summary>The notes the sender sees, with where they came from; corrections they turned off are not seen and stay home.</summary>
    private static Project Music(Project project, DateTimeOffset at)
    {
        Performance.SavedPerformance[] taken = [.. project.Performances.Where(static version => version.Taken.Count > 0)];
        return new Project(project.Id, project.FileName, project.Source, at, at, [], [])
        {
            NotesId = project.NotesId,
            KeptProvenance = project.HasNotes ? project.WorkingProvenance : null,
            Edits = project.EditsOff ? NoteEditLog.Empty : project.Edits,
            Check = project.Check is null ? null : [.. project.Check.Where(flag => taken.Length > 0 || flag.Source != CheckSource.Performance)],
            Scan = project.Scan is { } scan ? scan with { Marks = [], UnknownMarks = [] } : null,
            Transcription = project.Transcription,
            Layout = project.Layout,
            PlayerTempo = project.PlayerTempo,
            PartOf = project.PartOf,
            // Bars taken into the notes, and notes put together from several sources, are the notes themselves.
            Performances = taken,
            Assembly = project.Assembly.Applied is null ? PieceAssembly.Empty : project.Assembly,
        };
    }

    /// <summary>The copy called as the sender's library calls the piece; their tags are their own.</summary>
    private static Project Named(Project copy, PieceDetails details)
    {
        PieceDetails own = copy.Details;
        string? title = details.Title.Value == own.Title.Value ? null : details.Title.Value;
        string? composer = details.Composer?.Value == own.Composer?.Value ? null : details.Composer?.Value;
        return copy with { Metadata = new PieceMetadata(title, composer, null, null) };
    }

    private static Project Marked(Project music, Project project) => music with
    {
        Marks = project.Marks with { Unknown = [] },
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