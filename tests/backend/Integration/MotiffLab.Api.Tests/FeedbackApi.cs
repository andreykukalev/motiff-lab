using System.Collections.Concurrent;
using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

using MimeKit;

using MotiffLab.Api.Feedback;

namespace MotiffLab.Api.Tests;

/// <summary>The API with a support mailbox, the tests' mail server and its log.</summary>
internal sealed class FeedbackApi(string? mailbox = "support@motiff.example") : WebApplicationFactory<Program>
{
    public FakeMail Mail { get; } = new();

    public ConcurrentQueue<string> Log { get; } = new();

    /// <summary>Sends the body from an address, as Azure's front end passes it on; the answer's status and code.</summary>
    public async Task<(HttpStatusCode Status, string? Code)> SendAsync(string body, string from = "192.0.2.1:50000")
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "/feedback") { Content = new StringContent(body, Encoding.UTF8, "application/json") };
        request.Headers.Add("X-Forwarded-For", from);
        HttpResponseMessage response = await CreateClient().SendAsync(request);
        string answer = await response.Content.ReadAsStringAsync();
        return (response.StatusCode, answer.Length == 0 ? null : JsonDocument.Parse(answer).RootElement.GetProperty("code").GetString());
    }

    /// <summary>A message as the app sends it from Settings, with an id of its own, changed by the test.</summary>
    public static string Message(Action<JsonObject>? change = null)
    {
        var message = new JsonObject
        {
            ["id"] = Guid.NewGuid().ToString(),
            ["topic"] = "question",
            ["text"] = "Можно ли печатать ноты?",
            ["app"] = "Motiff Lab 1.39",
            ["system"] = "iPadOS 26.2",
            ["device"] = "iPad Pro 11″",
            ["language"] = "русский",
            ["screen"] = "Ассистент",
        };
        change?.Invoke(message);
        return message.ToJsonString();
    }

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        // As ASPNETCORE_FORWARDEDHEADERS_ENABLED sets it in infra/*.bicep.
        builder.UseSetting("ForwardedHeaders_Enabled", "true");
        if (mailbox is not null)
        {
            builder.UseSetting("Feedback:To", mailbox);
            builder.UseSetting("Feedback:Host", "mail.motiff.example");
            builder.UseSetting("Feedback:Password", "secret");
        }

        builder.ConfigureLogging(logging => logging.AddProvider(new ListLogger(Log)));
        builder.ConfigureTestServices(services => services.AddSingleton<IFeedbackMail>(Mail));
    }
}

/// <summary>A mail server that keeps each letter as it would travel, or refuses it.</summary>
internal sealed class FakeMail : IFeedbackMail
{
    public const string Refusal = "no such mailbox support@motiff.example";

    private readonly ConcurrentQueue<MimeMessage> _letters = new();

    public IReadOnlyCollection<MimeMessage> Letters => _letters;

    public bool Broken { get; set; }

    /// <summary>Keeps the server busy until it is set.</summary>
    public TaskCompletionSource? Hold { get; set; }

    public async Task SendAsync(MimeMessage letter, CancellationToken cancel)
    {
        if (Hold is { } hold)
        {
            await hold.Task.WaitAsync(cancel);
        }

        if (Broken)
        {
            throw new IOException(Refusal);
        }

        using var travelled = new MemoryStream();
        await letter.WriteToAsync(travelled, cancel);
        travelled.Position = 0;
        _letters.Enqueue(await MimeMessage.LoadAsync(travelled, cancel));
    }
}