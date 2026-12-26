namespace MotiffLab.Api.OwnChatProbe;

/// <summary>One call to the probe. <c>Told</c>: what the caller said of itself, <c>CodeLeaked</c>: the chat's own words held a card's code.</summary>
internal sealed record ProbeEvent(DateTimeOffset At, string Tool, string Outcome, string Told, bool CodeLeaked);

/// <summary>The last calls to the probe, in memory: gone when the server sleeps.</summary>
internal sealed class ProbeLog(TimeProvider time)
{
    private const int Most = 200;
    private const int LongestTold = 120;

    private readonly Lock _lock = new();
    private readonly Queue<ProbeEvent> _events = new();

    public void Add(string tool, string outcome, string told = "", bool codeLeaked = false)
    {
        lock (_lock)
        {
            if (_events.Count == Most)
            {
                _events.Dequeue();
            }

            _events.Enqueue(new ProbeEvent(time.GetUtcNow(), tool, outcome, told.Length > LongestTold ? told[..LongestTold] : told, codeLeaked));
        }
    }

    public ProbeEvent[] Read()
    {
        lock (_lock)
        {
            return [.. _events];
        }
    }
}