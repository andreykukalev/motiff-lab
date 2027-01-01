using System.Collections.Concurrent;

using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Tests.Subscriptions;

/// <summary>The subscriptions' contract without Cosmos DB, with ETags.</summary>
internal sealed class InMemorySubscriptionStore : ISubscriptionStore
{
    private readonly ConcurrentDictionary<string, StoredSubscription> _subscriptions = new();
    private readonly ConcurrentDictionary<string, StoredHoldings> _holdings = new();
    private int _version;

    public bool IsDown { get; set; }

    public Task<StoredSubscription?> GetAsync(string id, CancellationToken cancellationToken) => ReadAsync(_subscriptions, id);

    public Task PutAsync(Subscription subscription, string? owner, string? ifMatch, CancellationToken cancellationToken) =>
        Write(_subscriptions, subscription.Id, new StoredSubscription(subscription, owner, NewTag()), ifMatch, static one => one.ETag);

    public Task<StoredHoldings?> HoldingsAsync(string player, CancellationToken cancellationToken) => ReadAsync(_holdings, player);

    public Task PutHoldingsAsync(string player, Holdings holdings, string? ifMatch, CancellationToken cancellationToken) =>
        Write(_holdings, player, new StoredHoldings(holdings, NewTag()), ifMatch, static one => one.ETag);

    private async Task<T?> ReadAsync<T>(ConcurrentDictionary<string, T> from, string key)
    {
        await Task.Yield();
        return IsDown ? throw new HttpRequestException("Refused") : from.GetValueOrDefault(key);
    }

    private static Task Write<T>(ConcurrentDictionary<string, T> to, string key, T next, string? ifMatch, Func<T, string> tag)
        where T : class
    {
        bool written = ifMatch is null
            ? to.TryAdd(key, next)
            : to.TryGetValue(key, out T? current) && tag(current) == ifMatch && to.TryUpdate(key, next, current);
        return written ? Task.CompletedTask : throw new ConflictException();
    }

    private string NewTag() => $"\"{Interlocked.Increment(ref _version)}\"";
}