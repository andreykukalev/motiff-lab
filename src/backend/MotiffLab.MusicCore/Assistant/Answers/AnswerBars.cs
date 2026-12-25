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

    private AnswerBars((int From, int To)? all, BeatPlace? pickup, (int FromBar, int Beats)[] meters, Words words)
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
            ? [.. beats.EnumerateArray().Select(static meter => (JsonBars.Number(meter, "fromBar") ?? 0, JsonBars.Number(meter, "beats") ?? 0))]
            : [];
        BeatPlace? pickup = JsonBars.Number(bars, "pickup") is { } beat ? new BeatPlace(0, beat, AnswerGround.Text(bars, "pickupPart") is [var sign] ? BeatPart.Signed(sign) : null) : null;
        return new AnswerBars(all, pickup, meters, words);
    }

    /// <summary>"bars": {"from", "to", "pickup"?: the beat a pickup starts in, "pickupPart"?: the sign of its part that has passed there, "beats": [{"fromBar", "beats"}], each meter from its first bar}.</summary>
    public static void Write(Utf8JsonWriter json, AssistantPiece piece)
    {
        json.WriteStartObject("bars");
        json.WriteNumber("from", piece.FirstBar);
        json.WriteNumber("to", piece.LastBar);
        if (BarText.OnScreen(piece.Words, piece.Meter).Pickup is { } pickup)
        {
            json.WriteNumber("pickup", pickup.Beat);
            if (pickup.Part is { } part)
            {
                json.WriteString("pickupPart", $"{part.Sign}");
            }
        }

        json.WriteStartArray("beats");
        int last = 0;
        for (int bar = piece.FirstBar; bar <= piece.LastBar; bar++)
        {
            // A bar printed longer than its meter has the beats that fill it.
            Bar held = piece.Meter.GetBar(bar);
            int beats = Math.Max(held.Signature.Numerator, (int)((held.Span.Duration + held.Signature.BeatTicks - 1) / held.Signature.BeatTicks));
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
    /// The place <paramref name="written"/> names («2-4», «0.3-1», «4.3-8», «6.2», «4.2½-8») and its numerals; a place outside
    /// the piece has its numerals alone, and a beat its bar does not have is left out. Null when the words are no place.
    /// </summary>
    public (AnswerPlace? Place, string Numerals)? Read(string written)
    {
        Match match = PlacePattern().Match(written.Trim());
        if (!match.Success || Int(match, "from") is not { } from || (match.Groups["to"].Success ? Int(match, "to") : from) is not { } to)
        {
            return null;
        }

        BeatPlace? start = Beat(from, match, "from"), end = Beat(to, match, "to");
        if (from > to)
        {
            (from, to, start, end) = (to, from, end, start);
        }

        AnswerPlace place = Tidied(from, start, to, end);
        return (Holds(place.From) && Holds(place.To) ? place : null, Numerals(place));
    }

    /// <summary>Whether the piece has the bar.</summary>
    public bool Holds(int bar) => _all is { } all && bar >= all.From && bar <= all.To;

    /// <summary>«8.», «2–4», «0.3–1», «6.2», «2.3–4», as every other address (<see cref="BarText.Span"/>).</summary>
    public string Numerals(AnswerPlace place)
    {
        BeatPlace? from = place.FromBeat is { } first ? new BeatPlace(place.From, first, BeatPart.Signed(place.FromPart)) : null;
        BeatPlace? to = place.ToBeat is { } last ? new BeatPlace(place.To, last, BeatPart.Signed(place.ToPart)) : null;
        if (place.From == place.To && (from is not null || to is not null))
        {
            from ??= place.From == 0 && _written.Pickup is { } pickup ? pickup : new BeatPlace(place.From, 1);
            to ??= new BeatPlace(place.To, from.Value.Beat);
        }

        return _written.Span(new BarSpan(place.From, place.To, from, to));
    }

    /// <summary>
    /// The place by its bar alone where its beats are all the bar has: a pickup of one beat is one place as «0.3» and as «0.».
    /// </summary>
    public AnswerPlace Whole(AnswerPlace place)
    {
        BeatPlace opening = place.From == 0 && _written.Pickup is { } pickup ? pickup : new BeatPlace(place.From, 1);
        bool opens = place.FromBeat is not { } first || new BeatPlace(place.From, first, BeatPart.Signed(place.FromPart)) == opening;
        bool closes = place.ToPart is null && (place.ToBeat ?? place.FromBeat) == Beats(place.To);
        return place.From == place.To && opens && closes ? new AnswerPlace(place.From, place.To) : place;
    }

    /// <summary>The place without what the bars alone say: its first bar's first beat and its last bar's last one.</summary>
    private AnswerPlace Tidied(int from, BeatPlace? start, int to, BeatPlace? end)
    {
        bool opens = start is null or { Beat: 1, Part: null }, closes = end is null || end == new BeatPlace(to, Beats(to));
        bool within = from == to && !(opens && closes && end is not null);
        (start, end) = (opens && !within ? null : start, closes && !within ? null : end);
        return new AnswerPlace(from, to) { FromBeat = start?.Beat, FromPart = start?.Part?.Sign, ToBeat = end?.Beat, ToPart = end?.Part?.Sign };
    }

    /// <summary>The beat written, when <paramref name="bar"/> has it: a pickup's beats are those of its bar from the one it starts in.</summary>
    private BeatPlace? Beat(int bar, Match match, string end)
    {
        int first = bar == 0 ? _written.Pickup?.Beat ?? 1 : 1;
        return Int(match, $"{end}Beat") is { } beat && beat >= first && beat <= Beats(bar)
            ? new BeatPlace(bar, beat, match.Groups[$"{end}Part"].Value is [var sign] ? BeatPart.Signed(sign) : null)
            : null;
    }

    /// <summary>How many beats a bar of the meter there has.</summary>
    private int Beats(int bar) => _meters.LastOrDefault(meter => meter.FromBar <= bar).Beats;

    private static int? Int(Match match, string group) =>
        match.Groups[group].Success ? int.Parse(match.Groups[group].Value, CultureInfo.InvariantCulture) : null;

    [GeneratedRegex(@"^(?<from>[0-9]{1,4})(?:\.(?:(?<fromBeat>[0-9]{1,2})(?<fromPart>[" + BeatPart.Signs + @"])?)?)?(?:\s*[-–—]\s*(?<to>[0-9]{1,4})(?:\.(?:(?<toBeat>[0-9]{1,2})(?<toPart>[" + BeatPart.Signs + @"])?)?)?)?$", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex PlacePattern();
}