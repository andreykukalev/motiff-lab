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

/// <summary>Reads and adds to what an account used of Pro this month, however many requests do so at once.</summary>
internal sealed class UsageBook(IUsageStore store, TimeProvider clock)
{
    /// <summary>More than a player's devices and the parts of a recording in flight ever collide.</summary>
    private const int MostTries = 20;

    /// <summary>What the player used this month; nothing is written.</summary>
    public async Task<ProUsage> NowAsync(string player, CancellationToken cancel) =>
        Current(await store.GetAsync(player, cancel), clock.GetUtcNow());

    /// <summary>Adds to the player's month and returns it (<see cref="ProUsage.Take"/>).</summary>
    public async Task<ProUsage> TakeAsync(string player, ProCounter counter, int amount, string? receipt, CancellationToken cancel)
    {
        for (int tries = 1; ; tries++)
        {
            StoredUsage? kept = await store.GetAsync(player, cancel);
            ProUsage now = Current(kept, clock.GetUtcNow());
            ProUsage taken = now.Take(counter, amount, receipt);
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