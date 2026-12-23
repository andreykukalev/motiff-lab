using System.Text.Json;

using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

using static MotiffLab.MusicCore.Tests.Assistant.Answered;
using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;
using static MotiffLab.MusicCore.Tests.Assistant.Contexts;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>What an answer stands on: a link opens the fact it was told under that id, by the context or by a tool, and never another.</summary>
public class AnswerGroundTests
{
    private static readonly JsonElement s_context = ContextOf("""{"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "Am, такт 2, доля 1", "shows": "Am", "bars": {"from": 2, "to": 2}}""");

    private static AssistantAnswer Check(string text, params ToolOutcome[] results) => AnswerCheck.Check(text, s_context, results, Words.Russian)!.Answer;

    [Fact]
    public void A_fact_a_tool_told_is_linked_like_the_contexts()
    {
        AssistantPiece piece = Open(FurElise(), words: Words.Russian);
        IReadOnlyList<ToolOutcome> results = TurnRunner.Run(piece, [new ToolCall("c1", "facts.get", Json("""{"bars": {"from": 1, "to": 8}, "hand": "both"}"""))], 0);
        JsonElement told = results[0].Content.GetProperty("result").GetProperty("items").EnumerateArray().First(static item => item.GetProperty("kind").GetString() == "chord" && item.GetProperty("id").GetString() != "chord.2.1");
        string id = told.GetProperty("id").GetString()!;

        AssistantAnswer answer = Check($"Здесь [[{id}]].", [.. results]);

        Assert.Equal($"Здесь [{told.GetProperty("shows").GetString()} → {id}].", Line(answer.Lead));
        Assert.Equal(id, Assert.Single(answer.Facts).GetProperty("id").GetString());
    }

    /// <summary>«Сравни с тактами 5–8»: both places have a range, a harmony and a melody of their own.</summary>
    [Fact]
    public void A_fact_of_another_place_or_hand_opens_that_places_fact()
    {
        AssistantPiece piece = Open(FurElise(), words: Words.Russian);
        JsonElement context = AssistantContext.OfRange(piece, 1, 4, "Сравни с тактами 5–8");
        ToolCall Read(string call, int from, int to, string hand) => new(call, "facts.get", Json($$"""{"bars": {"from": {{from}}, "to": {{to}}}, "hand": "{{hand}}"}"""));
        ToolOutcome[] results = [.. TurnRunner.Run(piece, [Read("c1", 5, 8, "both"), Read("c2", 1, 4, "left")], 0)];
        string Told(string id, IEnumerable<JsonElement> items) => items.Single(item => item.GetProperty("id").GetString() == id).GetProperty("text").GetString()!;
        JsonElement[] Items(int result) => [.. results[result].Content.GetProperty("result").GetProperty("items").EnumerateArray()];

        AssistantAnswer answer = AnswerCheck.Check("Здесь [[range.R|высоко]], там [[5-8.range.R|выше]], слева [[1-4.L.range.L|так]].", context, results, Words.Russian)!.Answer;

        Assert.Equal(
            [Told("range.R", Part(context, "place.facts")), Told("5-8.range.R", Items(0)), Told("1-4.L.range.L", Items(1))],
            answer.Facts.Select(static fact => fact.GetProperty("text").GetString()));
        Assert.NotEqual(answer.Facts[0].GetProperty("text").GetString(), answer.Facts[1].GetProperty("text").GetString());
    }

    [Fact]
    public void An_id_told_twice_of_different_things_links_nothing()
    {
        static ToolOutcome Told(string shows) => new("c1", "facts.get", Json($$"""{"items": [{"id": "chord.2.1", "kind": "chord", "certainty": "inferred", "text": "{{shows}}, такт 2, доля 1", "shows": "{{shows}}", "bars": {"from": 2, "to": 2} }], "ids": ["chord.2.1"]}"""));

        Assert.Equal("Есть [Am → chord.2.1].", Line(Check("Есть [[chord.2.1]].", Told("Am")).Lead));
        Assert.Equal("Есть аккорд.", Line(Check("Есть [[chord.2.1|аккорд]].", Told("Dm")).Lead));
    }
}