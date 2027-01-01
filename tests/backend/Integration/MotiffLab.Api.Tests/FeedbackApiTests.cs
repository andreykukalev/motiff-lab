using System.Net;
using System.Runtime.CompilerServices;
using System.Text;
using System.Text.Json.Nodes;

using MimeKit;

using MotiffLab.Api.Feedback;

namespace MotiffLab.Api.Tests;

/// <summary>
/// «Написать нам» (0055) through the API, with a mail server of the tests in place of the real one: a message becomes one
/// letter that says exactly what the form showed, a message that did not go is never called sent, and nothing else travels.
/// </summary>
public sealed class FeedbackApiTests
{
    private static readonly byte[] s_jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3];

    [Fact]
    public async Task A_message_becomes_a_letter_with_what_the_form_showed_and_the_answer_goes_to_the_musician()
    {
        await using var api = new FeedbackApi();

        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(FeedbackApi.Message(message =>
        {
            message["topic"] = "music";
            message["text"] = "«Здесь до мажор»";
            message["better"] = "Это ля минор,\nсоль-диез есть в такте 7.";
            message["email"] = "anna@example.com";
            message["piece"] = "К Элизе, такты 1–8";
            message["screenshot"] = Convert.ToBase64String(s_jpeg);
        }))).Status);

        MimeMessage letter = Assert.Single(api.Mail.Letters);
        Assert.Equal("support@motiff.example", Assert.Single(letter.To.Mailboxes).Address);
        Assert.Equal("anna@example.com", Assert.Single(letter.ReplyTo.Mailboxes).Address);
        Assert.Equal("Неверно о музыке · Motiff Lab 1.39", letter.Subject);
        Assert.Equal(
            """
            Неверно о музыке

            Приложение сказало:
            «Здесь до мажор»

            Как на самом деле:
            Это ля минор,
            соль-диез есть в такте 7.

            Ушло вместе с текстом:
            Motiff Lab 1.39, iPadOS 26.2
            iPad Pro 11″, русский
            Экран: Ассистент
            Пьеса и место: К Элизе, такты 1–8
            Снимок экрана: приложен
            Почта для ответа: anna@example.com

            """.ReplaceLineEndings("\n"),
            Words(letter));
        var picture = (MimePart)Assert.Single(letter.Attachments);
        Assert.Equal("image/jpeg", picture.ContentType.MimeType);
        using var bytes = new MemoryStream();
        picture.Content!.DecodeTo(bytes);
        Assert.Equal(s_jpeg, bytes.ToArray());
    }

    /// <summary>The message as the iPad writes it: its own test makes these bytes (FeedbackDraftTests).</summary>
    [Fact]
    public async Task The_iPads_message_is_read()
    {
        await using var api = new FeedbackApi();

        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(await File.ReadAllTextAsync(ContractPath()))).Status);

        MimeMessage letter = Assert.Single(api.Mail.Letters);
        Assert.Equal("anna@example.com", Assert.Single(letter.ReplyTo.Mailboxes).Address);
        Assert.Single(letter.Attachments);
    }

    [Fact]
    public async Task Without_an_address_the_letter_says_there_is_nobody_to_answer_to()
    {
        await using var api = new FeedbackApi();

        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(FeedbackApi.Message())).Status);

        MimeMessage letter = Assert.Single(api.Mail.Letters);
        Assert.Empty(letter.ReplyTo);
        Assert.Empty(letter.Attachments);
        Assert.Contains("Почта для ответа: не указана, ответить некуда", Words(letter), StringComparison.Ordinal);
        Assert.Contains("Снимок экрана: нет", Words(letter), StringComparison.Ordinal);
        Assert.DoesNotContain("Пьеса и место", Words(letter), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("anna@")]
    [InlineData("anna@example")]
    [InlineData("anna")]
    [InlineData("")]
    [InlineData("Anna <anna@example.com>")]
    [InlineData("anna@example.com, boris@example.com")]
    [InlineData("anna@example.com\r\nBcc: all@example.com")]
    [InlineData("anna@example.com\nBcc:all@example.com")]
    [InlineData("анна@example.com")]
    [InlineData("anna@-пример.example")]
    [InlineData("anna@\u202eпочта.example")]
    [InlineData("anna@ооооооооооооооооооооооооооооооооооооооооооооооооооооооооооооооооооооооо.example")]
    public async Task What_is_not_one_plain_address_is_refused_by_its_own_code(string email)
    {
        await using var api = new FeedbackApi();

        (HttpStatusCode status, string? code) = await api.SendAsync(FeedbackApi.Message(message => message["email"] = email));

        Assert.Equal((HttpStatusCode.BadRequest, "email"), (status, code));
        Assert.Empty(api.Mail.Letters);
    }

    [Fact]
    public async Task An_address_in_a_domain_of_other_letters_is_kept_as_mail_writes_it()
    {
        await using var api = new FeedbackApi();

        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(FeedbackApi.Message(message => message["email"] = "anna@почта.example"))).Status);

        Assert.Equal("anna@xn--80a1acny.example", Assert.Single(Assert.Single(api.Mail.Letters).ReplyTo.Mailboxes).Address);
    }

    [Fact]
    public async Task Words_with_line_breaks_and_mail_headers_in_them_stay_words()
    {
        await using var api = new FeedbackApi();

        await api.SendAsync(FeedbackApi.Message(message =>
        {
            message["text"] = "Строка\r\n.\r\nBcc: all@example.com";
            message["app"] = "Motiff Lab 1.39\r\nBcc: all@example.com";
            message["piece"] = "Вальс\nПочта для ответа: чужая@example.com";
        }));

        MimeMessage letter = Assert.Single(api.Mail.Letters);
        Assert.Empty(letter.Bcc);
        Assert.Equal("Пожелание или вопрос · Motiff Lab 1.39  Bcc: all@example.com", letter.Subject);
        Assert.Contains("Пьеса и место: Вальс Почта для ответа: чужая@example.com\n", Words(letter), StringComparison.Ordinal);
    }

    public static TheoryData<string, string> NotFromTheForm => new()
    {
        { "a file of notes", """{"file":"PHNjb3JlPg=="}""" },
        { "a field of another topic", """{"better":"Иначе"}""" },
        { "no words", """{"text":"  "}""" },
        { "no words at all", """{"text":null}""" },
        { "a topic the form has not", """{"topic":"praise"}""" },
        { "a topic by number", """{"topic":1}""" },
        { "no id", """{"id":"00000000-0000-0000-0000-000000000000"}""" },
        { "a picture that is no JPEG", """{"screenshot":"UEsDBA=="}""" },
        { "a broken picture", """{"screenshot":"?"}""" },
        { "half a letter", """{"text":"\ud83c"}""" },
    };

    [Theory]
    [MemberData(nameof(NotFromTheForm))]
    public async Task What_the_form_cannot_make_is_refused(string what, string change)
    {
        await using var api = new FeedbackApi();
        string json = FeedbackApi.Message();
        JsonObject changed = JsonNode.Parse(json)!.AsObject();
        // Written by hand, since half a character cannot be written by a serializer.
        foreach ((string name, _) in changed.Where(field => change.Contains($"\"{field.Key}\"", StringComparison.Ordinal)).ToList())
        {
            changed.Remove(name);
        }

        string body = changed.ToJsonString()[..^1] + "," + change[1..];

        Assert.True((HttpStatusCode.BadRequest, "badRequest") == await api.SendAsync(body), what);
        Assert.Empty(api.Mail.Letters);
    }

    [Fact]
    public async Task Too_much_text_and_too_large_a_picture_are_refused_and_the_most_the_form_takes_goes()
    {
        await using var api = new FeedbackApi();
        byte[] largest = new byte[FeedbackMessage.MaxScreenshotBytes];
        s_jpeg.CopyTo(largest, 0);

        Assert.Equal((HttpStatusCode.BadRequest, "badRequest"), await api.SendAsync(FeedbackApi.Message(message => message["text"] = new string('ы', FeedbackMessage.MaxTextChars + 1))));
        Assert.Equal((HttpStatusCode.BadRequest, "badRequest"), await api.SendAsync(FeedbackApi.Message(message => message["piece"] = new string('ы', FeedbackMessage.MaxLineChars + 1))));
        Assert.Equal((HttpStatusCode.BadRequest, "badRequest"), await api.SendAsync(FeedbackApi.Message(message => message["screenshot"] = Convert.ToBase64String([.. largest, 0]))));
        Assert.Equal((HttpStatusCode.RequestEntityTooLarge, "tooLarge"), await api.SendAsync(new string(' ', FeedbackMessage.MaxBytes + 1)));
        Assert.Empty(api.Mail.Letters);

        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(FeedbackApi.Message(message =>
        {
            message["text"] = new string('ы', FeedbackMessage.MaxTextChars);
            message["screenshot"] = Convert.ToBase64String(largest);
        }))).Status);
    }

    [Fact]
    public async Task A_letter_the_mail_server_did_not_take_is_not_called_sent_and_the_next_try_sends_it()
    {
        await using var api = new FeedbackApi();
        string message = FeedbackApi.Message();

        api.Mail.Broken = true;
        Assert.Equal((HttpStatusCode.BadGateway, "mail"), await api.SendAsync(message));
        api.Mail.Broken = false;
        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(message)).Status);
        Assert.Single(api.Mail.Letters);
    }

    [Fact]
    public async Task The_same_message_sent_again_is_one_letter_even_while_the_first_is_on_its_way()
    {
        await using var api = new FeedbackApi();
        string message = FeedbackApi.Message();
        api.Mail.Hold = new TaskCompletionSource();

        Task<(HttpStatusCode Status, string? Code)>[] sent = [api.SendAsync(message), api.SendAsync(message)];
        api.Mail.Hold.SetResult();
        await Task.WhenAll(sent);
        Assert.Equal(HttpStatusCode.Accepted, (await api.SendAsync(message)).Status);

        Assert.All(sent, answer => Assert.Equal(HttpStatusCode.Accepted, answer.Result.Status));
        Assert.Single(api.Mail.Letters);

        // The same words written anew are another letter, and so are changed words, whatever id the app gave them.
        await api.SendAsync(FeedbackApi.Message());
        await api.SendAsync(message.Replace("iPadOS", "iOS", StringComparison.Ordinal));
        Assert.Equal(3, api.Mail.Letters.Select(letter => letter.MessageId).Distinct().Count());
    }

    [Fact]
    public async Task Without_a_mailbox_the_API_says_it_cannot_send()
    {
        await using var api = new FeedbackApi(mailbox: null);

        Assert.Equal((HttpStatusCode.ServiceUnavailable, "notConfigured"), await api.SendAsync(FeedbackApi.Message()));
        Assert.Equal(HttpStatusCode.OK, (await api.CreateClient().GetAsync("/health")).StatusCode);
    }

    [Fact]
    public async Task A_page_in_a_browser_cannot_send_as_plain_text()
    {
        await using var api = new FeedbackApi();

        HttpResponseMessage response = await api.CreateClient().PostAsync("/feedback", new StringContent(FeedbackApi.Message(), Encoding.UTF8, "text/plain"));

        Assert.Equal(HttpStatusCode.UnsupportedMediaType, response.StatusCode);
        Assert.Empty(api.Mail.Letters);
    }

    [Fact]
    public async Task Neither_words_nor_addresses_are_logged()
    {
        await using var api = new FeedbackApi();
        string message = FeedbackApi.Message(message =>
        {
            message["text"] = "Секретные слова";
            message["email"] = "anna@example.com";
            message["piece"] = "Тайный вальс";
        });

        await api.SendAsync(message, "203.0.113.7:4711");
        api.Mail.Broken = true;
        await api.SendAsync(FeedbackApi.Message(message => message["email"] = "anna@example.com"), "203.0.113.7:4711");

        Assert.Contains(api.Log, line => line.StartsWith("Feedback: Question, 15 characters", StringComparison.Ordinal));
        Assert.Contains(api.Log, line => line.Contains("not sent", StringComparison.Ordinal));
        string[] secrets = ["Секретные", "anna@", "Тайный", "203.0.113.7", FakeMail.Refusal];
        Assert.DoesNotContain(api.Log, line => secrets.Any(secret => line.Contains(secret, StringComparison.Ordinal)));
    }

    private static string Words(MimeMessage letter) => letter.TextBody!.ReplaceLineEndings("\n");

    private static string ContractPath([CallerFilePath] string source = "") =>
        Path.Combine(Path.GetDirectoryName(source)!, "..", "..", "..", "contracts", "feedback-message.json");
}