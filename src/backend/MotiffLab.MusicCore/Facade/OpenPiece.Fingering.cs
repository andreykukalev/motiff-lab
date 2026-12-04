using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Fingers;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The suggested piano fingering of a passage (decision record 0039; version 1.10, within contract 17, a call added):
/// worked out from the notes each time and never saved; the player keeps it with <c>fingering.set</c>'s "fingers".
/// </summary>
internal sealed partial class OpenPiece
{
    internal static partial class Calls
    {
        /// <summary>The fingering suggested for a passage.</summary>
        public static readonly FacadeCall<OpenPiece>[] Fingering =
        [
            new("fingering.suggest", static (piece, request) => piece.SuggestFingering(request), CallFlags.Showing),
        ];
    }

    /// <summary>
    /// <c>fingering.suggest</c>: the passage as the marks take it ("span", "bars" or "phrase"; else the selection's), "hand"
    /// ("both", the default; "right"; "left"), "strategy" ("all", the default; "fewerShifts"; "positions"; "phrases"),
    /// "handSize" ("small"; "medium", the default; "large"), "fixed" (the fingers the player gave notes of the passage while
    /// the suggestion is shown, [{"noteId", "finger"}], over their own fingering) and "semitones" (−12 to 12: worked out on
    /// the notes moved so far, as the transposed view shows them).
    /// </summary>
    private string SuggestFingering(Request request)
    {
        TickSpan span = request.Has("span") || request.Has("bars") || request.Has("phrase") ? Span(request) : Selection.Required().Span;
        Hand? hand = request.Text("hand") switch
        {
            null or "both" => null,
            "right" => Hand.Right,
            "left" => Hand.Left,
            _ => throw FacadeException.BadRequest("\"hand\" is \"both\", \"right\" or \"left\"."),
        };
        IReadOnlyList<PianoStrategy> strategies = request.Text("strategy") is null or "all" ? Enum.GetValues<PianoStrategy>() : [request.Enum<PianoStrategy>("strategy")!.Value];
        HandSize size = request.Enum<HandSize>("handSize") ?? HandSize.Medium;
        int semitones = request.Int("semitones") ?? 0;
        if (semitones is < -12 or > 12)
        {
            throw FacadeException.BadRequest("\"semitones\" is from -12 to 12.");
        }

        Note[] piece = [.. Notes.Select(note => semitones == 0 ? note : note with { Pitch = Transposition.Moved(note.Pitch, semitones) })];
        Note[] notes = [.. piece.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)];
        Tick[] phrases = [.. Phrases.Phrases.Select(static phrase => phrase.Span.Onset)];
        FingeringSuggestion suggestion = FingeringSuggestion.Of(notes, Own(request, notes), size, phrases, PlaybackScore.FromPiece(Piece).Tempos, strategies, Tonic(semitones), hand, piece);
        return Answer.Write(json => FingeringAnswer.Write(json, suggestion, notes, hand, Piece.Meter, Words));
    }

    /// <summary>The player's own fingers on the passage's <paramref name="notes"/>, with those the request sends as "fixed" over them.</summary>
    private Dictionary<string, int> Own(Request request, Note[] notes)
    {
        HashSet<string> ids = [.. notes.Select(static note => note.Id)];
        Dictionary<string, int> own = Project.Marks.Fingering.Where(finger => ids.Contains(finger.NoteId)).ToDictionary(static finger => finger.NoteId, static finger => finger.Finger, StringComparer.Ordinal);
        foreach ((string noteId, int finger) in Fingers(request, "fixed"))
        {
            own[ids.Contains(noteId) ? noteId : throw FacadeException.BadRequest($"\"fixed\" names {noteId}, which is not a note of the passage.")] = finger;
        }

        return own;
    }

    /// <summary>The pitch class of the piece's opening key's tonic, moved by <paramref name="semitones"/>; none where no key is found.</summary>
    private int? Tonic(int semitones) =>
        PieceDna.OpeningKey(Notes, Piece.Meter, Piece.Keys, Piece.End)?.Key.TonicPitchClass is int tonic
            ? Transposition.Moved(new Pitch(StaffHands.MiddleC + tonic), semitones).PitchClass
            : null;

    /// <summary>A list of {"noteId", "finger"} (1 to 5) the request sends as <paramref name="name"/>; none when it sends none.</summary>
    internal static IEnumerable<(string NoteId, int Finger)> Fingers(Request request, string name) =>
        request.Elements(name).Select(element =>
        {
            Request one = Request.Of(element);
            string noteId = one.Required("noteId");
            int finger = one.Int("finger") is int given and >= 1 and <= 5 ? given : throw FacadeException.BadRequest($"Each of \"{name}\" needs \"finger\", 1 to 5.");
            return (noteId, finger);
        });

    /// <summary>
    /// The fingers <c>notation</c> writes by the piece's notes: the player's own, and those of a suggestion shown, sent as
    /// "suggestedFingers" [{"noteId", "finger"}] (a note with a finger of the player's own keeps it).
    /// </summary>
    private Dictionary<string, WrittenFinger> WrittenFingers(Request request)
    {
        var written = new Dictionary<string, WrittenFinger>(StringComparer.Ordinal);
        foreach ((string noteId, int finger) in Fingers(request, "suggestedFingers"))
        {
            written[noteId] = new WrittenFinger(finger, Suggested: true);
        }

        foreach (Projects.Fingering finger in Project.Marks.Fingering)
        {
            written[finger.NoteId] = new WrittenFinger(finger.Finger, Suggested: false);
        }

        return written;
    }
}

/// <summary>The answer of <c>fingering.suggest</c> (decision record 0039), its own writer, out of <see cref="Answer"/>.</summary>
internal static class FingeringAnswer
{
    /// <summary>
    /// {"hand", "handSize", "handsInferred", "basis", "handsNote" (null when the hands are the score's or the player's),
    /// "strategies" [{"strategy", "same" (the strategies that came out the same), "summary", "fingers" [{"noteId", "finger",
    /// "hand", "own", "provenance", "confidence"}], "facts" [{"id", "text", "places"}]}], "differ" (the notes the strategies
    /// answered give different fingers), "unfingered" (notes of a chord of more than five in a hand)}.
    /// </summary>
    public static void Write(Utf8JsonWriter json, FingeringSuggestion suggestion, IReadOnlyList<Note> notes, Hand? hand, MeterMap meter, Words words)
    {
        json.WriteString("hand", hand is { } one ? JsonWrite.Name(one) : "both");
        json.WriteString("handSize", JsonWrite.Name(suggestion.Size));
        json.WriteBoolean("handsInferred", suggestion.HandsInferred);
        json.WriteString("basis", suggestion.Basis(words));
        if (suggestion.HandsNote(words) is { } handsNote)
        {
            json.WriteString("handsNote", handsNote);
        }
        else
        {
            json.WriteNull("handsNote");
        }

        json.WriteStartArray("strategies");
        foreach (StrategyFingering strategy in suggestion.Strategies)
        {
            json.WriteStartObject();
            json.WriteString("strategy", JsonWrite.Name(strategy.Strategy));
            json.WriteStartArray("same");
            foreach (PianoStrategy same in strategy.Same)
            {
                json.WriteStringValue(JsonWrite.Name(same));
            }

            json.WriteEndArray();
            json.WriteString("summary", FingeringSuggestion.Summary(strategy, meter, words));
            json.WriteStartArray("fingers");
            foreach (Note note in notes.Where(note => strategy.Fingers.ContainsKey(note.Id)).OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber))
            {
                json.WriteStartObject();
                json.WriteString("noteId", note.Id);
                json.WriteNumber("finger", strategy.Fingers[note.Id]);
                json.WriteString("hand", JsonWrite.Name(suggestion.Hands[note.Id]));
                json.WriteBoolean("own", suggestion.Own.Contains(note.Id));
                Answer.Attribution(json, suggestion.AttributionOf(note));
                json.WriteEndObject();
            }

            json.WriteEndArray();
            Answer.PlacedFacts(json, suggestion.Facts(strategy, notes, meter, words));
            json.WriteEndObject();
        }

        json.WriteEndArray();
        JsonWrite.Texts(json, "differ", suggestion.Differ);
        JsonWrite.Texts(json, "unfingered", [.. suggestion.Strategies.SelectMany(static strategy => strategy.Hands).SelectMany(static fingering => fingering.Unfingered).Distinct(StringComparer.Ordinal)]);
    }
}