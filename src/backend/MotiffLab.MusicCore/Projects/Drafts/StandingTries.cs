using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>A try that stands in the piece in the place of what is written.</summary>
/// <param name="Trial">Where, as the file keeps it.</param>
/// <param name="Row">Its music, as it is in the draft now.</param>
/// <param name="Number">Its number among the place's tries, from 1.</param>
internal sealed record StandingTry(PlaceTrial Trial, Draft Draft, DraftPlace Place, TryRow Row, int Number)
{
    public TickSpan Span => Trial.Span;

    /// <summary>What of the piece the draft took, and the try stands in the place of.</summary>
    public DraftPart Part => Place.BaseVariant.From.Part;
}

/// <summary>
/// «Поставить в пьесу» (brief 4.10.24; decision record 0048): a try of a draft heard and shown in the piece where the draft
/// was taken from. The file names the try and holds none of its notes, so changed in the draft it changes in the piece, and
/// the piece's own notes stay as they are, under it. Pure.
/// </summary>
internal static class StandingTries
{
    /// <summary>
    /// The tries that stand in the piece's notes as they are now (<paramref name="music"/>), in time order. One whose draft,
    /// place or row is gone, or whose bars are not the piece's, is read as none: what is written stands there.
    /// </summary>
    public static IReadOnlyList<StandingTry> Of(Project project, Func<SourceMusic> music)
    {
        ArgumentNullException.ThrowIfNull(project);
        if (project.Tries.Count == 0)
        {
            return [];
        }

        SourceMusic piece = music();
        return [.. project.Tries.Select(trial => trial.Named() is { } named && project.FindDraft(named.Draft) is { } draft ? In(draft, trial) : null)
            .OfType<StandingTry>()
            .Where(standing => TryFit.InPiece(standing.Place.BaseVariant, piece, project.NotesId, Words.English).Span == standing.Span)];
    }

    /// <summary>
    /// The piece's <paramref name="tries"/> once its draft <paramref name="draft"/> changed: those of it that can no longer stand
    /// go, so what is written is back at once and no try comes back by itself after a later change.
    /// </summary>
    public static IReadOnlyList<PlaceTrial> Kept(IReadOnlyList<PlaceTrial> tries, Draft draft)
    {
        bool Stays(PlaceTrial trial) => trial.Named()?.Draft != draft.Id || In(draft, trial) is not null;
        return tries.All(Stays) ? tries : [.. tries.Where(Stays)];
    }

    /// <summary>
    /// The notes heard and shown: the piece's, but in the place of each try those of the part its draft took are the try's. A
    /// note the try left as it was is the piece's own, with its marks; any other has an id of its own.
    /// </summary>
    public static IReadOnlyList<Note> Over(IReadOnlyList<Note> notes, IReadOnlyList<StandingTry> tries)
    {
        if (tries.Count == 0)
        {
            return notes;
        }

        HashSet<string> replaced = [];
        List<Note> put = [];
        foreach (StandingTry standing in tries)
        {
            Dictionary<string, Note> written = Written(notes, standing).ToDictionary(static note => note.Id, StringComparer.Ordinal);
            replaced.UnionWith(written.Keys);
            put.AddRange(standing.Row.Music.Notes.Select(note => Placed(note, standing.Span.Onset, written)));
        }

        return [.. notes.Where(note => !replaced.Contains(note.Id)).Concat(put).OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)];
    }

    /// <summary>The place and the row <paramref name="trial"/> names in the <paramref name="draft"/>, with the bars of what the place holds; null when they are not there, or are others.</summary>
    private static StandingTry? In(Draft draft, PlaceTrial trial)
    {
        if (trial.Named() is not { } named || draft.FindPlace(named.Place) is not { } place || place.BaseVariant.From.Span != trial.Span)
        {
            return null;
        }

        IReadOnlyList<TryRow> rows = DraftTries.Rows(draft, place);
        int index = rows.Index().Where(each => each.Item.Id == named.Variant).Select(static each => each.Index).FirstOrDefault(-1);
        return index >= 0 && TryFit.SameBars(place.BaseVariant.Music, rows[index].Music) ? new StandingTry(trial, draft, place, rows[index], index + 1) : null;
    }

    private static IEnumerable<Note> Written(IReadOnlyList<Note> notes, StandingTry standing)
    {
        IEnumerable<Note> there = notes.Where(note => note.Span.Onset >= standing.Span.Onset && note.Span.Onset < standing.Span.End);
        HashSet<string> taken = [.. standing.Place.BaseVariant.Music.Notes.Select(static note => note.Id)];
        return standing.Part switch
        {
            DraftPart.Right => there.Where(static note => note.Hand?.Value == Hand.Right),
            DraftPart.Left => there.Where(static note => note.Hand?.Value == Hand.Left),
            DraftPart.Melody => there.Where(note => taken.Contains(note.Id)),
            _ => there,
        };
    }

    private static Note Placed(Note note, Tick start, Dictionary<string, Note> written)
    {
        var span = new TickSpan(note.Span.Onset.Offset(start.Value), note.Span.Duration);
        return written.TryGetValue(note.Id, out Note? same) && same.Pitch == note.Pitch && same.Span == span && same.Hand?.Value == note.Hand?.Value
            ? same
            : note with { Id = $"t{start.Value}_{note.Id}", Span = span };
    }
}