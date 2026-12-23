using System.ClientModel;
using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Conversation;

using OpenAI.Responses;

namespace MotiffLab.Api.Assistant;

/// <summary>How the adapter asks Azure OpenAI: the name for the logs, the deployment, the reasoning effort and the longest reply in tokens (reasoning included).</summary>
internal sealed record AzureOpenAISettings(string Name, string Deployment, ResponseReasoningEffortLevel Effort, int MaxTokens);

/// <summary>
/// The assistant's model on Azure OpenAI in Microsoft Foundry (a GPT deployment), through the official OpenAI SDK on the
/// v1 Responses API (0028 section 4). One turn is one stateless Responses request (store false, no previous response): the
/// instructions, the tools as strict function tools; the question's context and the history as
/// input items, tool calls as function_call items and their results as function_call_output items. Effort is a setting. A
/// refused or incomplete response (the token limit, the content filter) answers why, never with the model's refusal. The
/// response is always read as a stream. It logs only the status and the error's type, never the turn's content.
/// </summary>
internal sealed class AzureOpenAIAssistantModel(ResponsesClient client, AzureOpenAISettings settings, ILogger logger) : IAssistantModel
{
    public string Name => settings.Name;

    public async Task<ModelReply> NextAsync(ModelTurn turn, Func<string, ValueTask> written, CancellationToken cancel)
    {
        ArgumentNullException.ThrowIfNull(turn);
        ArgumentNullException.ThrowIfNull(written);
        var names = ToolNames.From(turn.Tools);
        ResponseResult response;
        try
        {
            response = await ReadAsync(AzureOpenAIRequest.Build(turn, settings, names), written, cancel);
        }
        catch (IOException error)
        {
            cancel.ThrowIfCancellationRequested();
            logger.LogWarning("The model provider broke the turn off: {Error}.", error.GetType().Name);
            throw new HttpRequestException($"The model provider broke the turn off ({error.GetType().Name}).", error);
        }
        catch (ClientResultException error)
        {
            cancel.ThrowIfCancellationRequested();
            logger.LogWarning("The model provider failed the turn: {Error} ({Status}).", error.GetType().Name, error.Status);
            if (error.Status == 400 && error.Message.Contains("content_filter", StringComparison.Ordinal))
            {
                // Azure's filter refuses a question before the model reads it, as an error and not as an incomplete response.
                return new ModelReply([]) { NoAnswer = UnansweredReason.Declined };
            }

            throw new HttpRequestException($"The model provider failed the turn ({error.GetType().Name} {error.Status}).", error);
        }

        return AzureOpenAIReply.Read(response, names, logger);
    }

    /// <summary>The response as its last event holds it, its text handed on as it comes.</summary>
    private async Task<ResponseResult> ReadAsync(CreateResponseOptions request, Func<string, ValueTask> written, CancellationToken cancel)
    {
        ResponseResult? ended = null;
        await foreach (StreamingResponseUpdate update in (await client.CreateResponseStreamingAsync(request, cancel)).WithCancellation(cancel))
        {
            switch (update)
            {
                case StreamingResponseOutputTextDeltaUpdate text:
                    await written(text.Delta);
                    break;
                case StreamingResponseCompletedUpdate completed:
                    ended = completed.Response;
                    break;
                case StreamingResponseIncompleteUpdate incomplete:
                    ended = incomplete.Response;
                    break;
                case StreamingResponseFailedUpdate failed:
                    ended = failed.Response;
                    break;
                case StreamingResponseErrorUpdate error:
                    logger.LogWarning("The model provider failed the turn as it wrote: {Code}.", error.Code);
                    throw new HttpRequestException($"The model provider failed the turn ({error.Code}).");
            }
        }

        return ended ?? throw new HttpRequestException("The model provider's reply ended without its last event.");
    }
}

/// <summary>A turn as a Responses request.</summary>
internal static class AzureOpenAIRequest
{
    public static CreateResponseOptions Build(ModelTurn turn, AzureOpenAISettings settings, ToolNames names)
    {
        var request = new CreateResponseOptions
        {
            Model = settings.Deployment,
            Instructions = turn.Instructions,
            StoredOutputEnabled = false,
            StreamingEnabled = true,
            MaxOutputTokenCount = settings.MaxTokens,
            ReasoningOptions = new ResponseReasoningOptions { ReasoningEffortLevel = settings.Effort },
            ToolChoice = turn.MayCallTools ? ResponseToolChoice.CreateAutoChoice() : ResponseToolChoice.CreateNoneChoice(),
        };
        foreach (JsonElement tool in ToolNames.Entries(turn.Tools))
        {
            request.Tools.Add(ResponseTool.CreateFunctionTool(
                functionName: names.Wire(tool.GetProperty("name").GetString()!),
                functionParameters: BinaryData.FromString(StrictToolSchemas.ForOpenAI(tool.GetProperty("parameters"))),
                strictModeEnabled: true,
                functionDescription: ToolNames.Description(tool)));
        }

        foreach (ResponseItem item in Input(turn, names))
        {
            request.InputItems.Add(item);
        }

        return request;
    }

    /// <summary>The history in order, the context just before the question it belongs to (<see cref="ModelTurn.ContextAt"/>).</summary>
    private static IEnumerable<ResponseItem> Input(ModelTurn turn, ToolNames names)
    {
        int contextAt = turn.ContextAt;
        for (int index = 0; index <= turn.History.Count; index++)
        {
            if (index == contextAt)
            {
                yield return ResponseItem.CreateUserMessageItem(turn.ContextText);
            }

            if (index == turn.History.Count)
            {
                yield break;
            }

            foreach (ResponseItem item in Items(turn.History[index], names))
            {
                yield return item;
            }
        }
    }

    private static IEnumerable<ResponseItem> Items(TurnEntry entry, ToolNames names) => entry.Kind switch
    {
        TurnEntryKind.Question => Message(entry.Asked, static text => ResponseItem.CreateUserMessageItem(text)),
        TurnEntryKind.ToolCalls => Message(entry.Text, static text => ResponseItem.CreateAssistantMessageItem(text)).Concat(entry.Calls.Select(call => (ResponseItem)ResponseItem.CreateFunctionCallItem(
            call.Id, names.Wire(call.Name), BinaryData.FromString(call.Arguments.ValueKind == JsonValueKind.Object ? call.Arguments.GetRawText() : "{}")))),
        TurnEntryKind.ToolResults => entry.Results.Select(static result => (ResponseItem)ResponseItem.CreateFunctionCallOutputItem(result.Id, result.Content.GetRawText())),
        _ => Message(entry.Text, static text => ResponseItem.CreateAssistantMessageItem(text)),
    };

    private static IEnumerable<ResponseItem> Message(string? text, Func<string, MessageResponseItem> create) =>
        string.IsNullOrWhiteSpace(text) ? [] : [create(text)];
}

/// <summary>The whole response as the relay takes it: its function calls, or why it is no answer; and the tokens it cost.</summary>
internal static class AzureOpenAIReply
{
    public static ModelReply Read(ResponseResult response, ToolNames names, ILogger logger)
    {
        ArgumentNullException.ThrowIfNull(response);
        int input = (int)Math.Min(response.Usage?.InputTokenCount ?? 0, int.MaxValue);
        int output = (int)Math.Min(response.Usage?.OutputTokenCount ?? 0, int.MaxValue);
        if (response.Status != ResponseStatus.Completed)
        {
            logger.LogWarning("The model gave no usable answer: status {Status}, {Reason}.", response.Status, response.IncompleteStatusDetails?.Reason);
            return new ModelReply([], input, output) { NoAnswer = NoAnswer(response.IncompleteStatusDetails?.Reason) };
        }

        var calls = new List<ToolCall>();
        foreach (ResponseItem item in response.OutputItems)
        {
            if (item is FunctionCallResponseItem call)
            {
                calls.Add(new ToolCall(call.CallId, names.Catalogue(call.FunctionName), Arguments(call.FunctionArguments)));
            }
            else if (item is MessageResponseItem message && message.Content.Any(static part => part.Kind == ResponseContentPartKind.Refusal))
            {
                logger.LogWarning("The model gave no usable answer: refusal.");
                return new ModelReply([], input, output) { NoAnswer = UnansweredReason.Declined };
            }
        }

        return new ModelReply(calls, input, output);
    }

    /// <summary>Why a response that did not complete has no answer: the token limit, the content filter, or a failure.</summary>
    private static UnansweredReason NoAnswer(ResponseIncompleteStatusReason? reason) =>
        reason == ResponseIncompleteStatusReason.MaxOutputTokens ? UnansweredReason.CutOff
        : reason == ResponseIncompleteStatusReason.ContentFilter ? UnansweredReason.Declined
        : UnansweredReason.ModelError;

    /// <summary>The call's arguments as JSON; arguments that are not a JSON object are an empty one, which the device refuses.</summary>
    private static JsonElement Arguments(BinaryData arguments)
    {
        try
        {
            using JsonDocument json = JsonDocument.Parse(arguments.ToMemory());
            if (json.RootElement.ValueKind == JsonValueKind.Object)
            {
                return json.RootElement.Clone();
            }
        }
        catch (JsonException)
        {
        }

        return JsonSerializer.SerializeToElement(new Dictionary<string, object>());
    }
}