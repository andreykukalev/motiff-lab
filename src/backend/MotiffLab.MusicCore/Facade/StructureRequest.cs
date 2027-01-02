using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Как устроена» of the whole piece on the facade (brief 4.7.1, 4.7.8; canvas VP-01 to VP-04, VP-10 to VP-12, VP-17, O-06): what the
/// notes state, how much is new, and the app's version of the sections. The calls only read; structure, structure.guess and structure.key take "semitones":
/// keys and notes are named in the key shown.
/// </summary>
internal static class StructureRequest
{
    public static readonly FacadeCall<OpenPiece>[] Calls =
    [
        new("structure", static (piece, request) => Structure(piece.State, piece.InKey(request).Semitones), CallFlags.Showing | CallFlags.OpenFirst),
        new("structure.count", static (piece, _) => Count(piece.State), CallFlags.Showing),
        new("structure.guess", static (piece, request) => Answer.Write(json => SectionGuessAnswer.Write(json, piece.State, Guess(piece.State), piece.InKey(request).Semitones)), CallFlags.Showing),
        new("structure.key", static (piece, request) => PlaceKeyAnswer.Write(piece.State, piece.InKey(request), OwnReadingRequest.Within(request.Object("place"), piece.Piece.End)), CallFlags.Showing),
    ];

    /// <summary>The keys as they are usually written, five flats to six sharps.</summary>
    private static readonly MusicalKey[] s_named = [.. new[] { KeyMode.Major, KeyMode.Minor }.SelectMany(static mode => Enumerable.Range(-5, 12).Select(fifths => new MusicalKey(fifths, mode)))];

    /// <summary>
    /// structure: {"printed": what the notes state (<see cref="Printed"/>), "unchecked": the first bar of a recording whose
    /// place is still in doubt, {"onset", "end"}, or null}: what is seen before anything is counted.
    /// </summary>
    private static string Structure(SessionPiece state, int semitones) => Answer.Write(json =>
    {
        Printed(json, state, semitones);
        if (Unchecked(state) is { } bar)
        {
            Answer.Span(json, "unchecked", bar.Span);
        }
        else
        {
            json.WriteNull("unchecked");
        }
    });

    /// <summary>
    /// structure.count: {"novelty" (<see cref="SectionNoveltyAnswer"/>; null while a bar is unchecked, as it is counted by bars), "guess": whether the
    /// notes ground a version of the sections (structure.guess)}.
    /// </summary>
    private static string Count(SessionPiece state) => Answer.Write(json =>
    {
        if (Unchecked(state) is null)
        {
            SectionNoveltyAnswer.Write(json, state);
        }
        else
        {
            json.WriteNull("novelty");
        }

        json.WriteBoolean("guess", Guess(state).Count > 0);
    });

    private static IReadOnlyList<GuessedSection> Guess(SessionPiece state) =>
        Unchecked(state) is null ? SectionGuess.Of(state.Notes, state.Piece.Meter, state.Piece.End) : [];

    /// <summary>The first bar of a recording whose place is still in doubt: the tempo fits it poorly, or the frame of the piece's Notes is left, joined again or jumps there.</summary>
    private static Bar? Unchecked(SessionPiece state) =>
        state.Piece.Bars is not null && (state.Project.Check ?? [])
            .Where(static flag => !flag.Resolved && flag.Reason is (CheckReason.TempoUncertain or CheckReason.ReferenceLeft or CheckReason.ReferenceBack or CheckReason.ReferenceJump))
            .MinBy(static flag => flag.Bar) is { } first ? state.Piece.Meter.GetBar(first.Bar) : null;

    /// <summary>Whether the musician named the meter of a recording.</summary>
    private static bool MeterNamed(SessionPiece state) => state.Project.Transcription?.Entered?.Signature is not null;

    /// <summary>
    /// "printed": {"key": {"name", "text" («ля минор», guessed «Похоже, ля минор»), "fifths", "mode", "state" ("notes", "own" (the musician
    /// named it) or "guess"), "others": the keys to name in the place of a guess or of theirs, [{"name", "fifths", "mode"}], majors first, none where the
    /// key changes in the piece} or null, "meter" ("3/8") or null, "tempo" («Poco moto») or null, each at the piece's start and null where the
    /// notes do not say, "changes": where they change, [{"onset", "end" (its bar's), "address", "text" («Allegro · 4/4»), "spoken"}]}.
    /// </summary>
    private static void Printed(Utf8JsonWriter json, SessionPiece state, int semitones)
    {
        PiecePrints prints = PiecePrints.Of(state.Piece, state.Notes, state.Project.OwnReading, MeterNamed(state));
        Words words = state.Words;
        json.WriteStartObject("printed");
        if (prints.Start.Key is { } key)
        {
            MusicalKey shown = Moved(key.Key);
            json.WriteStartObject("key");
            json.WriteString("name", shown.NameIn(words));
            json.WriteString("text", Guessed(key) ? Words.Capitalize(Named(key)) : Named(key));
            json.WriteNumber("fifths", shown.Fifths);
            json.WriteString("mode", JsonWrite.Name(shown.Mode));
            json.WriteString("state", key.Own ? "own" : Guessed(key) ? "guess" : "notes");
            OwnReadingAnswer.List(json, "others", (key.Own || Guessed(key)) && prints.Changes.All(static place => place.Key is null) ? s_named.Where(other => other != shown) : [], other =>
            {
                json.WriteString("name", other.NameIn(words));
                json.WriteNumber("fifths", other.Fifths);
                json.WriteString("mode", JsonWrite.Name(other.Mode));
            });
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("key");
        }

        json.WriteString("meter", prints.Start.Meter?.ToString());
        json.WriteString("tempo", prints.Start.Tempo);
        OwnReadingAnswer.List(json, "changes", prints.Changes, place =>
        {
            Bar bar = state.Piece.Meter.BarAt(place.At);
            string text = string.Join(" · ", new[] { place.Key is { } to ? Named(to) : null, place.Tempo, place.Meter?.ToString() }.OfType<string>());
            json.WriteNumber("onset", place.At.Value);
            json.WriteNumber("end", bar.Span.End.Value);
            json.WriteString("address", BarText.OnScreen(words, state.Piece.Meter).Run(bar.Number, bar.Number));
            json.WriteString("text", text);
            json.WriteString("spoken", $"{Words.Capitalize(words.Bars(bar.Number, bar.Number))}: {text}");
        });
        json.WriteEndObject();

        MusicalKey Moved(MusicalKey of) => new(Transposition.Moved(of.Fifths, semitones), of.Mode);
        string Named(DnaKey of) => Guessed(of) ? words.Say("facade.structure.seems", ("moved", Moved(of.Key).NameIn(words))) : Moved(of.Key).NameIn(words);
        static bool Guessed(DnaKey of) => !of.Own && (of.ModeInferred || of.KeyInferred);
    }
}