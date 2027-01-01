using MotiffLab.Api.Subscriptions;

namespace MotiffLab.Api;

/// <summary>The accounts' plans, subscriptions and use of Pro (0053), as the API's start puts them together.</summary>
internal static class ProServices
{
    public static IServiceCollection AddPro(this IServiceCollection services) => services
        .AddSingleton(static _ => AppleSignature.Apples())
        .AddSingleton<AppleSubscriptions>()
        .AddSingleton<ISubscriptionStore, CosmosSubscriptionStore>()
        .AddSingleton<SubscriptionBook>()
        .AddSingleton<PlanBook>()
        .AddSingleton<IUsageStore, CosmosUsageStore>()
        .AddSingleton<UsageBook>()
        .AddSingleton<AccountAnswer>();

    /// <summary>Maps the addresses, and answers 503 "unavailable" wherever a request cannot go on without an account's record.</summary>
    public static void MapPro(this WebApplication app)
    {
        app.Use(async (http, next) =>
        {
            try
            {
                await next(http);
            }
            catch (RecordUnavailableException) when (!http.Response.HasStarted)
            {
                await ProjectEndpoints.Problem(StatusCodes.Status503ServiceUnavailable, "What the account has cannot be read now.", "unavailable").ExecuteAsync(http);
            }
        });
        app.MapAccount();
        app.MapUsage();
        app.MapSubscriptions();
    }
}