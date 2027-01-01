using MimeKit;

namespace MotiffLab.Api.Feedback;

/// <summary>
/// The support mailbox and the mail server that takes the letters to it (0055): Feedback:To, Feedback:Host, Feedback:Port
/// (587 unless set) and the secret Feedback:Password. The mailbox signs in there itself, and its letters come from it to it.
/// Settings of the server, so the mailbox can change without a new app.
/// </summary>
internal sealed record FeedbackOptions(MailboxAddress To, string Host, int Port, string Password)
{
    /// <summary>Mail submission (RFC 6409); Azure closes the older port 25.</summary>
    public const int DefaultPort = 587;

    /// <summary>Whether there is a mailbox to send to; while there is none the API says that it cannot send.</summary>
    public static bool AreSet(IConfiguration config) => new[] { "To", "Host", "Password" }.All(name => !string.IsNullOrWhiteSpace(config[$"Feedback:{name}"]));

    public static FeedbackOptions From(IConfiguration config)
    {
        IConfigurationSection feedback = config.GetSection("Feedback");
        return new FeedbackOptions(MailboxAddress.Parse(feedback["To"]!), feedback["Host"]!, feedback.GetValue("Port", DefaultPort), feedback["Password"]!);
    }
}