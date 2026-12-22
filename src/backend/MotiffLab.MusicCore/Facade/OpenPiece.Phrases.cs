using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The musician's own phrases of the open piece (decision record 0043): the project keeps them
/// (<see cref="Projects.Project.Phrases"/>), only the musician changes them, and a recalculation of the notes never moves
/// them. An edit never changes the selection.
/// </summary>
internal sealed partial class OpenPiece
{
    /// <summary>The phrases answer (<see cref="Answer.Phrases"/>).</summary>
    private void PhrasesAnswer(Utf8JsonWriter json) => Answer.Phrases(json, Structure, Words, Piece.Meter, Piece.End);

    /// <summary>
    /// phrases.edit: one change of the phrases, one step for Undo. "start" (a tick: a boundary set at the first note from
    /// it, the piece's end past the last, which closes the last phrase: nothing is unmarked after it), "split" (a tick:
    /// «Разделить здесь», the phrase there divided into parts at the first note from it), "remove" (the tick of a boundary
    /// of a phrase or of a part), "move" {from, to} (a boundary to the note nearest "to"), "name" {at, part, name} (the
    /// phrase, or with "part" true the part, that starts at "at"; a null or blank name takes it away), "remember" (a tick:
    /// the phrase or part there is the one to go on from) or "restore" (a "state" or "previous" an answer gave, with
    /// "expected", the "state" the step being undone or redone left; refused when the phrases have changed since). The
    /// answer is the phrases with "previous", the state before the edit.
    /// </summary>
    private string EditPhrases(Request request)
    {
        OwnPhrases before = Project.Phrases;
        try
        {
            Project = Project with { Phrases = Edited(before, request) };
        }
        catch (ArgumentOutOfRangeException exception)
        {
            throw FacadeException.BadRequest(exception.Message);
        }

        Selection.ForgetUnderstanding();
        return Answer.Write(json =>
        {
            PhrasesAnswer(json);
            Answer.PhraseState(json, "previous", before);
        });
    }

    private OwnPhrases Edited(OwnPhrases phrases, Request request)
    {
        if (request.Has("move"))
        {
            Request move = request.Object("move");
            Tick from = new(move.Long("from") ?? throw FacadeException.BadRequest("\"move\" needs \"from\", the tick of a boundary."));
            return phrases.Move(from, NoteNear(Within(move.Long("to") ?? throw FacadeException.BadRequest("\"move\" needs \"to\", a tick."))));
        }

        if (request.Has("name"))
        {
            Request name = request.Object("name");
            Tick at = new(name.Long("at") ?? throw FacadeException.BadRequest("\"name\" needs \"at\", the tick the phrase or part starts at."));
            return phrases.Named(at, name.Bool("part") == true, name.Text("name"));
        }

        return request.Long("start") is long start ? phrases.StartAt(NoteFrom(Within(start)))
            : request.Long("split") is long split ? phrases.Split(NoteFrom(Within(split)))
            : request.Long("remove") is long remove ? phrases.Remove(new Tick(remove))
            : request.Long("remember") is long remember ? phrases.Remember(new Tick(remember))
            : request.Has("restore") ? Restore(phrases, request)
            : throw FacadeException.BadRequest("Send \"start\", \"split\", \"remove\" or \"remember\" (a tick), \"move\" {from, to}, \"name\" {at, part, name}, or \"restore\" (a state) with \"expected\".");
    }

    /// <summary>A tick a boundary is asked at, within the piece, its end the last a phrase can end at; refused outside it.</summary>
    private Tick Within(long at) =>
        at >= 0 && at <= Piece.End.Value ? new Tick(at) : throw FacadeException.BadRequest("A boundary lies within the piece.");

    /// <summary>The first note to start at or after <paramref name="at"/>; the piece's end when none does.</summary>
    private Tick NoteFrom(Tick at) =>
        Notes.Where(note => note.Span.Onset >= at).Select(static note => note.Span.Onset).DefaultIfEmpty(Piece.End).Min();

    /// <summary>The note that starts nearest <paramref name="at"/>, the earlier of two as near; the piece's end when it is nearer than any, or there are no notes.</summary>
    private Tick NoteNear(Tick at) =>
        Notes.Select(static note => note.Span.Onset).Append(Piece.End).OrderBy(onset => Math.Abs(onset.Value - at.Value)).ThenBy(static onset => onset).First();

    /// <summary>
    /// The phrases "restore" puts back (Undo or Redo of a step), once the phrases now are those "expected" (the "state" the
    /// step left); otherwise, the phrases having changed since, refused.
    /// </summary>
    private OwnPhrases Restore(OwnPhrases phrases, Request request)
    {
        if (!request.Has("expected"))
        {
            throw FacadeException.BadRequest("\"restore\" needs \"expected\", the phrases the step being undone or redone left (its answer's \"state\").");
        }

        return StateOf(request.Object("expected")).In(Piece.End).Equals(phrases)
            ? StateOf(request.Object("restore"))
            : throw FacadeException.Unavailable(Words.T(
                "The phrases have changed since, so this step can no longer be undone.",
                "Фразы с тех пор изменились, этот шаг уже не отменить."));
    }

    /// <summary>
    /// The phrases a state holds, {ends, cuts, names, partNames, remembered} as the answers write it; a list left out is
    /// empty. Whether its last phrase is closed at the piece's end is read from the piece (<see cref="OwnPhrases.In"/>).
    /// </summary>
    private static OwnPhrases StateOf(Request state)
    {
        static Tick At(JsonElement tick, string name) =>
            tick.ValueKind == JsonValueKind.Number && tick.TryGetInt64(out long value) && value >= 0 ? new Tick(value) : throw FacadeException.BadRequest($"\"{name}\" holds ticks.");
        Tick[] Ticks(string name) => [.. state.Elements(name).Select(tick => At(tick, name))];
        PhraseName[] Names(string name) => [.. state.Elements(name).Select(entry =>
            entry.ValueKind == JsonValueKind.Object && entry.TryGetProperty("at", out JsonElement at) && entry.TryGetProperty("name", out JsonElement text) && text.ValueKind == JsonValueKind.String
                ? new PhraseName(At(at, name), text.GetString()!)
                : throw FacadeException.BadRequest($"\"{name}\" holds {{at, name}}."))];
        return OwnPhrases.Of(Ticks("ends"), Ticks("cuts"), Names("names"), Names("partNames"), state.Long("remembered") is long remembered ? new Tick(remembered) : null);
    }

    /// <summary>
    /// phrases.neighbour: where a shelf arrow goes (<see cref="OwnPhrases.Neighbour"/>) from the place chosen ("place"
    /// {onset, end}, left out with none) or the cursor ("cursor", a tick), forwards with "after" true. Answers "place",
    /// {onset, end}, or null where there is none on that side.
    /// </summary>
    private string PhraseNeighbour(Request request)
    {
        Tick cursor = new(request.Long("cursor") ?? 0);
        TickSpan? neighbour = Structure.Own.Neighbour(request.Span("place"), cursor, request.Bool("after") ?? throw FacadeException.BadRequest("\"after\" is true or false."));
        return Answer.Write(json =>
        {
            if (neighbour is { } place && place.End <= Piece.End)
            {
                Answer.Span(json, "place", place);
            }
            else
            {
                json.WriteNull("place");
            }
        });
    }

    /// <summary>
    /// places.compare: two places side by side (<see cref="PlaceComparison"/>; brief 4.3.18, 4.6.8), "first" and "second"
    /// each {onset, end}. Answers "bars", the pairs in order, each {first, second (the bar's number in that place, or null
    /// where the place is the shorter), same}, and "same", how many pairs hold the same notes. A fact of the notes shown,
    /// with no reading of why they differ.
    /// </summary>
    private string ComparePlaces(Request request)
    {
        TickSpan first = request.Span("first") ?? throw FacadeException.BadRequest("\"first\" is a place {onset, end}.");
        TickSpan second = request.Span("second") ?? throw FacadeException.BadRequest("\"second\" is a place {onset, end}.");
        if (first.End > Piece.End || second.End > Piece.End)
        {
            throw FacadeException.BadRequest("A place lies within the piece.");
        }

        IReadOnlyList<ComparedBar> bars = PlaceComparison.Of(Notes, Piece.Meter, first, second);
        return Answer.Write(json =>
        {
            json.WriteStartArray("bars");
            foreach (ComparedBar bar in bars)
            {
                json.WriteStartObject();
                Answer.Number(json, "first", bar.First);
                Answer.Number(json, "second", bar.Second);
                json.WriteBoolean("same", bar.Same);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteNumber("same", bars.Count(static bar => bar.Same));
        });
    }
}
