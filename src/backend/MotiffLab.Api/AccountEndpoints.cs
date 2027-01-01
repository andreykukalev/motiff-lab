using System.Text.Json;

using Microsoft.Azure.Cosmos;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api;

/// <summary>
/// The player's plan, so an app shows what Pro allows (redesign preparation item 14), and with Pro what of it is used this
/// month (0053). The servers check both on every request themselves; this answer only tells the app what to offer.
/// </summary>
internal static class AccountEndpoints
{
    public static void MapAccount(this IEndpointRouteBuilder app) =>
        app.MapGet("/account", async (HttpContext http, UsageBook book, ILoggerFactory loggers, CancellationToken cancel) =>
        {
            PlanState state = Player.Plan(http);
            ProUsage? usage = null;
            if (state.Plan == Plan.Pro)
            {
                try
                {
                    usage = await book.NowAsync(Player.Id(http.User), cancel);
                }
                catch (CosmosException error)
                {
                    // The plan is known without the database, and the app needs it more than the counters.
                    loggers.CreateLogger("MotiffLab.Api.Account").LogWarning("The usage could not be read: {Status}.", error.StatusCode);
                }
            }

            return Results.Text(Answer(state, usage), "application/json");
        }).RequireAuthorization(Player.Policy);

    /// <summary>
    /// <c>{"plan":"pro","tester":true,"chosen":"free"|null,"features":{"scan":true,…},"usage":null|{"from":"2026-12-31T10:00:00Z",
    /// "renews":"2027-01-31T10:00:00Z","counters":{"pages":{"used":8,"limit":100},…}}}</c>; the usage is null without Pro and when it
    /// could not be read. Recordings are counted in seconds.
    /// </summary>
    internal static string Answer(PlanState state, ProUsage? usage)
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
            WriteUsage(json, usage);
            json.WriteEndObject();
        }

        return System.Text.Encoding.UTF8.GetString(buffer.ToArray());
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