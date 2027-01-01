using System.Text.Json;

using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api;

internal static class AccountEndpoints
{
    public static void MapAccount(this IEndpointRouteBuilder app) =>
        app.MapGet("/account", (HttpContext http, AccountAnswer account, CancellationToken cancel) => account.ForAsync(http, cancel))
            .RequireAuthorization(Player.Policy);
}

/// <summary>
/// The player's plan, so an app shows what Pro allows (redesign preparation item 14), and the subscription it comes from and
/// what of Pro is used this month (0053). The servers check both on every request themselves; this answer only tells the app
/// what to offer.
/// </summary>
internal sealed class AccountAnswer(PlanBook plans, UsageBook book, TimeProvider clock, ILoggerFactory loggers)
{
    /// <exception cref="RecordUnavailableException">Whether the player has Pro could not be read.</exception>
    public async Task<IResult> ForAsync(HttpContext http, CancellationToken cancel)
    {
        (PlanState state, Subscription? subscription) = await plans.ShownAsync(http, cancel);
        ProUsage? usage = null;
        if (state.Plan == Plan.Pro)
        {
            try
            {
                usage = await book.NowAsync(Player.Id(http.User), cancel);
            }
            catch (RecordUnavailableException error)
            {
                // The plan is known without it, and the app needs it more than the counters.
                loggers.CreateLogger("MotiffLab.Api.Account").LogWarning("The usage could not be read: {Cause}.", error.InnerException!.GetType().Name);
            }
        }

        return Results.Text(Answer(state, subscription, clock.GetUtcNow(), usage), "application/json");
    }

    /// <summary>
    /// <c>{"plan":"pro","tester":true,"chosen":"free"|null,"features":{"scan":true,…},"subscription":null|{"state":"trial",
    /// "until":"2027-01-14T10:00:00Z","renews":true,"product":"…"},"usage":null|{"from":"2026-12-31T10:00:00Z",
    /// "renews":"2027-01-31T10:00:00Z","counters":{"pages":{"used":8,"limit":100},…}}}</c>. The subscription is null for who never
    /// had one; its "until" is when Pro ends, unless the store renews it then. The usage is null without Pro and when it could not
    /// be read. Recordings are counted in seconds.
    /// </summary>
    internal static string Answer(PlanState state, Subscription? subscription, DateTimeOffset now, ProUsage? usage)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            json.WriteStartObject();
            json.WriteString("plan", Plans.Id(state.Plan));
            json.WriteBoolean("tester", state.IsTester);
            if (state.Chosen is { } chosen)
            {
                json.WriteString("chosen", Plans.Id(chosen));
            }
            else
            {
                json.WriteNull("chosen");
            }

            json.WriteStartObject("features");
            foreach (ProFeature feature in Plans.Features)
            {
                json.WriteBoolean(Plans.Id(feature), state.Allows(feature));
            }

            json.WriteEndObject();
            WriteSubscription(json, subscription, now);
            WriteUsage(json, usage);
            json.WriteEndObject();
        }

        return System.Text.Encoding.UTF8.GetString(buffer.ToArray());
    }

    private static void WriteSubscription(Utf8JsonWriter json, Subscription? subscription, DateTimeOffset now)
    {
        if (subscription is null)
        {
            json.WriteNull("subscription");
            return;
        }

        json.WriteStartObject("subscription");
        json.WriteString("state", Subscription.Name(subscription.StateAt(now)));
        json.WriteString("until", subscription.Ends.UtcDateTime);
        json.WriteBoolean("renews", subscription.Renews && subscription.IsPro(now));
        json.WriteString("product", subscription.Product);
        json.WriteEndObject();
    }

    private static void WriteUsage(Utf8JsonWriter json, ProUsage? usage)
    {
        if (usage is null)
        {
            json.WriteNull("usage");
            return;
        }

        json.WriteStartObject("usage");
        json.WriteString("from", usage.From.UtcDateTime);
        json.WriteString("renews", usage.Renews.UtcDateTime);
        json.WriteStartObject("counters");
        foreach (ProCounter counter in ProUsage.Counters)
        {
            json.WriteStartObject(ProUsage.Id(counter));
            // The last part of a recording may go a little over; the app is never shown 61 minutes of 60.
            json.WriteNumber("used", ProUsage.Limit(counter) - usage.Left(counter));
            json.WriteNumber("limit", ProUsage.Limit(counter));
            json.WriteEndObject();
        }

        json.WriteEndObject();
        json.WriteEndObject();
    }
}