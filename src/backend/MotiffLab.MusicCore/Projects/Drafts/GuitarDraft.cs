using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Guitar;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>A guitar draft's version as it stands: the guitar version of its score with its notes placed, and the score.</summary>
internal sealed record GuitarDraftVersion(GuitarVersion Version, DraftMusic Score);

/// <summary>
/// The guitar draft (decision record 0038, section 8; version 1.9, «Сохранить для гитары»; project file 21): a draft of
/// the piece's notes that keeps the guitar version asked for and where the engine placed each note, and the player's
/// «другая струна» as steps of its journal, undone as any step. Its version is worked out again from the draft's score
/// each time, the places kept laid over the engine's: the draft's own positions win, so a later engine never moves a note
/// the draft placed. Pure: the same draft gives the same version.
/// </summary>
internal static class GuitarDraft
{
    /// <summary>
    /// <paramref name="started"/>, a new draft of one place, as a guitar draft: the guitar version <paramref name="request"/>
    /// asks for, on <paramref name="instrument"/>, made of its score, each note's place kept as the engine chose it.
    /// </summary>
    /// <exception cref="InvalidOperationException">The draft has no notes, or is a guitar draft already.</exception>
    public static Draft Start(Draft started, GuitarRequest request, GuitarInstrument instrument)
    {
        ArgumentNullException.ThrowIfNull(started);
        ArgumentNullException.ThrowIfNull(request);
        if (started.Guitar is not null)
        {
            throw new InvalidOperationException($"The draft {started.Id} is a guitar draft already.");
        }

        DraftMusic score = DraftMusic.Of(started);
        GuitarVersion version = Engine(score.Music, request, instrument);
        return version.Notes.Count == 0
            ? throw new InvalidOperationException($"The draft {started.Name} has no notes for the guitar.")
            : started with
            {
                Guitar = new DraftGuitar(instrument, version.Capo, request.Capo is null, request.Level, request.Strategy, [.. version.Notes.Select(static note => new GuitarPlace(note.Note.Id, note.Position))]),
            };
    }

    /// <summary>
    /// The guitar draft's version: the engine's version of its score with the capo kept, each note at its place in the draft
    /// (the player's last «другая струна», else where the engine placed it when the draft was made) where that place still
    /// sounds the note (<see cref="GuitarVersion.Placed"/>).
    /// </summary>
    /// <exception cref="InvalidOperationException">Not a guitar draft.</exception>
    public static GuitarDraftVersion Of(Draft draft)
    {
        ArgumentNullException.ThrowIfNull(draft);
        DraftGuitar guitar = draft.Guitar ?? throw new InvalidOperationException($"The draft {draft.Name} is not a guitar draft.");
        DraftMusic score = DraftMusic.Of(draft);
        GuitarVersion engine = Engine(score.Music, guitar.Request, guitar.Instrument);
        if (engine.Capo != guitar.Capo)
        {
            // The notes changed under a capo the engine chose: the draft's places are under the capo it kept.
            engine = Engine(score.Music, guitar.Request with { Capo = guitar.Capo }, guitar.Instrument);
        }

        Dictionary<string, FretPosition> placed = guitar.Positions.ToDictionary(static place => place.Note, static place => place.Position, StringComparer.Ordinal);
        HashSet<string> chosen = new(StringComparer.Ordinal);
        foreach (DraftString step in draft.Steps.OfType<DraftString>().OrderBy(static step => step.Number))
        {
            placed[step.Note] = step.Position;
            chosen.Add(step.Note);
        }

        return new GuitarDraftVersion(engine.Placed(placed, chosen, score.Music.Meter), score);
    }

    /// <summary>
    /// «Другая струна»: the note <paramref name="note"/> of the guitar draft played at <paramref name="to"/>, one of the other
    /// places the version lists for it, as a step of the journal at <paramref name="at"/>, the player's.
    /// </summary>
    /// <exception cref="InvalidOperationException">Not a guitar draft.</exception>
    /// <exception cref="KeyNotFoundException">The version has no such note.</exception>
    /// <exception cref="ArgumentOutOfRangeException">A place the version does not list for the note: not playable with the notes sounding with it.</exception>
    /// <exception cref="ArgumentException">The place the note has already.</exception>
    public static Draft Moved(Draft draft, string note, FretPosition to, DateTimeOffset at)
    {
        Listed(draft, note, to);
        string place = draft.Places.First(each => draft.ResultOf(each.Id).Music.Notes.Any(result => result.Id == note)).Id;
        return draft.With(next => new DraftString(next, at, place, note, to));
    }

    /// <summary>
    /// The other copy's «другая струна» <paramref name="step"/> put in the journal after this copy's (the sync,
    /// <see cref="SourcesMerge"/>): under the next number, with its time, group and origin, where the version as it stands
    /// still lists its place for its note; null where the notes this copy placed leave it unplayable.
    /// </summary>
    public static Draft? Joined(Draft draft, DraftString step)
    {
        ArgumentNullException.ThrowIfNull(step);
        try
        {
            Listed(draft, step.Note, step.Position);
        }
        catch (Exception exception) when (exception is ArgumentException or KeyNotFoundException)
        {
            return null;
        }

        return draft.With(next => new DraftString(next, step.At, step.Place, step.Note, step.Position) { Group = step.Group, Origin = step.Origin });
    }

    /// <summary>Checks that <paramref name="to"/> is one of the other places the version lists for the note <paramref name="note"/>.</summary>
    /// <exception cref="InvalidOperationException">Not a guitar draft.</exception>
    /// <exception cref="KeyNotFoundException">The version has no such note.</exception>
    /// <exception cref="ArgumentOutOfRangeException">A place the version does not list for the note.</exception>
    /// <exception cref="ArgumentException">The place the note has already.</exception>
    private static void Listed(Draft draft, string note, FretPosition to)
    {
        FrettedNote placed = Of(draft).Version.Notes.FirstOrDefault(each => each.Note.Id == note) ?? throw new KeyNotFoundException($"The guitar draft has no note {note}.");
        if (placed.Position == to)
        {
            throw new ArgumentException($"The note {note} is on string {to.String}, fret {to.Fret} already.", nameof(to));
        }

        if (!placed.Alternatives.Contains(to))
        {
            throw new ArgumentOutOfRangeException(nameof(to), to, $"The note {note} can't be played on string {to.String}, fret {to.Fret} with the notes sounding with it.");
        }
    }

    /// <summary>
    /// The name a new guitar draft takes: «Гитара · мелодия и аккорды», "Guitar · melody and chords"; saved in another key
    /// (version 1.10), where it is said as a draft in that key says it, «Гитара · мелодия · в до миноре» (<see cref="DraftLabels.MovedTo"/>).
    /// </summary>
    /// <param name="movedTo">Where the piece was moved, <see cref="DraftLabels.MovedTo"/>'s words; null as written.</param>
    public static string Name(GuitarLevel level, Words words, string? movedTo = null)
    {
        string what = level switch
        {
            GuitarLevel.MelodyAndBass => words.Say("projects.guitarDraft.melodyAndBass"),
            GuitarLevel.MelodyAndChords => words.Say("projects.guitarDraft.melodyAndChords"),
            _ => words.Say("projects.guitarDraft.melody"),
        };
        string name = words.Say("projects.guitarDraft.guitar", ("what", what));
        return movedTo is null ? name : $"{name} · {movedTo}";
    }

    /// <summary>The engine's guitar version of a score, in the key it opens in.</summary>
    private static GuitarVersion Engine(SourceMusic music, GuitarRequest request, GuitarInstrument instrument) =>
        GuitarVersion.Of(music.Notes, music.Meter, music.Keys, music.End, request, instrument);
}