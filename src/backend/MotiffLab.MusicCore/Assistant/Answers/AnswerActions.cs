using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>What an action under a part does.</summary>
public enum AnswerActionKind
{
    /// <summary>Plays the bars from the notes.</summary>
    Play,

    /// <summary>Plays the bars as written, then as the draft has them.</summary>
    Compare,

    /// <summary>Plays several places from the notes, one after another; only under a ready answer.</summary>
    PlayAll,

    /// <summary>Asks another ready question; only under a ready answer.</summary>
    Ask,
}

/// <summary>An action under an answer or a part of one: its button's words, the bars it plays and, to compare, the draft.</summary>
public sealed record AnswerAction(AnswerActionKind Kind, string Label, AnswerPlace? Bars, AnswerDraft? Draft = null)
{
    /// <summary>What <see cref="AnswerActionKind.PlayAll"/> plays, in order.</summary>
    public IReadOnlyList<AnswerPlace> Places { get; init; } = [];

    /// <summary>The id of the ready question <see cref="AnswerActionKind.Ask"/> asks (<see cref="Ready.ReadyAnswers"/>).</summary>
    public string? Question { get; init; }

    /// <summary>{"kind", "label", "bars"?: {"from", "to", "beats"?}, "draft"?: {"call", "index"}, "places"?: [{"bars"}], "question"?}.</summary>
    internal void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("kind", ToolSchema.Camel(Kind.ToString()));
        json.WriteString("label", Label);
        Bars?.Write(json);
        if (Places.Count > 0)
        {
            AnswerPlaces.Write(json, Places);
        }

        if (Question is not null)
        {
            json.WriteString("question", Question);
        }

        if (Draft is { } draft)
        {
            json.WriteStartObject("draft");
            json.WriteString("call", draft.Call);
            json.WriteNumber("index", draft.Index);
            json.WriteEndObject();
        }

        json.WriteEndObject();
    }
}

/// <summary>
/// The actions under an answer's parts, by a fixed rule and in the app's words (decision record 0045, section 6): the
/// place a part links first is played, else the chords it links one after another; never the model's choice, and a place an
/// earlier part plays is not offered again.
/// </summary>
internal static class AnswerActions
{
    /// <summary>The most bars an action plays.</summary>
    internal const int MaxBars = 8;

    /// <summary><paramref name="parts"/> with the actions under each.</summary>
    /// <param name="above">The parts that stand above them and keep their actions.</param>
    /// <param name="compares">Whether the part of this number asks to compare the question's draft with the notes.</param>
    public static IReadOnlyList<AnswerPart> Under(IReadOnlyList<AnswerPart> parts, Func<int, bool> compares, AnswerGround ground, IReadOnlyList<AnswerPart> above)
    {
        string Written(AnswerPlace place) => ground.Bars.Numerals(ground.Bars.Whole(place));

        // By the address written: «0.3–4» named with the pickup's beat and by its bars alone are one place.
        HashSet<string> played = [.. above.SelectMany(static part => part.Actions).Where(static action => action.Kind == AnswerActionKind.Play).Select(static action => action.Bars).OfType<AnswerPlace>().Select(Written)];
        var acting = new List<AnswerPart>();
        foreach ((AnswerPart part, int index) in parts.Select(static (part, index) => (part, index)))
        {
            var actions = new List<AnswerAction>();
            if (!ground.InDraft && Heard(part, ground) is { } bars && played.Add(Written(bars)))
            {
                string place = ground.Bars.Numerals(bars);
                actions.Add(new AnswerAction(AnswerActionKind.Play, ground.Words.Say("assistant.answerActions.play", ("place", place)), bars));
            }

            if (compares(index) && ground.Compared is { } draft)
            {
                actions.Add(new AnswerAction(AnswerActionKind.Compare, ground.Words.Say("assistant.answerActions.playBothVersions"), Led(new AnswerPlace(draft.From, draft.To), ground), draft));
            }

            acting.Add(part with { Actions = actions });
        }

        return acting;
    }

    /// <summary>The bars of the part to play: its first place that is short enough, else its chords together.</summary>
    private static AnswerPlace? Heard(AnswerPart part, AnswerGround ground)
    {
        AnswerPlace? place = part.Inlines.Select(static inline => inline.Bars).OfType<AnswerPlace>().FirstOrDefault(static bars => bars.To - bars.From < MaxBars);
        if (place is { } named)
        {
            return Led(named, ground);
        }

        (int From, int To)[] chords = [.. part.Inlines.Where(static inline => inline.Fact is not null).Select(inline => ground.Facts[inline.Fact!])
            .Where(static fact => AnswerGround.Text(fact, "kind") == "chord").Select(JsonBars.Read).OfType<(int, int)>()];
        if (chords.Length == 0)
        {
            return null;
        }

        var run = new AnswerPlace(chords.Min(static chord => chord.From), chords.Max(static chord => chord.To));
        return run.To - run.From < MaxBars ? Led(run, ground) : null;
    }

    /// <summary>A bar alone, or beats of it, is heard with the bar before it, which leads into it.</summary>
    private static AnswerPlace Led(AnswerPlace bars, AnswerGround ground) =>
        bars.From == bars.To && ground.Bars.Holds(bars.From - 1) ? new AnswerPlace(bars.From - 1, bars.To) : bars;
}