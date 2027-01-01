using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;

using Azure.Identity;

using Microsoft.Azure.Cosmos;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;

using MotiffLab.Api.Assistant;
using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Tests;

/// <summary>What an account used of Pro this month (0053): counted once however the requests come, shown by /account, and the strong answers' limit.</summary>
public sealed class UsageTests : IClassFixture<TestResetTests.DevelopApi>, IClassFixture<UsageTests.TwoModels>
{
    private readonly TestResetTests.DevelopApi _api;
    private readonly TwoModels _assistant;

    public UsageTests(TestResetTests.DevelopApi api, TwoModels assistant)
    {
        _api = api;
        _assistant = assistant;
    }

    [Fact]
    public async Task The_account_shows_what_is_used_this_month_and_when_it_renews()
    {
        string player = ProjectApiTests.Player();
        await Book(_api).TakeAsync(player, ProCounter.Pages, 92, null, default);
        await Book(_api).TakeAsync(player, ProCounter.RecordingSeconds, 3700, null, default);

        JsonElement usage = (await AccountAsync(_api, player)).GetProperty("usage");
        DateTimeOffset from = usage.GetProperty("from").GetDateTimeOffset();
        Assert.InRange(DateTimeOffset.UtcNow - from, TimeSpan.Zero, TimeSpan.FromMinutes(1));
        Assert.Equal(from.AddMonths(1), usage.GetProperty("renews").GetDateTimeOffset());
        // A part that went over the limit is not shown as more than all of it.
        Assert.Equal("""{"pages":{"used":92,"limit":100},"recordingSeconds":{"used":3600,"limit":3600},"strongAnswers":{"used":0,"limit":30}}""", usage.GetProperty("counters").GetRawText());

        Assert.Equal(JsonValueKind.Null, (await AccountAsync(_api, player, role: "None")).GetProperty("usage").ValueKind);
    }

    /// <summary>What a database that is down does, as seen with the SDK: it fails in one of these ways, or never answers.</summary>
    public static TheoryData<string> Outages => [nameof(CosmosException), nameof(HttpRequestException), nameof(AuthenticationFailedException), "silence"];

    [Theory]
    [MemberData(nameof(Outages))]
    public async Task Without_the_database_the_account_still_says_the_plan(string outage)
    {
        await using var api = new ProjectApiTests.Api();
        Store(api).Reading = Down(outage);

        JsonElement account = await AccountAsync(api, ProjectApiTests.Player());
        Assert.Equal("pro", account.GetProperty("plan").GetString());
        Assert.Equal(JsonValueKind.Null, account.GetProperty("usage").ValueKind);
    }

    [Fact]
    public async Task Parts_counted_at_the_same_time_all_count_and_one_sent_again_does_not()
    {
        string player = ProjectApiTests.Player();
        string[] parts = ["a", "b", "c", "d", "a"];
        await Task.WhenAll(parts.Select(part => Book(_api).TakeAsync(player, ProCounter.RecordingSeconds, 130, part, default)));
        Assert.Equal(4 * 130, (await Book(_api).NowAsync(player, default)).Used(ProCounter.RecordingSeconds));
    }

    [Fact]
    public async Task Deleting_everything_online_keeps_the_count_and_a_new_testing_cycle_clears_it()
    {
        string player = ProjectApiTests.Player();
        await Book(_api).TakeAsync(player, ProCounter.Pages, 5, null, default);
        HttpClient client = Client(_api, player, "Pro");

        await client.DeleteAsync("/me");
        Assert.Equal(5, (await Book(_api).NowAsync(player, default)).Used(ProCounter.Pages));
        // In Cosmos DB the count lies beside the pieces, and the deletion passes it by, as it does the subscription.
        Assert.False(CosmosProjectStore.IsErased(CosmosUsageStore.Kind) || CosmosProjectStore.IsErased(CosmosSubscriptionStore.HoldingsKind));
        Assert.All(["project", "profile", "playlists", null], kind => Assert.True(CosmosProjectStore.IsErased(kind)));
        await client.PostAsync("/me/reset", null);
        Assert.Equal(0, (await Book(_api).NowAsync(player, default)).Used(ProCounter.Pages));
    }

    [Fact]
    public void The_document_keeps_the_month_the_counters_and_the_names()
    {
        ProUsage usage = ProUsage.Begin(new DateTimeOffset(2026, 12, 31, 10, 0, 0, TimeSpan.Zero)).At(new DateTimeOffset(2027, 2, 28, 12, 0, 0, TimeSpan.Zero)).Take(ProCounter.Pages, 24, "job");
        string json = JsonSerializer.Serialize(CosmosUsageStore.UsageDocument.Of("player", usage), JsonSerializerOptions.Web);
        Assert.Contains("\"id\":\"player.usage\",\"ownerId\":\"player\",\"kind\":\"usage\"", json, StringComparison.Ordinal);

        ProUsage read = JsonSerializer.Deserialize<CosmosUsageStore.UsageDocument>(json, JsonSerializerOptions.Web)!.Usage();
        Assert.Equal((usage.Since, usage.From, usage.Renews), (read.Since, read.From, read.Renews));
        Assert.Equal(24, read.Used(ProCounter.Pages));
        Assert.Same(read, read.Take(ProCounter.Pages, 24, "job"));
    }

    [Fact]
    public async Task The_last_strong_answer_counts_and_the_simple_model_goes_on_after_it()
    {
        const string asked = "Which one answers?";
        ProUsage before = await Book(_assistant).TakeAsync("allowed-1", ProCounter.StrongAnswers, 29, null, default);
        _assistant.Model.Script(asked, "Strong.");
        _assistant.SimpleModel.Script(asked, "Simple.");

        JsonElement strong = await AskAsync("allowed-1", asked);
        Assert.StartsWith("Strong.", strong.GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.False(strong.TryGetProperty("strongAgain", out _));

        JsonElement simple = await AskAsync("allowed-1", asked);
        Assert.StartsWith("Simple.", simple.GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.Equal(before.Renews, simple.GetProperty("strongAgain").GetDateTimeOffset());
        Assert.Equal(30, (await Book(_assistant).NowAsync("allowed-1", default)).Used(ProCounter.StrongAnswers));
    }

    [Theory]
    [InlineData("foundry", "haiku", "foundry/haiku")]
    [InlineData("azure-openai", "small", "azure-openai/small")]
    [InlineData("foundry", " ", null)]
    public void The_simple_model_is_another_one_at_the_same_provider(string provider, string named, string? name)
    {
        var settings = new Dictionary<string, string?> { ["Assistant:Provider"] = provider, ["Assistant:Key"] = "k", ["Assistant:Endpoint"] = "motifflab-ai", ["Assistant:Model"] = "strong", ["Assistant:SimpleModel"] = named };
        AssistantModelChoice choice = AssistantModels.Create(new ConfigurationBuilder().AddInMemoryCollection(settings).Build(), NullLogger.Instance);
        Assert.Equal($"{provider}/strong", choice.Model!.Name);
        Assert.Equal(name, choice.Simple?.Name);
    }

    [Fact]
    public async Task A_step_with_tools_and_a_failed_answer_are_not_counted()
    {
        const string asked = "Does this count?";
        _assistant.Model.Script(asked, new ModelReply([new ToolCall("c1", "harmony.chords", JsonDocument.Parse("{}").RootElement.Clone())]));
        Assert.Equal("toolCalls", (await AskAsync("allowed-2", asked)).GetProperty("kind").GetString());
        _assistant.Model.Script(asked, null, "Half an ans");
        Assert.Equal("unanswered", (await AskAsync("allowed-2", asked)).GetProperty("kind").GetString());

        Assert.Equal(0, (await Book(_assistant).NowAsync("allowed-2", default)).Used(ProCounter.StrongAnswers));
    }

    [Theory]
    [MemberData(nameof(Outages))]
    public async Task Without_the_database_the_strong_model_answers(string outage)
    {
        const string asked = "Is the count down?";
        await using var api = new TwoModels();
        api.Model.Script(asked, "Strong.");
        Store(api).Reading = Down(outage);
        Assert.StartsWith("Strong.", (await AskAsync("allowed-1", asked, api)).GetProperty("text").GetString(), StringComparison.Ordinal);

        // Only the count after the answer fails.
        Store(api).Reading = static () => Task.CompletedTask;
        Store(api).Writing = Down(outage);
        Assert.StartsWith("Strong.", (await AskAsync("allowed-1", asked, api)).GetProperty("text").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public async Task Who_leaves_is_not_told_that_the_counter_is_down()
    {
        await using var api = new ProjectApiTests.Api();
        Store(api).Reading = Down("silence");
        using var left = new CancellationTokenSource(TimeSpan.FromMilliseconds(50));
        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => Book(api).NowAsync("player", left.Token));
    }

    private static Func<Task> Down(string outage) => outage switch
    {
        nameof(CosmosException) => static () => throw new CosmosException("Down", HttpStatusCode.ServiceUnavailable, 0, "", 0),
        nameof(HttpRequestException) => static () => throw new HttpRequestException("Refused"),
        nameof(AuthenticationFailedException) => static () => throw new CredentialUnavailableException("No identity"),
        _ => static () => Task.Delay(Timeout.Infinite),
    };

    private static UsageBook Book(ProjectApiTests.Api api) => api.Services.GetRequiredService<UsageBook>();

    private static InMemoryUsageStore Store(ProjectApiTests.Api api) => (InMemoryUsageStore)api.Services.GetRequiredService<IUsageStore>();

    private static HttpClient Client(ProjectApiTests.Api api, string player, string role)
    {
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token(player, "Projects.ReadWrite", [role]));
        return client;
    }

    private static async Task<JsonElement> AccountAsync(ProjectApiTests.Api api, string player, string role = "Pro") =>
        JsonDocument.Parse(await Client(api, player, role).GetStringAsync("/account")).RootElement;

    private async Task<JsonElement> AskAsync(string player, string question, TwoModels? api = null)
    {
        string turn = $$"""
            {"version": 2, "consent": {"version": "2.1", "provider": null}, "language": "en",
             "context": {{ModelTurns.Context("")}}, "history": [{"kind": "question", "text": "{{question}}"}]}
            """;
        HttpResponseMessage response = await Client(api ?? _assistant, player, "Pro").PostAsync("/assistant/turn", new StringContent(turn, Encoding.UTF8, "application/json"));
        return JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement;
    }

    /// <summary>The API with a strong model and a simple one.</summary>
    public sealed class TwoModels : AssistantApiTests.WithModel
    {
        public AssistantApiTests.FakeAssistantModel SimpleModel { get; } = new();

        protected override AssistantModelChoice? Choice => new(Model) { Simple = SimpleModel };
    }
}