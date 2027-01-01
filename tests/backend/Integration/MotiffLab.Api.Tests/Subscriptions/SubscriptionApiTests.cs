using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;

using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;

using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Tests.Subscriptions;

/// <summary>A subscription brought by the app or told by the App Store gives its one account Pro, until it ends (0053, section 3).</summary>
public sealed class SubscriptionApiTests(SubscriptionApiTests.Api api) : IClassFixture<SubscriptionApiTests.Api>
{
    private static readonly DateTimeOffset s_now = TestAppStore.Now;

    [Fact]
    public async Task A_purchase_gives_Pro_its_card_and_a_month_from_its_day()
    {
        HttpClient player = Client(NewPlayer());
        JsonElement before = await AccountAsync(player);
        Assert.Equal(("free", JsonValueKind.Null, JsonValueKind.Null), (before.GetProperty("plan").GetString(), before.GetProperty("subscription").ValueKind, before.GetProperty("usage").ValueKind));

        DateTimeOffset began = s_now.AddDays(-10);
        HttpResponseMessage brought = await BringAsync(player, Sold(NewId(), new() { ["originalPurchaseDate"] = TestAppStore.Ms(began), ["offerType"] = 1, ["offerDiscountType"] = "FREE_TRIAL", ["expiresDate"] = TestAppStore.Ms(s_now.AddDays(4)) }));
        Assert.Equal(HttpStatusCode.OK, brought.StatusCode);

        JsonElement account = await AccountAsync(player);
        Assert.Equal(await brought.Content.ReadAsStringAsync(), account.GetRawText());
        Assert.Equal("pro", account.GetProperty("plan").GetString());
        Assert.True(account.GetProperty("features").GetProperty("assistant").GetBoolean());
        JsonElement card = account.GetProperty("subscription");
        Assert.Equal(("trial", true, "pro.month"), (card.GetProperty("state").GetString(), card.GetProperty("renews").GetBoolean(), card.GetProperty("product").GetString()));
        Assert.Equal(s_now.AddDays(4), card.GetProperty("until").GetDateTimeOffset());
        Assert.Equal(began, account.GetProperty("usage").GetProperty("from").GetDateTimeOffset());
        Assert.Equal(began.AddMonths(1), account.GetProperty("usage").GetProperty("renews").GetDateTimeOffset());
    }

    [Fact]
    public async Task What_was_used_before_the_subscription_is_not_in_its_month_and_a_renewal_changes_nothing_in_it()
    {
        string player = NewPlayer(), id = NewId();
        UsageBook usage = api.Services.GetRequiredService<UsageBook>();
        await usage.TakeAsync(player, ProCounter.Pages, 40, null, default);
        await BringAsync(Client(player), Sold(id));
        Assert.Equal(0, (await usage.NowAsync(player, default)).Used(ProCounter.Pages));

        await usage.TakeAsync(player, ProCounter.Pages, 24, null, default);
        await NoticeAsync(Sold(id, new() { ["expiresDate"] = TestAppStore.Ms(s_now.AddMonths(2)) }, signed: s_now.AddMinutes(1)));
        Assert.Equal(24, (await usage.NowAsync(player, default)).Used(ProCounter.Pages));
    }

    [Fact]
    public async Task The_App_Stores_notices_keep_the_plan_as_it_is_there_whatever_order_they_come_in()
    {
        string id = NewId();
        HttpClient player = Client(NewPlayer());
        await BringAsync(player, Sold(id));

        long over = TestAppStore.Ms(s_now.AddMinutes(-1)), grace = TestAppStore.Ms(s_now.AddDays(16));
        await NoticeAsync(Sold(id, new() { ["expiresDate"] = over }, new() { ["gracePeriodExpiresDate"] = grace }, s_now.AddMinutes(2)));
        Assert.Equal(("pro", "grace", s_now.AddDays(16)), await CardAsync(player));
        await NoticeAsync(Sold(id, renewal: new() { ["autoRenewStatus"] = 0 }, signed: s_now.AddMinutes(1)));
        Assert.Equal(("pro", "grace", s_now.AddDays(16)), await CardAsync(player));
        await NoticeAsync(Sold(id, new() { ["revocationDate"] = over }, signed: s_now.AddMinutes(3)));
        Assert.Equal("free", (await CardAsync(player)).Plan);
        Assert.Equal("ended", (await CardAsync(player)).State);
        Assert.Equal(JsonValueKind.Null, (await AccountAsync(player)).GetProperty("usage").ValueKind);
    }

    [Fact]
    public async Task A_notice_of_a_purchase_made_for_an_account_reaches_it_before_the_app_does()
    {
        string player = NewPlayer();
        await NoticeAsync(Sold(NewId(), new() { ["appAccountToken"] = player }));
        Assert.Equal(("pro", "paid", s_now.AddMonths(1)), await CardAsync(Client(player)));
    }

    [Fact]
    public async Task A_code_taken_without_an_account_waits_for_the_first_that_brings_it()
    {
        string id = NewId(), player = NewPlayer();
        (string, string) gift = Sold(id, new() { ["offerType"] = 3, ["offerDiscountType"] = "FREE_TRIAL" }, new() { ["autoRenewStatus"] = 0 });
        await NoticeAsync(gift);
        Assert.Equal("free", (await CardAsync(Client(player))).Plan);
        await BringAsync(Client(player), gift);
        Assert.Equal(("pro", "gift", s_now.AddMonths(1)), await CardAsync(Client(player)));
        Assert.False((await AccountAsync(Client(player))).GetProperty("subscription").GetProperty("renews").GetBoolean());
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task A_subscription_of_another_account_stays_there_and_names_it_masked(bool boughtForIt)
    {
        string owner = NewPlayer(), other = NewPlayer();
        (string, string) sold = Sold(NewId(), new() { ["appAccountToken"] = boughtForIt ? owner : null });
        await BringAsync(Client(owner), sold, "pavlov@icloud.com");

        HttpResponseMessage refused = await BringAsync(Client(other), sold, "other@example.com");
        Assert.Equal(HttpStatusCode.Conflict, refused.StatusCode);
        JsonElement why = await JsonAsync(refused);
        Assert.Equal(("otherAccount", "p•••v@icloud.com"), (why.GetProperty("code").GetString(), why.GetProperty("mail").GetString()));
        Assert.Equal("free", (await CardAsync(Client(other))).Plan);
        Assert.Equal("pro", (await CardAsync(Client(owner))).Plan);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Two_accounts_bringing_it_at_once_never_both_have_it(bool toldBefore)
    {
        (string, string) gift = Sold(NewId());
        if (toldBefore)
        {
            await NoticeAsync(gift);
        }

        HttpResponseMessage[] answers = await Task.WhenAll(Enumerable.Range(0, 6).Select(_ => BringAsync(Client(NewPlayer()), gift)));
        Assert.Single(answers, answer => answer.StatusCode == HttpStatusCode.OK);
        Assert.Equal(5, answers.Count(answer => answer.StatusCode == HttpStatusCode.Conflict));
    }

    [Fact]
    public async Task Money_given_back_before_any_account_had_it_is_not_forgotten()
    {
        string id = NewId();
        (string, string) sold = Sold(id);
        await NoticeAsync(Sold(id, new() { ["revocationDate"] = TestAppStore.Ms(s_now) }, signed: s_now.AddMinutes(1)));
        HttpClient player = Client(NewPlayer());
        await BringAsync(player, sold);
        Assert.Equal(("free", "ended", s_now), await CardAsync(player));
    }

    [Fact]
    public async Task Money_given_back_is_not_forgotten_over_another_subscription_and_takes_nothing_from_it()
    {
        string year = NewId();
        Dictionary<string, object?> lasts = new() { ["expiresDate"] = TestAppStore.Ms(s_now.AddYears(1)) };
        (string, string) sold = Sold(year, lasts);
        HttpClient player = Client(NewPlayer());
        await BringAsync(player, sold);
        await BringAsync(player, Sold(NewId()));
        Assert.Equal(("pro", "paid", s_now.AddYears(1)), await CardAsync(player));
        await NoticeAsync(Sold(year, new(lasts) { ["revocationDate"] = TestAppStore.Ms(s_now) }, signed: s_now.AddMinutes(1)));
        await BringAsync(player, sold);
        Assert.Equal(("pro", "paid", s_now.AddMonths(1)), await CardAsync(player));
    }

    [Fact]
    public async Task What_the_App_Store_did_not_sign_is_refused()
    {
        HttpClient player = Client(NewPlayer());
        var forged = new TestAppStore();
        HttpResponseMessage refused = await BringAsync(player, (forged.Transaction(), forged.Renewal()));
        Assert.Equal((HttpStatusCode.BadRequest, "notApples"), (refused.StatusCode, (await JsonAsync(refused)).GetProperty("code").GetString()));
        Assert.Equal(HttpStatusCode.BadRequest, (await player.PostAsync("/subscription", new StringContent("no json"))).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await api.CreateClient().PostAsJsonAsync("/subscription", new { })).StatusCode);

        HttpClient apple = api.CreateClient();
        Assert.Equal(HttpStatusCode.BadRequest, (await apple.PostAsJsonAsync("/apple/notices", new { signedPayload = forged.Notice(forged.Transaction(), forged.Renewal()) })).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await apple.PostAsJsonAsync("/apple/notices", new { signedPayload = new string('a', 200_000) })).StatusCode);
        // The App Store's own test notice has no subscription in it, and some have no data at all.
        Assert.Equal(HttpStatusCode.OK, (await apple.PostAsJsonAsync("/apple/notices", new { signedPayload = api.Store.Notice("", "") })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await apple.PostAsJsonAsync("/apple/notices", new { signedPayload = api.Store.Sign(new() { ["notificationType"] = "RENEWAL_EXTENSION", ["signedDate"] = TestAppStore.Ms(s_now) }) })).StatusCode);
        Assert.Equal("free", (await CardAsync(player)).Plan);
    }

    [Fact]
    public async Task A_testers_choice_wins_over_the_subscription()
    {
        string player = NewPlayer();
        await BringAsync(Client(player), Sold(NewId()));
        HttpClient testing = Client(player, [Plans.TesterRole]);
        testing.DefaultRequestHeaders.Add(Plans.Header, "free");
        Assert.Equal(("free", "paid", s_now.AddMonths(1)), await CardAsync(testing));
    }

    [Fact]
    public async Task Without_the_database_nobody_is_told_they_have_no_Pro_and_a_notice_comes_again()
    {
        await using var down = new Api();
        ((InMemorySubscriptionStore)down.Services.GetRequiredService<ISubscriptionStore>()).IsDown = true;
        HttpResponseMessage account = await Client(NewPlayer(), from: down).GetAsync("/account");
        Assert.Equal((HttpStatusCode.ServiceUnavailable, "unavailable"), (account.StatusCode, (await JsonAsync(account)).GetProperty("code").GetString()));
        Assert.Equal("pro", (await AccountAsync(Client(NewPlayer(), [Plans.ProRole], down))).GetProperty("plan").GetString());

        string notice = down.Store.Notice(down.Store.Transaction(new() { ["appAccountToken"] = NewPlayer() }), down.Store.Renewal());
        Assert.Equal(HttpStatusCode.ServiceUnavailable, (await down.CreateClient().PostAsJsonAsync("/apple/notices", new { signedPayload = notice })).StatusCode);
    }

    [Fact]
    public async Task Where_no_store_is_named_nothing_is_sold()
    {
        await using var without = new ProjectApiTests.Api();
        Assert.Equal(HttpStatusCode.NotFound, (await without.CreateClient().PostAsJsonAsync("/apple/notices", new { })).StatusCode);
    }

    [Theory]
    [InlineData("pavlov@icloud.com", "p•••v@icloud.com")]
    [InlineData("ab@x.lt", "a•••@x.lt")]
    [InlineData("a@x.lt", "a•••@x.lt")]
    [InlineData("@x.lt", null)]
    [InlineData("pavlov", null)]
    [InlineData("pavlov@", null)]
    public void An_address_is_kept_with_its_middle_hidden(string mail, string? masked) => Assert.Equal(masked, SubscriptionBook.Masked(mail));

    [Fact]
    public void The_documents_keep_every_word_of_the_store()
    {
        var subscription = new Subscription("1000", "pro.year", s_now, s_now, s_now.AddYears(1), s_now.AddYears(1).AddDays(16), true, SubscriptionState.Gift, s_now, s_now);
        string json = JsonSerializer.Serialize(new CosmosSubscriptionStore.SubscriptionDocument("apple.subscription", "apple:1000", "subscription", subscription, "player"), JsonSerializerOptions.Web);
        Assert.Equal(subscription, JsonSerializer.Deserialize<CosmosSubscriptionStore.SubscriptionDocument>(json, JsonSerializerOptions.Web)!.Told);
        json = JsonSerializer.Serialize(new CosmosSubscriptionStore.HoldingsDocument("player.subscriptions", "player", CosmosSubscriptionStore.HoldingsKind, new Holdings(["1000"], null)), JsonSerializerOptions.Web);
        Assert.Equal(["1000"], JsonSerializer.Deserialize<CosmosSubscriptionStore.HoldingsDocument>(json, JsonSerializerOptions.Web)!.Holdings.Ids);
    }

    private static string NewPlayer() => Guid.NewGuid().ToString();

    private static string NewId() => $"{Random.Shared.NextInt64()}";

    /// <summary>What the test App Store says of subscription <paramref name="id"/>, signed at <paramref name="signed"/>.</summary>
    private (string Transaction, string Renewal) Sold(string id, Dictionary<string, object?>? transaction = null, Dictionary<string, object?>? renewal = null, DateTimeOffset? signed = null)
    {
        Dictionary<string, object?> both = new() { ["originalTransactionId"] = id, ["signedDate"] = TestAppStore.Ms(signed ?? s_now) };
        return (api.Store.Transaction(new(both.Concat(transaction ?? []))), api.Store.Renewal(new(both.Concat(renewal ?? []))));
    }

    private static Task<HttpResponseMessage> BringAsync(HttpClient player, (string Transaction, string Renewal) sold, string? mail = null) =>
        player.PostAsJsonAsync("/subscription", new { transaction = sold.Transaction, renewal = sold.Renewal, mail });

    private async Task NoticeAsync((string Transaction, string Renewal) sold) =>
        Assert.Equal(HttpStatusCode.OK, (await api.CreateClient().PostAsJsonAsync("/apple/notices", new { signedPayload = api.Store.Notice(sold.Transaction, sold.Renewal) })).StatusCode);

    private static async Task<JsonElement> JsonAsync(HttpResponseMessage response) => JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement;

    private static async Task<JsonElement> AccountAsync(HttpClient player) => JsonDocument.Parse(await player.GetStringAsync("/account")).RootElement;

    private static async Task<(string? Plan, string? State, DateTimeOffset? Until)> CardAsync(HttpClient player)
    {
        JsonElement account = await AccountAsync(player), card = account.GetProperty("subscription");
        return card.ValueKind == JsonValueKind.Null
            ? (account.GetProperty("plan").GetString(), null, null)
            : (account.GetProperty("plan").GetString(), card.GetProperty("state").GetString(), card.GetProperty("until").GetDateTimeOffset());
    }

    private HttpClient Client(string player, string[]? roles = null, Api? from = null)
    {
        HttpClient client = (from ?? api).CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token(player, "Projects.ReadWrite", roles ?? []));
        return client;
    }

    /// <summary>The API that takes the test App Store's sandbox.</summary>
    public sealed class Api : ProjectApiTests.Api
    {
        internal TestAppStore Store { get; } = new();

        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            base.ConfigureWebHost(builder);
            builder.UseSetting("Apple:Environments", "Sandbox");
            builder.ConfigureTestServices(services => services.AddSingleton(new AppleSignature(Store.Root)));
        }
    }
}