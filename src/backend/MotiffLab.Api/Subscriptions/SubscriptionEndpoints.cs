using System.Text.Json;

namespace MotiffLab.Api.Subscriptions;

/// <summary>
/// Where subscriptions come in (0053, section 3): from the iPad after a purchase, a code or «Восстановить», and from the App
/// Store's notices (App Store Server Notifications V2). Both bring what the App Store signed; nothing the app says itself is
/// taken. Not mapped where no store is named (<see cref="AppleSubscriptions"/>).
/// </summary>
internal static class SubscriptionEndpoints
{
    /// <summary>Several times what the App Store sends: two signed parts inside a third, each with its certificates.</summary>
    private const int MostBytes = 128 * 1024;

    public static void MapSubscriptions(this IEndpointRouteBuilder app)
    {
        if (!app.ServiceProvider.GetRequiredService<AppleSubscriptions>().IsOn)
        {
            return;
        }

        // {"transaction": "<JWS>", "renewal": "<JWS>", "mail": "…"|null}: answers as GET /account, or 409 "otherAccount" with the
        // masked address of the account the subscription belongs to.
        app.MapPost("/subscription", async (HttpContext http, AppleSubscriptions apple, SubscriptionBook book, AccountAnswer account, CancellationToken cancel) =>
        {
            Brought? brought = await BodyAsync<Brought>(http, cancel);
            if (apple.Read(brought?.Transaction, brought?.Renewal) is not { } told)
            {
                return ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, "This is not the App Store's word about a subscription to this app.", "notApples");
            }

            SubscriptionBrought became = await book.BroughtAsync(told, Player.Id(http.User), brought!.Mail, cancel);
            return became.Kept
                ? await account.ForAsync(http, cancel)
                : Results.Json(new { message = "This subscription belongs to another Motiff Lab account.", code = "otherAccount", mail = became.OtherMail }, statusCode: StatusCodes.Status409Conflict);
        }).RequireAuthorization(Player.Policy);

        // {"signedPayload": "<JWS>"}. Any answer but a 2xx makes the App Store send the notice again, so only one that could not be
        // kept gets another; one this API has no use for, such as the test notice, is taken and dropped.
        app.MapPost("/apple/notices", async (HttpContext http, AppleSubscriptions apple, SubscriptionBook book, ILoggerFactory loggers, CancellationToken cancel) =>
        {
            if (apple.Notice((await BodyAsync<Notice>(http, cancel))?.SignedPayload) is not { } notice)
            {
                return ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, "This is not a notice of the App Store.");
            }

            if (notice.About is { } told)
            {
                await book.NoticedAsync(told, cancel);
            }

            loggers.CreateLogger("MotiffLab.Api.Subscriptions").LogInformation("App Store notice {Kind}: {Outcome}.", notice.Kind, notice.About is null ? "nothing to keep" : "kept");
            return Results.Ok();
        });
    }

    private static async Task<T?> BodyAsync<T>(HttpContext http, CancellationToken cancel)
        where T : class
    {
        try
        {
            return await ProjectEndpoints.ReadBodyAsync(http.Request, MostBytes, cancel) is { } body ? JsonSerializer.Deserialize<T>(body, JsonSerializerOptions.Web) : null;
        }
        catch (JsonException)
        {
            return null;
        }
    }

    private sealed record Brought(string? Transaction, string? Renewal, string? Mail);

    private sealed record Notice(string? SignedPayload);
}