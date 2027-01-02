using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Аккорды по кругу» on the facade (brief 4.4.15; <see cref="ChordRound"/>): the bars of a place with the chord each
/// sounds, for playback's "of": "chords" and for playback.chords, which answers them to the app. Both read the piece's
/// harmony lane in the key shown, a chord on recognised notes still to check unclear as on the map
/// (<see cref="SelectionHarmony"/> reads the same lane), so the round sounds what the app names elsewhere.
/// </summary>
internal static class ChordRoundRequest
{
    private static readonly string[] States = ["chord", "silent", "unnamed"];

    /// <summary>The round's bars over the request's "span" {onset, end} (else `badRequest`), in the key of <paramref name="view"/>.</summary>
    public static IReadOnlyList<ChordRoundBar> Bars(SessionPiece state, KeyView view, Request request) =>
        ChordRound.Of(HarmonyOf(state, view), state.Piece.Meter, Span(request), request.Text("language") is { } language ? Words.For(language) : state.Words);

    /// <summary>The strokes of those bars, which playback's "of": "chords" sounds.</summary>
    public static IReadOnlyList<Note> Notes(SessionPiece state, KeyView view, Request request) => ChordRound.Strokes(Bars(state, view, request));

    /// <summary>The request's "span" {onset, end}, else `badRequest`.</summary>
    public static TickSpan Span(Request request) => request.Span("span") ?? throw FacadeException.BadRequest("The request needs \"span\".");

    /// <summary>The piece's harmony lane in the key of <paramref name="view"/>, a chord on notes still to check unclear.</summary>
    public static PieceDna HarmonyOf(SessionPiece state, KeyView view) =>
        state.Doubt().On(PieceDna.HarmonyOf(view.Notes, state.Piece.Meter, view.Keys, state.Piece.End, view.Moved(state.Project.OwnReading)));

    /// <summary>
    /// playback.chords: {"bars": [{"bar", "onset", "end", "state" ("chord": it sounds; "silent": the bar holds no chord;
    /// "unnamed": its chord is too unsure to name and stays silent), "symbol" and "name" (the chord in words, in
    /// "language"; both empty unless it sounds, "name" also for a kind the words do not name) and "function" ("tonic",
    /// "subdominant", "dominant" or "none"), "own": whether the chord is the musician's}], "sounds": whether any
    /// bar sounds, without which the round is not offered (rule 13)}.
    /// </summary>
    public static string Answer(SessionPiece state, KeyView view, Request request)
    {
        IReadOnlyList<ChordRoundBar> bars = Bars(state, view, request);
        return Facade.Answer.Write(json =>
        {
            json.WriteStartArray("bars");
            foreach (ChordRoundBar bar in bars)
            {
                json.WriteStartObject();
                json.WriteNumber("bar", bar.Bar);
                json.WriteNumber("onset", bar.Span.Onset.Value);
                json.WriteNumber("end", bar.Span.End.Value);
                json.WriteString("state", States[(int)bar.State]);
                json.WriteString("symbol", bar.Symbol);
                json.WriteString("name", bar.Name);
                json.WriteString("function", JsonWrite.Name(bar.Function));
                json.WriteBoolean("own", bar.Own);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteBoolean("sounds", bars.Any(static bar => bar.State == ChordRoundState.Sounds));
        });
    }
}