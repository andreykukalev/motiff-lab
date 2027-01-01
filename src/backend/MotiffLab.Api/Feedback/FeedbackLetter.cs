using System.Text;

using MimeKit;

namespace MotiffLab.Api.Feedback;

/// <summary>
/// The letter a message becomes: exactly what the form showed, nothing added (0055, section 2). In Russian, the language of
/// the people who read the support mailbox, whatever language the musician wrote in; plain text, so nothing in it can run or
/// load.
/// </summary>
internal static class FeedbackLetter
{
    public static MimeMessage Write(FeedbackMessage message, FeedbackOptions options, DateTimeOffset now)
    {
        var letter = new MimeMessage
        {
            // One message is one letter however many times it was sent: a mailbox knows the second copy by this.
            MessageId = $"{message.Fingerprint()}@{options.To.Domain}",
            Date = now,
            Subject = $"{Topic(message.Topic)} · {Line(message.App)}",
        };
        letter.From.Add(options.To);
        letter.To.Add(options.To);
        if (message.ReplyTo() is { } address)
        {
            letter.ReplyTo.Add(address);
        }

        // Nobody's automatic answer may go to an address a stranger typed (RFC 3834).
        letter.Headers.Add(HeaderId.AutoSubmitted, "auto-generated");

        var body = new BodyBuilder { TextBody = Words(message) };
        if (message.Screenshot is { } screenshot)
        {
            body.Attachments.Add("screenshot.jpg", screenshot, new ContentType("image", "jpeg"));
        }

        letter.Body = body.ToMessageBody();
        return letter;
    }

    private static string Words(FeedbackMessage message)
    {
        (string text, string? better) = Fields(message.Topic);
        var words = new StringBuilder();
        words.Append(Topic(message.Topic)).Append("\n\n").Append(text).Append(":\n").Append(message.Text.Trim()).Append("\n\n");
        if (better is not null)
        {
            words.Append(better).Append(":\n").Append(string.IsNullOrWhiteSpace(message.Better) ? "не указано" : message.Better.Trim()).Append("\n\n");
        }

        words.Append("Ушло вместе с текстом:\n");
        words.Append(Line(message.App)).Append(", ").Append(Line(message.System)).Append('\n');
        words.Append(Line(message.Device)).Append(", ").Append(Line(message.Language)).Append('\n');
        words.Append("Экран: ").Append(Line(message.Screen)).Append('\n');
        if (message.Piece is { } piece)
        {
            words.Append("Пьеса и место: ").Append(Line(piece)).Append('\n');
        }

        words.Append("Снимок экрана: ").Append(message.Screenshot is null ? "нет" : "приложен").Append('\n');
        return words.Append("Почта для ответа: ").Append(message.Email ?? "не указана, ответить некуда").Append('\n').ToString();
    }

    private static string Topic(FeedbackTopic topic) => topic switch
    {
        FeedbackTopic.Broken => "Что-то сломалось",
        FeedbackTopic.Translation => "Неточный перевод",
        FeedbackTopic.Music => "Неверно о музыке",
        FeedbackTopic.Question => "Пожелание или вопрос",
        _ => throw new ArgumentOutOfRangeException(nameof(topic)),
    };

    /// <summary>The names of the topic's fields in the form; the second only where there is one.</summary>
    private static (string Text, string? Better) Fields(FeedbackTopic topic) => topic switch
    {
        FeedbackTopic.Broken => ("Что случилось", null),
        FeedbackTopic.Translation => ("Какой текст вы увидели", "Как правильно"),
        FeedbackTopic.Music => ("Приложение сказало", "Как на самом деле"),
        FeedbackTopic.Question => ("Сообщение", null),
        _ => throw new ArgumentOutOfRangeException(nameof(topic)),
    };

    /// <summary>One line of the form on one line of the letter, so a piece's title cannot pass for a line of its own.</summary>
    private static string Line(string text) => string.Concat(text.Select(static letter => char.IsControl(letter) || letter is '\u2028' or '\u2029' ? ' ' : letter));
}