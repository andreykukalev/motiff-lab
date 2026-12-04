using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The guitar version (decision record 0038): its notation, each note's place on the fretboard, the chords and their
/// shapes, and its facts. Its own writer, out of <see cref="Answer"/>, which holds enough types.
/// </summary>
internal static class GuitarAnswer
{
    /// <summary>
    /// {"mei", "staves", "excerpt", "level", "strategy", "display", "instrument" {"tuning", "frets"}, "capo" {"fret", "auto"},
    /// "melody" {"shift", "singleLine"}, "notes", "chords", "shapes", "facts"}. The notes and chords are those of the bars
    /// written; a note's id is its id in the piece, and in the tablature it takes <see cref="FrettedNotation.TabIdPrefix"/>.
    /// </summary>
    public static void Write(Utf8JsonWriter json, GuitarVersion version, GeneratedNotation notation, GuitarDisplay display, MeterMap meter, Words words)
    {
        json.WriteString("mei", notation.Mei);
        Answer.StavesAndExcerpt(json, notation);
        bool Written(Tick at) => notation.Excerpt is not { } excerpt || meter.BarAt(at).Number is var bar && bar >= excerpt.FirstBar && bar <= excerpt.LastBar;
        json.WriteString("level", JsonWrite.Name(version.Request.Level));
        json.WriteString("strategy", JsonWrite.Name(version.Request.Strategy));
        json.WriteString("display", JsonWrite.Name(display));
        json.WriteStartObject("instrument");
        JsonWrite.Numbers(json, "tuning", version.Instrument.Strings);
        json.WriteNumber("frets", version.Instrument.Frets);
        json.WriteEndObject();
        json.WriteStartObject("capo");
        json.WriteNumber("fret", version.Capo);
        json.WriteBoolean("auto", version.Request.Capo is null);
        json.WriteEndObject();
        json.WriteStartObject("melody");
        json.WriteNumber("shift", version.Melody.Shift);
        json.WriteBoolean("singleLine", version.Melody.SingleLine);
        json.WriteEndObject();
        GuitarNotes(json, version.Notes.Where(note => Written(note.Note.Span.Onset)), version.Chosen);
        GuitarChords(json, version, [.. version.Chords.Where(chord => Written(chord.Span.Onset))], meter);
        Facts(json, version.Facts(meter, words).Select(static fact => (fact.Id, fact.Text, fact.Places)));
    }

    /// <summary>"facts": each {"id", "text", "places"}, as the guitar's and the fingering's answers write them.</summary>
    internal static void Facts(Utf8JsonWriter json, IEnumerable<(string Id, string Text, IReadOnlyList<FactPlace> Places)> facts)
    {
        json.WriteStartArray("facts");
        foreach ((string id, string text, IReadOnlyList<FactPlace> places) in facts)
        {
            json.WriteStartObject();
            json.WriteString("id", id);
            json.WriteString("text", text);
            json.WriteStartArray("places");
            foreach (FactPlace place in places)
            {
                Answer.PlaceOfFact(json, place);
            }

            json.WriteEndArray();
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// "notes": each {"id", "voice", "pitch", "written", "onset", "end", "string", "fret", "provenance", "confidence",
    /// "alternatives" [{"string", "fret"}]}; in a guitar draft (<paramref name="chosen"/>) also "chosen": true where the
    /// player put the note on that string, false where the engine did.
    /// </summary>
    private static void GuitarNotes(Utf8JsonWriter json, IEnumerable<FrettedNote> notes, IReadOnlySet<string>? chosen)
    {
        json.WriteStartArray("notes");
        foreach (FrettedNote note in notes)
        {
            json.WriteStartObject();
            json.WriteString("id", note.Note.Id);
            json.WriteString("voice", JsonWrite.Name(note.Line.Voice));
            json.WriteNumber("pitch", note.Line.Pitch);
            json.WriteNumber("written", note.Line.Written);
            json.WriteNumber("onset", note.Note.Span.Onset.Value);
            json.WriteNumber("end", note.Note.Span.End.Value);
            json.WriteNumber("string", note.Position.String);
            json.WriteNumber("fret", note.Position.Fret);
            if (chosen is not null)
            {
                json.WriteBoolean("chosen", chosen.Contains(note.Note.Id));
            }

            Answer.Attribution(json, note.Note.Attribution);
            json.WriteStartArray("alternatives");
            foreach (FretPosition other in note.Alternatives)
            {
                json.WriteStartObject();
                json.WriteNumber("string", other.String);
                json.WriteNumber("fret", other.Fret);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// "chords": each {"onset", "end", "bar", "beat", "symbol" (as it sounds), "shape" (as the hand holds it under the capo),
    /// "simplified", "confidence", "uncertain"}; "shapes": the legend, each shape once in the order it first comes,
    /// {"name", "frets" (string 6 to string 1, null for a string not played), "baseFret" (the fret its diagram starts at),
    /// "open", "easy"}.
    /// </summary>
    private static void GuitarChords(Utf8JsonWriter json, GuitarVersion version, GuitarChord[] chords, MeterMap meter)
    {
        json.WriteStartArray("chords");
        foreach (GuitarChord chord in chords)
        {
            Bar bar = meter.BarAt(chord.Span.Onset);
            json.WriteStartObject();
            json.WriteNumber("onset", chord.Span.Onset.Value);
            json.WriteNumber("end", chord.Span.End.Value);
            json.WriteNumber("bar", bar.Number);
            json.WriteNumber("beat", 1 + ((chord.Span.Onset.Value - bar.Origin) / bar.Signature.BeatTicks));
            json.WriteString("symbol", chord.Chord.Symbol(version.Key));
            json.WriteString("shape", chord.Played.Symbol(version.PlayedKey));
            json.WriteBoolean("simplified", chord.Simplified);
            json.WriteNumber("confidence", chord.Found.Confidence);
            json.WriteBoolean("uncertain", chord.Found.IsUncertain);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteStartArray("shapes");
        foreach (GuitarChord chord in chords.DistinctBy(chord => chord.Played))
        {
            json.WriteStartObject();
            json.WriteString("name", chord.Played.Symbol(version.PlayedKey));
            json.WriteStartArray("frets");
            foreach (int? fret in chord.Shape.Frets)
            {
                if (fret is { } held)
                {
                    json.WriteNumberValue(held);
                }
                else
                {
                    json.WriteNullValue();
                }
            }

            json.WriteEndArray();
            json.WriteNumber("baseFret", chord.Shape.BaseFret);
            json.WriteBoolean("open", chord.Shape.IsOpen);
            json.WriteBoolean("easy", chord.Shape.IsEasy);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }
}