using System.Text.Json;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Subscriptions;

/// <summary>A subscription the App Store described, and the Motiff Lab account the app bought it for; null when it was bought without one, as by a code.</summary>
internal sealed record AppleSubscription(Subscription Subscription, Guid? Account);

/// <param name="Kind">The notice's type and subtype, for the log.</param>
/// <param name="About">The subscription it tells of, if it is one of this app's.</param>
internal sealed record AppleNotice(string Kind, AppleSubscription? About);

/// <summary>
/// Reads a subscription to Pro from what the App Store signs of it: its last transaction (the period) and its renewal (what
/// comes after it). Both come from the iPad after a purchase, in the App Store's notices and in its status answer.
/// Apple:BundleId is the app's; Apple:Environments the stores taken, comma-separated (Sandbox, Production), none by default,
/// so that a test purchase gives no Pro where it is not meant to.
/// </summary>
internal sealed class AppleSubscriptions(AppleSignature signature, IConfiguration config)
{
    private const string AppsBundle = "com.andreykukalev.motifflab";

    private readonly string _bundle = config["Apple:BundleId"] is { Length: > 0 } named ? named : AppsBundle;
    private readonly string[] _environments = (config["Apple:Environments"] ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);

    /// <summary>Whether any store is taken here.</summary>
    public bool IsOn => _environments.Length > 0;

    /// <summary>The subscription the two describe; null when they are not the App Store's word about one of this app's.</summary>
    public AppleSubscription? Read(string? signedTransaction, string? signedRenewal)
    {
        if (signature.Read(signedTransaction) is not { } transaction || signature.Read(signedRenewal) is not { } renewal || !IsOurs(transaction, renewal))
        {
            return null;
        }

        DateTimeOffset? began = Moment(renewal, "recentSubscriptionStartDate") ?? Moment(transaction, "originalPurchaseDate");
        if (began is not { } start || Moment(transaction, "purchaseDate") is not { } from || Moment(transaction, "expiresDate") is not { } until)
        {
            return null;
        }

        var subscription = new Subscription(
            Text(transaction, "originalTransactionId")!,
            Text(transaction, "productId") ?? "",
            start,
            from,
            until,
            Moment(renewal, "gracePeriodExpiresDate"),
            Number(renewal, "autoRenewStatus") == 1,
            PeriodOf(transaction),
            Moment(transaction, "revocationDate"),
            // Of the two the earlier, so a pair made of an old half never beats a newer pair.
            AppleSignature.SignedAt(transaction) < AppleSignature.SignedAt(renewal) ? AppleSignature.SignedAt(transaction) : AppleSignature.SignedAt(renewal));
        return new AppleSubscription(subscription, Guid.TryParse(Text(transaction, "appAccountToken"), out Guid account) ? account : null);
    }

    /// <summary>A notice of the App Store; null when it did not sign it. The test notice and a few more are about no subscription.</summary>
    public AppleNotice? Notice(string? signedPayload) =>
        signature.Read(signedPayload) is not { } notice ? null
        : new AppleNotice(
            $"{Text(notice, "notificationType")} {Text(notice, "subtype")}".TrimEnd(),
            notice.TryGetProperty("data", out JsonElement data) && data.ValueKind == JsonValueKind.Object ? Read(Text(data, "signedTransactionInfo"), Text(data, "signedRenewalInfo")) : null);

    /// <summary>One auto-renewable subscription of this app, the musician's own rather than shared by a family, and not one they have left for another product.</summary>
    private bool IsOurs(JsonElement transaction, JsonElement renewal) =>
        Text(transaction, "bundleId") == _bundle
        && Text(transaction, "environment") is { } environment
        && _environments.Contains(environment, StringComparer.Ordinal)
        && Text(renewal, "environment") == environment
        // Only a renewal says this: a transaction sent in its place would give another day to count the months from.
        && Number(renewal, "autoRenewStatus") is not null
        && Text(transaction, "originalTransactionId") is { Length: > 0 } id
        && Text(renewal, "originalTransactionId") == id
        && Text(transaction, "type") == "Auto-Renewable Subscription"
        && Text(transaction, "inAppOwnershipType") == "PURCHASED"
        && !(transaction.TryGetProperty("isUpgraded", out JsonElement left) && left.ValueKind == JsonValueKind.True);

    /// <summary>Free days are the trial as an introductory offer, and a gift by an offer code; any other offer is paid for.</summary>
    private static SubscriptionState PeriodOf(JsonElement transaction) =>
        Text(transaction, "offerDiscountType") != "FREE_TRIAL" ? SubscriptionState.Paid
        : Number(transaction, "offerType") == 1 ? SubscriptionState.Trial
        : SubscriptionState.Gift;

    private static string? Text(JsonElement of, string name) =>
        of.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    private static long? Number(JsonElement of, string name) =>
        of.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.Number ? value.GetInt64() : null;

    private static DateTimeOffset? Moment(JsonElement of, string name) =>
        Number(of, name) is { } milliseconds ? DateTimeOffset.FromUnixTimeMilliseconds(milliseconds) : null;
}