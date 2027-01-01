using System.Diagnostics;

using MailKit.Net.Smtp;

using MimeKit;

namespace MotiffLab.Api.Feedback;

/// <summary>What became of a message.</summary>
internal enum FeedbackOutcome
{
    /// <summary>The mail server has the letter.</summary>
    Sent,

    /// <summary>The mail server did not take it: the app keeps the message.</summary>
    Failed,

    /// <summary>The mailbox has had its letters for now.</summary>
    Full,
}

/// <summary>
/// Turns messages into letters, each message once: the app sends again when an answer was lost on the way, and the musician
/// must not write twice. It remembers the last day's fingerprints, in memory only and never the words; a letter lives
/// here while the mail server takes it (0055: no database of messages).
/// </summary>
internal sealed class FeedbackPost(FeedbackOptions options, IFeedbackMail mail, TimeProvider clock, ILogger<FeedbackPost> logger)
{
    /// <summary>More than the musicians write, and less than free mailboxes send (Gmail: 500 a day), so a flood stops here.</summary>
    public const int LettersADay = 200;

    private static readonly TimeSpan s_day = TimeSpan.FromDays(1);

    /// <summary>How long the mail server may take; the iPad waits longer than this.</summary>
    private static readonly TimeSpan s_patience = TimeSpan.FromSeconds(30);

    private readonly Lock _gate = new();
    private readonly Dictionary<string, (DateTimeOffset At, Task<FeedbackOutcome> Letter)> _letters = [];

    /// <summary>
    /// Sends the letter, or waits for the same message's letter. Nobody's leaving stops it: whether the letter went would
    /// then be unknown.
    /// </summary>
    public Task<FeedbackOutcome> SendAsync(FeedbackMessage message)
    {
        DateTimeOffset now = clock.GetUtcNow();
        string fingerprint = message.Fingerprint();
        lock (_gate)
        {
            foreach ((string known, (DateTimeOffset at, Task<FeedbackOutcome> letter)) in _letters)
            {
                if (now - at >= s_day || (letter.IsCompleted && letter.Result == FeedbackOutcome.Failed))
                {
                    _letters.Remove(known);
                }
            }

            if (_letters.TryGetValue(fingerprint, out var same))
            {
                return same.Letter;
            }

            if (_letters.Count >= LettersADay)
            {
                logger.LogWarning("Feedback: {Letters} letters in a day, no more are sent", _letters.Count);
                return Task.FromResult(FeedbackOutcome.Full);
            }

            Task<FeedbackOutcome> sent = Task.Run(() => PostAsync(message, now));
            _letters[fingerprint] = (now, sent);
            return sent;
        }
    }

    private async Task<FeedbackOutcome> PostAsync(FeedbackMessage message, DateTimeOffset now)
    {
        var watch = Stopwatch.StartNew();
        using var patience = new CancellationTokenSource(s_patience);
        try
        {
            using MimeMessage letter = FeedbackLetter.Write(message, options, now);
            await mail.SendAsync(letter, patience.Token);
            logger.LogInformation("Feedback: {Topic}, {Chars} characters, screenshot {Bytes} bytes, sent in {Milliseconds} ms", message.Topic, message.Text.Length, message.Screenshot?.Length ?? 0, watch.ElapsedMilliseconds);
            return FeedbackOutcome.Sent;
        }
        catch (Exception error)
        {
            // Whatever it was, the letter is not known to have gone. Only its kind: a mail server's words can name an address.
            logger.LogError("Feedback: {Topic}, not sent after {Milliseconds} ms: {Error} {Status}", message.Topic, watch.ElapsedMilliseconds, error.GetType().Name, (error as SmtpCommandException)?.StatusCode);
            return FeedbackOutcome.Failed;
        }
    }
}