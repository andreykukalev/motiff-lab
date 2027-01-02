using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Fingers;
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
            new("reading.anchors", static (piece, request) => piece.ReadingAnchors(request), CallFlags.Showing),
        ];
    }

    /// <summary>
    /// <c>fingering.suggest</c>: the passage as the marks take it ("span", "bars" or "phrase"; "whole", the piece whatever is selected; else the selection's), "hand"
    /// ("both", the default; "right"; "left"), "strategy" ("all", the default; "fewerShifts"; "positions"; "phrases"),
    /// "handSize" ("small"; "medium", the default; "large"), "fixed" (the fingers the player gave notes of the passage while
    /// the suggestion is shown, [{"noteId", "finger"}], over their own fingering) and "semitones" (−12 to 12: worked out on
    /// the notes moved so far, as the transposed view shows them, the player's own fingers left out).
    /// </summary>
    private string SuggestFingering(Request request)
    {
        TickSpan span = request.Bool("whole") == true ? WholePiece : Passage(request);
        Hand? hand = request.Text("hand") switch
        {
            null or "both" => null,
            "right" => Hand.Right,
            "left" => Hand.Left,
            _ => throw FacadeException.BadRequest("\"hand\" is \"both\", \"right\" or \"left\"."),
        };
        Tick[] phrases = [.. Structure.Phrases.Select(static phrase => phrase.Span.Onset)];
        // «По фразам» stands on the musician's own phrases (brief 4.10.22, 7.1 rule 19): with none it is not worked out.
        IReadOnlyList<PianoStrategy> strategies = request.Text("strategy") is null or "all"
            ? [.. Enum.GetValues<PianoStrategy>().Where(strategy => strategy != PianoStrategy.Phrases || phrases.Length > 0)]
            : [request.Enum<PianoStrategy>("strategy")!.Value];
        HandSize size = request.Enum<HandSize>("handSize") ?? HandSize.Medium;
        KeyView view = InKey(request);
        Note[] notes = [.. view.Notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)];
        FingeringSuggestion suggestion = FingeringSuggestion.Of(notes, Own(request, notes, view.Semitones == 0), size, phrases, PlaybackScore.FromPiece(Piece).Tempos, strategies, Tonic(view), hand, view.Notes);
        return Answer.Write(json =>
        {
            FingeringAnswer.Write(json, suggestion, notes, hand, Piece.Meter, Words);
            json.WriteBoolean("ownPhrases", phrases.Length > 0);
        });
    }

    /// <summary>
    /// <c>reading.anchors</c> (brief 4.5.9; canvas IN-28): the notes of the passage as <c>fingering.suggest</c> takes one
    /// ("span", "bars" or "phrase"), but with none the whole piece's whatever is selected, named in the key "semitones"
    /// shows, the reference notes told; those of the tries that stand in the piece with them, as they are what is read.
    /// </summary>
    private string ReadingAnchors(Request request) =>
        ReadingRequest.Anchors(TriesView.Shown(this, request), NamedPassage(request) ?? WholePiece, Piece.Meter, Words.Notes);

    private TickSpan WholePiece => TickSpan.FromBounds(Tick.Zero, Piece.End);

    /// <summary>The passage a request names ("span", "bars" or "phrase"), else the selection's.</summary>
    private TickSpan Passage(Request request) => NamedPassage(request) ?? Selection.Required().Span;

    private TickSpan? NamedPassage(Request request) =>
        request.Has("span") || request.Has("bars") || request.Has("phrase") ? Span(request) : null;

    /// <summary>
    /// The player's own fingers on the passage's <paramref name="notes"/> where they are for the key shown
    /// (<paramref name="written"/>: in another key they belong to the written one and are left out, plan decision 5), with
    /// those the request sends as "fixed" over them, which hold in any key.
    /// </summary>
    private Dictionary<string, int> Own(Request request, Note[] notes, bool written)
    {
        HashSet<string> ids = [.. notes.Select(static note => note.Id)];
        Dictionary<string, int> own = Project.Marks.Fingering.Where(finger => written && ids.Contains(finger.NoteId)).ToDictionary(static finger => finger.NoteId, static finger => finger.Finger, StringComparer.Ordinal);
        foreach ((string noteId, int finger) in Fingers(request, "fixed"))
        {
            own[ids.Contains(noteId) ? noteId : throw FacadeException.BadRequest($"\"fixed\" names {noteId}, which is not a note of the passage.")] = finger;
        }

        return own;
    }

    /// <summary>The pitch class of the tonic of the key the page writes the <paramref name="view"/> in; none where it writes no key.</summary>
    private int? Tonic(KeyView view) => WrittenKey is { } written ? MovedBy(written, view.Semitones, view.Notes).TonicPitchClass : null;

    /// <summary>A list of {"noteId", "finger"} (1 to 5) the request sends as <paramref name="name"/>; none when it sends none.</summary>
    internal static IEnumerable<(string NoteId, int Finger)> Fingers(Request request, string name) =>
        request.Elements(name).Select(element =>
        {
            Request one = Request.Of(element);
            string noteId = one.Required("noteId");
            int finger = one.Int("finger") is int given and >= 1 and <= 5 ? given : throw FacadeException.BadRequest($"Each of \"{name}\" needs \"finger\", 1 to 5.");
            return (noteId, finger);
        });
}

/// <summary>The answer of <c>fingering.suggest</c> (decision record 0039), its own writer, out of <see cref="Answer"/>.</summary>
internal static class FingeringAnswer
{
    /// <summary>
    /// {"hand", "handSize", "handsInferred", "basis", "handsNote" (null when the hands are the score's or the player's),
    /// "strategies" [{"strategy", "same" (the strategies that came out the same), "summary" and each fact's "text" (as the
    /// screen writes them, a bar in numerals: <see cref="BarText"/>), "summarySpoken" and each fact's "spoken" (the same in words), "fingers" [{"noteId", "finger",
    /// "hand", "own", "key" (a point where the digit is written, <see cref="FingeringSuggestion.KeyPoints"/>), "provenance", "confidence"}], "facts" [{"id", "text", "spoken", "places"}]}], "differ" (the notes the strategies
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
            json.WriteString("summary", FingeringSuggestion.Summary(strategy, meter, BarText.OnScreen(words, meter)));
            json.WriteString("summarySpoken", FingeringSuggestion.Summary(strategy, meter, BarText.Spoken(words)));
            IReadOnlySet<string> points = FingeringSuggestion.KeyPoints(strategy);
            json.WriteStartArray("fingers");
            foreach (Note note in notes.Where(note => strategy.Fingers.ContainsKey(note.Id)).OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber))
            {
                json.WriteStartObject();
                json.WriteString("noteId", note.Id);
                json.WriteNumber("finger", strategy.Fingers[note.Id]);
                json.WriteString("hand", JsonWrite.Name(suggestion.Hands[note.Id]));
                json.WriteBoolean("own", suggestion.Own.Contains(note.Id));
                json.WriteBoolean("key", points.Contains(note.Id));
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