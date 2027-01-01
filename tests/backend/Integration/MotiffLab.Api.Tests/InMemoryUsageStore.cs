using System.Collections.Concurrent;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Tests;

/// <summary>The usage store's contract without Cosmos DB, with ETags.</summary>
internal sealed class InMemoryUsageStore : IUsageStore
{
    private readonly ConcurrentDictionary<string, StoredUsage> _kept = new();
    private int _version;

    /// <summary>What every call fails with, as when the database does not answer.</summary>
    public Exception? Down { get; set; }

    public async Task<StoredUsage?> GetAsync(string ownerId, CancellationToken cancellationToken)
    {
        await Task.Yield();
        return Down is { } error ? throw error : _kept.GetValueOrDefault(ownerId);
    }

    public Task PutAsync(string ownerId, ProUsage usage, string? ifMatch, CancellationToken cancellationToken)
    {
        var next = new StoredUsage(usage, $"\"{Interlocked.Increment(ref _version)}\"");
        bool written = Down is { } error
            ? throw error
            : ifMatch is null
                ? _kept.TryAdd(ownerId, next)
                : _kept.TryGetValue(ownerId, out StoredUsage? current) && current.ETag == ifMatch && _kept.TryUpdate(ownerId, next, current);
        return written ? Task.CompletedTask : throw new ConflictException();
    }

    public Task DeleteAsync(string ownerId, CancellationToken cancellationToken)
    {
        _kept.TryRemove(ownerId, out _);
        return Task.CompletedTask;
    }
}