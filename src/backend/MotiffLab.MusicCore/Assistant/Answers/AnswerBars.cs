using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>
/// The bars an answer may name, as the question's context tells them ("bars"): the first and the last, the beat a pickup
/// starts in and the beats of each meter. It reads the places the model writes and writes them by the kit («Такты
/// числами», <see cref="BarText"/>).
/// </summary>
internal sealed partial class AnswerBars
{
    private readonly (int From, int To)? _all;
    private readonly (int FromBar, int Beats)[] _meters;
    private readonly BarText _written;

    private AnswerBars((int From, int To)? all, int? pickup, (int FromBar, int Beats)[] meters, Words words)
    {
        _all = all;
        _meters = meters;
        _written = new BarText(words, true, pickup);
    }

    /// <summary>The bars <paramref name="context"/> tells; none of them known when it tells none.</summary>
    public static AnswerBars Of(JsonElement context, Words words)
    {
        if (JsonBars.Read(context) is not { } all)
        {
            return new AnswerBars(null, null, [], words);
        }

        JsonElement bars = context.GetProperty("bars");
        (int, int)[] meters = bars.TryGetProperty("beats", out JsonElement beats) && beats.ValueKind == JsonValueKind.Array
            ? [.. beats.EnumerateArray().Select(static meter => (Number(meter, "fromBar") ?? 0, Number(meter, "beats") ?? 0))]
            : [];
        return new AnswerBars(all, Number(bars, "pickup"), meters, words);
    }

    /// <summary>"bars": {"from", "to", "pickup"?: the beat a pickup starts in, "beats": [{"fromBar", "beats"}], each meter from its first bar}.</summary>
    public static void Write(Utf8JsonWriter json, AssistantPiece piece)
    {
        json.WriteStartObject("bars");
        json.WriteNumber("from", piece.FirstBar);
        json.WriteNumber("to", piece.LastBar);
        if (BarText.OnScreen(piece.Words, piece.Meter).PickupBeat is { } pickup)
        {
            json.WriteNumber("pickup", pickup);
        }

        json.WriteStartArray("beats");
        int last = 0;
        for (int bar = piece.FirstBar; bar <= piece.LastBar; bar++)
        {
            int beats = piece.Meter.GetBar(bar).Signature.Numerator;
            if (beats != last)
            {
                json.WriteStartObject();
                json.WriteNumber("fromBar", bar);
                json.WriteNumber("beats", beats);
                json.WriteEndObject();
                last = beats;
            }
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>
    /// The place <paramref name="written"/> names («2-4», «0.3-1», «6.2») and its numerals; a place outside the piece has its
    /// numerals alone, and a beat its bar does not have is left out. Null when the words are no place.
    /// </summary>
    public (AnswerPlace? Place, string Numerals)? Read(string written)
    {
        Match match = PlacePattern().Match(written.Trim());
        if (!match.Success || Int(match, "from") is not { } from || (match.Groups["to"].Success ? Int(match, "to") : from) is not { } to)
        {
            return null;
        }

        (int First, int? Beat) start = (from, Beat(from, Int(match, "fromBeat")));
        (int Last, int? Beat) end = (to, Beat(to, Int(match, "toBeat")));
        if (start.First > end.Last)
        {
            (start, end) = (end, start);
        }

        var place = new AnswerPlace(start.First, end.Last) { FromBeat = start.Beat, ToBeat = end.Beat };
        return (Holds(place.From) && Holds(place.To) ? place : null, Numerals(place));
    }

    /// <summary>Whether the piece has the bar.</summary>
    public bool Holds(int bar) => _all is { } all && bar >= all.From && bar <= all.To;

    /// <summary>«8.», «2–4», «0.3–1», «6.2», «2.3–4».</summary>
    public string Numerals(AnswerPlace place)
    {
        if (place is { FromBeat: null, ToBeat: null })
        {
            return _written.Run(place.From, place.To);
        }

        string from = place.FromBeat is { } first ? _written.Beat(place.From, first) : $"{place.From}";
        return place.From == place.To && (place.ToBeat is null || place.ToBeat == place.FromBeat)
            ? from
            : $"{from}–{(place.ToBeat is { } last ? _written.Beat(place.To, last) : $"{place.To}")}";
    }

    /// <summary>The beat, when <paramref name="bar"/> has it: a pickup's beats are those of its bar from the one it starts in.</summary>
    private int? Beat(int bar, int? beat)
    {
        int beats = _meters.LastOrDefault(meter => meter.FromBar <= bar).Beats;
        int first = bar == 0 ? _written.PickupBeat ?? 1 : 1;
        return beat >= first && beat <= beats ? beat : null;
    }

    private static int? Number(JsonElement holder, string name) =>
        holder.ValueKind == JsonValueKind.Object && holder.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Number && value.TryGetInt32(out int number) ? number : null;

    private static int? Int(Match match, string group) =>
        match.Groups[group].Success ? int.Parse(match.Groups[group].Value, CultureInfo.InvariantCulture) : null;

    [GeneratedRegex(@"^(?<from>\d{1,4})(?:\.(?<fromBeat>\d{1,2})?)?(?:\s*[-–—]\s*(?<to>\d{1,4})(?:\.(?<toBeat>\d{1,2})?)?)?$", RegexOptions.CultureInvariant, 100)]
    private static partial Regex PlacePattern();
}