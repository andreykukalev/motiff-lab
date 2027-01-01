using System.ClientModel;
using System.ClientModel.Primitives;
using System.Text.RegularExpressions;

using Anthropic;
using Anthropic.Foundry;
using Anthropic.Models.Beta.Messages;

using OpenAI.Responses;

namespace MotiffLab.Api.Assistant;

/// <summary>
/// The model the relay uses, or none; the tests put their own in its place. <paramref name="Company"/> is the one the consent
/// must name for it: null for the app's model (<see cref="MotiffLab.MusicCore.Assistant.Context.AssistantConsent.Provider"/>).
/// </summary>
public sealed record AssistantModelChoice(IAssistantModel? Model, string? Company = null)
{
    /// <summary>The cheaper model that answers once the month's strong answers are used (0053); null where there is none, so the strong one goes on.</summary>
    public IAssistantModel? Simple { get; init; }
}

/// <summary>
/// Chooses the model from the settings (infra/README.md, "The assistant's model"): Assistant:Provider names the provider,
/// Assistant:Key is its key (a Container App secret, never in the repository), Assistant:Model the model or deployment,
/// Assistant:SimpleModel the one that answers after the month's strong answers, at the same provider and with the same
/// key (empty for none), Assistant:Endpoint where the provider needs one, Assistant:Effort how hard the model thinks (default medium),
/// Assistant:MaxTokens how long an answer may be and Assistant:TimeoutSeconds how long a request may take. Three providers: two Claude through the Anthropic SDK, one GPT
/// through the OpenAI SDK:
/// <list type="bullet">
/// <item><c>anthropic</c>: the Claude API; the key is a Claude Console API key; the model defaults to <see cref="DefaultModel"/>.</item>
/// <item><c>foundry</c>: Claude on Microsoft Foundry; the key is the Foundry resource's API key; the endpoint is the resource's
/// name or its endpoint (https://&lt;resource&gt;.services.ai.azure.com/anthropic); the model is the deployment's name,
/// <see cref="DefaultModel"/> when it was left as the model's.</item>
/// <item><c>azure-openai</c>: a GPT model on Azure OpenAI in Microsoft Foundry, on the v1 Responses API; the key is the
/// resource's API key; the endpoint is the resource's name or its endpoint (https://&lt;resource&gt;.openai.azure.com); the
/// model is the deployment's name, required; the effort is the reasoning effort.</item>
/// </list>
/// With no provider or no key, an unknown provider, Foundry without an endpoint, or Azure OpenAI without an endpoint or a
/// deployment, there is no model: the relay answers "not
/// configured", nothing is sent to any provider and nothing costs anything.
/// </summary>
internal static partial class AssistantModels
{
    /// <summary>The model when Assistant:Model is empty.</summary>
    public const string DefaultModel = "claude-opus-5-5";

    /// <summary>The provider name of Azure OpenAI in Microsoft Foundry.</summary>
    public const string AzureOpenAI = "azure-openai";

    private static readonly string[] s_azureHosts = [".openai.azure.com", ".services.ai.azure.com", ".cognitiveservices.azure.com"];

    public static AssistantModelChoice Create(IConfiguration config, ILogger logger) => Create(config, logger, null);

    /// <summary>The model; <paramref name="handler"/> takes the provider's HTTP requests in the tests.</summary>
    public static AssistantModelChoice Create(IConfiguration config, ILogger logger, HttpMessageHandler? handler)
    {
        ArgumentNullException.ThrowIfNull(config);
        string simple = (config["Assistant:SimpleModel"] ?? "").Trim();
        return new AssistantModelChoice(Model(config, (config["Assistant:Model"] ?? "").Trim(), logger, handler))
        {
            Simple = simple.Length == 0 ? null : Model(config, simple, logger, handler),
        };
    }

    /// <summary>The model named <paramref name="named"/> at the provider of the settings; null when they make none.</summary>
    private static IAssistantModel? Model(IConfiguration config, string named, ILogger logger, HttpMessageHandler? handler)
    {
        string provider = (config["Assistant:Provider"] ?? "").Trim().ToLowerInvariant();
        string key = (config["Assistant:Key"] ?? "").Trim();
        if (provider.Length == 0 || key.Length == 0)
        {
            return null;
        }

        AssistantOptions limits = AssistantOptions.From(config);
        if (provider == AzureOpenAI)
        {
            return AzureOpenAIModel(config, named, key, limits, handler, logger);
        }

        HttpClient http = handler is null ? new HttpClient() : new HttpClient(handler, disposeHandler: false);

        // THE SEAM: one client per provider; the adapter is the same.
        AnthropicClient? client = provider switch
        {
            "anthropic" => new AnthropicClient { ApiKey = key, Timeout = limits.Timeout, HttpClient = http },
            "foundry" => FoundryResource(config["Assistant:Endpoint"]) is { } resource
                ? new AnthropicFoundryClient(new AnthropicFoundryApiKeyCredentials(key, resource)) { Timeout = limits.Timeout, HttpClient = http }
                : null,
            _ => null,
        };
        if (client is null)
        {
            http.Dispose();
            logger.LogWarning("Assistant:Provider is not anthropic, foundry with Assistant:Endpoint or azure-openai; the assistant stays not configured.");
            return null;
        }

        string model = named.Length > 0 ? named : DefaultModel;
        var settings = new ClaudeSettings($"{provider}/{model}", model, EffortOf(config["Assistant:Effort"], logger), limits.MaxTokens, Fallbacks: provider == "anthropic");
        return new ClaudeAssistantModel(client, settings, logger);
    }

    /// <summary>The Azure OpenAI model: the <paramref name="deployment"/> at the resource of Assistant:Endpoint, else none.</summary>
    private static AzureOpenAIAssistantModel? AzureOpenAIModel(IConfiguration config, string deployment, string key, AssistantOptions limits, HttpMessageHandler? handler, ILogger logger)
    {
        Uri? endpoint = AzureOpenAIEndpoint(config["Assistant:Endpoint"]);
        if (endpoint is null || deployment.Length == 0)
        {
            logger.LogWarning("azure-openai needs Assistant:Endpoint (the resource) and Assistant:Model (the deployment); the assistant stays not configured.");
            return null;
        }

        var options = new ResponsesClientOptions { Endpoint = endpoint, NetworkTimeout = limits.Timeout };
        if (handler is not null)
        {
            options.Transport = new HttpClientPipelineTransport(new HttpClient(handler, disposeHandler: false));
        }

        var settings = new AzureOpenAISettings($"{AzureOpenAI}/{deployment}", deployment, ReasoningOf(EffortOf(config["Assistant:Effort"], logger)), limits.MaxTokens);
        return new AzureOpenAIAssistantModel(new ResponsesClient(new ApiKeyCredential(key), options), settings, logger);
    }

    /// <summary>
    /// The v1 API of an Azure OpenAI resource, https://&lt;resource&gt;.openai.azure.com/openai/v1/, from the resource's name or
    /// its endpoint (on openai.azure.com, services.ai.azure.com or cognitiveservices.azure.com); null when it is neither.
    /// </summary>
    internal static Uri? AzureOpenAIEndpoint(string? endpoint)
    {
        string value = (endpoint ?? "").Trim();
        if (ResourceName().IsMatch(value))
        {
            return new Uri($"https://{value}.openai.azure.com/openai/v1/");
        }

        return Uri.TryCreate(value, UriKind.Absolute, out Uri? address) && address.Scheme == Uri.UriSchemeHttps
            && s_azureHosts.Any(host => address.Host.EndsWith(host, StringComparison.OrdinalIgnoreCase))
            && ResourceName().IsMatch(address.Host.Split('.')[0])
            ? new Uri($"https://{address.Host.ToLowerInvariant()}/openai/v1/")
            : null;
    }

    /// <summary>The reasoning effort for Assistant:Effort: max is the highest Azure OpenAI takes, xhigh.</summary>
    internal static ResponseReasoningEffortLevel ReasoningOf(Effort effort) =>
        effort == Effort.Low ? ResponseReasoningEffortLevel.Low
        : effort == Effort.High ? ResponseReasoningEffortLevel.High
        : effort == Effort.Xhigh || effort == Effort.Max ? new ResponseReasoningEffortLevel("xhigh")
        : ResponseReasoningEffortLevel.Medium;

    /// <summary>The Foundry resource's name, from the name itself or from its endpoint's address; null when it is neither.</summary>
    internal static string? FoundryResource(string? endpoint)
    {
        string value = (endpoint ?? "").Trim();
        if (Uri.TryCreate(value, UriKind.Absolute, out Uri? address))
        {
            value = address.Host.Split('.')[0];
        }

        return ResourceName().IsMatch(value) ? value : null;
    }

    /// <summary>Assistant:Effort: low, medium (the default), high, xhigh or max; another value is medium, with a warning.</summary>
    internal static Effort EffortOf(string? setting, ILogger logger)
    {
        switch ((setting ?? "").Trim().ToLowerInvariant())
        {
            case "low":
                return Effort.Low;
            case "high":
                return Effort.High;
            case "xhigh":
                return Effort.Xhigh;
            case "max":
                return Effort.Max;
            case "" or "medium":
                return Effort.Medium;
            default:
                logger.LogWarning("Assistant:Effort is not low, medium, high, xhigh or max; medium is used.");
                return Effort.Medium;
        }
    }

    [GeneratedRegex("^[A-Za-z0-9][A-Za-z0-9-]{0,62}$", RegexOptions.CultureInvariant)]
    private static partial Regex ResourceName();
}