using System.Text.Json;

using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What «Править ноты руками» does with a note of a try.</summary>
internal enum TryNoteEdit
{
    Change,
    Remove,
    Add,

    /// <summary>The last change of the notes taken back, one made in an earlier session too.</summary>
    Undo,

    /// <summary>The change taken back last put back.</summary>
    Redo,
}

/// <summary>The notes of a try changed by hand (build 1.37, #1147; brief 4.10.6; canvas B-31): <see cref="TryNotes"/>.</summary>
internal static class DraftTryNotesRequest
{
    /// <summary>
    /// What the musician changed by hand in the row "variant" (as drafts.lanes names it, what is written when none) of the
    /// place "place" (its first when none) of the draft "draft", nothing changed: "draft", "place", "variant"; "reason", why
    /// its notes cannot be changed, in words, null when they can; "changed" [{"id" (the note's, as drafts.open's notes have
    /// it), "element" (what its element of drafts.notation is called after the row's "ids"), "removed", "was" {"pitch", "onset", "length", "name" (as the score writes it, without the octave)} (what stood
    /// there before, in the row's ticks; null for a note added)}]; "undo" and "redo", whether drafts.tryNote takes them.
    /// </summary>
    public static string Notes(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.PlaceOf(owner, request);
        string row = request.Text("variant") ?? place.Base;
        TryNotes? notes = null;
        IReadOnlyList<TryNoteChange> changes = [];
        string? reason = null;
        try
        {
            notes = Of(draft, place, row, owner.Words);
            changes = notes.Changed();
        }
        catch (KeyNotFoundException missing)
        {
            throw FacadeException.BadRequest(missing.Message);
        }
        catch (InvalidOperationException refused)
        {
            reason = refused.Message;
        }

        Func<Note, string> name = NamesIn(draft, place, row, owner.Words);
        return Answer.Write(json =>
        {
            json.WriteString("draft", draft.Id);
            json.WriteString("place", place.Id);
            json.WriteString("variant", row);
            json.WriteString("reason", reason);
            OwnReadingAnswer.List(json, "changed", changes, change =>
            {
                json.WriteString("id", change.Id);
                json.WriteString("element", MeiWriter.ElementId(change.Id, 0));
                json.WriteBoolean("removed", change.Removed);
                Was(json, change.Was, name);
            });
            json.WriteBoolean("undo", notes?.Recipe.Edits.IsEmpty == false);
            json.WriteBoolean("redo", notes is not null && owner.Sources.TryNotes.Next(draft.Id, row, notes.Recipe) is not null);
        });
    }

    /// <summary>
    /// A note of the row "variant" of the place "place" of the draft "draft" changed by hand, "edit" saying how: "change" the
    /// note "note" to "pitch" (MIDI, as it sounds), "onset" and "length" (the row's ticks), each kept when not sent; "remove"
    /// "note"; "add" one at "onset", "length" long, on "pitch", or on a free key near what sounds there when none, or with "step" (ticks) one step long on such a key,
    /// from the step's line at or before "onset"; "undo" the
    /// last of these changes, "redo" the one taken back last. A row that is not a try gives a new one, as drafts.try does.
    /// "now" is its time. A note that would leave the keyboard or the place is unavailable, in words. Answers the sources
    /// with "draft", "place", "variant" (the try), "dropped" (none) and "note", the note changed or put in, null when none stands.
    /// </summary>
    public static string Change(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.PlaceOf(owner, request);
        string row = request.Text("variant") ?? place.Base;
        TryNoteEdit edit = request.Enum<TryNoteEdit>("edit") ?? throw FacadeException.BadRequest("Send \"edit\": change, remove, add, undo or redo.");
        TryNotes notes = DraftCarryRequest.Refused(() => Of(draft, place, row, owner.Words));
        (NoteEditLog edits, string? note) = DraftCarryRequest.Refused(() => Edited(owner, request, notes, edit, draft.Id, row));
        (Draft changed, string id) = DraftCarryRequest.Refused(() => DraftTries.Changed(draft, place.Id, row, recipe => recipe with { Edits = edits }, request.Now(), owner.Ids, owner.Words));
        string answer = DraftRequest.Restructured(owner, request, draft, place.Id, id, _ => changed, (json, _) => json.WriteString("note", note));
        if (edit == TryNoteEdit.Undo)
        {
            owner.Sources.TryNotes.Keep(draft.Id, row, notes.Recipe);
        }
        else if (edit == TryNoteEdit.Redo)
        {
            owner.Sources.TryNotes.PutBack(draft.Id, row, notes.Recipe with { Edits = edits });
        }

        return answer;
    }

    private static (NoteEditLog Edits, string? Note) Edited(OpenPiece owner, Request request, TryNotes notes, TryNoteEdit edit, string draft, string row)
    {
        NoteEditLog now = notes.Recipe.Edits;
        switch (edit)
        {
            case TryNoteEdit.Change:
                string changed = request.Required("note");
                return (notes.Change(changed, request.Int("pitch"), request.Long("onset"), request.Long("length")), changed);
            case TryNoteEdit.Remove:
                return (notes.Remove(request.Required("note")), null);
            case TryNoteEdit.Add when request.Long("step") is { } step:
                return (notes.AddOnStep(request.Long("onset") ?? throw Needs("onset"), step, out string laid), laid);
            case TryNoteEdit.Add:
                NoteEditLog with = notes.Add(request.Int("pitch"), request.Long("onset") ?? throw Needs("onset"), request.Long("length") ?? throw Needs("length"), out string added);
                return (with, added);
            case TryNoteEdit.Undo when !now.IsEmpty:
                return (now.Undo(), now.Edits[^1] is { Before: not null } undone ? undone.NoteId : null);
            case TryNoteEdit.Redo when owner.Sources.TryNotes.Next(draft, row, notes.Recipe) is { } next:
                return (new NoteEditLog([.. now.Edits, next]), next.After is null ? null : next.NoteId);
            default:
                throw new InvalidOperationException(edit == TryNoteEdit.Undo
                    ? owner.Words.T("There is nothing to undo.", "Отменять нечего.")
                    : owner.Words.T("There is nothing to put back.", "Возвращать нечего."));
        }
    }

    private static FacadeException Needs(string field) => FacadeException.BadRequest($"A note added needs \"{field}\".");

    private static TryNotes Of(Draft draft, DraftPlace place, string row, Words words)
    {
        (TryRecipe recipe, SourceMusic start) = DraftTries.Changing(draft, place.Id, row, words);
        return TryNotes.Of(recipe, start, words);
    }

    /// <summary>A note's name as the row's own notes are written (drafts.open), without its octave.</summary>
    private static Func<Note, string> NamesIn(Draft draft, DraftPlace place, string row, Words words)
    {
        SourceMusic music = DraftMusic.OfRow(draft, row, place.Id);
        var spelled = PianoRollData.Spelled([.. OpenPiece.NotationKeys(Transcribed.AreHeard(music.Notes), music.Keys, music.Notes)], DraftTries.SpellingOf(draft, row));
        return note => NoteNames.Name(spelled(note), words.Notes, octave: false);
    }

    private static void Was(Utf8JsonWriter json, Note? was, Func<Note, string> name)
    {
        if (was is null)
        {
            json.WriteNull("was");
            return;
        }

        json.WriteStartObject("was");
        json.WriteNumber("pitch", was.Pitch.MidiNumber);
        json.WriteNumber("onset", was.Span.Onset.Value);
        json.WriteNumber("length", was.Span.Duration);
        json.WriteString("name", name(was));
        json.WriteEndObject();
    }
}