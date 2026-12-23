using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Tests;

/// <summary>
/// The answer as it is written (docs/assistant-answer.md, "As it is written"): each part goes to the device when it is
/// ready, the last event says what stands however the answer ended, and a device that leaves stops the model. A device
/// that asks for the whole reply gets the same last reply.
/// </summary>
public sealed class AssistantStreamTests(AssistantAnswerTests.WithQuickModel api) : IClassFixture<AssistantAnswerTests.WithQuickModel>
{
    private const string Written = "Самое плотное место [[density.32]].\n\n## Почему {notes}\nТак говорит [[density.32]].\n\n## Откуда {knowledge}\nТак писали тогда";

    private static readonly string s_context = ModelTurns.Context("""
        {"id": "density.32", "kind": "density", "certainty": "detected", "text": "Bar 32, the densest: 7 notes per beat", "shows": "32.", "bars": {"from": 32, "to": 32}}
        """);

    private static StringContent Turn(string question, string more = "") => new(
        $$"""{"version": 2, "consent": {"version": "2.0", "provider": null}, "language": "ru", "context": {{s_context}}, "history": [{"kind": "question", "text": "{{question}}"}{{more}}]}""",
        Encoding.UTF8,
        "application/json");

    private HttpClient Client(bool asWritten = true)
    {
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token("allowed-answer", "Projects.ReadWrite", ["Pro"]));
        client.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue(asWritten ? "text/event-stream" : "application/json"));
        return client;
    }

    private static async Task<HttpResponseMessage> SendAsync(HttpClient client, StringContent turn, CancellationToken cancel = default)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "/assistant/turn") { Content = turn };
        return await client.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, cancel);
    }

    /// <summary>The next event's reply; null when the stream has ended.</summary>
    private static async Task<JsonElement?> NextAsync(StreamReader stream)
    {
        if (await stream.ReadLineAsync() is not { } line)
        {
            return null;
        }

        Assert.StartsWith("data: ", line, StringComparison.Ordinal);
        Assert.Equal("", await stream.ReadLineAsync());
        return ModelTurns.Json(line["data: ".Length..]);
    }

    private async Task<JsonElement[]> EventsAsync(string question, string more = "")
    {
        using HttpResponseMessage response = await SendAsync(Client(), Turn(question, more));
        Assert.Equal("text/event-stream", response.Content.Headers.ContentType!.MediaType);
        using var stream = new StreamReader(await response.Content.ReadAsStreamAsync());
        var events = new List<JsonElement>();
        while (await NextAsync(stream) is { } reply)
        {
            events.Add(reply);
        }

        return [.. events];
    }

    private async Task<JsonElement> WholeAsync(string question)
    {
        using HttpResponseMessage response = await SendAsync(Client(asWritten: false), Turn(question));
        Assert.Equal("application/json", response.Content.Headers.ContentType!.MediaType);
        return ModelTurns.Json(await response.Content.ReadAsStringAsync());
    }

    private static string Kind(JsonElement reply) => reply.GetProperty("kind").GetString()!;

    /// <summary>The headings of the reply's parts; null when it holds nothing of an answer.</summary>
    private static string? Parts(JsonElement reply) => !reply.TryGetProperty("answer", out JsonElement answer) ? null
        : string.Join(", ", answer.GetProperty("parts").EnumerateArray().Select(static part => part.GetProperty("heading").GetString()));

    [Fact]
    public async Task Each_part_goes_out_when_it_is_ready_and_the_last_event_is_the_whole_reply()
    {
        const string asked = "Что здесь?";
        var end = new TaskCompletionSource();
        api.Model.Script(asked, new ModelReply([], 100, 10), Written, end.Task);

        using HttpResponseMessage response = await SendAsync(Client(), Turn(asked));
        using var stream = new StreamReader(await response.Content.ReadAsStreamAsync());

        // The model has not ended: these two are out before it does.
        JsonElement opening = (await NextAsync(stream))!.Value;
        Assert.Equal(("answering", ""), (Kind(opening), Parts(opening)));
        Assert.NotEmpty(opening.GetProperty("answer").GetProperty("lead").EnumerateArray());
        JsonElement first = (await NextAsync(stream))!.Value;
        Assert.Equal(("answering", "Почему"), (Kind(first), Parts(first)));

        end.SetResult();
        JsonElement last = (await NextAsync(stream))!.Value;
        Assert.Equal(("answer", "Почему, Откуда"), (Kind(last), Parts(last)));
        Assert.Null(await NextAsync(stream));
        Assert.Equal((await WholeAsync(asked)).GetRawText(), last.GetRawText());
        Assert.Contains(api.Logs, static line => line.Contains("tokens 100/10", StringComparison.Ordinal) && line.Contains("first part", StringComparison.Ordinal));
        Assert.DoesNotContain(api.Logs, static line => line.Contains("Так говорит", StringComparison.Ordinal));
    }

    [Theory]
    [InlineData("cutOff", "Почему")]
    [InlineData("timeout", "Почему")]
    [InlineData("modelError", "Почему")]
    [InlineData("declined", null)]
    public async Task However_an_answer_breaks_off_the_last_event_says_why_and_what_stands(string reason, string? stands)
    {
        string asked = $"Оборвётся {reason}?";
        api.Model.Script(
            asked,
            reason switch
            {
                "cutOff" => new ModelReply([]) { NoAnswer = UnansweredReason.CutOff },
                "declined" => new ModelReply([]) { NoAnswer = UnansweredReason.Declined },
                _ => null,
            },
            Written,
            reason == "timeout" ? Task.Delay(Timeout.Infinite) : null);

        JsonElement[] events = await EventsAsync(asked);

        Assert.Equal(["answering", "answering", "unanswered"], events.Select(Kind));
        Assert.Equal((reason, stands), (events[^1].GetProperty("reason").GetString(), Parts(events[^1])));
        Assert.Equal((await WholeAsync(asked)).GetRawText(), events[^1].GetRawText());
    }

    [Fact]
    public async Task What_was_shown_before_a_tool_stays_and_the_answer_goes_on_from_it()
    {
        const string asked = "Разбери и сыграй";
        api.Model.Script(asked, new ModelReply([new ToolCall("c1", "facts.get", ModelTurns.Json("{}"))]), Written + ".\n");
        JsonElement[] before = await EventsAsync(asked);
        Assert.Equal(["answering", "answering", "toolCalls"], before.Select(Kind));
        Assert.Equal("Почему", Parts(before[1]));
        string entry = before[^1].GetProperty("entry").GetRawText();

        api.Model.Script(asked, "И ещё.\n\n## Итог {reading}\nПокой.");
        JsonElement[] events = await EventsAsync(asked, $$""", {{entry}}, {"kind": "toolResults", "results": [{"id": "c1", "name": "facts.get", "content": {"ok": true} }]}""");

        Assert.Equal(["Почему", "Почему, Откуда", "Почему, Откуда, Итог"], events.Select(Parts));
        Assert.Equal("answer", Kind(events[^1]));
    }

    [Fact]
    public async Task A_word_before_a_tool_that_was_never_shown_is_left_out()
    {
        const string asked = "Что за аккорд?";
        api.Model.Script(asked, new ModelReply([new ToolCall("c1", "facts.get", ModelTurns.Json("{}"))]), "Сейчас посмотрю.\n\nМинуту.\n");

        JsonElement only = Assert.Single(await EventsAsync(asked));
        Assert.Equal(("toolCalls", null), (Kind(only), Parts(only)));
        Assert.False(only.GetProperty("entry").TryGetProperty("text", out _));
    }

    [Fact]
    public async Task A_device_that_leaves_stops_the_model()
    {
        const string asked = "Уйду?";
        api.Model.Script(asked, null, Written, new TaskCompletionSource().Task);
        using (HttpResponseMessage response = await SendAsync(Client(), Turn(asked)))
        using (var stream = new StreamReader(await response.Content.ReadAsStreamAsync()))
        {
            Assert.NotNull(await NextAsync(stream));
        }

        // Well within the turn's own second.
        using var soon = new CancellationTokenSource(TimeSpan.FromMilliseconds(700));
        while (!api.Model.Stopped.ContainsKey(asked))
        {
            await Task.Delay(10, soon.Token);
        }
    }

    [Fact]
    public async Task A_refused_turn_is_refused_the_same_way_before_any_event()
    {
        using HttpResponseMessage refused = await SendAsync(Client(), new StringContent("not json", Encoding.UTF8, "application/json"));

        Assert.Equal(HttpStatusCode.BadRequest, refused.StatusCode);
        Assert.Equal("badRequest", ModelTurns.Json(await refused.Content.ReadAsStringAsync()).GetProperty("code").GetString());
    }
}
