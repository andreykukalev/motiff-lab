namespace MotiffLab.MusicCore.Accounts;

/// <summary>What of Pro is counted by the month (0053).</summary>
public enum ProCounter
{
    /// <summary>Pages of scans and photos read on the server.</summary>
    Pages,

    /// <summary>Seconds of recordings heard on the server; the apps show minutes.</summary>
    RecordingSeconds,

    /// <summary>Whole answers of the assistant by the strong model; the simple model answers after them, uncounted.</summary>
    StrongAnswers,
}

/// <summary>
/// What an account used of Pro in one month of its subscription (0053). The month runs from the day the subscription
/// began, for a yearly one too: from the 31st it renews on the last day of a shorter month and on the 31st again after
/// it. What is left does not pass to the next month. The trial and a gift have the same limits.
/// </summary>
public sealed class ProUsage
{
    private readonly Dictionary<ProCounter, int> _used;
    private readonly HashSet<string> _receipts;

    /// <param name="since">When the subscription began, or Pro was first used without one: the months are counted from it.</param>
    /// <param name="from">The start of the month <paramref name="used"/> was counted in.</param>
    /// <param name="used">What was used in that month; a counter left out is at 0.</param>
    /// <param name="receipts">What was counted in that month under a name, which is not counted again.</param>
    public ProUsage(DateTimeOffset since, DateTimeOffset from, IReadOnlyDictionary<ProCounter, int> used, IEnumerable<string> receipts)
    {
        ArgumentNullException.ThrowIfNull(used);
        ArgumentNullException.ThrowIfNull(receipts);
        Since = since.ToUniversalTime();
        From = from.ToUniversalTime();
        _used = new Dictionary<ProCounter, int>(used);
        _receipts = new HashSet<string>(receipts, StringComparer.Ordinal);
    }

    /// <summary>Every counter, in the order the app lists them.</summary>
    public static IReadOnlyList<ProCounter> Counters { get; } = [ProCounter.Pages, ProCounter.RecordingSeconds, ProCounter.StrongAnswers];

    public DateTimeOffset Since { get; }

    public DateTimeOffset From { get; }

    /// <summary>When the counters start again from 0.</summary>
    public DateTimeOffset Renews => Since.AddMonths(MonthOf(From) + 1);

    public IReadOnlyCollection<string> Receipts => _receipts;

    /// <summary>Nothing used yet, in the first month.</summary>
    public static ProUsage Begin(DateTimeOffset since) => new(since, since, new Dictionary<ProCounter, int>(), []);

    /// <summary>How much of it a month of Pro holds (Andrei, 2027-01-01): 100 pages, 60 minutes, 30 strong answers.</summary>
    public static int Limit(ProCounter counter) => counter switch
    {
        ProCounter.Pages => 100,
        ProCounter.RecordingSeconds => 60 * 60,
        ProCounter.StrongAnswers => 30,
        _ => throw new ArgumentOutOfRangeException(nameof(counter), counter, null),
    };

    /// <summary>The counter's name in JSON: <c>pages</c>, <c>recordingSeconds</c>, <c>strongAnswers</c>.</summary>
    public static string Id(ProCounter counter) => counter switch
    {
        ProCounter.Pages => "pages",
        ProCounter.RecordingSeconds => "recordingSeconds",
        ProCounter.StrongAnswers => "strongAnswers",
        _ => throw new ArgumentOutOfRangeException(nameof(counter), counter, null),
    };

    public int Used(ProCounter counter) => _used.GetValueOrDefault(counter);

    public int Left(ProCounter counter) => Math.Max(0, Limit(counter) - Used(counter));

    /// <summary>The usage of the month <paramref name="now"/> is in: this one, or nothing used yet when a new month has begun.</summary>
    public ProUsage At(DateTimeOffset now)
    {
        DateTimeOffset from = Since.AddMonths(MonthOf(now.ToUniversalTime()));
        return from <= From ? this : new ProUsage(Since, from, new Dictionary<ProCounter, int>(), []);
    }

    /// <summary>
    /// The usage with <paramref name="amount"/> more. This one, when <paramref name="receipt"/> names what this month has
    /// counted already, such as a part sent again after its answer was lost on the way.
    /// </summary>
    public ProUsage Take(ProCounter counter, int amount, string? receipt = null)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(amount);
        if (receipt is not null && _receipts.Contains(receipt))
        {
            return this;
        }

        int used = (int)Math.Min(int.MaxValue, (long)Used(counter) + amount);
        return new ProUsage(Since, From, new Dictionary<ProCounter, int>(_used) { [counter] = used }, receipt is null ? _receipts : _receipts.Append(receipt));
    }

    /// <summary>How many whole months of the subscription had passed at <paramref name="moment"/>; 0 before it began.</summary>
    private int MonthOf(DateTimeOffset moment)
    {
        int months = ((moment.Year - Since.Year) * 12) + moment.Month - Since.Month;
        return Math.Max(0, Since.AddMonths(months) > moment ? months - 1 : months);
    }
}