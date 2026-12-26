using System.Net;

using Anthropic;
using Anthropic.Exceptions;
using Anthropic.Models;

using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Assistant;

/// <summary>
/// Claude on the musician's own key (0045, section 4, of 2026-12-26): the device sends the key with each turn in
/// <see cref="Header"/>, and it lives here only as long as that turn's request, in no log, store or answer. The instructions,
/// the tools and the checks of the answer are those of the app's model; how hard it thinks and how long it may take are the
/// same settings (<see cref="AssistantModels"/>).
/// </summary>
/// <param name="handler">Takes the provider's HTTP requests in the tests.</param>
internal sealed class OwnKeyModels(IConfiguration config, ILoggerFactory loggers, HttpMessageHandler? handler = null)
{
    /// <summary>The request header that carries the key.</summary>
    public const string Header = "Motiff-Assistant-Key";

    /// <summary>The model that answers on the musician's key.</summary>
    public const string Model = "claude-opus-5-6";

    /// <summary>
    /// How a Claude Console API key begins. The other keys of Anthropic are refused here: a subscription's sign-in token
    /// ("sk-ant-oat"), which an app may not use, and an administrator's key.
    /// </summary>
    private const string KeyStart = "sk-ant-api";

    private const int LongestKey = 256;

    // One for all keys, so a question's turns share a connection; each request names its own key.
    private readonly HttpClient _http = handler is null ? new HttpClient() : new HttpClient(handler, disposeHandler: false);

    private readonly AssistantOptions _limits = AssistantOptions.From(config);

    private readonly ILogger _logger = loggers.CreateLogger("MotiffLab.Api.Assistant");

    /// <summary>The model on the key <paramref name="request"/> carries; null when it carries none, so the app's model answers.</summary>
    public AssistantModelChoice? Of(HttpRequest request)
    {
        ArgumentNullException.ThrowIfNull(request);
        if (!request.Headers.TryGetValue(Header, out var sent))
        {
            return null;
        }

        string key = sent.ToString().Trim();
        return new AssistantModelChoice(IsKey(key) ? Claude(key) : new RefusedKey(), AssistantConsent.Claude);
    }

    /// <summary>What is wrong with the key or its account, when that is why the provider failed the turn; else null.</summary>
    public static UnansweredReason? KeyProblem(Exception error) => error switch
    {
        AnthropicEnforcedSpendLimitReachedException => UnansweredReason.NoCredit,
        AnthropicApiException { StatusCode: HttpStatusCode.PaymentRequired } => UnansweredReason.NoCredit,
        // An empty balance and a limit the musician set come as a bad request, told apart only by its words.
        AnthropicBadRequestException refused when Says(refused, "credit balance") || Says(refused, "usage limits") => UnansweredReason.NoCredit,
        AnthropicUnauthorizedException or AnthropicForbiddenException => UnansweredReason.KeyRefused,
        AnthropicApiException { StatusCode: HttpStatusCode.NotFound } => UnansweredReason.ModelNotAllowed,
        AnthropicApiException { StatusCode: HttpStatusCode.TooManyRequests } => UnansweredReason.RateLimit,
        _ => null,
    };

    private static bool Says(AnthropicApiException error, string words) => error.Message.Contains(words, StringComparison.OrdinalIgnoreCase);

    private static bool IsKey(string key) =>
        key.Length <= LongestKey && key.StartsWith(KeyStart, StringComparison.Ordinal) && key.All(static sign => char.IsAsciiLetterOrDigit(sign) || sign is '-' or '_');

    private ClaudeAssistantModel Claude(string key) => new(
        new AnthropicClient { ApiKey = key, Timeout = _limits.Timeout, HttpClient = _http },
        new ClaudeSettings($"own-key/{Model}", Model, AssistantModels.EffortOf(config["Assistant:Effort"], _logger), _limits.MaxTokens, Fallbacks: true) { OwnKey = true },
        _logger);

    /// <summary>In the place of a model where what was sent is no key of the Claude Console: it goes nowhere.</summary>
    private sealed class RefusedKey : IAssistantModel
    {
        public string Name => "own-key/refused";

        public Task<ModelReply> NextAsync(ModelTurn turn, Func<string, ValueTask> written, CancellationToken cancel) =>
            Task.FromResult(new ModelReply([]) { NoAnswer = UnansweredReason.KeyRefused });
    }
}