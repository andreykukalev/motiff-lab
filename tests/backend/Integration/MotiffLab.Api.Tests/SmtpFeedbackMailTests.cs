using System.Net;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;

using MimeKit;

using MotiffLab.Api.Feedback;

namespace MotiffLab.Api.Tests;

/// <summary>
/// The letters of «Написать нам» (0055) over real sockets to a small mail server of the tests, since no mailbox stands behind
/// CI: the password and the letter go only over TLS and only to a server whose certificate is trusted.
/// </summary>
public sealed class SmtpFeedbackMailTests
{
    [Fact]
    public async Task A_letter_goes_signed_in_and_over_tls()
    {
        using var server = new MailServer(offersTls: true);

        await new SmtpFeedbackMail(server.Options, trust: (_, _, _, _) => true).SendAsync(Letter(), CancellationToken.None);

        string[] heard = await server.Heard;
        int tls = Array.IndexOf(heard, "STARTTLS");
        Assert.InRange(tls, 0, heard.Length);
        string signIn = Convert.ToBase64String(Encoding.UTF8.GetBytes("\0support@motiff.example\0secret"));
        Assert.InRange(Array.FindIndex(heard, line => line.Contains(signIn, StringComparison.Ordinal)), tls + 1, heard.Length);
        Assert.Contains(heard, line => line.StartsWith("RCPT TO:<support@motiff.example>", StringComparison.Ordinal));
        Assert.Contains("Reply-To: anna@example.com", heard);
    }

    [Fact]
    public async Task A_server_without_tls_gets_neither_the_password_nor_the_letter()
    {
        using var server = new MailServer(offersTls: false);

        await Assert.ThrowsAnyAsync<Exception>(() => new SmtpFeedbackMail(server.Options).SendAsync(Letter(), CancellationToken.None));

        Assert.All(await server.Heard, line => Assert.Matches("^(EHLO|QUIT)", line));
    }

    [Fact]
    public async Task A_server_with_a_strange_certificate_gets_neither()
    {
        using var server = new MailServer(offersTls: true);

        await Assert.ThrowsAnyAsync<Exception>(() => new SmtpFeedbackMail(server.Options).SendAsync(Letter(), CancellationToken.None));

        Assert.All(await server.Heard, line => Assert.Matches("^(EHLO|STARTTLS|QUIT)", line));
    }

    private static MimeMessage Letter()
    {
        var mailbox = MailboxAddress.Parse("support@motiff.example");
        var letter = new MimeMessage([mailbox], [mailbox], "Вопрос", new TextPart("plain") { Text = "Можно?" });
        letter.ReplyTo.Add(MailboxAddress.Parse("anna@example.com"));
        return letter;
    }

    /// <summary>As much of a mail server (RFC 5321) as one letter needs; it keeps every line it was told.</summary>
    private sealed class MailServer : IDisposable
    {
        private readonly TcpListener _listener = new(IPAddress.Loopback, 0);
        private readonly bool _offersTls;

        public MailServer(bool offersTls)
        {
            _offersTls = offersTls;
            _listener.Start();
            Heard = Task.Run(ServeAsync);
        }

        /// <summary>What was said to the server, once the conversation is over.</summary>
        public Task<string[]> Heard { get; }

        public FeedbackOptions Options => new(MailboxAddress.Parse("support@motiff.example"), "localhost", ((IPEndPoint)_listener.LocalEndpoint).Port, "secret");

        public void Dispose() => _listener.Dispose();

        private async Task<string[]> ServeAsync()
        {
            var heard = new List<string>();
            using TcpClient client = await _listener.AcceptTcpClientAsync();
            Stream stream = client.GetStream();
            try
            {
                await SayAsync(stream, "220 ready");
                while (await ListenAsync(stream) is { } line)
                {
                    heard.Add(line);
                    await SayAsync(stream, Answer(line, tls: stream is SslStream));
                    if (line == "STARTTLS")
                    {
                        stream = await SecureAsync(stream);
                    }
                    else if (line == "DATA")
                    {
                        while (await ListenAsync(stream) is { } words && words != ".")
                        {
                            heard.Add(words);
                        }

                        await SayAsync(stream, "250 taken");
                    }
                }
            }
            catch (Exception error) when (error is IOException or System.Security.Authentication.AuthenticationException)
            {
                // The app hung up, as it must on a server it does not trust.
            }

            return [.. heard];
        }

        private string Answer(string line, bool tls) => line.Split(' ')[0] switch
        {
            "EHLO" when tls => "250-motiff\r\n250 AUTH PLAIN",
            "EHLO" => _offersTls ? "250-motiff\r\n250 STARTTLS" : "250-motiff\r\n250 AUTH PLAIN",
            "STARTTLS" => "220 go on",
            "AUTH" => "235 welcome",
            "DATA" => "354 go on",
            _ => "250 fine",
        };

        private static async Task<Stream> SecureAsync(Stream plain)
        {
            using var key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
            X509Certificate2 certificate = new CertificateRequest("CN=localhost", key, HashAlgorithmName.SHA256)
                .CreateSelfSigned(DateTimeOffset.UtcNow.AddDays(-1), DateTimeOffset.UtcNow.AddDays(1));
            var secure = new SslStream(plain);
            await secure.AuthenticateAsServerAsync(certificate);
            return secure;
        }

        private static async Task SayAsync(Stream stream, string line) => await stream.WriteAsync(Encoding.ASCII.GetBytes(line + "\r\n"));

        /// <summary>One line, read byte by byte so nothing of the TLS handshake is taken with it; null once the app has hung up.</summary>
        private static async Task<string?> ListenAsync(Stream stream)
        {
            var line = new List<byte>();
            byte[] next = new byte[1];
            while (await stream.ReadAsync(next) > 0)
            {
                if (next[0] == '\n')
                {
                    return Encoding.UTF8.GetString([.. line]).TrimEnd('\r');
                }

                line.Add(next[0]);
            }

            return null;
        }
    }
}