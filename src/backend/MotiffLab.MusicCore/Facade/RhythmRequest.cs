using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The rhythm of the selection for the tools of 2.0 stage 3 (brief 4.4.13, 4.4.14, 4.6.9; canvas B-42, B-43, B-45),
/// three calls that only read: rhythm.count, the count over the notes, of the whole piece too (<see cref="BeatCount"/>); rhythm.hands, the two
/// hands' rhythm as two lanes (the strokes <see cref="RhythmSound"/> sounds, so what is seen is what is heard,
/// a try that stands in the piece too, <see cref="TriesView"/>);
/// rhythm.place, how the place's rhythm is made (<see cref="PlaceRhythm"/>). Its own class, with its calls' list
/// (<see cref="CallRegistry.OnPiece"/>), keeps them out of <see cref="OpenPiece"/>.
/// </summary>
internal static class RhythmRequest
{
    /// <summary>The rhythm's calls on an open piece, each answered for its selection; rhythm.hands for a "span" too.</summary>
    public static readonly FacadeCall<OpenPiece>[] Calls =
    [
        new("rhythm.count", static (piece, request) => Count(piece, request.Bool("whole") == true)),
        new("rhythm.hands", static (piece, request) => Hands(piece, request.Span("span"))),
        new("rhythm.place", static (piece, _) => Place(piece.State, piece.Selection.Required())),
    ];

    /// <summary>
    /// {"marks": [{"at", "text", "kind": "beat" | "half" | "part"}], "changes": [the starts of the bars where the count changes],
    /// "noMeter": nothing is counted, as the meter is not known there} of the selection, or of the whole piece whatever is selected.
    /// </summary>
    private static string Count(OpenPiece piece, bool whole)
    {
        SessionPiece state = piece.State;
        TickSpan span = whole ? TickSpan.FromBounds(Tick.Zero, state.Piece.End) : piece.Selection.Required().Span;
        IReadOnlyList<Note> counted = whole ? TriesView.Notes(piece) : TriesView.Chosen(piece, piece.Selection.Required());
        PlaceCount count = BeatCount.Of(counted, state.Piece.Meter, span, state.Words, state.Piece.FreeTime);
        return Answer.Write(json =>
        {
            json.WriteStartArray("marks");
            foreach (CountMark mark in count.Marks)
            {
                json.WriteStartObject();
                json.WriteNumber("at", mark.At.Value);
                json.WriteString("text", mark.Text);
                json.WriteString("kind", mark.Kind switch { CountKind.Beat => "beat", CountKind.Half => "half", _ => "part" });
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteStartArray("changes");
            foreach (Tick change in count.Changes)
            {
                json.WriteNumberValue(change.Value);
            }

            json.WriteEndArray();
            json.WriteBoolean("noMeter", count.Marks.Count == 0 && state.Piece.FreeTime.Any(free => free.Onset < span.End && free.End > span.Onset));
        });
    }

    /// <summary>
    /// {"bars": [{"number", "onset", "end"}], "beats": [{"at", "number" (in its bar)}], "right": [{"onset", "end"}], "left": the same,
    /// "together": [ticks where both hands strike], "inferred": whether a hand of the notes was inferred}.
    /// Of <paramref name="asked"/>, the notes that start in it, where it is given: with no place chosen the rhythm goes on from the
    /// red line to the piece's end.
    /// </summary>
    private static string Hands(OpenPiece piece, TickSpan? asked)
    {
        SessionPiece state = piece.State;
        TickSpan span = asked ?? piece.Selection.Required().Span;
        Note[] chosen = asked is null
            ? TriesView.Chosen(piece, piece.Selection.Required())
            : [.. TriesView.Notes(piece).Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)];
        IReadOnlyList<Note> strokes = RhythmSound.Of(chosen);
        Note[] left = [.. strokes.Where(static stroke => stroke.Pitch.MidiNumber == RhythmSound.LeftPitch)];
        Note[] right = [.. strokes.Where(static stroke => stroke.Pitch.MidiNumber == RhythmSound.RightPitch)];
        var struck = left.Select(static stroke => stroke.Span.Onset).ToHashSet();
        MeterMap meter = state.Piece.Meter;
        return Answer.Write(json =>
        {
            json.WriteStartArray("bars");
            for (Bar bar = meter.BarAt(span.Onset); bar.Span.Onset < span.End; bar = meter.GetBar(bar.Number + 1))
            {
                json.WriteStartObject();
                json.WriteNumber("number", bar.Number);
                json.WriteNumber("onset", bar.Span.Onset.Value);
                json.WriteNumber("end", bar.Span.End.Value);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteStartArray("beats");
            foreach (CountedBeat beat in BeatCount.Beats(meter, span).Where(beat => beat.Start >= beat.Bar.Span.Onset.Value))
            {
                json.WriteStartObject();
                json.WriteNumber("at", beat.Start);
                json.WriteNumber("number", beat.Number);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            Strokes(json, "right", right);
            Strokes(json, "left", left);
            json.WriteStartArray("together");
            foreach (Note stroke in right.Where(stroke => struck.Contains(stroke.Span.Onset)))
            {
                json.WriteNumberValue(stroke.Span.Onset.Value);
            }

            json.WriteEndArray();
            json.WriteBoolean("inferred", PlaybackHands.Of(chosen).Inferred);
        });
    }

    /// <summary>
    /// {"patterns": [{"bars": [numbers], "label", "places": [{"onset", "end"}], "figure"?, "spoken"?}], "syncopations":
    /// [{"label" (as the screen writes it, "after 2.1, held into 2.2"), "spoken" (the same in words), "onset", "end", "noteIds"}], "inferred": the rhythm is a reading (notes off the grid, or heard from a
    /// recording)}. "patterns" is empty unless a pattern repeats.
    /// </summary>
    public static string Place(SessionPiece state, MotifSelection selection)
    {
        PlaceRhythm rhythm = PlaceRhythm.Of(state.Notes, state.Piece.Meter, selection, state.Words);
        return Answer.Write(json =>
        {
            json.WriteStartArray("patterns");
            foreach (RhythmPattern pattern in rhythm.Patterns)
            {
                json.WriteStartObject();
                json.WriteStartArray("bars");
                foreach (int bar in pattern.Bars)
                {
                    json.WriteNumberValue(bar);
                }

                json.WriteEndArray();
                json.WriteString("label", pattern.Label);
                json.WriteStartArray("places");
                foreach (TickSpan place in pattern.Places)
                {
                    Span(json, place);
                }

                json.WriteEndArray();
                if (pattern.Figure is not null)
                {
                    json.WriteString("figure", pattern.Figure);
                    json.WriteString("spoken", pattern.Spoken);
                }

                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteStartArray("syncopations");
            foreach ((FactPlace place, string spoken) in rhythm.Syncopations)
            {
                json.WriteStartObject();
                json.WriteString("label", place.Label);
                json.WriteString("spoken", spoken);
                json.WriteNumber("onset", place.Span.Onset.Value);
                json.WriteNumber("end", place.Span.End.Value);
                json.WriteStartArray("noteIds");
                foreach (string id in place.NoteIds)
                {
                    json.WriteStringValue(id);
                }

                json.WriteEndArray();
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteBoolean("inferred", rhythm.Inferred || Transcribed.IsHeard(state.Piece));
        });
    }

    private static void Strokes(Utf8JsonWriter json, string name, Note[] strokes)
    {
        json.WriteStartArray(name);
        foreach (Note stroke in strokes)
        {
            Span(json, stroke.Span);
        }

        json.WriteEndArray();
    }

    private static void Span(Utf8JsonWriter json, TickSpan span)
    {
        json.WriteStartObject();
        json.WriteNumber("onset", span.Onset.Value);
        json.WriteNumber("end", span.End.Value);
        json.WriteEndObject();
    }
}