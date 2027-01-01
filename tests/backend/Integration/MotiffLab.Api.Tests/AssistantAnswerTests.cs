using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;

using Microsoft.AspNetCore.Hosting;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Tests;

/// <summary>
/// What the relay makes of the model's answer (decision record 0045, section 6): the checked answer, never replaced and
/// never cut; or why there is none, each reason in the reply and in the log; and the one set of instructions it goes with.
/// </summary>
public sealed class AssistantAnswerTests(AssistantAnswerTests.WithQuickModel api) : IClassFixture<AssistantAnswerTests.WithQuickModel>
{
    private static readonly string s_context = ModelTurns.Context("""
        {"id": "density.32", "kind": "density", "certainty": "detected", "text": "Bar 32, the densest: 7 notes per beat", "shows": "32.", "bars": {"from": 32, "to": 32}}
        """);

    private static readonly ModelReply s_ended = new([], InputTokens: 100, OutputTokens: 10);

    private static ToolCall Call(int number) => new($"c{number}", "facts.get", ModelTurns.Json("""{"bars": {"from": 1, "to": 1}, "hand": "both"}"""));

    /// <summary>The history of <paramref name="question"/> with <paramref name="calls"/> tool calls answered.</summary>
    private static string History(string question, int calls)
    {
        IEnumerable<string> made = Enumerable.Range(1, calls).Select(static call => $$"""{"id": "c{{call}}", "name": "facts.get", "arguments": {} }""");
        IEnumerable<string> answered = Enumerable.Range(1, calls).Select(static call => $$"""{"id": "c{{call}}", "name": "facts.get", "content": {"ok": true} }""");
        string asked = $$"""{"kind": "question", "text": "{{question}}"}""";
        return calls == 0 ? asked : $$"""{{asked}}, {"kind": "toolCalls", "calls": [{{string.Join(", ", made)}}]}, {"kind": "toolResults", "results": [{{string.Join(", ", answered)}}]}""";
    }

    private async Task<JsonElement> AskAsync(string question, int callsBefore = 0)
    {
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token("allowed-answer", "Projects.ReadWrite", ["Pro"]));
        string turn = $$"""{"version": 2, "consent": {"version": "2.1", "provider": null}, "language": "ru", "context": {{s_context}}, "history": [{{History(question, callsBefore)}}]}""";
        HttpResponseMessage response = await client.PostAsync("/assistant/turn", new StringContent(turn, Encoding.UTF8, "application/json"));
        return JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.Clone();
    }

    private string Logged() => api.Logs.Last(static line => line.StartsWith("Assistant turn", StringComparison.Ordinal)).Split("outcome ")[1].Split(',')[0];

    [Fact]
    public async Task A_part_that_does_not_hold_is_marked_down_and_the_answer_stays_whole()
    {
        const string asked = "Что здесь трудно?";
        string longer = string.Join(' ', Enumerable.Repeat("Подробно о том, как это устроено.", 400));
        api.Model.Script(asked, s_ended, $"Самое плотное место [[density.32]].\n\n## Почему {{notes}}\nТак говорит [[density.99|неизвестный факт]]. {longer}");

        JsonElement reply = await AskAsync(asked);

        JsonElement part = Assert.Single(reply.GetProperty("answer").GetProperty("parts").EnumerateArray());
        Assert.Equal("reading", part.GetProperty("source").GetString());
        Assert.EndsWith(longer, reply.GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.DoesNotContain("density.99", reply.GetRawText(), StringComparison.Ordinal);
        Assert.Equal("Answer", Logged());
        Assert.Contains(api.Logs, static line => line.Contains("prompt assistant-v4", StringComparison.Ordinal) && line.Contains("tokens 100/10", StringComparison.Ordinal));
    }

    [Theory]
    [InlineData(UnansweredReason.Declined, "declined")]
    [InlineData(UnansweredReason.CutOff, "cutOff")]
    public async Task What_the_model_refused_or_did_not_finish_is_not_an_answer(UnansweredReason reason, string written)
    {
        string asked = $"Почему {written}?";
        api.Model.Script(asked, new ModelReply([]) { NoAnswer = reason });

        await UnansweredAsync(asked, written);
    }

    [Fact]
    public async Task An_empty_answer_a_failed_provider_and_a_late_one_say_why()
    {
        api.Model.Script("Пусто?", s_ended, " \n");
        await UnansweredAsync("Пусто?", "empty");

        api.Model.Script("Сбой?", reply: null);
        await UnansweredAsync("Сбой?", "modelError");

        api.Model.Script("Долго?", s_ended, "Не дойдёт.", Task.Delay(Timeout.Infinite));
        await UnansweredAsync("Долго?", "timeout");
    }

    private async Task UnansweredAsync(string asked, string reason)
    {
        JsonElement reply = await AskAsync(asked);

        Assert.Equal(("unanswered", reason), (reply.GetProperty("kind").GetString(), reply.GetProperty("reason").GetString()));
        Assert.False(reply.TryGetProperty("text", out _));
        Assert.Equal($"Unanswered:{reason}", Logged(), ignoreCase: true);
    }

    [Fact]
    public async Task The_model_gets_only_the_calls_the_question_may_still_take_and_then_is_asked_to_answer()
    {
        const string asked = "Сколько раз можно посмотреть?";
        api.Model.Script(asked, new ModelReply([Call(7), Call(8), Call(9)]));

        JsonElement last = await AskAsync(asked, callsBefore: OfferedTools.MostToolCalls - 1);
        Assert.Equal(["c7"], last.GetProperty("entry").GetProperty("calls").EnumerateArray().Select(static call => call.GetProperty("id").GetString()));
        Assert.True(api.Model.Seen(asked).MayCallTools);

        JsonElement past = await AskAsync(asked, callsBefore: OfferedTools.MostToolCalls);
        Assert.Equal(("unanswered", "toolLimit"), (past.GetProperty("kind").GetString(), past.GetProperty("reason").GetString()));
        Assert.False(api.Model.Seen(asked).MayCallTools);
    }

    [Fact]
    public void The_instructions_are_one_file_in_the_musicians_language()
    {
        Assert.Contains("Answer in Russian, the language of the musician's app", AssistantPrompts.For("ru"), StringComparison.Ordinal);
        Assert.Contains("Answer in English, the language of the musician's app", AssistantPrompts.For("en"), StringComparison.Ordinal);
        Assert.DoesNotContain("{language}", AssistantPrompts.For("ru"), StringComparison.Ordinal);
        Assert.Contains("no octave number", AssistantPrompts.For("ru"), StringComparison.Ordinal);
        Assert.Contains($"At most {OfferedTools.MostToolCalls} calls", AssistantPrompts.For("en"), StringComparison.Ordinal);
    }

    /// <summary>The API with the fake model and a turn's time of a second, so a slow model is cut off quickly.</summary>
    public sealed class WithQuickModel : AssistantApiTests.WithModel
    {
        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            base.ConfigureWebHost(builder);
            builder.UseSetting("Assistant:Allowed", "allowed-answer");
            builder.UseSetting("Assistant:DailyRequests", "100");
            builder.UseSetting("Assistant:TimeoutSeconds", "1");
        }
    }
}