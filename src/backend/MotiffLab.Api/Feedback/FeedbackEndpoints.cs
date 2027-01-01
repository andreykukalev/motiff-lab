using System.Threading.RateLimiting;

namespace MotiffLab.Api.Feedback;

/// <summary>
/// «Написать нам» (decision record 0055): <c>POST /feedback</c> takes one message from the app, without a sign-in, and answers
/// 202 once it is on its way as a letter in the support mailbox. Nothing is kept: no database, no file, no words in the log.
/// Every other answer means that the app keeps the message: 503 <c>notConfigured</c> while no mailbox is set, 429 <c>limit</c>
/// (<see cref="FeedbackLimits"/>, <see cref="FeedbackPost.LettersADay"/>), 502 <c>mail</c> when the mail server did not take
/// it, 408 <c>timeout</c>, 413 <c>tooLarge</c>, and 400 <c>email</c> or <c>badRequest</c> for a message the form could not have made.
/// </summary>
internal static class FeedbackEndpoints
{
    /// <summary>Time for a screenshot over a slow connection, and no more: each request holds one of the few places.</summary>
    private static readonly TimeSpan s_reading = TimeSpan.FromMinutes(2);

    public static void AddFeedback(this IServiceCollection services, IConfiguration config)
    {
        // Read on first use, so a mistyped mailbox stops the letters and not the API.
        services.AddSingleton(_ => FeedbackOptions.From(config));
        services.AddSingleton<IFeedbackMail, SmtpFeedbackMail>();
        services.AddSingleton<FeedbackPost>();
        services.AddSingleton<FeedbackLimits>();
    }

    public static void MapFeedback(this IEndpointRouteBuilder app)
    {
        if (FeedbackOptions.AreSet(app.ServiceProvider.GetRequiredService<IConfiguration>()))
        {
            app.MapPost("/feedback", TakeAsync);
        }
        else
        {
            app.MapPost("/feedback", static () => ProjectEndpoints.Problem(StatusCodes.Status503ServiceUnavailable, "No support mailbox is set; messages cannot be sent yet.", "notConfigured"));
        }
    }

    private static async Task<IResult> TakeAsync(HttpContext http, FeedbackLimits limits, FeedbackPost post, CancellationToken cancel)
    {
        using RateLimitLease place = limits.Enter(http);
        if (!place.IsAcquired)
        {
            return TooMany();
        }

        // Only the app's own type: a page in a browser cannot send it to another site without asking first (CORS).
        if (!http.Request.HasJsonContentType())
        {
            return ProjectEndpoints.Problem(StatusCodes.Status415UnsupportedMediaType, "A message is JSON.", "badRequest");
        }

        byte[]? body;
        using var reading = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        reading.CancelAfter(s_reading);
        try
        {
            body = await ProjectEndpoints.ReadBodyAsync(http.Request, FeedbackMessage.MaxBytes, reading.Token);
        }
        catch (OperationCanceledException) when (!cancel.IsCancellationRequested)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status408RequestTimeout, "The message took too long to arrive.", "timeout");
        }

        if (body is null)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status413PayloadTooLarge, $"The message is larger than {FeedbackMessage.MaxBytes / (1024 * 1024)} MB.", "tooLarge");
        }

        (FeedbackMessage? message, string? refusal) = FeedbackMessage.Read(body);
        if (message is null)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, "This is not a message the form makes.", refusal);
        }

        return await post.SendAsync(message) switch
        {
            FeedbackOutcome.Sent => Results.Accepted(),
            FeedbackOutcome.Full => TooMany(),
            _ => ProjectEndpoints.Problem(StatusCodes.Status502BadGateway, "The mail server did not take the letter.", "mail"),
        };
    }

    private static IResult TooMany() => ProjectEndpoints.Problem(StatusCodes.Status429TooManyRequests, "Too many messages for now; this one is not sent.", "limit");
}