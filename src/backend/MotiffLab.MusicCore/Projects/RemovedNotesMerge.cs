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
    public static MergedProject? Merged(Project winner, Project loser, Project? @base)
    {
        ArgumentNullException.ThrowIfNull(winner);
        ArgumentNullException.ThrowIfNull(loser);
        if (new[] { winner, loser, @base }.All(static copy => copy is null || copy.Sources.RemovedNotes.Count == 0))
        {
            return ProjectMerge.Merged(winner, loser, @base);
        }

        (Project mine, Project theirs, Project? before) = OnOneNotes(Back(winner), Back(loser), @base is null ? null : Back(@base));
        if (ProjectMerge.Merged(mine, theirs, before) is not { } merged)
        {
            return null;
        }

        Project kept = StillRemoved(winner, loser, @base).Aggregate(merged.Project, static (project, removed) => Removed(project, removed.Notes.Id, removed.At));
        return merged with { Project = ProjectFile.Write(kept).AsSpan().SequenceEqual(ProjectFile.Write(winner)) ? winner : kept };
    }

    /// <summary>The copy with every removed Notes back in it.</summary>
    private static Project Back(Project copy) => copy.Sources.RemovedNotes.Aggregate(copy, static (project, removed) => project.WithNotesBack(removed.Notes.Id));

    /// <summary>The Notes removed in both copies, and in one where the other did not take them back since the base; the time is the later.</summary>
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
                yield return mine.At >= theirs.At ? mine : theirs;
            }
            else if (In(@base, id) is null || !Has(mine is null ? winner : loser, id))
            {
                yield return removed;
            }
        }
    }

    /// <summary>The merged piece without the Notes, as they were removed; with them where bars were taken into them meanwhile, which only the musician undoes.</summary>
    private static Project Removed(Project project, string id, DateTimeOffset at)
    {
        bool working = project.HasNotes && project.NotesId == id;
        return (working && !project.TakesBars) || project.Sources.Notes.Any(notes => notes.Id == id) ? project.Without(id, at) : project;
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
