using System.Net;
using System.Net.Http.Headers;
using System.Text;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Tests;

/// <summary>
/// Both providers' replies read as streams: the text piece by piece as it comes, a text before a tool call, and a stream
/// that fails, is lost or is stopped in the middle. No network, no key.
/// </summary>
public sealed class ProviderStreamTests
{
    private const string Text = "Bar 6 is dark.\n\n## Why {notes}\nIt rests on [[chord.6.1]].";

    private static readonly string s_claude = ProviderStreams.Claude($$"""
        {"id": "msg_1", "type": "message", "role": "assistant", "model": "claude-opus-5-5",
         "content": [{"type": "thinking", "thinking": "", "signature": "s"}, {"type": "text", "text": {{Quoted(Text)}}},
                     {"type": "tool_use", "id": "toolu_2", "name": "harmony_chords", "input": {"bars": {"from": 6, "to": 7} } }],
         "stop_reason": "tool_use", "stop_sequence": null, "usage": {"input_tokens": 12, "output_tokens": 7} }
        """);

    private static readonly string s_azure = ProviderStreams.Responses($$"""
        {"id": "resp_1", "object": "response", "created_at": 1763200000, "status": "completed", "model": "gpt-6.1-sol",
         "output": [{"type": "reasoning", "id": "rs_1", "summary": []},
                    {"type": "message", "id": "msg_1", "role": "assistant", "status": "completed", "content": [{"type": "output_text", "text": {{Quoted(Text)}}, "annotations": []}]},
                    {"type": "function_call", "id": "fc_1", "call_id": "toolu_2", "name": "harmony_chords", "arguments": "{\"bars\": {\"from\": 6, \"to\": 7} }", "status": "completed"}],
         "usage": {"input_tokens": 12, "input_tokens_details": {"cached_tokens": 0}, "output_tokens": 7, "output_tokens_details": {"reasoning_tokens": 0}, "total_tokens": 19} }
        """);

    public static TheoryData<string> Providers => ["anthropic", "azure-openai"];

    private static string Quoted(string text) => System.Text.Json.JsonSerializer.Serialize(text);

    private static string Stream(string provider) => provider == "anthropic" ? s_claude : s_azure;

    /// <summary>The provider's stream as far as its text's first piece.</summary>
    private static string Begun(string provider) => ProviderStreams.LostAfter(Stream(provider), provider == "anthropic" ? "text_delta" : "output_text.delta");

    private static IAssistantModel Model(string provider, HttpMessageHandler handler) => ModelTurns.Model(
        new() { ["Assistant:Provider"] = provider, ["Assistant:Key"] = "k", ["Assistant:Endpoint"] = "motifflab-ai", ["Assistant:Model"] = "a-model" },
        handler)!;

    [Theory]
    [MemberData(nameof(Providers))]
    public async Task The_text_comes_piece_by_piece_and_the_calls_with_the_end(string provider)
    {
        var fake = new FakeProvider(Stream(provider));
        var pieces = new List<string>();
        ModelReply reply = await Model(provider, fake).NextAsync(ModelTurns.Turn(), piece => { pieces.Add(piece); return ValueTask.CompletedTask; }, CancellationToken.None);

        Assert.True(fake.Body.GetProperty("stream").GetBoolean());
        Assert.True(pieces.Count > 5);
        Assert.Equal(Text, string.Concat(pieces));
        ToolCall call = Assert.Single(reply.Calls);
        Assert.Equal(("toolu_2", "harmony.chords", 7), (call.Id, call.Name, call.Arguments.GetProperty("bars").GetProperty("to").GetInt32()));
        Assert.Equal((12, 7), (reply.InputTokens, reply.OutputTokens));
        Assert.Null(reply.NoAnswer);
    }

    [Theory]
    [MemberData(nameof(Providers))]
    public async Task What_the_model_wrote_before_its_call_goes_back_beside_it(string provider)
    {
        var fake = new FakeProvider(Stream(provider));
        ModelTurn turn = ModelTurns.Turn();
        TurnEntry[] history = [turn.History[0], TurnEntry.Called(turn.History[1].Calls, "It is dark."), turn.History[2]];
        await Model(provider, fake).StepAsync(turn with { History = history });

        string sent = fake.Body.GetRawText();
        int said = sent.IndexOf("It is dark.", StringComparison.Ordinal);
        Assert.InRange(said, sent.IndexOf("Why does bar 6 sound so dark?", StringComparison.Ordinal), sent.IndexOf("toolu_1", StringComparison.Ordinal));
    }

    [Theory]
    [MemberData(nameof(Providers))]
    public async Task A_stream_that_ends_before_its_last_event_failed(string provider)
    {
        string lost = Begun(provider);
        await Assert.ThrowsAsync<HttpRequestException>(() => Model(provider, new FakeProvider(lost)).StepAsync());
    }

    [Fact]
    public async Task A_call_cut_at_the_longest_reply_is_a_cut_answer_and_no_call()
    {
        string cut = ProviderStreams.LostAfter(s_claude, "input_json_delta")
            + """
            event: content_block_stop
            data: {"type": "content_block_stop", "index": 2}

            event: message_delta
            data: {"type": "message_delta", "delta": {"stop_reason": "max_tokens", "stop_sequence": null}, "usage": {"output_tokens": 7}}

            event: message_stop
            data: {"type": "message_stop"}


            """.ReplaceLineEndings("\n");
        (ModelReply reply, string text) = await Model("anthropic", new FakeProvider(cut)).StepAsync();

        Assert.Equal((UnansweredReason.CutOff, 0, Text), (reply.NoAnswer, reply.Calls.Count, text));
    }

    [Fact]
    public async Task A_call_of_a_model_that_declined_in_the_middle_is_not_run()
    {
        string passed = ProviderStreams.Claude("""
            {"id": "msg_1", "type": "message", "role": "assistant", "model": "claude-opus-5-5",
             "content": [{"type": "text", "text": "Bar 6"}, {"type": "tool_use", "id": "toolu_1", "name": "harmony_chords", "input": {} },
                         {"type": "fallback", "from": {"model": "claude-opus-5-5"}, "to": {"model": "claude-opus-4-8"}, "trigger": {"type": "refusal", "category": null} },
                         {"type": "tool_use", "id": "toolu_2", "name": "harmony_chords", "input": {} }],
             "stop_reason": "tool_use", "stop_sequence": null, "usage": {"input_tokens": 12, "output_tokens": 7} }
            """);
        (ModelReply reply, _) = await Model("anthropic", new FakeProvider(passed)).StepAsync();

        Assert.Equal("toolu_2", Assert.Single(reply.Calls).Id);
    }

    [Theory]
    [InlineData("anthropic", """{"type": "error", "error": {"type": "overloaded_error", "message": "Overloaded"}}""")]
    [InlineData("azure-openai", """{"type": "error", "code": "server_error", "message": "Bad.", "param": null, "sequence_number": 9}""")]
    public async Task An_error_in_the_middle_of_a_stream_fails_the_turn(string provider, string error)
    {
        string broken = $"{Begun(provider)}event: error\ndata: {error}\n\n";
        await Assert.ThrowsAsync<HttpRequestException>(() => Model(provider, new FakeProvider(broken)).StepAsync());
    }

    [Theory]
    [MemberData(nameof(Providers))]
    public async Task A_connection_lost_in_the_middle_fails_the_turn(string provider)
    {
        using var slow = new SlowProvider(Begun(provider), static _ => throw new IOException("Reset."));
        await Assert.ThrowsAsync<HttpRequestException>(() => Model(provider, slow).StepAsync());
    }

    [Theory]
    [MemberData(nameof(Providers))]
    public async Task Stopping_the_turn_stops_the_providers_stream(string provider)
    {
        var closed = new TaskCompletionSource();
        using var slow = new SlowProvider(Begun(provider), cancel =>
        {
            cancel.Register(closed.SetResult);
            return Task.Delay(Timeout.Infinite, cancel);
        });
        using var stop = new CancellationTokenSource();
        var first = new TaskCompletionSource();
        Task<ModelReply> step = Model(provider, slow).NextAsync(ModelTurns.Turn(), _ => { first.TrySetResult(); return ValueTask.CompletedTask; }, stop.Token);
        await first.Task.WaitAsync(TimeSpan.FromSeconds(10));
        Assert.False(step.IsCompleted || closed.Task.IsCompleted);

        await stop.CancelAsync();

        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => step);
        await closed.Task.WaitAsync(TimeSpan.FromSeconds(10));
    }

    /// <summary>A provider that sends the beginning of a stream, then does <paramref name="next"/> where the rest of it would be read.</summary>
    private sealed class SlowProvider(string beginning, Func<CancellationToken, Task> next) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            var content = new StreamContent(new Body(Encoding.UTF8.GetBytes(beginning), next));
            content.Headers.ContentType = new MediaTypeHeaderValue("text/event-stream");
            return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK) { Content = content });
        }

        private sealed class Body(byte[] beginning, Func<CancellationToken, Task> next) : MemoryStream(beginning)
        {
            public override Task<int> ReadAsync(byte[] buffer, int offset, int count, CancellationToken cancellationToken) =>
                ReadAsync(buffer.AsMemory(offset, count), cancellationToken).AsTask();

            public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default)
            {
                int read = await base.ReadAsync(buffer, cancellationToken);
                if (read == 0)
                {
                    await next(cancellationToken);
                }

                return read;
            }
        }
    }
}