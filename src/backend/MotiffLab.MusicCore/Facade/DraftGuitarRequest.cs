using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The guitar draft's calls (decision record 0038, section 8; version 1.9 я-2, within contract 17, calls added):
/// «Сохранить для гитары» makes one from the guitar version chosen, its version is read with the draft's own places, and
/// «другая струна» puts a note on another string as a step of its journal, undone by drafts.undo. Which of them the player
/// may use is the app's to check against the account (Pro), not music-core's.
/// </summary>
internal static class DraftGuitarRequest
{
    /// <summary>
    /// <c>drafts.newGuitar</c>, «Сохранить для гитары»: a new draft of the whole piece, as <c>guitar.view</c> works its
    /// version out from all the notes whatever bars it shows, with the guitar version "level", "capo" and "strategy" ask
    /// for, as guitar.view reads them, on the standard guitar, each note's place kept where guitar.view puts it; "name", else
    /// «Гитара · мелодия и аккорды»; "now" its time; "semitones" (version 1.10) the piece in another key, as guitar.view
    /// takes it, kept as a transposition step of the draft's journal the version is worked out over, the name saying where
    /// («Гитара · мелодия · в до миноре»). Answers the sources
    /// with "draft", "place" and "variant", the ids. A piece with no notes for the guitar is unavailable.
    /// </summary>
    public static string New(OpenPiece owner, FragmentOrigin from, Request request)
    {
        GuitarRequest asked = OpenPiece.GuitarAsked(request);
        int semitones = OpenPiece.SemitonesOf(request);
        string? movedTo = semitones == 0 ? null : DraftLabels.MovedTo(from.Open.StatedKeyMovedBy(semitones), semitones, owner.Words);
        Draft started = DraftRequest.Started(owner, from, request, whole: true, name: GuitarDraft.Name(asked.Level, owner.Words, movedTo), semitones: semitones);
        Draft made;
        try
        {
            made = GuitarDraft.Start(started, asked, GuitarInstrument.Standard);
        }
        catch (InvalidOperationException)
        {
            throw FacadeException.Unavailable(owner.Words.T("The piece has no notes to play on the guitar.", "В пьесе нет нот, которые можно сыграть на гитаре."));
        }

        return DraftRequest.New(owner, request, made);
    }

    /// <summary>
    /// <c>drafts.guitar</c>: the guitar draft "draft" as <c>guitar.view</c> answers a piece (<see cref="GuitarAnswer"/>), its
    /// version worked out from the draft's score with the draft's places over the engine's (<see cref="GuitarDraft.Of"/>),
    /// "display", "title" (the draft's name by default), "bars" {first, last} (of the draft's bars) and "fingers" as
    /// guitar.view reads them; with "draft", its id, and each note's "chosen" (true where the player put it on that string),
    /// its finger from where the draft keeps it. The notes' ids are the draft's, as drafts.open shows them.
    /// </summary>
    public static string Read(OpenPiece owner, Request request)
    {
        Draft draft = GuitarDraftOf(owner, request);
        GuitarDraftVersion made = GuitarDraft.Of(draft);
        SourceMusic music = made.Score.Music;
        if (music.Notes.Count == 0)
        {
            throw FacadeException.Unavailable(owner.Words.T($"The draft «{draft.Name}» has no notes to show yet.", $"В черновике «{draft.Name}» пока нет нот."));
        }

        GuitarDisplay display = request.Enum<GuitarDisplay>("display") ?? GuitarDisplay.Both;
        BarRange? bars = OpenPiece.ExcerptOf(request, music.Meter, music.End, selection: null);
        // Notes heard in a recording are written in the key that fits them where their source states none, as guitar.view writes them.
        bool heard = draft.Places.All(static place => place.BaseVariant.Provenance.Op == NotesProvenance.AudioRecognition);
        IEnumerable<KeyChange> keys = OpenPiece.NotationKeys(heard, music.Keys, music.Notes);
        GuitarFingering fingering = made.Version.Fingering();
        bool fingers = OpenPiece.FingersAsked(request);
        GeneratedNotation notation = made.Version.Notation(music.Meter, keys, music.End, display, request.Text("title") ?? draft.Name, bars, made.Score.Spelling, fingers ? fingering : null);
        return Answer.Write(json =>
        {
            json.WriteString("draft", draft.Id);
            GuitarAnswer.Write(json, made.Version, fingering, fingers, notation, display, music.Meter, owner.Words);
        });
    }

    /// <summary>
    /// <c>drafts.guitarString</c>, «другая струна»: the note "note" of the guitar draft "draft" played on "string" at "fret",
    /// one of the places drafts.guitar lists for it ("alternatives"), as a step of the draft's journal, the player's, "now"
    /// its time (<see cref="GuitarDraft.Moved"/>). A place not listed (not playable with the notes sounding with it) is
    /// unavailable, with the reason in the player's language; the place the note has already, or a note the version does not
    /// have, is a bad request. Answers the sources with "draft", "place" (the place of the draft the note is in) and "step",
    /// its number. Undone by drafts.undo.
    /// </summary>
    public static string String(OpenPiece owner, Request request)
    {
        Draft draft = GuitarDraftOf(owner, request);
        string note = request.Required("note");
        var to = new FretPosition(request.RequiredInt("string"), request.RequiredInt("fret"));
        Draft moved;
        try
        {
            moved = GuitarDraft.Moved(draft, note, to, request.Now());
        }
        catch (ArgumentOutOfRangeException)
        {
            throw FacadeException.Unavailable(owner.Words.T(
                "The note can't be played there together with the notes sounding with it.",
                "Здесь эту ноту не сыграть вместе с нотами, которые звучат с ней."));
        }
        catch (Exception exception) when (exception is ArgumentException or KeyNotFoundException)
        {
            throw FacadeException.BadRequest(exception.Message);
        }

        DraftStep step = moved.Steps[^1];
        return owner.Changed(request, piece => piece.ChangeDraft(draft.Id, _ => moved), json =>
        {
            json.WriteString("draft", draft.Id);
            json.WriteString("place", step.Place);
            json.WriteNumber("step", step.Number);
        });
    }

    /// <summary>The draft "draft" of the piece, a guitar draft; any other is a bad request.</summary>
    private static Draft GuitarDraftOf(OpenPiece owner, Request request)
    {
        string id = request.Required("draft");
        Draft draft = owner.Project.FindDraft(id) ?? throw FacadeException.BadRequest($"There is no draft {id}.");
        return draft.Guitar is null ? throw FacadeException.BadRequest($"The draft {id} is not a guitar draft.") : draft;
    }
}