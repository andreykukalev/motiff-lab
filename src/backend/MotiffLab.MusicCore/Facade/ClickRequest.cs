using System.Text.Json;

using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The metronome's clicks (brief 4.4.8, 7.9; <see cref="ClickPattern"/>). A request names the pattern: "what" ("beat",
/// the default; "halves", "thirds", "quarters", "first", "between") and, for bars of silence, "clickBars" and
/// "silentBars" (each 1 to <see cref="ClickPattern.MostBars"/>, or neither). Both answers end with "cycle", which bars
/// click in turn and round again ([true] with no silence), and write a place's level as 0 silent, 1 a part of a beat,
/// 2 a beat, 3 the bar's first beat.
/// </summary>
internal static class ClickRequest
{
    private static readonly string[] Names = ["beat", "halves", "thirds", "quarters", "first", "between"];

    public static ClickPattern Of(Request request)
    {
        string what = request.Text("what") ?? Names[0];
        int index = Array.IndexOf(Names, what);
        if (index < 0)
        {
            throw FacadeException.BadRequest($"\"what\" is one of {string.Join(", ", Names)}.");
        }

        int clickBars = request.Int("clickBars") ?? 0;
        int silentBars = request.Int("silentBars") ?? 0;
        bool silence = clickBars != 0 || silentBars != 0;
        return silence && (clickBars is < 1 or > ClickPattern.MostBars || silentBars is < 1 or > ClickPattern.MostBars)
            ? throw FacadeException.BadRequest($"\"clickBars\" and \"silentBars\" are both 1 to {ClickPattern.MostBars}, or neither is sent.")
            : new ClickPattern((ClickWhat)index, clickBars, silentBars);
    }

    /// <summary>
    /// metronome.clicks, on piece 0: a bar of "beats" beats (1 to 12) for the metronome clicking on its own: {"parts",
    /// the places to a beat; "levels", each place of the bar in order; "cycle"}.
    /// </summary>
    public static string Bar(Request request)
    {
        ClickPattern pattern = Of(request);
        int beats = request.RequiredInt("beats");
        if (beats is < 1 or > 12)
        {
            throw FacadeException.BadRequest("\"beats\" is 1 to 12.");
        }

        return Answer.Write(json =>
        {
            json.WriteNumber("parts", pattern.Parts);
            json.WriteStartArray("levels");
            foreach (ClickLevel level in pattern.Bar(beats))
            {
                json.WriteNumberValue((int)level);
            }

            json.WriteEndArray();
            Cycle(json, pattern);
        });
    }

    /// <summary>
    /// playback.clicks, on a piece: the pattern's places over the piece's bars, as the engine clicks them with the notes:
    /// {"at", their ticks in order; "levels" and "starts" (whether a full bar starts there), one for each; "cycle"}.
    /// </summary>
    public static string Piece(Request request, MeterMap meter, Tick end)
    {
        ClickPattern pattern = Of(request);
        IReadOnlyList<Click> clicks = pattern.Clicks(meter, end);
        return Answer.Write(json =>
        {
            json.WriteStartArray("at");
            foreach (Click click in clicks)
            {
                json.WriteNumberValue(click.At.Value);
            }

            json.WriteEndArray();
            json.WriteStartArray("levels");
            foreach (Click click in clicks)
            {
                json.WriteNumberValue((int)click.Level);
            }

            json.WriteEndArray();
            json.WriteStartArray("starts");
            foreach (Click click in clicks)
            {
                json.WriteBooleanValue(click.StartsBar);
            }

            json.WriteEndArray();
            Cycle(json, pattern);
        });
    }

    private static void Cycle(Utf8JsonWriter json, ClickPattern pattern)
    {
        json.WriteStartArray("cycle");
        foreach (bool clicks in pattern.Cycle)
        {
            json.WriteBooleanValue(clicks);
        }

        json.WriteEndArray();
    }
}