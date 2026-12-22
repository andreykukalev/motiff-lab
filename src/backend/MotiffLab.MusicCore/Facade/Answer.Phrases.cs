using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// What the facade answers of the musician's own phrases (decision record 0043; contract 18): the phrases with their
/// parts, the one remembered, what the project keeps of them (which an Undo sends back) and the sections of the form
/// read over them.
/// </summary>
internal static partial class Answer
{
    /// <summary>
    /// "phrases", each {number, name, parts} with its place (<see cref="PhrasePlace"/>), a part {index, letter, name} with
    /// its place; "remembered", the phrase or part the musician stopped at ({onset, end, phrase, part: its index or null}),
    /// or null; "state", what the project keeps (<see cref="PhraseState"/>); and "sections", where each section of the form
    /// starts: the section as Piece DNA writes it, with the phrase and the bar and beat it starts at.
    /// </summary>
    public static void Phrases(Utf8JsonWriter json, PieceStructure structure, Words words, MeterMap meter)
    {
        HashSet<int> within = [.. structure.Phrases.Select(static phrase => phrase.Number)];
        OwnPhrase[] phrases = [.. structure.Own.Phrases.Where(phrase => within.Contains(phrase.Number))];
        json.WriteStartArray("phrases");
        foreach (OwnPhrase phrase in phrases)
        {
            json.WriteStartObject();
            json.WriteNumber("number", phrase.Number);
            json.WriteString("name", phrase.Name);
            PhrasePlace(json, phrase.Span, meter);
            json.WriteStartArray("parts");
            foreach (OwnPart part in phrase.Parts)
            {
                json.WriteStartObject();
                json.WriteNumber("index", part.Index);
                json.WriteString("letter", OwnPhrases.Letter(part.Index, words.IsRussian));
                json.WriteString("name", part.Name);
                PhrasePlace(json, part.Span, meter);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteEndObject();
        }

        json.WriteEndArray();
        if (structure.Own.RememberedPlace is { } remembered && within.Contains(remembered.Phrase.Number))
        {
            json.WriteStartObject("remembered");
            json.WriteNumber("onset", remembered.Span.Onset.Value);
            json.WriteNumber("end", remembered.Span.End.Value);
            json.WriteNumber("phrase", remembered.Phrase.Number);
            Number(json, "part", remembered.Part?.Index);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("remembered");
        }

        PhraseState(json, "state", structure.Own);
        json.WriteStartArray("sections");
        foreach (DnaSection section in structure.Sections)
        {
            json.WriteStartObject();
            FormSection(json, section, meter);
            Number(json, "phrase", structure.Phrases.FirstOrDefault(phrase => phrase.Span.Onset == section.Span.Onset)?.Number);
            BarAndBeat(json, meter, section.Span.Onset);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// What the project keeps of the phrases, as its file writes it: {ends, cuts, names, partNames, remembered}. An edit
    /// answers the one before it as "previous", and phrases.edit "restore" takes one back (Undo, Redo).
    /// </summary>
    public static void PhraseState(Utf8JsonWriter json, string name, OwnPhrases phrases)
    {
        json.WriteStartObject(name);
        JsonWrite.Numbers(json, "ends", phrases.Ends.Select(static tick => tick.Value));
        JsonWrite.Numbers(json, "cuts", phrases.Cuts.Select(static tick => tick.Value));
        foreach ((string list, IReadOnlyList<PhraseName> names) in new[] { ("names", phrases.Names), ("partNames", phrases.PartNames) })
        {
            json.WriteStartArray(list);
            foreach (PhraseName entry in names)
            {
                json.WriteStartObject();
                json.WriteNumber("at", entry.At.Value);
                json.WriteString("name", entry.Name);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        }

        Number(json, "remembered", phrases.Remembered?.Value);
        json.WriteEndObject();
    }

    /// <summary>
    /// Where a phrase or a part lies: its ticks, the bars it touches, the bar and beat it starts at, and "selectable", the
    /// span a tap selects (<see cref="FormAnalyzer.Selectable(TickSpan, int, MeterMap)"/>).
    /// </summary>
    private static void PhrasePlace(Utf8JsonWriter json, TickSpan span, MeterMap meter)
    {
        int firstBar = meter.BarAt(span.Onset).Number;
        json.WriteNumber("onset", span.Onset.Value);
        json.WriteNumber("end", span.End.Value);
        json.WriteNumber("firstBar", firstBar);
        json.WriteNumber("lastBar", meter.BarAt(new Tick(span.End.Value - 1)).Number);
        BarAndBeat(json, meter, span.Onset);
        Span(json, "selectable", FormAnalyzer.Selectable(span, firstBar, meter));
    }

    private static void Number(Utf8JsonWriter json, string name, long? value)
    {
        if (value is long number)
        {
            json.WriteNumber(name, number);
        }
        else
        {
            json.WriteNull(name);
        }
    }

    /// <summary>The bar and beat a tick falls in, as <see cref="MeterMap.ToPosition"/> counts them, so an app writes bar.beat ("4.3").</summary>
    private static void BarAndBeat(Utf8JsonWriter json, MeterMap meter, Tick at)
    {
        MetricPosition place = meter.ToPosition(at);
        json.WriteNumber("bar", place.Bar);
        json.WriteNumber("beat", place.Beat);
    }
}