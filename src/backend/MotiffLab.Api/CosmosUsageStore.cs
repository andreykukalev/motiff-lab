using Microsoft.Azure.Cosmos;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api;

/// <summary>What each account used of Pro, in the container of the projects, in the player's own partition.</summary>
internal sealed class CosmosUsageStore(Container container) : IUsageStore
{
    public const string Kind = "usage";

    /// <summary>Not a project id (those have no dot), so no project can take its place.</summary>
    private const string UsageId = "player.usage";

    public async Task<StoredUsage?> GetAsync(string ownerId, CancellationToken cancellationToken) =>
        await container.ReadAsync<UsageDocument>(ownerId, UsageId, cancellationToken) is { } read ? new StoredUsage(read.Resource.Usage(), read.ETag) : null;

    public Task PutAsync(string ownerId, ProUsage usage, string? ifMatch, CancellationToken cancellationToken) =>
        container.WriteAsync(UsageDocument.Of(ownerId, usage), UsageId, ownerId, ifMatch, cancellationToken);

    public async Task DeleteAsync(string ownerId, CancellationToken cancellationToken)
    {
        using ResponseMessage gone = await container.DeleteItemStreamAsync(UsageId, new PartitionKey(ownerId), cancellationToken: cancellationToken);
        if (gone.StatusCode != System.Net.HttpStatusCode.NotFound)
        {
            gone.EnsureSuccessStatusCode();
        }
    }

    /// <summary>The counters by their names (<see cref="ProUsage.Id"/>); a name this API does not know is left out.</summary>
    internal sealed record UsageDocument(string Id, string OwnerId, string Kind, DateTimeOffset Since, DateTimeOffset From, Dictionary<string, int> Used, string[] Receipts)
    {
        public static UsageDocument Of(string ownerId, ProUsage usage) => new(
            UsageId,
            ownerId,
            CosmosUsageStore.Kind,
            usage.Since,
            usage.From,
            ProUsage.Counters.ToDictionary(ProUsage.Id, usage.Used),
            [.. usage.Receipts]);

        public ProUsage Usage() => new(
            Since,
            From,
            ProUsage.Counters.Where(counter => Used.ContainsKey(ProUsage.Id(counter))).ToDictionary(counter => counter, counter => Used[ProUsage.Id(counter)]),
            Receipts);
    }
}