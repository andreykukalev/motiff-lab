using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What the facade answers of the musician's own reading (decision record 0046; <see cref="OwnReadingRequest"/>).</summary>
internal static class OwnReadingAnswer
{
    /// <summary>
    /// "chords": each at its place (<see cref="Place"/>) with the chord (<see cref="Chord"/>) and "at"; "keys": each
    /// {"from", "bar", "whole" (it holds the whole piece), "fifths", "mode", "name"}, holding until the next; "sections": each
    /// place with its "name" or null; "meters": each {"bar", "value"} the musician said the page prints or gave for a
    /// recording's bars (kept with the scan and the recording, read here); "tempo": the one they set, or null; and "state",
    /// what the piece keeps (<see cref="State"/>). Chords and keys in the key shown, <paramref name="view"/>.
    /// </summary>
    public static void Write(Utf8JsonWriter json, SessionPiece state, KeyView view)
    {
        OwnReading own = view.Moved(state.Project.OwnReading);
        MeterMap meter = state.Piece.Meter;
        List(json, "chords", own.Chords, chord =>
        {
            Place(json, chord.Span, state);
            Chord(json, chord, state.Words);
            json.WriteString("at", Time(chord.At));
        });
        List(json, "keys", own.Keys, key =>
        {
            json.WriteNumber("from", key.From.Value);
            json.WriteNumber("bar", meter.BarAt(key.From).Number);
            json.WriteBoolean("whole", own.Keys.Count == 1 && key.From == Tick.Zero);
            json.WriteNumber("fifths", key.Key.Fifths);
            json.WriteString("mode", JsonWrite.Name(key.Key.Mode));
            json.WriteString("name", key.Key.NameIn(state.Words));
        });
        List(json, "sections", own.Sections, section =>
        {
            Place(json, section.Span, state);
            json.WriteString("name", section.Name);
        });
        Meters(json, state.Project, meter);
        Answer.OptionalNumber(json, "tempo", state.Project.PlayerTempo);
        State(json, "state", state.Project.OwnReading);
    }

    /// <summary>What the piece keeps, in its own key: {"chords": [{"onset", "end", "step", "alter", "type", "at"}], "keys": [{"from", "fifths", "mode"}], "sections": [{"onset", "end", "name"}], "waiting": [each of the three with its "kind"]}, one set on other Notes with "home" {"notes", "onset", "end"}. An edit answers the one before it as "previous" and takes one back with "restore".</summary>
    public static void State(Utf8JsonWriter json, string name, OwnReading own)
    {
        json.WriteStartObject(name);
        List(json, "chords", own.Chords, chord => Kept(json, chord));
        List(json, "keys", own.Keys, key => Kept(json, key));
        List(json, "sections", own.Sections, section => Kept(json, section));
        List(json, "waiting", own.Waiting, word =>
        {
            json.WriteString("kind", word switch { OwnChord => "chord", OwnKey => "key", _ => "section" });
            Kept(json, word);
        });
        json.WriteEndObject();
    }

    private static void Kept(Utf8JsonWriter json, IOwnWord word)
    {
        switch (word)
        {
            case OwnChord chord:
                Span(json, chord.Span);
                Root(json, chord);
                json.WriteString("at", Time(chord.At));
                break;
            case OwnKey key:
                json.WriteNumber("from", key.From.Value);
                json.WriteNumber("fifths", key.Key.Fifths);
                json.WriteString("mode", JsonWrite.Name(key.Key.Mode));
                break;
            case OwnSection section:
                Span(json, section.Span);
                json.WriteString("name", section.Name);
                break;
        }

        if (word.Home is { } home)
        {
            json.WriteStartObject("home");
            json.WriteString("notes", home.Notes);
            Span(json, home.Span);
            json.WriteEndObject();
        }
    }

    /// <summary>
    /// "gaveWay": each older chord or section the edit's place was laid over, {"kind": "chord" or "section", "onset", "end",
    /// "left": what stays of it, [{"onset", "end"}], "text", "spoken": the sentence that says so}; empty when none was.
    /// </summary>
    public static void GaveWay(Utf8JsonWriter json, SessionPiece state, IReadOnlyList<GivenWay> given, KeyView view)
    {
        List(json, "gaveWay", given, place =>
        {
            json.WriteString("kind", place.Chord is null ? "section" : "chord");
            Span(json, place.Span);
            List(json, "left", place.Left, left => Span(json, left));
            json.WriteString("text", Said(place, state, view, BarText.OnScreen(state.Words, state.Piece.Meter)));
            json.WriteString("spoken", Said(place, state, view, BarText.Spoken(state.Words)));
        });
    }

    /// <summary>«Раздел «Тема» уступил место новому и остался в 1–22.», «Аккорд Am в 8. заменён новым.»</summary>
    private static string Said(GivenWay place, SessionPiece state, KeyView view, BarText text)
    {
        Words words = state.Words;
        string where = text.In(Bars(state.Piece.Meter, [place.Span]), 3);
        string what = place.Chord is { } chord ? words.T($"The chord {view.Moved(chord).Symbol}", $"Аккорд {view.Moved(chord).Symbol}")
            : place.Name is { } name ? words.T($"The section “{name}”", $"Раздел «{name}»")
            : words.T("The section", "Раздел");
        return BarText.Ended(place.Left.Count == 0
            ? words.T($"{what} {where} is replaced by the new one", $"{what} {where} заменён новым")
            : words.T($"{what} gave way to the new one and stays {text.In(Bars(state.Piece.Meter, place.Left), 3)}", $"{what} уступил место новому и остался {text.In(Bars(state.Piece.Meter, place.Left), 3)}"));
    }

    private static int[] Bars(MeterMap meter, IEnumerable<TickSpan> places) =>
        [.. places.SelectMany(place => Enumerable.Range(meter.BarAt(place.Onset).Number, LastBar(meter, place) - meter.BarAt(place.Onset).Number + 1))];

    /// <summary>"step", "alter", "type", "symbol" ("E", the same in both languages) and "name", the chord in words («ми, мажорное трезвучие»).</summary>
    public static void Chord(Utf8JsonWriter json, OwnChord chord, Words words)
    {
        Root(json, chord);
        json.WriteString("symbol", chord.Symbol);
        json.WriteString("name", $"{chord.Root.Said(words)}, {ChordReference.Name(chord.Chord.Type, words)}");
    }

    /// <summary>"onset", "end", "firstBar", "lastBar", "address" and "addressSpoken" (<see cref="PlaceAnswer.Address"/>) of a place.</summary>
    public static void Place(Utf8JsonWriter json, TickSpan place, SessionPiece state)
    {
        Span(json, place);
        json.WriteNumber("firstBar", state.Piece.Meter.BarAt(place.Onset).Number);
        json.WriteNumber("lastBar", LastBar(state.Piece.Meter, place));
        PlaceAnswer.Address(json, place, state.Piece, state.Words);
    }

    private static void Root(Utf8JsonWriter json, OwnChord chord)
    {
        json.WriteNumber("step", chord.Root.Step);
        json.WriteNumber("alter", chord.Root.Alter);
        json.WriteString("type", ChordReference.Id(chord.Chord.Type));
    }

    /// <summary>The musician's meters from the one place each is kept: the scan's marks (project file 18), or what they gave for a recording's bars.</summary>
    private static void Meters(Utf8JsonWriter json, Project project, MeterMap meter)
    {
        json.WriteStartArray("meters");
        IEnumerable<(int Bar, string Value)> marked = (project.Scan?.Marks ?? []).Where(static mark => mark.Kind == ReadingMarkKind.Meter).Select(static mark => (mark.Bar, mark.Value!));
        IEnumerable<(int Bar, string Value)> entered = project.Transcription?.Entered?.Signature is { } signature ? [(meter.FirstBarNumber, signature.ToString())] : [];
        foreach ((int bar, string value) in marked.Concat(entered))
        {
            json.WriteStartObject();
            json.WriteNumber("bar", bar);
            json.WriteString("value", value);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    private static void List<T>(Utf8JsonWriter json, string name, IEnumerable<T> items, Action<T> write)
    {
        json.WriteStartArray(name);
        foreach (T item in items)
        {
            json.WriteStartObject();
            write(item);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    private static void Span(Utf8JsonWriter json, TickSpan span)
    {
        json.WriteNumber("onset", span.Onset.Value);
        json.WriteNumber("end", span.End.Value);
    }

    private static int LastBar(MeterMap meter, TickSpan place) => meter.BarAt(new Tick(place.End.Value - 1)).Number;

    private static string Time(DateTimeOffset at) => at.ToString("O", CultureInfo.InvariantCulture);
}

/// <summary>An older place of the musician's that a new one was laid over, and what stays of it.</summary>
/// <param name="Chord">The chord it said; null for a section.</param>
/// <param name="Name">A section's name, if any.</param>
internal sealed record GivenWay(TickSpan Span, OwnChord? Chord, string? Name, IReadOnlyList<TickSpan> Left)
{
    /// <summary>What <paramref name="laid"/> makes give way among <paramref name="places"/>, in time order.</summary>
    public static IReadOnlyList<GivenWay> Under<T>(IEnumerable<T> places, IReadOnlyList<TickSpan> laid)
        where T : class, IOwnPlace<T> =>
        [.. places.Where(place => laid.Any(place.Span.Overlaps)).Select(place => new GivenWay(
            place.Span,
            place as OwnChord,
            (place as OwnSection)?.Name,
            [.. laid.Aggregate<TickSpan, IEnumerable<T>>([place], static (left, over) => OwnPlaces.Without(left, over)).Select(static left => left.Span)]))];
}