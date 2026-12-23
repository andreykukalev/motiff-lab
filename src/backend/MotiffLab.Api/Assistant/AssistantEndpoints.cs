using System.Diagnostics;
using System.Text.Json;

using MotiffLab.MusicCore;
using MotiffLab.MusicCore.Accounts;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Assistant;

/// <summary>
/// The assistant's relay (decision records 0003, 0028 section 4 and 0045): one turn of a conversation at a time,
/// stateless. The device sends the consent the turn goes under, the language, the context of the question and the history;
/// the relay hands it to the model with the one set of instructions (<see cref="AssistantPrompts"/>) and the tools of the
/// place the question is asked in (<see cref="OfferedTools"/>), and answers with the model's tool calls for the device to
/// run (it never runs a tool), with its answer, checked (<see cref="AnswerCheck"/>), or with why there is none
/// (<see cref="UnansweredReason"/>).
/// A turn goes only under the consent music-core asks for now, and holds only what it covers (0045, section 4).
/// Gates: signed in with the API's scope, on the allow-list (Assistant:Allowed), Pro, a turn of at most
/// <see cref="TurnRequest.MaxBytes"/>, at most Assistant:DailyRequests turns a day. With no model configured it answers
/// "not configured" before reading the turn. It logs the outcome, counts and timing, never the turn's content.
/// </summary>
internal static class AssistantEndpoints
{
    public static void MapAssistant(this IEndpointRouteBuilder app)
    {
        RouteGroupBuilder assistant = app.MapGroup("/assistant").RequireAuthorization(Player.Policy);

        // {"configured": bool, "allowed": bool, "pro": bool, "left": n}: what the app needs before it sends anything.
        assistant.MapGet("/status", (HttpContext http, AssistantModelChoice choice, AssistantOptions options, AssistantUsage usage) =>
        {
            string player = Player.Id(http.User);
            return Results.Ok(new
            {
                configured = choice.Model is not null,
                allowed = options.Allowed.Contains(player),
                pro = Player.Plan(http).Allows(ProFeature.Assistant),
                left = usage.Left(player, options.DailyRequests),
            });
        });

        assistant.MapPost("/turn", TurnAsync);
    }

    private static async Task<IResult> TurnAsync(HttpContext http, AssistantModelChoice choice, AssistantOptions options, AssistantUsage usage, ILoggerFactory loggers, CancellationToken cancel)
    {
        ILogger logger = loggers.CreateLogger("MotiffLab.Api.Assistant");
        string player = Player.Id(http.User);
        if (!options.Allowed.Contains(player))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status403Forbidden, "The assistant is not open to this account yet.", "notAllowed");
        }

        if (!Player.Plan(http).Allows(ProFeature.Assistant))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status403Forbidden, "The assistant is part of Pro.", "pro");
        }

        if (choice.Model is not { } model)
        {
            return Reply(TurnReply.NotConfigured);
        }

        (TurnRequest? request, IResult? problem) = await ReadAsync(http, cancel);
        if (request is null)
        {
            return problem!;
        }

        if (!usage.TryTake(player, options.DailyRequests))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status429TooManyRequests, $"At most {options.DailyRequests} questions and steps a day.", "dailyCap");
        }

        var watch = Stopwatch.StartNew();
        (TurnReply reply, ModelReply? answered) = await AskAsync(model, request, options.Timeout, cancel);
        logger.LogInformation(
            "Assistant turn: prompt {Prompt}, model {Model}, outcome {Outcome}, history {Entries}, calls {Calls}, tokens {Input}/{Output}, {Milliseconds} ms",
            AssistantPrompts.Version,
            model.Name,
            cancel.IsCancellationRequested ? "cancelled" : Outcome(reply),
            request.History.Count,
            reply.Calls.Count,
            answered?.InputTokens ?? 0,
            answered?.OutputTokens ?? 0,
            watch.ElapsedMilliseconds);
        return Reply(reply);
    }

    /// <summary>The turn in the body, or the problem with it: too large, not JSON, under another consent, or not a turn the format allows.</summary>
    private static async Task<(TurnRequest? Request, IResult? Problem)> ReadAsync(HttpContext http, CancellationToken cancel)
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
            if (!AssistantConsent.Covers(TurnRequest.ConsentOf(json.RootElement)))
            {
                return (null, ProjectEndpoints.Problem(StatusCodes.Status403Forbidden, "The player agreed to another list, or to none.", "consent"));
            }

            return TurnRequest.Read(json.RootElement, out string? refusal) is { } request
                ? (request, null)
                : (null, ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, refusal!, "badRequest"));
        }
        catch (JsonException)
        {
            return (null, ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, "The turn is JSON.", "badRequest"));
        }
    }

    private static IResult TooLarge() =>
        ProjectEndpoints.Problem(StatusCodes.Status413RequestEntityTooLarge, $"A turn is at most {TurnRequest.MaxBytes / 1024} KB; select fewer bars.", "tooLarge");

    /// <summary>
    /// The turn's reply, within <paramref name="timeout"/>: the model's tool calls, as many as the question may still take, its
    /// answer checked, or why there is none; and what the model answered, null when it failed. A call the device will not
    /// run is passed on like any other: the device answers it with the reason, which the model reads.
    /// </summary>
    private static async Task<(TurnReply Reply, ModelReply? Answered)> AskAsync(IAssistantModel model, TurnRequest request, TimeSpan timeout, CancellationToken cancel)
    {
        int callsLeft = OfferedTools.MostToolCalls - request.ToolCallsInQuestion;
        var turn = new ModelTurn(AssistantPrompts.For(request.Language), request.Language, Catalogue(OfferedTools.InDraft(request.Context)), request.Context, request.History)
        {
            LeftOut = request.LeftOut,
            MayCallTools = callsLeft > 0,
        };
        using var limit = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        limit.CancelAfter(timeout);
        ModelReply answered;
        try
        {
            answered = await model.NextAsync(turn, limit.Token);
        }
        catch (Exception error) when (error is OperationCanceledException or HttpRequestException or InvalidOperationException or JsonException)
        {
            return (TurnReply.Unanswered(error is OperationCanceledException ? UnansweredReason.Timeout : UnansweredReason.ModelError), null);
        }

        if (answered.NoAnswer is { } reason)
        {
            return (TurnReply.Unanswered(reason), answered);
        }

        if (answered.Calls.Count > 0)
        {
            return (callsLeft > 0 ? TurnReply.Called([.. answered.Calls.Take(callsLeft)]) : TurnReply.Unanswered(UnansweredReason.ToolLimit), answered);
        }

        CheckedAnswer? answer = AnswerCheck.Check(answered.Text, request.Context, request.ResultsInQuestion, Words.For(request.Language));
        return (answer is null ? TurnReply.Unanswered(UnansweredReason.Empty) : TurnReply.Answered(answer), answered);
    }

    /// <summary>What the log says of a reply: its kind, and why there is no answer.</summary>
    private static string Outcome(TurnReply reply) => reply.Reason is { } reason ? $"{reply.Kind}:{reason}" : $"{reply.Kind}";

    private static JsonElement Catalogue(bool inDraft)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            json.WriteStartObject();
            OfferedTools.WriteCatalogue(json, inDraft);
            json.WriteEndObject();
        }

        using JsonDocument document = JsonDocument.Parse(buffer.ToArray());
        return document.RootElement.Clone();
    }

    private static IResult Reply(TurnReply reply)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            reply.Write(json);
        }

        return Results.Bytes(buffer.ToArray(), "application/json");
    }
}