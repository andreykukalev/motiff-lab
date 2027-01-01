using System.Net.Security;

using MailKit;
using MailKit.Net.Smtp;
using MailKit.Security;

using MimeKit;

namespace MotiffLab.Api.Feedback;

/// <summary>
/// The mailbox's own mail server (0055), always over TLS: a server that offers none gets neither the password nor the letter.
/// </summary>
/// <param name="options">The mail server and the account on it.</param>
/// <param name="trust">Which certificate to accept; null for the system's rule. Only a test names one.</param>
internal sealed class SmtpFeedbackMail(FeedbackOptions options, RemoteCertificateValidationCallback? trust = null) : IFeedbackMail
{
    /// <summary>The port where the connection begins with TLS (RFC 8314); on any other it is asked for first.</summary>
    private const int TlsPort = 465;

    public async Task SendAsync(MimeMessage letter, CancellationToken cancel)
    {
        using var client = new SmtpClient { ServerCertificateValidationCallback = trust };
        await client.ConnectAsync(options.Host, options.Port, options.Port == TlsPort ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTls, cancel);
        await client.AuthenticateAsync(options.To.Address, options.Password, cancel);
        // No goodbye after it: the letter is accepted, and an error in the goodbye must not make it look lost.
        await client.SendAsync(letter, cancel);
    }
}