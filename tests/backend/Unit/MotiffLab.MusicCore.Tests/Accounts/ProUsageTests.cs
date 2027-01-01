using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.MusicCore.Tests.Accounts;

public sealed class ProUsageTests
{
    [Fact]
    public void A_month_of_Pro_holds_100_pages_60_minutes_and_30_strong_answers()
    {
        Assert.Equal(Enum.GetValues<ProCounter>(), ProUsage.Counters);
        Assert.Equal([100, 3600, 30], ProUsage.Counters.Select(ProUsage.Limit));
        Assert.Equal(["pages", "recordingSeconds", "strongAnswers"], ProUsage.Counters.Select(ProUsage.Id));
    }

    [Theory]
    [InlineData("2026-12-31T10:00Z", "2026-12-31T10:00Z", "2026-12-31T10:00Z", "2027-01-31T10:00Z")]
    [InlineData("2026-12-31T10:00Z", "2027-01-31T09:59Z", "2026-12-31T10:00Z", "2027-01-31T10:00Z")]
    [InlineData("2026-12-31T10:00Z", "2027-01-31T10:00Z", "2027-01-31T10:00Z", "2027-02-28T10:00Z")]
    [InlineData("2026-12-31T10:00Z", "2027-03-01T00:00Z", "2027-02-28T10:00Z", "2027-03-31T10:00Z")] // the 31st again after a short month
    [InlineData("2027-01-15T00:00Z", "2028-02-20T00:00Z", "2028-02-15T00:00Z", "2028-03-15T00:00Z")] // the second year of a yearly one
    [InlineData("2027-01-15T02:00+03:00", "2027-02-14T22:59Z", "2027-01-14T23:00Z", "2027-02-14T23:00Z")]
    [InlineData("2027-01-15T00:00Z", "2027-01-14T23:59Z", "2027-01-15T00:00Z", "2027-02-15T00:00Z")] // a clock a little behind
    public void The_month_runs_from_the_day_of_the_subscription(string since, string now, string from, string renews)
    {
        ProUsage month = ProUsage.Begin(At(since)).At(At(now));
        Assert.Equal(At(from), month.From);
        Assert.Equal(At(renews), month.Renews);
    }

    [Fact]
    public void A_new_month_starts_from_nothing_and_a_part_of_the_last_one_counts_again()
    {
        ProUsage january = ProUsage.Begin(At("2027-01-15T00:00Z")).Take(ProCounter.RecordingSeconds, 120, "part");
        Assert.Same(january, january.At(At("2027-02-14T23:59Z")));

        ProUsage february = january.At(At("2027-02-15T00:00Z"));
        Assert.Equal(0, february.Used(ProCounter.RecordingSeconds));
        Assert.Equal(90, february.Take(ProCounter.RecordingSeconds, 90, "part").Used(ProCounter.RecordingSeconds));
    }

    [Fact]
    public void What_is_counted_under_a_name_is_counted_once()
    {
        ProUsage once = ProUsage.Begin(At("2027-01-15T00:00Z")).Take(ProCounter.Pages, 24, "job");
        Assert.Same(once, once.Take(ProCounter.Pages, 24, "job"));
        Assert.Equal(25, once.Take(ProCounter.Pages, 1, "another").Used(ProCounter.Pages));
        // An answer has no name, and each one counts.
        Assert.Equal(2, once.Take(ProCounter.StrongAnswers, 1).Take(ProCounter.StrongAnswers, 1).Used(ProCounter.StrongAnswers));
    }

    [Fact]
    public void What_is_left_never_goes_below_nothing_and_counters_do_not_share()
    {
        ProUsage usage = ProUsage.Begin(At("2027-01-15T00:00Z")).Take(ProCounter.Pages, 92);
        Assert.Equal(8, usage.Left(ProCounter.Pages));
        Assert.Equal(0, usage.Take(ProCounter.Pages, int.MaxValue).Left(ProCounter.Pages));
        Assert.Equal(30, usage.Left(ProCounter.StrongAnswers));
        Assert.Throws<ArgumentOutOfRangeException>(() => usage.Take(ProCounter.Pages, 0));
    }

    private static DateTimeOffset At(string moment) => DateTimeOffset.Parse(moment, System.Globalization.CultureInfo.InvariantCulture);
}