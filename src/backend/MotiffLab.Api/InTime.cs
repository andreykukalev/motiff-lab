using Azure.Identity;

using Microsoft.Azure.Cosmos;

namespace MotiffLab.Api;

/// <summary>The database did not answer in time or at all. Who can go on without the answer does (0053); for the rest it is a 503 (Program.cs).</summary>
internal sealed class RecordUnavailableException(Exception cause) : Exception("What the account has could not be read or kept.", cause);

/// <summary>
/// Work with an account's records in the database that ends within <see cref="Longest"/> or throws
/// <see cref="RecordUnavailableException"/>: a database that is down would otherwise hold a request for minutes.
/// </summary>
internal static class InTime
{
    /// <summary>Enough for the first request after a start, which also signs in to the database.</summary>
    public static readonly TimeSpan Longest = TimeSpan.FromSeconds(5);

    /// <summary>More than a player's devices and the parts of a recording in flight ever collide.</summary>
    private const int MostTries = 20;

    /// <exception cref="RecordUnavailableException"/>
    public static async Task<T> DoAsync<T>(Func<CancellationToken, Task<T>> work, CancellationToken cancel)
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
            throw new RecordUnavailableException(error);
        }
    }

    /// <summary>As <see cref="DoAsync"/>, for work that reads, changes and writes: again from the start when another request wrote in between.</summary>
    /// <exception cref="RecordUnavailableException"/>
    public static Task<T> ChangeAsync<T>(Func<CancellationToken, Task<T>> work, CancellationToken cancel) => DoAsync(
        async limit =>
        {
            for (int tries = 1; ; tries++)
            {
                try
                {
                    return await work(limit);
                }
                catch (ConflictException) when (tries < MostTries)
                {
                }
            }
        },
        cancel);
}