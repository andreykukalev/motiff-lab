using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;

namespace MotiffLab.MusicCore.Assistant.Conversation;

/// <summary>What the server answers to a turn.</summary>
public enum TurnReplyKind
{
    /// <summary>The model asks the device to run tools and send their results in the next turn.</summary>
    ToolCalls,

    /// <summary>What of the answer is ready, checked, while the model writes on (<see cref="AnswerAsWritten"/>); another reply follows.</summary>
    Answering,

    /// <summary>The model's answer, checked (<see cref="AnswerCheck"/>).</summary>
    Answer,

    /// <summary>There is no whole answer: the app says why in its own words and keeps the question, under the parts that were ready.</summary>
    Unanswered,

    /// <summary>No model is switched on: nothing was sent to any provider.</summary>
    NotConfigured,
}

/// <summary>Why a question has no whole answer.</summary>
public enum UnansweredReason
{
    /// <summary>The model, or its provider's filter, refused to answer: what it wrote before that does not stand.</summary>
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

    /// <summary>The provider does not take the musician's own key: mistyped, deleted or not allowed to ask.</summary>
    KeyRefused,

    /// <summary>The musician's own key is not allowed the model that answers.</summary>
    ModelNotAllowed,

    /// <summary>The account of the musician's own key has no money left, or reached the limit set for it.</summary>
    NoCredit,

    /// <summary>More went on the musician's own key in a short time than its account may send.</summary>
    RateLimit,
}

/// <summary>
/// The server's answer to a <see cref="TurnRequest"/>: tool calls to run, an answer, why there is none, or that no model is
/// switched on. To a device that reads the answer as it is written, any number of <see cref="TurnReplyKind.Answering"/>
/// come first, each holding all that is ready and only adding to the one before; the last reply says what stands.
/// </summary>
public sealed record TurnReply
{
    private string? _shown;

    private TurnReply(TurnReplyKind kind) => Kind = kind;

    public TurnReplyKind Kind { get; }

    public IReadOnlyList<ToolCall> Calls { get; private init; } = [];

    /// <summary>The answer, or its parts that are ready; null when nothing of one stands.</summary>
    public CheckedAnswer? Answer { get; private init; }

    /// <summary>Why there is no answer; null for the other kinds.</summary>
    public UnansweredReason? Reason { get; private init; }

    /// <summary>
    /// When the strong model answers again, in a reply of the simple one after the month's strong answers were used (0053);
    /// null when the strong one answered.
    /// </summary>
    public DateTimeOffset? StrongAgain { get; init; }

    public static TurnReply NotConfigured { get; } = new(TurnReplyKind.NotConfigured);

    /// <param name="shown">What this turn showed of the answer before the model asked for the tools (<see cref="AnswerAsWritten.Shown"/>); null when nothing.</param>
    public static TurnReply Called(IReadOnlyList<ToolCall> calls, string? shown = null) => new(TurnReplyKind.ToolCalls) { Calls = calls, _shown = shown };

    public static TurnReply Answering(CheckedAnswer ready) => new(TurnReplyKind.Answering) { Answer = ready ?? throw new ArgumentNullException(nameof(ready)) };

    public static TurnReply Answered(CheckedAnswer answer) => new(TurnReplyKind.Answer) { Answer = answer ?? throw new ArgumentNullException(nameof(answer)) };

    /// <param name="ready">The parts that were ready when the answer broke off; none of a declined one stands.</param>
    public static TurnReply Unanswered(UnansweredReason reason, CheckedAnswer? ready = null) =>
        new(TurnReplyKind.Unanswered) { Reason = reason, Answer = reason == UnansweredReason.Declined ? null : ready };

    public void Write(Utf8JsonWriter json)
    {
        ArgumentNullException.ThrowIfNull(json);
        json.WriteStartObject();
        json.WriteString("kind", ToolSchema.Camel(Kind.ToString()));
        if (Kind == TurnReplyKind.ToolCalls)
        {
            json.WritePropertyName("entry");
            TurnEntry.Called(Calls, _shown).Write(json);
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

        if (StrongAgain is { } again)
        {
            json.WriteString("strongAgain", again.UtcDateTime);
        }

        json.WriteEndObject();
    }
}