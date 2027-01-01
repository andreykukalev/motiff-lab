using MotiffLab.Api.Subscriptions;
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

/// <summary>
/// Reads and adds to what an account used of Pro this month, however many requests do so at once (<see cref="InTime"/>). The
/// months are those of the player's subscription, or run from the first use when Pro was given without one.
/// </summary>
internal sealed class UsageBook(IUsageStore store, SubscriptionBook subscriptions, TimeProvider clock)
{
    /// <summary>What the player used this month; nothing is written.</summary>
    /// <exception cref="RecordUnavailableException"/>
    public Task<ProUsage> NowAsync(string player, CancellationToken cancel) =>
        InTime.DoAsync(async limit => (await ReadAsync(player, limit)).Now, cancel);

    /// <summary>Adds to the player's month and returns it (<see cref="ProUsage.Take"/>).</summary>
    /// <exception cref="RecordUnavailableException"/>
    public Task<ProUsage> TakeAsync(string player, ProCounter counter, int amount, string? receipt, CancellationToken cancel) =>
        InTime.ChangeAsync(
            async limit =>
            {
                (ProUsage now, string? etag) = await ReadAsync(player, limit);
                ProUsage taken = now.Take(counter, amount, receipt);
                if (!ReferenceEquals(taken, now))
                {
                    await store.PutAsync(player, taken, etag, limit);
                }

                return taken;
            },
            cancel);

    private async Task<(ProUsage Now, string? ETag)> ReadAsync(string player, CancellationToken cancel)
    {
        DateTimeOffset now = clock.GetUtcNow();
        StoredUsage? kept = await store.GetAsync(player, cancel);
        DateTimeOffset since = (await subscriptions.OfAsync(player, cancel))?.Began ?? kept?.Usage.Since ?? now;
        // Another day to count from, as after a new subscription, begins a month of its own.
        ProUsage usage = kept?.Usage is { } counted && counted.Since == since ? counted : ProUsage.Begin(since);
        return (usage.At(now), kept?.ETag);
    }
}