namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// The merge of two copies where Notes were removed on one or both (#1435; docs/project-file.md, "Removed notes"): the removed
/// Notes are laid back in each copy, the copies merge as ever (<see cref="ProjectMerge"/>), so what the other device did in
/// them meanwhile is held with them, and then they are removed again. A removal since the base goes through, and one taken
/// back since the base is taken back; with no base a removal stands, for nothing is lost by it. Where one copy is on other
/// working notes since, its own or read again, each copy's work follows the music into those first. Pure.
/// </summary>
internal static class RemovedNotesMerge
{
    /// <summary>As <see cref="ProjectMerge.Merged"/>, null when that refuses.</summary>
    public static MergedProject? Merged(Project winner, Project loser, Project? @base) => Over(winner, loser, @base, ProjectMerge.Merged);

    /// <summary>The winner with the loser's sources (<see cref="SourcesMerge.Merged"/>), where <see cref="Merged"/> refuses and the loser is kept beside.</summary>
    public static MergedProject Unmerged(Project winner, Project loser, Project? @base) => Over(winner, loser, @base, SourcesMerge.Merged)!;

    private static MergedProject? Over(Project winner, Project loser, Project? @base, Func<Project, Project, Project?, MergedProject?> merge)
    {
        ArgumentNullException.ThrowIfNull(winner);
        ArgumentNullException.ThrowIfNull(loser);
        if (new[] { winner, loser, @base }.All(static copy => copy is null || copy.Sources.RemovedNotes.Count == 0))
        {
            return merge(winner, loser, @base);
        }

        (Project mine, Project theirs, Project? before) = OnOneNotes(Back(winner), Back(loser), @base is null ? null : Back(@base));
        if (merge(mine, theirs, before) is not { } merged)
        {
            return null;
        }

        Project kept = StillRemoved(winner, loser, @base).Aggregate(merged.Project, Removed);
        return merged with { Project = ProjectFile.Write(kept).AsSpan().SequenceEqual(ProjectFile.Write(winner)) ? winner : kept };
    }

    /// <summary>The copy with every removed Notes back in it.</summary>
    private static Project Back(Project copy) => copy.Sources.RemovedNotes.Aggregate(copy, static (project, removed) => project.WithNotesBack(removed.Notes.Id));

    /// <summary>The Notes removed in both copies, and in one where the other did not take them back since the base; the time is the later, and they were the working ones if either copy removed them so.</summary>
    private static IEnumerable<RemovedNotes> StillRemoved(Project winner, Project loser, Project? @base)
    {
        static RemovedNotes? In(Project? copy, string id) => copy?.Sources.RemovedNotes.FirstOrDefault(removed => removed.Notes.Id == id);
        static bool Has(Project copy, string id) => (copy.HasNotes && copy.NotesId == id) || copy.Sources.Notes.Any(notes => notes.Id == id);
        foreach (RemovedNotes removed in winner.Sources.RemovedNotes.Concat(loser.Sources.RemovedNotes.Where(theirs => In(winner, theirs.Notes.Id) is null)))
        {
            string id = removed.Notes.Id;
            RemovedNotes? mine = In(winner, id), theirs = In(loser, id);
            if (mine is not null && theirs is not null)
            {
                yield return (mine.At >= theirs.At ? mine : theirs) with { HoldsWork = mine.HoldsWork || theirs.HoldsWork };
            }
            else if (In(@base, id) is null || !Has(mine is null ? winner : loser, id))
            {
                yield return removed;
            }
        }
    }

    /// <summary>
    /// The merged piece without the Notes, as they were removed. With them where they are its working ones and one iPad removed them
    /// only as others, which the other made the main ones since; where bars were taken into them, which only the musician undoes; and
    /// where the PDF is gone, for they are all the piece has.
    /// </summary>
    private static Project Removed(Project project, RemovedNotes removed)
    {
        string id = removed.Notes.Id;
        bool goes = project.HasNotes && project.NotesId == id
            ? removed.HoldsWork && !project.TakesBars && (project.DescribesDocument || project.Document is not null)
            : project.Sources.Notes.Any(notes => notes.Id == id);
        return goes ? project.Without(id, removed.At) : project;
    }

    /// <summary>
    /// The copies all on the working notes the merge comes to: those of the copy that changed them since the base, or that has
    /// any. As they are where both copies changed them, which is a conflict as ever.
    /// </summary>
    private static (Project Mine, Project Theirs, Project? Base) OnOneNotes(Project mine, Project theirs, Project? before)
    {
        Project? on = SameWorking(mine, theirs) ? null
            : !mine.HasNotes || (before is not null && theirs.HasNotes && SameWorking(mine, before)) ? theirs
            : !theirs.HasNotes || (before is not null && SameWorking(theirs, before)) ? mine
            : null;
        return on is null || new[] { mine, theirs, before }.Any(static copy => copy?.TakesBars == true) ? (mine, theirs, before)
            : (On(mine, on), On(theirs, on), before is null ? null : On(before, on));
    }

    private static bool SameWorking(Project one, Project other) => one.HasNotes == other.HasNotes && one.NotesId == other.NotesId;

    /// <summary>The copy with the working notes of <paramref name="other"/> its own, its work following the music into them.</summary>
    private static Project On(Project copy, Project other)
    {
        string id = other.NotesId;
        return SameWorking(copy, other) ? copy
            : (copy.Sources.Notes.Any(notes => notes.Id == id) ? copy : copy.AddNotes(other.WorkingNotes())).MakeWorking(id, out _);
    }
}