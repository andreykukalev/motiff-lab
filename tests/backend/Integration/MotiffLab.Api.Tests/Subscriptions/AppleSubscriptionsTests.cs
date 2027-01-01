using System.Text.Json;

using Microsoft.AspNetCore.WebUtilities;
using Microsoft.Extensions.Configuration;

using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Tests.Subscriptions;

/// <summary>Only what the App Store signed about a subscription of this app gives Pro (0053, section 3).</summary>
public sealed class AppleSubscriptionsTests
{
    private static readonly DateTimeOffset s_now = TestAppStore.Now;

    private readonly TestAppStore _store = new();

    [Fact]
    public void The_App_Stores_words_make_the_subscription()
    {
        var account = Guid.NewGuid();
        AppleSubscription read = Read(_store.Transaction(new() { ["appAccountToken"] = account.ToString() }), _store.Renewal())!;
        Assert.Equal(new Subscription("1000", "pro.month", s_now, s_now, s_now.AddMonths(1), null, Renews: true, SubscriptionState.Paid, RevokedAt: null, s_now), read.Subscription);
        Assert.Equal(account, read.Account);
    }

    [Fact]
    public void Grace_a_cancellation_a_return_and_a_new_start_after_a_long_break_are_read()
    {
        DateTimeOffset grace = s_now.AddDays(47), again = s_now.AddDays(-3);
        Subscription read = Read(
            _store.Transaction(new() { ["originalPurchaseDate"] = TestAppStore.Ms(s_now.AddYears(-1)), ["revocationDate"] = TestAppStore.Ms(s_now) }),
            _store.Renewal(new() { ["autoRenewStatus"] = 0, ["gracePeriodExpiresDate"] = TestAppStore.Ms(grace), ["recentSubscriptionStartDate"] = TestAppStore.Ms(again), ["signedDate"] = TestAppStore.Ms(s_now.AddHours(1)) }))!.Subscription;
        Assert.Equal((again, s_now, grace, false, s_now), (read.Began, read.From, read.GraceUntil!.Value, read.Renews, read.RevokedAt!.Value));
        // The pair is as old as its older half.
        Assert.Equal(s_now, read.SignedAt);
    }

    [Theory]
    [InlineData(1, "FREE_TRIAL", SubscriptionState.Trial)]
    [InlineData(3, "FREE_TRIAL", SubscriptionState.Gift)]
    [InlineData(3, "PAY_UP_FRONT", SubscriptionState.Paid)]
    [InlineData(1, "PAY_AS_YOU_GO", SubscriptionState.Paid)]
    public void Free_days_are_a_trial_or_by_a_code_a_gift(int offer, string discount, SubscriptionState period) =>
        Assert.Equal(period, Read(_store.Transaction(new() { ["offerType"] = offer, ["offerDiscountType"] = discount }), _store.Renewal())!.Subscription.Period);

    [Theory]
    [InlineData("bundleId", "com.example.other")]
    [InlineData("environment", "Production")]
    [InlineData("environment", "Xcode")]
    [InlineData("originalTransactionId", "2000")]
    [InlineData("type", "Consumable")]
    [InlineData("inAppOwnershipType", "FAMILY_SHARED")]
    [InlineData("isUpgraded", true)]
    [InlineData("purchaseDate", null)]
    [InlineData("expiresDate", null)]
    [InlineData("signedDate", null)]
    public void Another_apps_or_kind_of_purchase_gives_nothing(string field, object? value) =>
        Assert.Null(Read(_store.Transaction(new() { [field] = value }), _store.Renewal()));

    [Fact]
    public void A_transaction_in_place_of_the_renewal_is_refused()
    {
        string transaction = _store.Transaction();
        Assert.Null(Read(transaction, transaction));
    }

    [Fact]
    public void Nothing_that_the_App_Store_did_not_sign_is_read()
    {
        string transaction = _store.Transaction(), renewal = _store.Renewal();
        Assert.NotNull(Read(transaction, renewal));

        // The same words by someone else with certificates of the same look.
        Assert.Null(Read(new TestAppStore().Transaction(), renewal));
        // Changed after signing.
        string[] parts = transaction.Split('.');
        string changed = WebEncoders.Base64UrlEncode(JsonSerializer.SerializeToUtf8Bytes(new { originalTransactionId = "1000", expiresDate = 99999999999999 }));
        Assert.Null(Read($"{parts[0]}.{changed}.{parts[2]}", renewal));
        Assert.Null(Read($"{parts[0]}.{parts[1]}.", renewal));
        Assert.Null(Read(_store.Sign([], new() { ["signedDate"] = TestAppStore.Ms(s_now) }, alg: "none"), renewal));
        // Signed long after the certificates ended.
        Assert.Null(Read(_store.Transaction(new() { ["signedDate"] = TestAppStore.Ms(s_now.AddYears(5)) }), renewal));
        Assert.All([null, "", "a.b.c", "....", "{}"], junk => Assert.Null(Read(junk, renewal)));
    }

    [Theory]
    [InlineData("1.2.3.4", AppleSignature.IssuerMark)]
    [InlineData(AppleSignature.LeafMark, "1.2.3.4")]
    public void A_certificate_the_root_gave_for_something_else_signs_nothing(string leaf, string issuer)
    {
        var other = new TestAppStore(leaf, issuer);
        Assert.Null(new AppleSignature(other.Root).Read(other.Transaction()));
    }

    [Fact]
    public void No_store_is_taken_until_one_is_named()
    {
        Assert.False(Of("").IsOn);
        Assert.Null(Of("").Read(_store.Transaction(), _store.Renewal()));
        Assert.Null(Of("Production").Read(_store.Transaction(), _store.Renewal()));
        Assert.NotNull(Of("Production, Sandbox").Read(_store.Transaction(), _store.Renewal()));
    }

    [Fact]
    public void The_root_that_comes_with_the_API_is_Apples()
    {
        using Stream file = typeof(AppleSignature).Assembly.GetManifestResourceStream("apple-root-ca-g3.cer")!;
        // As Apple publishes it: https://www.apple.com/certificateauthority/.
        Assert.Equal("63343ABFB89A6A03EBB57E9B3F5FA7BE7C4F5C756F3017B3A8C488C3653E9179", Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(file)));
        Assert.Null(AppleSignature.Apples().Read(_store.Transaction()));
    }

    private AppleSubscription? Read(string? transaction, string? renewal) => Of("Sandbox").Read(transaction, renewal);

    private AppleSubscriptions Of(string environments) => new(
        new AppleSignature(_store.Root),
        new ConfigurationBuilder().AddInMemoryCollection([new("Apple:Environments", environments)]).Build());
}