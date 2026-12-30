using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// Notes the musician removed from the piece while its PDF stays (version 28, #1435): kept whole in the file, shown nowhere, so
/// they come back as they were, on this device or another (docs/project-file.md, "Removed notes").
/// </summary>
/// <param name="Notes">The notes as other Notes keep them: music, corrections, Check flags and what was marked on them.</param>
/// <param name="At">When they were removed.</param>
public sealed record RemovedNotes(OtherNotes Notes, DateTimeOffset At)
{
    /// <summary>
    /// They were the working notes, and the piece has had none since: the musician's phrases, bookmarks, labels and the rest
    /// kept in ticks with the piece still stand in the bars of these notes, and wait for them or for notes read again.
    /// </summary>
    public bool HoldsWork { get; init; }
}

/// <summary>The piece with notes read again after the ones before were removed (<see cref="NotesRemoval.ReadAgain"/>).</summary>
/// <param name="Followed">What of the work followed the music into them; null when there was none, or either notes do not open.</param>
/// <param name="Bars">How many bars the notes before had and these have; null when either do not open.</param>
internal sealed record NotesReadAgain(Project Project, FollowedWork? Followed, (int Before, int Now)? Bars);

/// <summary>
/// Removing Notes with the way back (#1435; <see cref="NotesOperations"/> for the rest of the operations on Notes). Pure.
/// </summary>
internal static class NotesRemoval
{
    /// <summary>
    /// The piece without the Notes <paramref name="id"/>, kept whole for <see cref="WithNotesBack"/>. The working notes go only
    /// from a piece with a PDF, which it is then; the title and composer they said stay the piece's, and the musician's work in
    /// their ticks waits (<see cref="RemovedNotes.HoldsWork"/>). A version compared goes for good (<see cref="NotesOperations.DeleteNotes"/>).
    /// </summary>
    /// <exception cref="KeyNotFoundException">The piece has no Notes with the id.</exception>
    /// <exception cref="InvalidOperationException">They are the working notes of a piece with no PDF, or take bars from versions or an assembly.</exception>
    public static Project RemoveNotes(this Project project, string id, DateTimeOffset at)
    {
        ArgumentNullException.ThrowIfNull(project);
        if (!project.HasNotes || id != project.NotesId)
        {
            return project.Sources.Notes.Any(notes => notes.Id == id) ? project.Without(id, at) : project.DeleteNotes(id);
        }

        if (project.TakesBars)
        {
            throw new InvalidOperationException("The working notes take bars from versions or an assembly: undo it before they are removed.");
        }

        return project.DescribesDocument || project.Document is not null ? project.Without(id, at)
            : throw new InvalidOperationException("The working notes are all the piece has: remove the piece instead.");
    }

    /// <summary>
    /// The piece with the removed Notes <paramref name="id"/> back as they were: the working notes again while the work waits for
    /// them, else other Notes beside those the piece has now.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No Notes removed have the id.</exception>
    public static Project WithNotesBack(this Project project, string id)
    {
        ArgumentNullException.ThrowIfNull(project);
        RemovedNotes removed = project.Sources.RemovedNotes.FirstOrDefault(each => each.Notes.Id == id) ?? throw new KeyNotFoundException($"There are no removed Notes {id}.");
        SourcesLayer left = project.Sources with { RemovedNotes = [.. project.Sources.RemovedNotes.Where(each => each != removed)] };
        return removed.HoldsWork && !project.HasNotes
            ? (project with { Sources = left }).Working(removed.Notes, id)
            : project with { Sources = left with { Notes = [.. left.Notes, removed.Notes] } };
    }

    /// <summary>
    /// The drafts the piece shows: all but those made wholly of its own notes since removed (<see cref="SourcesLayer.RemovedNotes"/>), which
    /// wait in the file for them (#1435).
    /// </summary>
    public static IEnumerable<Draft> ShownDrafts(this Project project)
    {
        ArgumentNullException.ThrowIfNull(project);
        HashSet<string> removed = [.. project.Sources.RemovedNotes.Select(static each => each.Notes.Id)];
        return project.Drafts.Where(draft => !draft.Variants.Any() || !draft.Variants.All(variant => variant.From.Project is null && removed.Contains(variant.From.Notes)));
    }

    /// <summary>The Notes the work waits for; null when the piece has notes, or never had.</summary>
    public static RemovedNotes? WaitedFor(this Project project)
    {
        ArgumentNullException.ThrowIfNull(project);
        return project.HasNotes ? null : project.Sources.RemovedNotes.FirstOrDefault(static each => each.HoldsWork);
    }

    /// <summary>
    /// The piece with <paramref name="notes"/> its working notes where the ones before were removed: the work follows the music
    /// from those by bars (<see cref="FollowedWork"/>), and so do the fingers on notes that are the same in both and the margin
    /// notes of bars that are there. The removed ones stay as they were removed, with all that was marked on them.
    /// </summary>
    /// <exception cref="InvalidOperationException">The piece has notes, or never had.</exception>
    public static NotesReadAgain ReadAgain(this Project project, OtherNotes notes)
    {
        RemovedNotes before = project.WaitedFor() ?? throw new InvalidOperationException("No removed notes wait to be read again.");
        Project was = project.WithNotesBack(before.Notes.Id);
        Project made = was.AddNotes(notes).MakeWorking(notes.Id, out FollowedWork? followed).Without(before.Notes.Id, before.At);
        if (FollowedWork.Seen(was) is not { } earlier || FollowedWork.Seen(made) is not { } now)
        {
            return new NotesReadAgain(made, followed, null);
        }

        IReadOnlyDictionary<string, string> same = ReadingCarry.SameNotes(earlier, now);
        var match = new ReadingMatch(earlier, now);
        return new NotesReadAgain(
            made with
            {
                Marks = made.Marks with
                {
                    Fingering = [.. was.Marks.Fingering.Where(finger => same.ContainsKey(finger.NoteId)).Select(finger => new Fingering(same[finger.NoteId], finger.Finger))],
                    Notes = [.. was.Marks.Notes.Select(note => (Note: note, Place: match.Place(note.Span))).Where(static each => each.Place.Matched).Select(static each => each.Note with { Span = each.Place.Span })],
                },
            },
            followed,
            (Bars(earlier), Bars(now)));
    }

    /// <summary>The Notes gone into <see cref="SourcesLayer.RemovedNotes"/>, whatever else the piece has.</summary>
    internal static Project Without(this Project project, string id, DateTimeOffset at)
    {
        if (!project.HasNotes || id != project.NotesId)
        {
            OtherNotes other = project.Sources.Notes.First(notes => notes.Id == id);
            return project with { Sources = project.Sources with { Notes = [.. project.Sources.Notes.Where(notes => notes != other)], RemovedNotes = [.. project.Sources.RemovedNotes, new RemovedNotes(other, at)] } };
        }

        PieceDetails details = project.Details;
        static string? Written(Attributed<string>? detail) => detail is { } said && said.Attribution == Attribution.Imported ? said.Value : null;
        return project with
        {
            NotesId = Project.FirstNotesId,
            FileName = project.DocumentFileName,
            Source = [],
            KeptProvenance = null,
            Edits = NoteEditLog.Empty,
            Check = null,
            Scan = null,
            Transcription = null,
            DocumentPages = null,
            ReadFrom = null,
            Layout = null,
            Marks = Marks.Empty,
            Metadata = new PieceMetadata(project.Metadata.Title ?? Written(details.Title), project.Metadata.Composer ?? Written(details.Composer), project.Metadata.Tags, project.Metadata.Playlists),
            // What was made on these notes names them, as when others are working.
            Motifs = [.. project.Motifs.Select(motif => motif with { Notes = motif.Notes ?? id })],
            Observations = [.. project.Observations.Select(observation => observation.Variation is null ? observation : observation with { Notes = observation.Notes ?? id })],
            Sources = project.Sources with { RemovedNotes = [.. project.Sources.RemovedNotes, new RemovedNotes(project.WorkingNotes(), at) { HoldsWork = true }] },
        };
    }

    private static int Bars(ImportedPiece piece) => piece.Meter.BarAt(new Time.Tick(Math.Max(0, piece.End.Value - 1))).Number - piece.Meter.FirstBarNumber + 1;
}