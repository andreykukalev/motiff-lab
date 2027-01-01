using System.Diagnostics;
using System.Text.Json;

using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Assistant;

/// <summary>
/// The assistant's relay (decision records 0003, 0028 section 4 and 0045): one turn of a conversation at a time,
/// stateless. The device sends the consent the turn goes under, the language, the context of the question and the history;
/// the relay hands it to the model with the one set of instructions (<see cref="AssistantPrompts"/>) and the tools of the
/// place the question is asked in (<see cref="OfferedTools"/>), and answers with the model's tool calls for the device to
/// run (it never runs a tool), with its answer, checked and, to a device that asks so, part by part as it is written
/// (<see cref="AnsweringTurn"/>, <see cref="TurnResponse"/>), or with why there is no whole one (<see cref="UnansweredReason"/>).
/// A device that leaves stops the model's request too.
/// A turn goes only under the consent music-core asks for now, and holds only what it covers (0045, section 4).
/// Gates: signed in with the API's scope, on the allow-list (Assistant:Allowed), Pro, a turn of at most
/// <see cref="TurnRequest.MaxBytes"/>, at most Assistant:DailyRequests turns a day. With no model configured it answers
/// "not configured" before reading the turn. A turn with a key of the musician's own is answered on it instead of the app's
/// model (<see cref="OwnKeyModels"/>), behind the same gates and under a consent that names that model's company. The app's strong
/// model answers as often as the month of Pro holds, then the simple one (<see cref="StrongAnswers"/>). It logs the
/// outcome, counts and timing, never the turn's content or a key.
/// </summary>
internal static class AssistantEndpoints
{
    public static void MapAssistant(this IEndpointRouteBuilder app)
    {
        RouteGroupBuilder assistant = app.MapGroup("/assistant").RequireAuthorization(Player.Policy);

        // {"configured": bool, "ownKey": true, "allowed": bool, "pro": bool, "left": n}: what the app needs before it sends
        // anything; "ownKey": this API answers on a musician's own key, which one before 2026-12-26 does not say.
        assistant.MapGet("/status", async (HttpContext http, AssistantModelChoice choice, AssistantOptions options, AssistantUsage usage, PlanBook plans, CancellationToken cancel) =>
        {
            string player = Player.Id(http.User);
            return Results.Ok(new
            {
                configured = choice.Model is not null,
                ownKey = true,
                allowed = options.Allowed.Contains(player),
                pro = await plans.AllowsAsync(ProFeature.Assistant, http, cancel),
                left = usage.Left(player, options.DailyRequests),
            });
        });

        assistant.MapPost("/turn", TurnAsync);
    }

    private static async Task<IResult> TurnAsync(HttpContext http, AssistantModelChoice appsModel, OwnKeyModels ownKeys, AssistantOptions options, AssistantUsage usage, StrongAnswers strong, PlanBook plans, ILoggerFactory loggers, CancellationToken cancel)
    {
        ILogger logger = loggers.CreateLogger("MotiffLab.Api.Assistant");
        string player = Player.Id(http.User);
        if (!options.Allowed.Contains(player))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status403Forbidden, "The assistant is not open to this account yet.", "notAllowed");
        }

        if (!await plans.AllowsAsync(ProFeature.Assistant, http, cancel))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status403Forbidden, "The assistant is part of Pro.", "pro");
        }

        AssistantModelChoice choice = ownKeys.Of(http.Request) ?? appsModel;
        if (choice.Model is null)
        {
            await new TurnResponse(http).EndAsync(TurnReply.NotConfigured, cancel);
            return Results.Empty;
        }

        (TurnRequest? request, IResult? problem) = await ReadAsync(http, choice.Company, cancel);
        if (request is null)
        {
            return problem!;
        }

        if (!usage.TryTake(player, options.DailyRequests))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status429TooManyRequests, $"At most {options.DailyRequests} questions and steps a day.", "dailyCap");
        }

        StrongAnswers.Answerer answerer = await strong.ForAsync(player, choice, cancel);
        var watch = Stopwatch.StartNew();
        var response = new TurnResponse(http);
        long? first = null;
        var turn = new AnsweringTurn(answerer.Model, request, options.Timeout, ready =>
        {
            first ??= watch.ElapsedMilliseconds;
            return response.AnsweringAsync(ready, cancel);
        });
        (TurnReply reply, ModelReply? answered) = await turn.AskAsync(cancel);
        logger.LogInformation(
            "Assistant turn: prompt {Prompt}, model {Model}, outcome {Outcome}, history {Entries}, calls {Calls}, tokens {Input}/{Output}, {Milliseconds} ms, first part {First} ms",
            AssistantPrompts.Version,
            answerer.Model.Name,
            cancel.IsCancellationRequested ? "cancelled" : Outcome(reply),
            request.History.Count,
            reply.Calls.Count,
            answered?.InputTokens ?? 0,
            answered?.OutputTokens ?? 0,
            watch.ElapsedMilliseconds,
            first ?? watch.ElapsedMilliseconds);
        if (!cancel.IsCancellationRequested)
        {
            await response.EndAsync(reply with { StrongAgain = answerer.StrongAgain }, cancel);
            await strong.CountAsync(player, answerer, reply);
        }

        return Results.Empty;
    }

    /// <summary>The turn in the body, or the problem with it: too large, not JSON, under another consent, or not a turn the format allows.</summary>
    private static async Task<(TurnRequest? Request, IResult? Problem)> ReadAsync(HttpContext http, string? company, CancellationToken cancel)
    {
        if (http.Request.ContentLength > TurnRequest.MaxBytes)
        {
            return (null, TooLarge());
        }

        using var body = new MemoryStream();
        byte[] chunk = new byte[16 * 1024];
        int read;
        while ((read = await http.Request.Body.ReadAsync(chunk, cancel)) > 0)
        {
            body.Write(chunk, 0, read);
            if (body.Length > TurnRequest.MaxBytes)
            {
                return (null, TooLarge());
            }
        }

        try
        {
            using JsonDocument json = JsonDocument.Parse(body.ToArray());
            if (!AssistantConsent.Accepts(TurnRequest.ConsentOf(json.RootElement), company))
            {
                return (null, ProjectEndpoints.Problem(StatusCodes.Status403Forbidden, "The player agreed to another list, or to none.", "consent"));
            }

            return TurnRequest.Read(json.RootElement, out string? refusal, company) is { } request
                ? (request, null)
                : (null, ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, refusal!, "badRequest"));
        }
        catch (JsonException)
        {
            return (null, ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, "The turn is JSON.", "badRequest"));
        }
    }

    private static IResult TooLarge() =>
        ProjectEndpoints.Problem(StatusCodes.Status413RequestEntityTooLarge, $"A turn is at most {TurnRequest.MaxBytes / 1024} KB; attach fewer or shorter places.", "tooLarge");

    /// <summary>What the log says of a reply: its kind, and why there is no answer.</summary>
    private static string Outcome(TurnReply reply) => reply.Reason is { } reason ? $"{reply.Kind}:{reason}" : $"{reply.Kind}";
}