using System.Net;

using Microsoft.Azure.Cosmos;

namespace MotiffLab.Api;

/// <summary>A player's documents in Cosmos DB, one at a time, in the partition of their id: what every store here reads and writes by.</summary>
internal static class PlayerDocuments
{
    /// <summary>The player's document with this id, or null when there is none.</summary>
    public static async Task<ItemResponse<T>?> ReadAsync<T>(this Container container, string ownerId, string id, CancellationToken cancellationToken)
    {
        try
        {
            return await container.ReadItemAsync<T>(id, new PartitionKey(ownerId), cancellationToken: cancellationToken);
        }
        catch (CosmosException error) when (error.StatusCode == HttpStatusCode.NotFound)
        {
            return null;
        }
    }

    /// <summary>Writes a document over the one that still has <paramref name="ifMatch"/>, or, without it, only as a new one; its new ETag.</summary>
    public static async Task<string> WriteAsync<T>(this Container container, T document, string id, string ownerId, string? ifMatch, CancellationToken cancellationToken)
    {
        try
        {
            var options = new ItemRequestOptions { IfMatchEtag = ifMatch, EnableContentResponseOnWrite = false };
            ItemResponse<T> written = ifMatch is null
                ? await container.CreateItemAsync(document, new PartitionKey(ownerId), options, cancellationToken)
                : await container.ReplaceItemAsync(document, id, new PartitionKey(ownerId), options, cancellationToken);
            return written.ETag;
        }
        // 409: created over one kept with the id; 412: changed since; 404: gone since.
        catch (CosmosException error) when (error.StatusCode is HttpStatusCode.PreconditionFailed or HttpStatusCode.Conflict or HttpStatusCode.NotFound)
        {
            throw new ConflictException();
        }
    }
}