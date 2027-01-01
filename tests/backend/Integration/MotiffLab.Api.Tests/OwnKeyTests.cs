using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;

using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Accounts;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Tests;

/// <summary>
/// Claude on the musician's own key (0045, section 4, of 2026-12-26) through the relay, against a fake provider: whose model
/// answers, the consent it needs, what is wrong with a key, and that the key is nowhere but in the provider's request.
/// </summary>
public sealed class OwnKeyTests
{
    private const string Key = "sk-ant-api03-the_musicians-own";

    private const string Answer = """
        {"id": "msg_1", "type": "message", "role": "assistant", "model": "claude-opus-5-6", "content": [{"type": "text", "text": "It is dark."}],
         "stop_reason": "end_turn", "stop_sequence": null, "usage": {"input_tokens": 12, "output_tokens": 7}}
        """;

    private static string Turn(string? company, string question = "Why?") => $$"""
        {"version": 2, "consent": {"version": "2.1", "provider": {{(company is null ? "null" : $"\"{company}\"")}}}, "language": "en",
         "context": {{ModelTurns.Context("")}}, "history": [{"kind": "question", "text": "{{question}}"}]}
        """;

    /// <summary>What the API answers to a turn sent with <paramref name="key"/> under a consent to <paramref name="company"/>.</summary>
    private static async Task<(HttpStatusCode Status, string Text)> SendAsync(OwnKeyApi api, string? key, string? company, string question = "Why?", string player = "allowed-1", string role = "Pro")
    {
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token(player, "Projects.ReadWrite", [role]));
        if (key is not null)
        {
            client.DefaultRequestHeaders.Add("Motiff-Assistant-Key", key);
        }

        HttpResponseMessage response = await client.PostAsync("/assistant/turn", new StringContent(Turn(company, question), Encoding.UTF8, "application/json"));
        return (response.StatusCode, await response.Content.ReadAsStringAsync());
    }

    /// <summary>How many strong answers of the month (0053) the player of these tests used.</summary>
    private static async Task<int> StrongAnswersAsync(OwnKeyApi api) =>
        (await api.Services.GetRequiredService<UsageBook>().NowAsync("allowed-1", default)).Used(ProCounter.StrongAnswers);

    private static string? Of(string answer, string name) => JsonDocument.Parse(answer).RootElement.TryGetProperty(name, out JsonElement value) ? value.GetString() : null;

    [Fact]
    public async Task A_turn_with_the_musicians_key_is_answered_by_Claude_on_it()
    {
        var provider = new FakeProvider(ProviderStreams.Claude(Answer));
        await using var api = new OwnKeyApi(provider);

        (HttpStatusCode status, string text) = await SendAsync(api, Key, "Anthropic");

        Assert.Equal(HttpStatusCode.OK, status);
        Assert.Equal("answer", Of(text, "kind"));
        Assert.StartsWith("It is dark.", Of(text, "text"), StringComparison.Ordinal);
        Assert.Equal("https://api.anthropic.com/v1/messages", provider.Uri!.GetLeftPart(UriPartial.Path));
        Assert.Contains(Key, provider.Header("Authorization") + provider.Header("x-api-key"), StringComparison.Ordinal);
        Assert.Equal("claude-opus-5-6", provider.Body.GetProperty("model").GetString());
        Assert.Equal(0, await StrongAnswersAsync(api));
    }

    [Fact]
    public async Task Without_a_key_the_apps_model_answers_as_before()
    {
        var provider = new FakeProvider(ProviderStreams.Claude(Answer));
        await using var api = new OwnKeyApi(provider);
        api.Model.Script("Whose?", "The app's.");

        (HttpStatusCode status, string text) = await SendAsync(api, null, null, "Whose?");

        Assert.Equal(HttpStatusCode.OK, status);
        Assert.StartsWith("The app's.", Of(text, "text"), StringComparison.Ordinal);
        Assert.Equal(0, provider.Requests);
        Assert.Equal(1, await StrongAnswersAsync(api));
    }

    [Theory]
    [InlineData(Key, null)]
    [InlineData(null, "Anthropic")]
    public async Task A_consent_to_the_other_company_sends_nothing(string? key, string? company)
    {
        var provider = new FakeProvider(ProviderStreams.Claude(Answer));
        await using var api = new OwnKeyApi(provider);

        (HttpStatusCode status, string text) = await SendAsync(api, key, company);

        Assert.Equal((HttpStatusCode.Forbidden, "consent"), (status, Of(text, "code")));
        Assert.Equal(0, provider.Requests);
    }

    [Theory]
    [InlineData("someone-else", "Pro", "notAllowed")]
    [InlineData("allowed-1", "Free", "pro")]
    public async Task A_key_opens_no_gate(string player, string role, string code)
    {
        var provider = new FakeProvider(ProviderStreams.Claude(Answer));
        await using var api = new OwnKeyApi(provider);

        (_, string text) = await SendAsync(api, Key, "Anthropic", player: player, role: role);

        Assert.Equal(code, Of(text, "code"));
        Assert.Equal(0, provider.Requests);
    }

    /// <summary>A subscription's sign-in token, an administrator's key, another company's key and one with a stray sign in it.</summary>
    [Theory]
    [InlineData("sk-ant-oat01-subscription")]
    [InlineData("sk-ant-admin01-organization")]
    [InlineData("sk-proj-another")]
    [InlineData("sk-ant-api03-one two")]
    [InlineData(" ")]
    public async Task What_is_no_Claude_API_key_goes_nowhere(string key)
    {
        var provider = new FakeProvider(ProviderStreams.Claude(Answer));
        await using var api = new OwnKeyApi(provider);

        (_, string text) = await SendAsync(api, key, "Anthropic");

        Assert.Equal(("unanswered", "keyRefused"), (Of(text, "kind"), Of(text, "reason")));
        Assert.Equal(0, provider.Requests);
    }

    [Theory]
    [InlineData(HttpStatusCode.Unauthorized, "authentication_error", "invalid x-api-key", "keyRefused")]
    [InlineData(HttpStatusCode.Forbidden, "permission_error", "Your API key does not have permission.", "keyRefused")]
    [InlineData(HttpStatusCode.PaymentRequired, "billing_error", "Check your payment details.", "noCredit")]
    [InlineData(HttpStatusCode.BadRequest, "invalid_request_error", "Your credit balance is too low to access the Anthropic API.", "noCredit")]
    [InlineData(HttpStatusCode.BadRequest, "invalid_request_error", "You have reached your specified API usage limits.", "noCredit")]
    [InlineData(HttpStatusCode.NotFound, "not_found_error", "model: claude-opus-5-6", "modelNotAllowed")]
    [InlineData(HttpStatusCode.TooManyRequests, "rate_limit_error", "This request would exceed your account's rate limit.", "rateLimit")]
    [InlineData(HttpStatusCode.BadRequest, "invalid_request_error", "messages: at least one message is required", "modelError")]
    public async Task What_is_wrong_with_the_key_or_its_account_is_told_apart(HttpStatusCode status, string type, string message, string reason)
    {
        string error = $$"""{"type": "error", "error": {"type": "{{type}}", "message": "{{message}}"}, "request_id": "req_1"}""";
        await using var api = new OwnKeyApi(new FakeProvider(error, status));

        (_, string text) = await SendAsync(api, Key, "Anthropic");

        Assert.Equal(reason, Of(text, "reason"));
    }

    [Theory]
    [InlineData(HttpStatusCode.OK)]
    [InlineData(HttpStatusCode.Unauthorized)]
    public async Task The_key_is_in_no_log_and_no_answer(HttpStatusCode status)
    {
        // A provider that repeats the key in its error.
        string reply = status == HttpStatusCode.OK ? ProviderStreams.Claude(Answer) : $$$"""{"type": "error", "error": {"type": "authentication_error", "message": "invalid key {{{Key}}}"}}""";
        await using var api = new OwnKeyApi(new FakeProvider(reply, status));

        (_, string text) = await SendAsync(api, Key, "Anthropic");

        Assert.NotEmpty(api.Logs);
        Assert.Contains(api.Logs, static line => line.Contains("own-key/claude-opus-5-6", StringComparison.Ordinal));
        Assert.DoesNotContain(api.Logs.Append(text), static line => line.Contains(Key, StringComparison.Ordinal));
    }

    [Fact]
    public async Task The_status_says_that_a_musicians_key_is_taken()
    {
        await using var api = new OwnKeyApi(new FakeProvider(""));
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token("allowed-1", "Projects.ReadWrite", ["Pro"]));

        JsonElement status = JsonDocument.Parse(await client.GetStringAsync("/assistant/status")).RootElement;

        Assert.True(status.GetProperty("ownKey").GetBoolean());
    }

    /// <summary>The API with the app's fake model, and Claude behind <paramref name="provider"/> for a musician's key.</summary>
    private sealed class OwnKeyApi(FakeProvider provider) : AssistantApiTests.WithModel
    {
        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            base.ConfigureWebHost(builder);
            builder.ConfigureTestServices(services => services.AddSingleton(made => ActivatorUtilities.CreateInstance<OwnKeyModels>(made, provider)));
        }
    }
}