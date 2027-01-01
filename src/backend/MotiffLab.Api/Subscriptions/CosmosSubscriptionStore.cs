using Microsoft.Azure.Cosmos;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Subscriptions;

/// <summary>
/// Subscriptions in the container of the projects: each with its owner in a partition of its own, so that two accounts can never
/// both take it, and in a player's partition only the names of theirs.
/// </summary>
internal sealed class CosmosSubscriptionStore(Container container) : ISubscriptionStore
{
    public const string HoldingsKind = "subscriptions";

    /// <summary>Not a project id (those have no dot), so no project can take its place.</summary>
    private const string HoldingsId = "player.subscriptions";

    private const string Kind = "subscription";
    private const string DocumentId = "apple.subscription";

    public async Task<StoredSubscription?> GetAsync(string id, CancellationToken cancellationToken) =>
        await container.ReadAsync<SubscriptionDocument>(Partition(id), DocumentId, cancellationToken) is { } read
            ? new StoredSubscription(read.Resource.Told, read.Resource.Player, read.ETag)
            : null;

    public Task PutAsync(Subscription subscription, string? owner, string? ifMatch, CancellationToken cancellationToken) =>
        container.WriteAsync(new SubscriptionDocument(DocumentId, Partition(subscription.Id), Kind, subscription, owner), DocumentId, Partition(subscription.Id), ifMatch, cancellationToken);

    public async Task<StoredHoldings?> HoldingsAsync(string player, CancellationToken cancellationToken) =>
        await container.ReadAsync<HoldingsDocument>(player, HoldingsId, cancellationToken) is { } read
            ? new StoredHoldings(read.Resource.Holdings, read.ETag)
            : null;

    public Task PutHoldingsAsync(string player, Holdings holdings, string? ifMatch, CancellationToken cancellationToken) =>
        container.WriteAsync(new HoldingsDocument(HoldingsId, player, HoldingsKind, holdings), HoldingsId, player, ifMatch, cancellationToken);

    /// <summary>No player's: an account's id is a GUID.</summary>
    private static string Partition(string id) => $"apple:{id}";

    internal sealed record SubscriptionDocument(string Id, string OwnerId, string Kind, Subscription Told, string? Player);

    internal sealed record HoldingsDocument(string Id, string OwnerId, string Kind, Holdings Holdings);
}