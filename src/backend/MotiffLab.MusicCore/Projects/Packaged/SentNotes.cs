using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Performance;

namespace MotiffLab.MusicCore.Projects.Packaged;

/// <summary>
/// The corrections that give another musician the notes the sender sees. Bars the sender took from a performance go as
/// corrections too: the performance itself, which may be the sender's own playing, stays home.
/// </summary>
/// <param name="Edits">The sender's corrections, then the bars taken, note by note.</param>
/// <param name="Ids">The id a note taken from a performance goes under, by the id it has at the sender's.</param>
internal sealed record SentNotes(NoteEditLog Edits, IReadOnlyDictionary<string, string> Ids)
{
    public static SentNotes Of(Project project)
    {
        ArgumentNullException.ThrowIfNull(project);
        NoteEditLog edits = project.EditsOff ? NoteEditLog.Empty : project.Edits;
        Dictionary<string, string> ids = new(StringComparer.Ordinal);
        // An assembly holds the notes as they were put together, the bars taken before it among them.
        if (project.Assembly.Applied is not null || !project.TakenBars.Any())
        {
            return new SentNotes(edits, ids);
        }

        IReadOnlyList<Note> imported = OpenedProject.Read(project).Notes;
        IReadOnlyList<Note> before = edits.ApplyEach(imported).Notes, after = PerformanceTake.Apply(before, project.TakenBars);
        foreach (Note gone in before.ExceptBy(after.Select(static note => note.Id), static note => note.Id).ToList())
        {
            edits = edits.Remove(imported, gone.Id);
        }

        foreach (Note taken in after.ExceptBy(before.Select(static note => note.Id), static note => note.Id).ToList())
        {
            edits = edits.Add(imported, NoteValues.Of(taken), taken.Track, taken.Hand?.Value, out string id);
            ids[taken.Id] = id;
        }

        return new SentNotes(edits, ids);
    }
}