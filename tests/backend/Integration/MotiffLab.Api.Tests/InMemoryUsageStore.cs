using System.Collections.Concurrent;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Tests;

/// <summary>The usage store's contract without Cosmos DB, with ETags.</summary>
internal sealed class InMemoryUsageStore : IUsageStore
{
    private readonly ConcurrentDictionary<string, StoredUsage> _kept = new();
    private int _version;

    /// <summary>What reading and writing wait for first, to fail or never to answer, as with a database that is down.</summary>
    public Func<Task> Reading { get; set; } = static () => Task.CompletedTask;

    public Func<Task> Writing { get; set; } = static () => Task.CompletedTask;

    public async Task<StoredUsage?> GetAsync(string ownerId, CancellationToken cancellationToken)
    {
        await Task.Yield();
        await Reading();
        return _kept.GetValueOrDefault(ownerId);
    }

    public async Task PutAsync(string ownerId, ProUsage usage, string? ifMatch, CancellationToken cancellationToken)
    {
        await Writing();
        var next = new StoredUsage(usage, $"\"{Interlocked.Increment(ref _version)}\"");
        bool written = ifMatch is null
            ? _kept.TryAdd(ownerId, next)
            : _kept.TryGetValue(ownerId, out StoredUsage? current) && current.ETag == ifMatch && _kept.TryUpdate(ownerId, next, current);
        if (!written)
        {
            throw new ConflictException();
        }
    }

    public Task DeleteAsync(string ownerId, CancellationToken cancellationToken)
    {
        _kept.TryRemove(ownerId, out _);
        return Task.CompletedTask;
    }
}