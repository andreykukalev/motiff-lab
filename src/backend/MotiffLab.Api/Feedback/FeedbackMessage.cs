using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Serialization;

using MimeKit;

namespace MotiffLab.Api.Feedback;

/// <summary>What a message is about: the four tiles of the form (behavior.md, part 13; MSG-01).</summary>
internal enum FeedbackTopic
{
    Broken,
    Translation,
    Music,
    Question,
}

/// <summary>
/// One message from the form «Написать нам» (0055): the musician's words, and what the form showed as going with them, each
/// line as it stood there. A field the format does not name is refused, so a file of notes or a recording cannot travel here.
/// </summary>
/// <param name="Id">Made by the app, one for each message, so that the same words written twice are two messages.</param>
/// <param name="Text">The topic's own field: what happened, the text seen, what the app said, or the message.</param>
/// <param name="Better">How it should be, for a translation and for music; the musician may not know it.</param>
/// <param name="Email">Where to answer, null when the musician gave none.</param>
/// <param name="Piece">The piece and the place, null until the musician adds them.</param>
/// <param name="Screenshot">A JPEG, null until the musician adds it.</param>
internal sealed record FeedbackMessage(
    Guid Id,
    FeedbackTopic Topic,
    string Text,
    string App,
    string System,
    string Device,
    string Language,
    string Screen,
    string? Better = null,
    string? Email = null,
    string? Piece = null,
    byte[]? Screenshot = null)
{
    /// <summary>A screenshot of <see cref="MaxScreenshotBytes"/> in base64, with room for the words.</summary>
    public const int MaxBytes = 5 * 1024 * 1024;

    public const int MaxScreenshotBytes = 3 * 1024 * 1024;

    public const int MaxTextChars = 5_000;

    public const int MaxLineChars = 500;

    /// <summary>The longest address mail can carry (RFC 5321, section 4.5.3.1.3).</summary>
    private const int MaxEmailChars = 254;

    private static readonly JsonSerializerOptions s_json = new(JsonSerializerOptions.Strict)
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        Converters = { new JsonStringEnumConverter<FeedbackTopic>(JsonNamingPolicy.CamelCase, allowIntegerValues: false) },
    };

    /// <summary>The address the answer goes to, parsed; null when none was given.</summary>
    public MailboxAddress? ReplyTo() => Email is null ? null : AddressIn(Email);

    /// <summary>
    /// The same for the same message sent again, and another as soon as its id or anything else in it differs: what is told
    /// apart by it never takes changed words for words already sent.
    /// </summary>
    public string Fingerprint() => Convert.ToHexStringLower(SHA256.HashData(JsonSerializer.SerializeToUtf8Bytes(this, s_json)));

    /// <summary>The message in the body, or the code of what is wrong with it: <c>badRequest</c>, or <c>email</c> for an address nobody can answer to.</summary>
    public static (FeedbackMessage? Message, string? Refusal) Read(byte[] body)
    {
        FeedbackMessage? message;
        try
        {
            message = JsonSerializer.Deserialize<FeedbackMessage>(body, s_json);
        }
        catch (JsonException)
        {
            return (null, "badRequest");
        }

        if (message is null || !message.IsWithinTheForm())
        {
            return (null, "badRequest");
        }

        return message.Email is not null && message.ReplyTo() is null ? (null, "email") : (message, null);
    }

    private bool IsWithinTheForm()
    {
        string?[] lines = [App, System, Device, Language, Screen, Piece];
        return Id != Guid.Empty
            && !string.IsNullOrWhiteSpace(Text)
            && Text.Length <= MaxTextChars
            && (Better is null || (Topic is FeedbackTopic.Translation or FeedbackTopic.Music && Better.Length <= MaxTextChars))
            && lines.All(static line => line is null || line.Length <= MaxLineChars)
            && (Screenshot is null || IsJpeg(Screenshot));
    }

    private static bool IsJpeg(byte[] bytes) => bytes.Length <= MaxScreenshotBytes && bytes.AsSpan().StartsWith((ReadOnlySpan<byte>)[0xFF, 0xD8, 0xFF]);

    /// <summary>
    /// The text as one plain address, or null. It becomes a header of the letter, so nothing but an address may be in it: no
    /// name, second address, space or line break, and it can be written in the letters every mail server takes.
    /// </summary>
    private static MailboxAddress? AddressIn(string text)
    {
        bool plain = text.Length <= MaxEmailChars && !text.Any(static letter => char.IsWhiteSpace(letter) || char.IsControl(letter) || "<>()[],;:\\\"".Contains(letter, StringComparison.Ordinal));
        return plain
            && MailboxAddress.TryParse(text, out MailboxAddress? address)
            && address.Domain.Contains('.', StringComparison.Ordinal)
            && address.GetAddress(idnEncode: true).All(char.IsAscii)
            ? address
            : null;
    }
}