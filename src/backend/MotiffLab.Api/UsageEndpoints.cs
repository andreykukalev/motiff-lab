using System.Text.Json;
using System.Text.RegularExpressions;

using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api;

/// <summary>
/// What the scan server asks and tells of a player's month (0053, section 2), with the player's own token, which it has just
/// checked: whether something may still be read, and what was. The strong answers are this API's own to count, so they are not
/// here. A player who calls this themselves can only add to their own month: the receipts of what is read are signed by the
/// scan server with a key of its own, so none can be told first with a smaller amount.
/// </summary>
internal static partial class UsageEndpoints
{
    public static void MapUsage(this IEndpointRouteBuilder app)
    {
        RouteGroupBuilder usage = app.MapGroup("/usage/{counter}").RequireAuthorization(Player.UsagePolicy);

        // {"left": 8, "renews": "2027-01-31T10:00:00Z", "counted": false}: what is left of the month, and whether it has counted
        // what ?receipt= names already, which is then free.
        usage.MapGet("/", (string counter, string? receipt, HttpContext http, UsageBook book, CancellationToken cancel) =>
            AnswerAsync(http, counter, receipt, (player, _) => book.NowAsync(player, cancel)));

        // {"amount": 140, "receipt": "…"}: what was read, pages or seconds. It is counted even over the limit, as it is read by now.
        usage.MapPost("/", async (string counter, HttpContext http, UsageBook book, CancellationToken cancel) =>
        {
            Taken? taken;
            try
            {
                taken = await http.Request.ReadFromJsonAsync<Taken>(cancel);
            }
            catch (Exception error) when (error is JsonException or InvalidOperationException)
            {
                taken = null;
            }

            return taken is { Amount: > 0, Receipt: not null }
                ? await AnswerAsync(http, counter, taken.Receipt, (player, of) => book.TakeAsync(player, of, taken.Amount, taken.Receipt, cancel))
                : ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, "What was read is JSON with an amount from 1 and a receipt.");
        });
    }

    private static async Task<IResult> AnswerAsync(HttpContext http, string counter, string? receipt, Func<string, ProCounter, Task<ProUsage>> ask)
    {
        ProCounter? of = counter == ProUsage.Id(ProCounter.Pages) ? ProCounter.Pages : counter == ProUsage.Id(ProCounter.RecordingSeconds) ? ProCounter.RecordingSeconds : null;
        if (of is not { } read)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status404NotFound, "There is no such counter.");
        }

        if (receipt is not null && !Receipt().IsMatch(receipt))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, "A receipt has up to 64 letters, digits, - and _ only.");
        }

        if ((await http.RequestServices.GetRequiredService<PlanBook>().OfAsync(http, http.RequestAborted)).Plan != Plan.Pro)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status403Forbidden, "Reading music on Motiff Lab's server is part of Pro.", "pro");
        }

        try
        {
            ProUsage usage = await ask(Player.Id(http.User), read);
            return Results.Ok(new { left = usage.Left(read), renews = usage.Renews.UtcDateTime, counted = receipt is not null && usage.Receipts.Contains(receipt) });
        }
        catch (RecordUnavailableException)
        {
            // Apart from a plan that could not be read ("unavailable"): who has Pro is served all the same.
            return ProjectEndpoints.Problem(StatusCodes.Status503ServiceUnavailable, "The counter does not answer.", "usage");
        }
    }

    private sealed record Taken(int Amount, string? Receipt);

    [GeneratedRegex("^[A-Za-z0-9_-]{1,64}$", RegexOptions.CultureInvariant)]
    private static partial Regex Receipt();
}