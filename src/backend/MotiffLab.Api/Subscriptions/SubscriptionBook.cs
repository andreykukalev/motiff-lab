using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Subscriptions;

/// <summary>Where subscriptions are kept (0053, section 3): each once, with the one account it belongs to, and for an account which are its own.</summary>
internal interface ISubscriptionStore
{
    /// <summary>A subscription the App Store ever told of; null when it is new.</summary>
    Task<StoredSubscription?> GetAsync(string id, CancellationToken cancellationToken);

    /// <summary>Keeps it, over the one that still has <paramref name="ifMatch"/> or, with none, only as the first.</summary>
    /// <param name="owner">The player it belongs to; null while no account has it.</param>
    /// <exception cref="ConflictException">Another request has written it since.</exception>
    Task PutAsync(Subscription subscription, string? owner, string? ifMatch, CancellationToken cancellationToken);

    /// <summary>What the player has; null when they never had a subscription.</summary>
    Task<StoredHoldings?> HoldingsAsync(string player, CancellationToken cancellationToken);

    /// <summary>Keeps what the player has, as <see cref="PutAsync"/>.</summary>
    /// <exception cref="ConflictException">Another request has written it since.</exception>
    Task PutHoldingsAsync(string player, Holdings holdings, string? ifMatch, CancellationToken cancellationToken);
}

internal sealed record StoredSubscription(Subscription Told, string? Owner, string ETag);

/// <summary>A player's subscriptions by name.</summary>
/// <param name="Mail">The address of the player's account with its middle hidden (<see cref="SubscriptionBook.Masked"/>).</param>
internal sealed record Holdings(IReadOnlyList<string> Ids, string? Mail);

internal sealed record StoredHoldings(Holdings Holdings, string ETag);

/// <summary>What became of a subscription the player brought.</summary>
/// <param name="Kept">It is theirs.</param>
/// <param name="OtherMail">When it belongs to another account, that one's masked address, if the account ever gave it.</param>
internal sealed record SubscriptionBrought(bool Kept, string? OtherMail = null);

/// <summary>
/// The accounts' subscriptions. One belongs to the account it was bought for, or, bought without one, to the first that brings
/// it, and never moves to another by itself.
/// </summary>
internal sealed class SubscriptionBook(ISubscriptionStore store, TimeProvider clock)
{
    /// <summary>The player's subscription that counts now, ended or not; null when they never had one.</summary>
    /// <exception cref="RecordUnavailableException"/>
    public Task<Subscription?> OfAsync(string player, CancellationToken cancel) => InTime.DoAsync(
        async limit =>
        {
            IReadOnlyList<string> ids = (await store.HoldingsAsync(player, limit))?.Holdings.Ids ?? [];
            StoredSubscription?[] all = await Task.WhenAll(ids.Select(id => store.GetAsync(id, limit)));
            return Subscription.Best(all.OfType<StoredSubscription>().Select(static one => one.Told), clock.GetUtcNow());
        },
        cancel);

    /// <summary>Keeps what the App Store said, brought by the player's app.</summary>
    /// <param name="mail">The address the player signs in with, kept masked to remind them of it from another account.</param>
    /// <exception cref="RecordUnavailableException"/>
    public Task<SubscriptionBrought> BroughtAsync(AppleSubscription told, string player, string? mail, CancellationToken cancel) => InTime.ChangeAsync(
        async limit =>
        {
            StoredSubscription? kept = await store.GetAsync(told.Subscription.Id, limit);
            if (OwnerOf(kept, told) is { } owner && owner != player)
            {
                return new SubscriptionBrought(false, (await store.HoldingsAsync(owner, limit))?.Holdings.Mail);
            }

            await KeepAsync(kept, told.Subscription, player, mail is null ? null : Masked(mail), limit);
            return new SubscriptionBrought(true);
        },
        cancel);

    /// <summary>Keeps what the App Store said in a notice, also of a subscription no account has yet: whoever brings it later gets it as it is by then.</summary>
    /// <exception cref="RecordUnavailableException"/>
    public Task NoticedAsync(AppleSubscription told, CancellationToken cancel) => InTime.ChangeAsync(
        async limit =>
        {
            StoredSubscription? kept = await store.GetAsync(told.Subscription.Id, limit);
            await KeepAsync(kept, told.Subscription, OwnerOf(kept, told), mail: null, limit);
            return true;
        },
        cancel);

    /// <summary>The address with the middle of its name hidden, <c>p•••v@icloud.com</c>; null when it is no address.</summary>
    internal static string? Masked(string mail)
    {
        int at = mail.LastIndexOf('@');
        return at < 1 || at == mail.Length - 1 || mail.Length > 254 || mail.Any(char.IsControl) ? null
            : at < 3 ? $"{mail[0]}•••{mail[at..]}"
            : $"{mail[0]}•••{mail[at - 1]}{mail[at..]}";
    }

    private static string? OwnerOf(StoredSubscription? kept, AppleSubscription told) => kept?.Owner ?? told.Account?.ToString();

    /// <summary>The subscription first and then whose it is, so what was cut short in between is put right when told again.</summary>
    private async Task KeepAsync(StoredSubscription? kept, Subscription told, string? owner, string? mail, CancellationToken cancel)
    {
        Subscription holds = kept?.Told.Or(told) ?? told;
        if (kept is null || !ReferenceEquals(holds, kept.Told) || owner != kept.Owner)
        {
            await store.PutAsync(holds, owner, kept?.ETag, cancel);
        }

        if (owner is not null)
        {
            await HoldAsync(owner, told.Id, mail, cancel);
        }
    }

    private async Task HoldAsync(string player, string id, string? mail, CancellationToken cancel)
    {
        StoredHoldings? has = await store.HoldingsAsync(player, cancel);
        Holdings holdings = has?.Holdings ?? new Holdings([], null);
        bool isNew = !holdings.Ids.Contains(id);
        if (isNew || (mail is not null && mail != holdings.Mail))
        {
            await store.PutHoldingsAsync(player, new Holdings(isNew ? [.. holdings.Ids, id] : holdings.Ids, mail ?? holdings.Mail), has?.ETag, cancel);
        }
    }
}