using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.MusicCore.Tests.Accounts;

public sealed class SubscriptionTests
{
    private static readonly DateTimeOffset s_start = new(2027, 1, 1, 12, 0, 0, TimeSpan.Zero);

    private static readonly Subscription s_paid = new("1", "pro.month", s_start, s_start, s_start.AddMonths(1), null, Renews: true, SubscriptionState.Paid, RevokedAt: null, s_start);

    [Theory]
    [InlineData(SubscriptionState.Trial)]
    [InlineData(SubscriptionState.Gift)]
    [InlineData(SubscriptionState.Paid)]
    public void While_its_period_lasts_it_is_what_the_period_is_cancelled_or_not(SubscriptionState period)
    {
        Subscription subscription = s_paid with { Period = period, Renews = false };
        Assert.Equal(period, subscription.StateAt(subscription.Until.AddSeconds(-1)));
        Assert.Equal(SubscriptionState.Ended, subscription.StateAt(subscription.Until));
        Assert.False(subscription.IsPro(subscription.Until));
    }

    [Fact]
    public void A_failed_payment_leaves_Pro_for_the_days_of_grace()
    {
        Subscription failed = s_paid with { GraceUntil = s_paid.Until.AddDays(16) };
        Assert.Equal(SubscriptionState.Paid, failed.StateAt(s_start));
        Assert.Equal(SubscriptionState.Grace, failed.StateAt(s_paid.Until));
        Assert.True(failed.IsPro(s_paid.Until.AddDays(16).AddSeconds(-1)));
        Assert.Equal(SubscriptionState.Ended, failed.StateAt(s_paid.Until.AddDays(16)));
        Assert.Equal(s_paid.Until.AddDays(16), failed.Ends);
    }

    [Fact]
    public void Money_given_back_ends_it_at_once()
    {
        Subscription returned = s_paid with { RevokedAt = s_start.AddDays(2), GraceUntil = s_start.AddYears(1) };
        Assert.Equal(SubscriptionState.Ended, returned.StateAt(s_start));
        Assert.Equal(s_start.AddDays(2), returned.Ends);
    }

    [Fact]
    public void Of_one_period_what_the_store_said_last_holds_however_late_the_rest_comes()
    {
        Subscription cancelled = s_paid with { Renews = false, SignedAt = s_start.AddDays(1) };
        Assert.Same(cancelled, s_paid.Or(cancelled));
        Assert.Same(cancelled, cancelled.Or(s_paid));
        Assert.Same(cancelled, cancelled.Or(cancelled with { }));
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void News_of_an_old_period_takes_nothing_from_the_one_paid_now(bool returned)
    {
        Subscription renewed = s_paid with { From = s_paid.Until, Until = s_start.AddMonths(2), SignedAt = s_paid.Until };
        Subscription old = s_paid with { RevokedAt = returned ? s_start.AddDays(40) : null, SignedAt = s_start.AddDays(40) };
        Assert.Same(renewed, renewed.Or(old));
        Assert.Same(renewed, old.Or(renewed));
    }

    [Fact]
    public void A_month_bought_after_a_year_was_given_back_holds_though_it_ends_sooner()
    {
        Subscription year = s_paid with { Until = s_start.AddYears(1), RevokedAt = s_start.AddDays(3), SignedAt = s_start.AddDays(3) };
        Subscription month = s_paid with { From = s_start.AddDays(4), Until = s_start.AddDays(34), SignedAt = s_start.AddDays(4) };
        Assert.Same(month, year.Or(month));
    }

    [Fact]
    public void Of_several_the_longest_that_gives_Pro_counts()
    {
        Subscription year = s_paid with { Id = "2", Until = s_start.AddYears(1) }, returned = year with { Id = "3", RevokedAt = s_start };
        Assert.Same(year, Subscription.Best([s_paid, returned, year], s_start));
        Assert.Same(s_paid, Subscription.Best([returned, s_paid], s_start));
        Assert.Same(s_paid, Subscription.Best([returned, s_paid], s_start.AddYears(2)));
        Assert.Null(Subscription.Best([], s_start));
    }

    [Fact]
    public void Every_state_has_its_name() =>
        Assert.Equal(["trial", "gift", "paid", "grace", "ended"], Enum.GetValues<SubscriptionState>().Select(Subscription.Name));
}