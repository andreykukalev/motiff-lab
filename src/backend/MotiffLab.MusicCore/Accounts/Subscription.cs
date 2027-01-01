namespace MotiffLab.MusicCore.Accounts;

/// <summary>What a subscription to Pro is at a moment, as the app says it on the plan's card (0053).</summary>
public enum SubscriptionState
{
    /// <summary>The free days before the first payment.</summary>
    Trial,

    /// <summary>A period given by a code, with nothing paid for it.</summary>
    Gift,

    Paid,

    /// <summary>A payment failed and Pro goes on for the days the store gives to put it right.</summary>
    Grace,

    /// <summary>Over, or given back. What was read and written with it stays the musician's.</summary>
    Ended,
}

/// <summary>A subscription to Pro as the store last described it (0053, section 3). Only what the store signed makes one.</summary>
/// <param name="Id">The store's name of the subscription, the same through its renewals (Apple's original transaction).</param>
/// <param name="Product">The product paid for now: by the month or by the year.</param>
/// <param name="Began">When it began, a lapse of up to 60 days left out: the months of <see cref="ProUsage"/> are counted from it.</param>
/// <param name="From">When the period described began: a later period is newer, whenever the store spoke of it.</param>
/// <param name="Until">The end of the period that is paid, tried or given.</param>
/// <param name="GraceUntil">How long Pro goes on past <paramref name="Until"/> while a payment fails; null when none does.</param>
/// <param name="Renews">Whether the store will renew it at <paramref name="Until"/>: false once the musician cancelled, and for a code that does not renew.</param>
/// <param name="Period">What the period is, while it lasts: <see cref="SubscriptionState.Trial"/>, <see cref="SubscriptionState.Gift"/> or <see cref="SubscriptionState.Paid"/>.</param>
/// <param name="RevokedAt">When the store gave the money back or took the period away; null when it did not.</param>
/// <param name="SignedAt">When the store said all this: of two descriptions of a period the later holds.</param>
public sealed record Subscription(
    string Id,
    string Product,
    DateTimeOffset Began,
    DateTimeOffset From,
    DateTimeOffset Until,
    DateTimeOffset? GraceUntil,
    bool Renews,
    SubscriptionState Period,
    DateTimeOffset? RevokedAt,
    DateTimeOffset SignedAt)
{
    /// <summary>When Pro ends, unless it is renewed or paid by then, or when it ended.</summary>
    public DateTimeOffset Ends => RevokedAt ?? (GraceUntil > Until ? GraceUntil.Value : Until);

    public bool IsPro(DateTimeOffset now) => StateAt(now) != SubscriptionState.Ended;

    public SubscriptionState StateAt(DateTimeOffset now) =>
        RevokedAt is not null || now >= Ends ? SubscriptionState.Ended
        : now < Until ? Period
        : SubscriptionState.Grace;

    /// <summary>
    /// Which holds of two descriptions of this subscription, this one, kept, and <paramref name="told"/>, as the store's words
    /// come out of order: that of the later period, as money given back for an old one takes nothing from the one paid now;
    /// of one period what the store said last.
    /// </summary>
    public Subscription Or(Subscription told)
    {
        ArgumentNullException.ThrowIfNull(told);
        return told.From > From || (told.From == From && told.SignedAt > SignedAt) ? told : this;
    }

    /// <summary>The one that counts of all that a musician has: one that gives Pro before one that is over, then the one that lasts longer.</summary>
    public static Subscription? Best(IEnumerable<Subscription> all, DateTimeOffset now) =>
        all.OrderByDescending(one => one.IsPro(now)).ThenByDescending(static one => one.Ends).FirstOrDefault();

    /// <summary>The state's name in JSON: <c>trial</c>, <c>gift</c>, <c>paid</c>, <c>grace</c>, <c>ended</c>.</summary>
    public static string Name(SubscriptionState state) => state switch
    {
        SubscriptionState.Trial => "trial",
        SubscriptionState.Gift => "gift",
        SubscriptionState.Paid => "paid",
        SubscriptionState.Grace => "grace",
        SubscriptionState.Ended => "ended",
        _ => throw new ArgumentOutOfRangeException(nameof(state), state, null),
    };
}