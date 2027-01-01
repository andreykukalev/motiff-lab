using Azure.Identity;

using Microsoft.Azure.Cosmos;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api;

/// <summary>Where what each account used of Pro is kept (0053): one document per player, beside their projects.</summary>
internal interface IUsageStore
{
    /// <summary>What the player used in the last month anything was counted in; null when nothing ever was.</summary>
    Task<StoredUsage?> GetAsync(string ownerId, CancellationToken cancellationToken);

    /// <summary>Keeps the player's usage, over the one that still has <paramref name="ifMatch"/> or, with none, only as the first.</summary>
    /// <exception cref="ConflictException">Another request has written it since.</exception>
    Task PutAsync(string ownerId, ProUsage usage, string? ifMatch, CancellationToken cancellationToken);

    Task DeleteAsync(string ownerId, CancellationToken cancellationToken);
}

internal sealed record StoredUsage(ProUsage Usage, string ETag);

/// <summary>The counter did not answer in time or at all: whoever asked goes on without it (0053, section 2).</summary>
internal sealed class UsageUnavailableException(Exception cause) : Exception("What the account used could not be read or kept.", cause);

/// <summary>
/// Reads and adds to what an account used of Pro this month, however many requests do so at once. It answers within
/// <see cref="Longest"/> or throws <see cref="UsageUnavailableException"/>: a database that is down would otherwise hold a
/// request for minutes.
/// </summary>
internal sealed class UsageBook(IUsageStore store, TimeProvider clock)
{
    /// <summary>More than a player's devices and the parts of a recording in flight ever collide.</summary>
    private const int MostTries = 20;

    /// <summary>Enough for the first request after a start, which also signs in to the database.</summary>
    public static readonly TimeSpan Longest = TimeSpan.FromSeconds(5);

    /// <summary>What the player used this month; nothing is written.</summary>
    /// <exception cref="UsageUnavailableException"/>
    public Task<ProUsage> NowAsync(string player, CancellationToken cancel) =>
        InTimeAsync(async limit => Current(await store.GetAsync(player, limit), clock.GetUtcNow()), cancel);

    /// <summary>Adds to the player's month and returns it (<see cref="ProUsage.Take"/>).</summary>
    /// <exception cref="UsageUnavailableException"/>
    public Task<ProUsage> TakeAsync(string player, ProCounter counter, int amount, string? receipt, CancellationToken cancel) =>
        InTimeAsync(limit => AddAsync(player, usage => usage.Take(counter, amount, receipt), limit), cancel);

    private static async Task<ProUsage> InTimeAsync(Func<CancellationToken, Task<ProUsage>> work, CancellationToken cancel)
    {
        using var limit = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        limit.CancelAfter(Longest);
        try
        {
            return await work(limit.Token).WaitAsync(limit.Token);
        }
        catch (Exception error) when (!cancel.IsCancellationRequested
            && error is CosmosException or HttpRequestException or AuthenticationFailedException or OperationCanceledException or ConflictException)
        {
            throw new UsageUnavailableException(error);
        }
    }

    private async Task<ProUsage> AddAsync(string player, Func<ProUsage, ProUsage> take, CancellationToken cancel)
    {
        for (int tries = 1; ; tries++)
        {
            StoredUsage? kept = await store.GetAsync(player, cancel);
            ProUsage now = Current(kept, clock.GetUtcNow());
            ProUsage taken = take(now);
            if (ReferenceEquals(taken, now))
            {
                return now;
            }

            try
            {
                await store.PutAsync(player, taken, kept?.ETag, cancel);
                return taken;
            }
            catch (ConflictException) when (tries < MostTries)
            {
                // Another request was counted in between: read again and add to that.
            }
        }
    }

    private static ProUsage Current(StoredUsage? kept, DateTimeOffset now) => kept?.Usage.At(now) ?? ProUsage.Begin(now);
}