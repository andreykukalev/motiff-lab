using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>The parameters every ranged tool shares: the bars and the hand.</summary>
internal static class ToolArguments
{
    /// <summary>{"from": first bar, "to": last bar}.</summary>
    internal static ToolSchema BarsSchema => ToolSchema.Object(
        ("from", ToolSchema.Integer(0, AssistantTools.MaxBarNumber), "The first bar, as the score numbers it (the pickup is bar 0)."),
        ("to", ToolSchema.Integer(0, AssistantTools.MaxBarNumber), "The last bar, inclusive."));

    /// <summary>A beat as an address writes it after the bar: "3", or "2½" for a position between two beats.</summary>
    internal static ToolSchema BeatSchema => ToolSchema.Text($"^[1-9][0-9]?[{BeatPart.Signs}]?$");

    /// <summary>The beat (<see cref="BeatSchema"/>) of <paramref name="bar"/> under <paramref name="name"/>; null when it is null.</summary>
    internal static BeatPlace? BeatOf(JsonElement parameters, string name, int bar)
    {
        if (parameters.GetProperty(name).GetString() is not { } written)
        {
            return null;
        }

        BeatPart? part = BeatPart.Signed(written[^1]);
        return new BeatPlace(bar, int.Parse(part is null ? written : written[..^1], CultureInfo.InvariantCulture), part);
    }

    /// <summary>"both", "right" or "left".</summary>
    internal static ToolSchema HandSchema => ToolSchema.Choice("both", "right", "left");

    internal static (int From, int To) BarsOf(JsonElement parameters)
    {
        JsonElement bars = parameters.GetProperty("bars");
        return (bars.GetProperty("from").GetInt32(), bars.GetProperty("to").GetInt32());
    }

    internal static Hand? HandOf(JsonElement parameters) => parameters.GetProperty("hand").GetString() switch
    {
        "right" => Hand.Right,
        "left" => Hand.Left,
        _ => null,
    };

    /// <summary>Why the notes of the call's bars may not be read, or null; then <see cref="AssistantPiece.Read"/> may run.</summary>
    internal static string? RangeRefusal(AssistantPiece piece, JsonElement parameters)
    {
        (int from, int to) = BarsOf(parameters);
        return Refusal(piece, from, to, notes: true);
    }

    /// <summary>
    /// Refuses a range the piece does not have, or one beyond the question's reach (<see cref="ToolReach"/>); otherwise runs
    /// <paramref name="run"/> on it. With <paramref name="notes"/> the tool answers notes, else only what music-core found.
    /// </summary>
    internal static ToolResult Ranged(AssistantPiece piece, JsonElement parameters, bool notes, Func<int, int, ToolResult> run)
    {
        (int from, int to) = BarsOf(parameters);
        return Refusal(piece, from, to, notes) is { } refusal ? ToolResult.Refused(refusal) : run(from, to);
    }

    /// <summary>Why bars <paramref name="from"/> to <paramref name="to"/> may not be read for the question, or null.</summary>
    internal static string? Refusal(AssistantPiece piece, int from, int to, bool notes) =>
        piece.RangeRefusal(from, to) ?? piece.Reach?.Refusal(from, to, notes, piece.Words);
}