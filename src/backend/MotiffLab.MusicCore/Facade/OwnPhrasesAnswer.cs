using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// What the facade answers of the musician's own phrases (decision record 0043; contract 18): the phrases with their
/// parts, the one remembered, what the project keeps of them (which an Undo sends back) and the sections of the form
/// read over them. Its own class beside <see cref="Answer"/>, so the phrases' types stay out of that one, like
/// <see cref="PathAnswer"/>.
/// </summary>
internal static class OwnPhrasesAnswer
{
    /// <summary>
    /// "phrases", each {number, name, parts, splitLetters} with its place (<see cref="PhrasePlace"/>), a part {index,
    /// letter, name} with its place, and "splitLetters", the letters its parts would have with one part more («Разделить
    /// здесь» says what it makes, «станет 5а … и 5б …», so the alphabet is here alone); "remembered", the phrase or part the musician stopped at ({onset, end, phrase, part: its index or null}),
    /// or null; "unmarked", the rest of the piece after the last phrase ({onset, end, firstBar, lastBar}; the whole piece
    /// while there are no phrases), or null where the last one ends with the piece (<paramref name="end"/>). It and the music
    /// between two phrases that do not touch are no phrase: no number, a plain line in the strip, not in the phrase map and
    /// no arrow goes into them (brief 4.3.11, 4.3.18); "state", what the project keeps (<see cref="State"/>); and "sections", where each
    /// section of the form starts: the section as Piece DNA writes it, with the phrase and the bar and beat it starts at.
    /// </summary>
    public static void Write(Utf8JsonWriter json, PieceStructure structure, Words words, MeterMap meter, Tick end)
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
            JsonWrite.Texts(json, "splitLetters", Enumerable.Range(0, Math.Max(phrase.Parts.Count, 1) + 1).Select(index => OwnPhrases.Letter(index, words.IsRussian)));
            json.WriteEndObject();
        }

        json.WriteEndArray();
        if (structure.Own.RememberedPlace is { } remembered && within.Contains(remembered.Phrase.Number))
        {
            json.WriteStartObject("remembered");
            json.WriteNumber("onset", remembered.Span.Onset.Value);
            json.WriteNumber("end", remembered.Span.End.Value);
            json.WriteNumber("phrase", remembered.Phrase.Number);
            Answer.OptionalNumber(json, "part", remembered.Part?.Index);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("remembered");
        }

        Tick marked = phrases.Length > 0 ? phrases[^1].Span.End : Tick.Zero;
        if (marked < end)
        {
            json.WriteStartObject("unmarked");
            json.WriteNumber("onset", marked.Value);
            json.WriteNumber("end", end.Value);
            json.WriteNumber("firstBar", meter.BarAt(marked).Number);
            json.WriteNumber("lastBar", meter.BarAt(new Tick(end.Value - 1)).Number);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("unmarked");
        }

        State(json, "state", structure.Own);
        json.WriteStartArray("sections");
        foreach (DnaSection section in structure.Sections)
        {
            json.WriteStartObject();
            Answer.FormSection(json, section, meter);
            Answer.OptionalNumber(json, "phrase", structure.Phrases.FirstOrDefault(phrase => phrase.Span.Onset == section.Span.Onset)?.Number);
            BarAndBeat(json, meter, section.Span.Onset);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>
    /// What the project keeps of the phrases: {spans (each {onset, end}), cuts, names, partNames, remembered}. An edit answers the one before
    /// it as "previous", and phrases.edit "restore" takes one back (Undo, Redo). The file's "toEnd" is not in it: on an
    /// open piece the last phrase is closed exactly when it ends at the piece's end ("unmarked" is then null).
    /// </summary>
    public static void State(Utf8JsonWriter json, string name, OwnPhrases phrases)
    {
        json.WriteStartObject(name);
        json.WriteStartArray("spans");
        foreach (TickSpan span in phrases.Spans)
        {
            json.WriteStartObject();
            json.WriteNumber("onset", span.Onset.Value);
            json.WriteNumber("end", span.End.Value);
            json.WriteEndObject();
        }

        json.WriteEndArray();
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

        Answer.OptionalNumber(json, "remembered", phrases.Remembered?.Value);
        json.WriteEndObject();
    }

    /// <summary>Where the bookmarks stand, as phrases.edit answers and "restore" takes them: each {id, span}.</summary>
    public static void Bookmarks(Utf8JsonWriter json, string name, IReadOnlyDictionary<string, TickSpan> places)
    {
        json.WriteStartArray(name);
        foreach ((string id, TickSpan span) in places)
        {
            json.WriteStartObject();
            json.WriteString("id", id);
            Answer.Span(json, "span", span);
            json.WriteEndObject();
        }

        json.WriteEndArray();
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
        Answer.Span(json, "selectable", FormAnalyzer.Selectable(span, firstBar, meter));
    }

    /// <summary>The bar and beat a tick falls in, as <see cref="MeterMap.ToPosition"/> counts them, so an app writes bar.beat ("4.3").</summary>
    private static void BarAndBeat(Utf8JsonWriter json, MeterMap meter, Tick at)
    {
        MetricPosition place = meter.ToPosition(at);
        json.WriteNumber("bar", place.Bar);
        json.WriteNumber("beat", place.Beat);
    }
}