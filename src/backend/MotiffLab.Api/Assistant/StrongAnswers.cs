using Microsoft.Azure.Cosmos;

using MotiffLab.MusicCore.Accounts;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Assistant;

/// <summary>
/// Which of the app's models answers (0053): the strong one while the month of Pro has strong answers left, then the simple
/// one. Only whole answers of the strong model are counted; a question on the musician's own key is never counted. When the
/// count cannot be read or kept, the musician is answered by the strong model all the same.
/// </summary>
internal sealed class StrongAnswers(UsageBook book, ILoggerFactory loggers)
{
    private readonly ILogger _logger = loggers.CreateLogger("MotiffLab.Api.Assistant");

    /// <summary>The model for the player's turn.</summary>
    public async Task<Answerer> ForAsync(string player, AssistantModelChoice choice, CancellationToken cancel)
    {
        var strong = new Answerer(choice.Model ?? throw new ArgumentException("There is no model to answer.", nameof(choice)), null, Counts: choice.Company is null);
        if (choice.Simple is not { } simple)
        {
            return strong;
        }

        try
        {
            ProUsage usage = await book.NowAsync(player, cancel);
            return usage.Left(ProCounter.StrongAnswers) > 0 ? strong : new Answerer(simple, usage.Renews, Counts: false);
        }
        catch (CosmosException error)
        {
            _logger.LogWarning("The strong answers could not be read: {Status}.", error.StatusCode);
            return strong;
        }
    }

    /// <summary>Counts a whole answer of the strong model, which the musician has by now: leaving does not stop the count.</summary>
    public async Task CountAsync(string player, Answerer answerer, TurnReply reply)
    {
        if (!answerer.Counts || reply.Kind != TurnReplyKind.Answer)
        {
            return;
        }

        try
        {
            await book.TakeAsync(player, ProCounter.StrongAnswers, 1, receipt: null, CancellationToken.None);
        }
        catch (Exception error) when (error is CosmosException or ConflictException)
        {
            _logger.LogWarning("A strong answer could not be counted: {Error}.", error.GetType().Name);
        }
    }

    /// <summary>The model that answers a turn.</summary>
    /// <param name="StrongAgain">When the strong model answers again; null unless this is the simple one.</param>
    /// <param name="Counts">Whether its whole answer is one of the month's strong answers: not on the musician's own key.</param>
    internal sealed record Answerer(IAssistantModel Model, DateTimeOffset? StrongAgain, bool Counts);
}