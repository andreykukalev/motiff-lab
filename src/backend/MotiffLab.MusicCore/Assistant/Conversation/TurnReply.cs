using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;

namespace MotiffLab.MusicCore.Assistant.Conversation;

/// <summary>What the server answers to a turn.</summary>
public enum TurnReplyKind
{
    /// <summary>The model asks the device to run tools and send their results in the next turn.</summary>
    ToolCalls,

    /// <summary>The model's answer, checked (<see cref="AnswerCheck"/>).</summary>
    Answer,

    /// <summary>There is no answer: the app says why in its own words and keeps the question.</summary>
    Unanswered,

    /// <summary>No model is switched on: nothing was sent to any provider.</summary>
    NotConfigured,
}

/// <summary>Why a question has no answer.</summary>
public enum UnansweredReason
{
    /// <summary>The model, or its provider's filter, refused to answer.</summary>
    Declined,

    /// <summary>The answer broke off at the longest the model may write.</summary>
    CutOff,

    /// <summary>The model wrote nothing.</summary>
    Empty,

    /// <summary>The model asked only for tools, past the most a question may take.</summary>
    ToolLimit,

    /// <summary>The model did not answer within the turn's time.</summary>
    Timeout,

    /// <summary>The model's provider failed the turn.</summary>
    ModelError,
}

/// <summary>The server's answer to a <see cref="TurnRequest"/>: tool calls to run, an answer, why there is none, or that no model is switched on.</summary>
public sealed record TurnReply
{
    private TurnReply(TurnReplyKind kind) => Kind = kind;

    public TurnReplyKind Kind { get; }

    public IReadOnlyList<ToolCall> Calls { get; private init; } = [];

    /// <summary>The answer; null for the other kinds.</summary>
    public CheckedAnswer? Answer { get; private init; }

    /// <summary>Why there is no answer; null for the other kinds.</summary>
    public UnansweredReason? Reason { get; private init; }

    public static TurnReply NotConfigured { get; } = new(TurnReplyKind.NotConfigured);

    public static TurnReply Called(IReadOnlyList<ToolCall> calls) => new(TurnReplyKind.ToolCalls) { Calls = calls };

    public static TurnReply Answered(CheckedAnswer answer) => new(TurnReplyKind.Answer) { Answer = answer ?? throw new ArgumentNullException(nameof(answer)) };

    public static TurnReply Unanswered(UnansweredReason reason) => new(TurnReplyKind.Unanswered) { Reason = reason };

    public void Write(Utf8JsonWriter json)
    {
        ArgumentNullException.ThrowIfNull(json);
        json.WriteStartObject();
        json.WriteString("kind", ToolSchema.Camel(Kind.ToString()));
        if (Kind == TurnReplyKind.ToolCalls)
        {
            json.WritePropertyName("entry");
            TurnEntry.Called(Calls).Write(json);
        }

        if (Answer is { } answer)
        {
            json.WriteString("text", answer.Text);
            json.WritePropertyName("answer");
            answer.Answer.Write(json);
        }

        if (Reason is { } reason)
        {
            json.WriteString("reason", ToolSchema.Camel(reason.ToString()));
        }

        json.WriteEndObject();
    }
}