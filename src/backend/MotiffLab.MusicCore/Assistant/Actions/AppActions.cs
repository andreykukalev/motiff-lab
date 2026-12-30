using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// The actions that change nothing in the piece (decision record 0045, section 5), one entry each, only what the musician
/// can do on the screens of today. The tempo there is now and what sounds never go to the model (section 4), so a change
/// of the tempo is a step the device works out, and it holds what is asked within the same share of the piece's tempo.
/// </summary>
internal static class AppActions
{
    /// <summary>The slowest tempo of playback, in percent of the piece's own.</summary>
    public const int SlowestPercent = 10;

    /// <summary>The fastest tempo of playback, in percent of the piece's own.</summary>
    public const int FastestPercent = 125;

    /// <summary>More beats a minute than any piece's tempo comes to: what the piece allows is the device's.</summary>
    private const int MostBeats = 400;

    private const int LargestChange = FastestPercent - SlowestPercent;

    internal static IEnumerable<AssistantTool> All()
    {
        yield return At("app.choose", "Chooses a place, as a tap on it does: what plays, repeats and is asked about next is this place.");
        yield return At("app.goTo", "Shows a place in the notes and puts the cursor at its start, without choosing it.");
        yield return Act("app.play", "Plays: the chosen place, else from the cursor. Call it last, after the place, the hands, the tempo and the repeat.", ToolSchema.Object(), static (_, _) => ToolResult.Acting(AssistantAction.Bare));
        yield return Act("app.stop", "Stops what sounds.", ToolSchema.Object(), static (_, _) => ToolResult.Acting(AssistantAction.Bare));
        yield return Act(
            "app.speed",
            "Sets the playing tempo: to \"beats\" a minute, to \"percent\" of the piece's own, or by \"change\" from what it is now, which you are not told. Exactly one of the three; \"a little slower\" with no number is a change of -10. The app shows the tempo as beats a minute and a share of the piece's: 0.7 is 70 percent.",
            ToolSchema.Object(
                ("beats", ToolSchema.OrNull(ToolSchema.Integer(1, MostBeats)), "Beats a minute, in the note the meter counts (an eighth in 3/8, a dotted quarter in 6/8); null with another."),
                ("percent", ToolSchema.OrNull(ToolSchema.Integer(SlowestPercent, FastestPercent)), "The tempo in percent of the piece's own, 100 as written; null with another."),
                ("change", ToolSchema.OrNull(ToolSchema.Integer(-LargestChange, LargestChange)), "Percentage points faster, or slower below 0; null with another.")),
            Tempo);
        yield return Act(
            "app.repeat",
            "Turns the repeat on, so that the chosen place plays round and round, or off. It does not start the sound.",
            ToolSchema.Object(("on", ToolSchema.Boolean, "Whether to repeat.")),
            static (_, parameters) => ToolResult.Acting(new(json => json.WriteBoolean("on", parameters.GetProperty("on").GetBoolean()))));
        yield return Act(
            "app.hands",
            "Plays one hand alone, or both again.",
            ToolSchema.Object(("hand", ToolArguments.HandSchema, "The hand to hear.")),
            static (_, parameters) => ToolResult.Acting(new(json => json.WriteString("hand", parameters.GetProperty("hand").GetString()!.ToLowerInvariant()))));
        yield return Act(
            "app.sideBySide",
            "Puts two of the musician's own phrases or parts side by side in the notes.",
            ToolSchema.Object(("one", ActionPlace.Schema, "The one."), ("other", ActionPlace.Schema, "The other.")),
            SideBySide);
    }

    private static AssistantTool Act(string name, string description, ToolSchema parameters, Func<AssistantPiece, JsonElement, ToolResult> execute) =>
        new(name, ToolKind.Act, description, parameters, execute);

    /// <summary>An action whose one parameter is its place.</summary>
    private static AssistantTool At(string name, string description) => Act(name, description, ToolSchema.Object(("place", ActionPlace.Schema, "The place.")), static (piece, parameters) =>
    {
        (ActionPlace? place, string? refusal) = ActionPlace.Of(piece, parameters.GetProperty("place"));
        return place is null ? ToolResult.Refused(refusal!) : ToolResult.Acting(new(json => place.Write(json, "place", piece)));
    });

    private static ToolResult Tempo(AssistantPiece piece, JsonElement parameters)
    {
        string[] sent = [.. new[] { "beats", "percent", "change" }.Where(name => parameters.GetProperty(name).ValueKind != JsonValueKind.Null)];
        if (sent.Length != 1)
        {
            return ToolResult.Refused(piece.Words.T("Send one of \"beats\", \"percent\" and \"change\", the others null.", "Нужно одно из трёх: «beats», «percent» или «change», остальные — null."));
        }

        int value = parameters.GetProperty(sent[0]).GetInt32();
        return value == 0
            ? ToolResult.Refused(piece.Words.T("A change of 0 changes nothing.", "Изменение на 0 ничего не меняет."))
            : ToolResult.Acting(new(json => json.WriteNumber(sent[0], value)));
    }

    private static ToolResult SideBySide(AssistantPiece piece, JsonElement parameters)
    {
        (ActionPlace? one, string? oneRefused) = ActionPlace.Of(piece, parameters.GetProperty("one"));
        (ActionPlace? other, string? otherRefused) = ActionPlace.Of(piece, parameters.GetProperty("other"));
        if (one is null || other is null)
        {
            return ToolResult.Refused((oneRefused ?? otherRefused)!);
        }

        if (one.Own is null || other.Own is null)
        {
            return ToolResult.Refused(piece.Words.T("Only the musician's own phrases and parts stand side by side.", "Рядом встают только фразы и части, которые отметил музыкант."));
        }

        return one.Span == other.Span
            ? ToolResult.Refused(piece.Words.T("The two places are the same.", "Это одно и то же место."))
            : ToolResult.Acting(new(json =>
            {
                one.Write(json, "one", piece);
                other.Write(json, "other", piece);
            }));
    }
}