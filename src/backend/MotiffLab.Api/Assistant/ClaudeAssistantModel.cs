using System.Text.Json;

using Anthropic;
using Anthropic.Exceptions;
using Anthropic.Helpers;
using Anthropic.Models.Beta;
using Anthropic.Models.Beta.Messages;

using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Assistant;

/// <summary>How the adapter asks Claude: the name for the logs, the model or deployment, the effort, the longest reply in tokens (thinking included), and whether a declined request is retried on the provider's fallback model.</summary>
internal sealed record ClaudeSettings(string Name, string Model, Effort Effort, int MaxTokens, bool Fallbacks)
{
    /// <summary>The key is the musician's own, so what is wrong with it is told to them (<see cref="OwnKeyModels"/>).</summary>
    public bool OwnKey { get; init; }
}

/// <summary>
/// The assistant's model on Claude, through the official Anthropic SDK (0028 section 4), the same for the Claude API and for
/// Claude on Microsoft Foundry: only the client differs (<see cref="AssistantModels"/>). One turn is one Messages request:
/// the instructions as the system prompt and the tools, both cached (they are the same for every turn over the piece, or in
/// a draft, in a language); the question's context and the history as messages, tool calls as tool_use and their results as tool_result.
/// Thinking is left to the model (adaptive) and effort is a setting. A declined request (stop reason "refusal"), one cut off
/// by the token limit or one whose tool calls broke their schema answers why. The reply is always read as a stream. It logs only the
/// stop reason and the error's type, never the turn's content, and stores nothing.
/// </summary>
internal sealed class ClaudeAssistantModel(AnthropicClient client, ClaudeSettings settings, ILogger logger) : IAssistantModel
{
    public string Name => settings.Name;

    public async Task<ModelReply> NextAsync(ModelTurn turn, Func<string, ValueTask> written, CancellationToken cancel)
    {
        ArgumentNullException.ThrowIfNull(turn);
        ArgumentNullException.ThrowIfNull(written);
        var names = ToolNames.From(turn.Tools);
        BetaMessage message;
        try
        {
            var whole = new BetaMessageContentAggregator();
            await foreach (BetaRawMessageStreamEvent step in client.Beta.Messages.CreateStreaming(ClaudeRequest.Build(turn, settings, names), cancel).CollectAsync(whole))
            {
                if (step.TryPickContentBlockDelta(out BetaRawContentBlockDeltaEvent? part) && part.Delta.TryPickText(out BetaTextDelta? text))
                {
                    await written(text.Text);
                }
            }

            message = whole.Message();
        }
        catch (Exception error) when (error is AnthropicException or IOException or HttpRequestException)
        {
            cancel.ThrowIfCancellationRequested();
            logger.LogWarning("The model provider failed the turn: {Error}.", error.GetType().Name);
            if (settings.OwnKey && OwnKeyModels.KeyProblem(error) is { } problem)
            {
                return new ModelReply([]) { NoAnswer = problem };
            }

            throw new HttpRequestException($"The model provider failed the turn ({error.GetType().Name}).", error);
        }

        return ClaudeReply.Read(message, names, logger);
    }
}

/// <summary>A turn as a Claude Messages request.</summary>
internal static class ClaudeRequest
{
    public static MessageCreateParams Build(ModelTurn turn, ClaudeSettings settings, ToolNames names)
    {
        var request = new MessageCreateParams
        {
            Model = settings.Model,
            MaxTokens = settings.MaxTokens,
            System = new List<BetaTextBlockParam> { new() { Text = turn.Instructions, CacheControl = new BetaCacheControlEphemeral() } },
            Tools = [.. Tools(turn.Tools, names)],
            ToolChoice = turn.MayCallTools ? new BetaToolChoiceAuto() : new BetaToolChoiceNone(),
            Messages = Messages(turn, names),
            OutputConfig = new BetaOutputConfig { Effort = settings.Effort },
            CacheControl = new BetaCacheControlEphemeral(),
        };

        // A field set to null is sent as null, so the fallback fields are only set where they are wanted.
        return settings.Fallbacks ? request with { Betas = [AnthropicBeta.ServerSideFallback2026_07_01], Fallbacks = new Default() } : request;
    }

    /// <summary>The tools, strict, named as Claude allows (<see cref="ToolNames"/>).</summary>
    private static IEnumerable<BetaToolUnion> Tools(JsonElement catalogue, ToolNames names) =>
        ToolNames.Entries(catalogue).Select(tool => (BetaToolUnion)new BetaTool
        {
            Name = names.Wire(tool.GetProperty("name").GetString()!),
            Description = ToolNames.Description(tool),
            InputSchema = new InputSchema(StrictToolSchemas.ForClaude(tool.GetProperty("parameters"))),
            Strict = true,
        });

    /// <summary>The history, the context just before the question it belongs to (<see cref="ModelTurn.ContextAt"/>); entries of the same side in a row share one message.</summary>
    private static List<BetaMessageParam> Messages(ModelTurn turn, ToolNames names)
    {
        var messages = new ClaudeMessages();
        int contextAt = turn.ContextAt;
        foreach ((TurnEntry entry, int index) in turn.History.Select(static (entry, index) => (entry, index)))
        {
            if (index == contextAt)
            {
                messages.Add(Role.User, Text(turn.ContextText));
            }

            switch (entry.Kind)
            {
                case TurnEntryKind.Question:
                    messages.Add(Role.User, Text(entry.Asked));
                    break;
                case TurnEntryKind.ToolCalls:
                    messages.Add(Role.Assistant, [.. Text(entry.Text), .. entry.Calls.Select(call => ToolUse(call, names))]);
                    break;
                case TurnEntryKind.ToolResults:
                    messages.Add(Role.User, [.. entry.Results.Select(ToolResult)]);
                    break;
                default:
                    messages.Add(Role.Assistant, Text(entry.Text));
                    break;
            }
        }

        return messages.Build();
    }

    private static BetaContentBlockParam[] Text(string? text) =>
        string.IsNullOrWhiteSpace(text) ? [] : [new BetaTextBlockParam { Text = text }];

    private static BetaContentBlockParam ToolUse(ToolCall call, ToolNames names) => new BetaToolUseBlockParam
    {
        ID = call.Id,
        Name = names.Wire(call.Name),
        Input = call.Arguments.ValueKind == JsonValueKind.Object
            ? call.Arguments.EnumerateObject().ToDictionary(static property => property.Name, static property => property.Value.Clone(), StringComparer.Ordinal)
            : new Dictionary<string, JsonElement>(StringComparer.Ordinal),
    };

    private static BetaContentBlockParam ToolResult(ToolOutcome result) => new BetaToolResultBlockParam
    {
        ToolUseID = result.Id,
        Content = result.Content.GetRawText(),
        IsError = result.Content.ValueKind == JsonValueKind.Object && result.Content.TryGetProperty("ok", out JsonElement ok) && ok.ValueKind == JsonValueKind.False,
    };

    private enum Role
    {
        User,
        Assistant,
    }

    /// <summary>Builds the messages, joining blocks of the same side in a row (Claude alternates user and assistant).</summary>
    private sealed class ClaudeMessages
    {
        private readonly List<(Role Role, List<BetaContentBlockParam> Blocks)> _messages = [];

        public void Add(Role role, IReadOnlyList<BetaContentBlockParam> blocks)
        {
            if (blocks.Count == 0)
            {
                return;
            }

            if (_messages.Count > 0 && _messages[^1].Role == role)
            {
                _messages[^1].Blocks.AddRange(blocks);
            }
            else
            {
                _messages.Add((role, [.. blocks]));
            }
        }

        public List<BetaMessageParam> Build() =>
            [.. _messages.Select(static message => message.Role == Role.User
                ? (BetaMessageParam)new BetaUserMessageParam { Content = message.Blocks }
                : new BetaAssistantMessageParam { Content = message.Blocks })];
    }
}

/// <summary>Claude's whole message as the relay takes it: its tool calls, or why it is no answer; and the tokens it cost.</summary>
internal static class ClaudeReply
{
    public static ModelReply Read(BetaMessage message, ToolNames names, ILogger logger)
    {
        ArgumentNullException.ThrowIfNull(message);
        (int input, int output) = Tokens(message.Usage);
        string stop = message.StopReason?.Raw() ?? "";
        if (NoAnswer(stop) is { } reason)
        {
            logger.LogWarning("The model gave no usable answer: stop reason {Stop}.", stop);
            return new ModelReply([], input, output) { NoAnswer = reason };
        }

        var calls = new List<ToolCall>();
        foreach (BetaContentBlock block in message.Content)
        {
            if (block.TryPickToolUse(out BetaToolUseBlock? use))
            {
                calls.Add(new ToolCall(use.ID, names.Catalogue(use.Name), JsonSerializer.SerializeToElement(use.Input)));
            }
            else if (block.TryPickFallback(out _))
            {
                // The model before it declined in the middle and another goes on: only this one's calls are to be run.
                calls.Clear();
            }
        }

        return new ModelReply(calls, input, output);
    }

    /// <summary>Why a reply that stopped this way is not to be used; null when it is.</summary>
    private static UnansweredReason? NoAnswer(string stop) => stop switch
    {
        "refusal" => UnansweredReason.Declined,
        "max_tokens" or "model_context_window_exceeded" => UnansweredReason.CutOff,
        "schema_enforcement_failed" => UnansweredReason.ModelError,
        _ => null,
    };

    /// <summary>The input tokens with those written to and read from the cache, and the output tokens.</summary>
    private static (int Input, int Output) Tokens(BetaUsage usage)
    {
        long input = usage.InputTokens + (usage.CacheCreationInputTokens ?? 0) + (usage.CacheReadInputTokens ?? 0);
        return ((int)Math.Min(input, int.MaxValue), (int)Math.Min(usage.OutputTokens, int.MaxValue));
    }
}