using System.Text.Json;

using MotiffLab.MusicCore;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Assistant;

/// <summary>
/// One turn taken from the model to its reply, within <paramref name="timeout"/>. The model's text is read and checked as it
/// is written (<see cref="AnswerAsWritten"/>), and each time more of the answer is ready it goes to
/// <paramref name="ready"/>; the whole answer is the same text read to its end. An answer that breaks off keeps the parts
/// that were ready, whatever broke it, except a declined one, of which nothing stands.
/// </summary>
internal sealed class AnsweringTurn(IAssistantModel model, TurnRequest request, TimeSpan timeout, Func<CheckedAnswer, Task> ready)
{
    private readonly AnswerAsWritten _answer = new(request.Context, request.ResultsInQuestion, Words.For(request.Language), request.WrittenInQuestion);

    /// <summary>
    /// The turn's reply: the model's tool calls, as many as the question may still take, its answer checked, or why there
    /// is no whole one; and how the model ended, null when it failed. A call the device will not run is passed on like any
    /// other: the device answers it with the reason, which the model reads.
    /// </summary>
    public async Task<(TurnReply Reply, ModelReply? Answered)> AskAsync(CancellationToken cancel)
    {
        int callsLeft = OfferedTools.MostToolCalls - request.ToolCallsInQuestion;
        var turn = new ModelTurn(AssistantPrompts.For(request.Language), request.Language, Catalogue(OfferedTools.InDraft(request.Context)), request.Context, request.History)
        {
            LeftOut = request.LeftOut,
            MayCallTools = callsLeft > 0,
        };
        using var limit = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        limit.CancelAfter(timeout);
        ModelReply answered;
        try
        {
            answered = await model.NextAsync(turn, WrittenAsync, limit.Token);
        }
        catch (Exception error) when (error is OperationCanceledException or HttpRequestException or InvalidOperationException or JsonException)
        {
            return (BrokenOff(error is OperationCanceledException ? UnansweredReason.Timeout : UnansweredReason.ModelError), null);
        }

        return (Reply(answered, callsLeft), answered);
    }

    private TurnReply Reply(ModelReply answered, int callsLeft)
    {
        if (answered.NoAnswer is { } reason)
        {
            return BrokenOff(reason);
        }

        if (answered.Calls.Count > 0)
        {
            // What the model says before its calls is the way to its answer, and is left out unless some of it was shown.
            return callsLeft > 0
                ? TurnReply.Called([.. answered.Calls.Take(callsLeft)], _answer.IsShown ? _answer.Whole()?.Text : null)
                : BrokenOff(UnansweredReason.ToolLimit);
        }

        return _answer.Whole() is { } whole ? TurnReply.Answered(whole) : TurnReply.Unanswered(UnansweredReason.Empty);
    }

    private TurnReply BrokenOff(UnansweredReason reason) => TurnReply.Unanswered(reason, _answer.BrokenOff());

    private async ValueTask WrittenAsync(string piece)
    {
        if (_answer.Add(piece) is { } more)
        {
            await ready(more);
        }
    }

    private static JsonElement Catalogue(bool inDraft)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            json.WriteStartObject();
            OfferedTools.WriteCatalogue(json, inDraft);
            json.WriteEndObject();
        }

        using JsonDocument document = JsonDocument.Parse(buffer.ToArray());
        return document.RootElement.Clone();
    }
}
