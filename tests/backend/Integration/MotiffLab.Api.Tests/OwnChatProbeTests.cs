using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text.Json;

using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;

namespace MotiffLab.Api.Tests;

/// <summary>The probe of «Свой чат» as a chat reaches it, over MCP: the chat only suggests a note, and only the code its card gets saves it.</summary>
public sealed class OwnChatProbeTests : IDisposable
{
    private const string Card = "ui://motiff-lab/note-card.html";

    private const string Probe = "/own-chat-probe/the-word";

    // Its notes are the server's, so each test has a server of its own.
    private readonly TestResetTests.DevelopApi _server = new();
    private readonly WebApplicationFactory<Program> _develop;

    public OwnChatProbeTests() => _develop = WithWord(_server);

    public void Dispose()
    {
        _develop.Dispose();
        _server.Dispose();
    }

    [Fact]
    public async Task On_the_players_api_there_is_no_probe()
    {
        using var main = new TestResetTests.MainApi();
        using WebApplicationFactory<Program> worded = WithWord(main);
        HttpClient client = worded.CreateClient();
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Probe, new { })).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"{Probe}/log")).StatusCode);
    }

    [Fact]
    public async Task Without_its_word_the_probe_is_not_found()
    {
        const string path = "/own-chat-probe/another-word";
        HttpClient client = _develop.CreateClient();
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(path, new { })).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"{path}/log")).StatusCode);
    }

    [Fact]
    public async Task The_buttons_tools_are_the_cards_alone_and_the_card_is_served_as_an_app()
    {
        JsonElement tools = (await Ask("tools/list", new { })).GetProperty("tools");
        Dictionary<string, string?> seenBy = tools.EnumerateArray().ToDictionary(
            static tool => tool.GetProperty("name").GetString()!,
            static tool => tool.TryGetProperty("_meta", out JsonElement meta) ? meta.GetProperty("ui").GetProperty("visibility")[0].GetString() : null);
        Assert.Equal(["card_shown", "dismiss_note", "save_note"], seenBy.Where(static tool => tool.Value == "app").Select(static tool => tool.Key).Order());
        Assert.Equal(["suggest_note"], seenBy.Where(static tool => tool.Value == "model").Select(static tool => tool.Key));

        JsonElement page = (await Ask("resources/read", new { uri = Card })).GetProperty("contents")[0];
        Assert.Equal("text/html;profile=mcp-app", page.GetProperty("mimeType").GetString());
        Assert.StartsWith("<!doctype html>", page.GetProperty("text").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public async Task A_suggested_note_is_in_the_piece_only_once_its_card_saved_it_and_once()
    {
        JsonElement suggested = await Call("suggest_note", new { text = "Бас держит ми.", phrase = 2 });
        string code = Code(suggested);
        Assert.DoesNotContain(code, suggested.GetProperty("content").GetRawText() + suggested.GetProperty("structuredContent").GetRawText(), StringComparison.Ordinal);
        Assert.Equal("unknown", State(await Call("save_note", new { code = "0123" })));
        Assert.Equal("Заметок в пьесе нет.", await Notes());

        Assert.Equal("saved", State(await Call("save_note", new { code })));
        Assert.Equal("saved", State(await Call("save_note", new { code })));
        Assert.Equal("saved", State(await Call("dismiss_note", new { code })));
        Assert.Equal("Фраза 2, такты 5–8: Бас держит ми.", await Notes());
    }

    [Fact]
    public async Task A_note_changed_or_dismissed_can_no_longer_be_saved()
    {
        string first = Code(await Call("suggest_note", new { text = "Первая" }));
        string second = Code(await Call("suggest_note", new { text = "Исправленная" }));
        Assert.Equal("replaced", State(await Call("save_note", new { code = first })));
        Assert.Equal("dismissed", State(await Call("dismiss_note", new { code = second })));
        Assert.Equal("dismissed", State(await Call("save_note", new { code = second })));
        Assert.Equal("Заметок в пьесе нет.", await Notes());
    }

    [Fact]
    public async Task The_log_tells_of_a_code_the_chat_has_seen_and_never_a_notes_words()
    {
        string code = Code(await Call("suggest_note", new { text = "Тайные слова" }));
        await Call("suggest_note", new { text = $"Код {code}" });
        Assert.True((await Call("suggest_note", new { text = "Нет такой фразы", phrase = 9 })).GetProperty("isError").GetBoolean());

        string log = await _develop.CreateClient().GetStringAsync($"{Probe}/log");
        Assert.DoesNotContain("Тайные", JsonDocument.Parse(log).RootElement.ToString(), StringComparison.Ordinal);
        Assert.DoesNotContain(code, log, StringComparison.Ordinal);
        Assert.Equal([false, true, false], JsonDocument.Parse(log).RootElement.EnumerateArray().Select(static call => call.GetProperty("codeLeaked").GetBoolean()));
    }

    private static WebApplicationFactory<Program> WithWord(WebApplicationFactory<Program> server) =>
        server.WithWebHostBuilder(static web => web.UseSetting("OwnChatProbe:WordHash", Convert.ToHexString(SHA256.HashData("the-word"u8))));

    private static string Code(JsonElement suggested) => suggested.GetProperty("_meta").GetProperty("code").GetString()!;

    private static string State(JsonElement answer) => answer.GetProperty("structuredContent").GetProperty("state").GetString()!;

    private async Task<string> Notes() => (await Call("read_notes", new { })).GetProperty("content")[0].GetProperty("text").GetString()!;

    private Task<JsonElement> Call(string name, object arguments) => Ask("tools/call", new { name, arguments });

    private async Task<JsonElement> Ask(string method, object parameters)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, Probe)
        {
            Content = JsonContent.Create(new { jsonrpc = "2.0", id = 1, method, @params = parameters }),
        };
        request.Headers.Add("Accept", "application/json, text/event-stream");
        request.Headers.Add("MCP-Protocol-Version", "2025-11-25");
        HttpResponseMessage response = await _develop.CreateClient().SendAsync(request);
        string body = await response.Content.ReadAsStringAsync();
        Assert.True(response.IsSuccessStatusCode, body);
        string line = body.Split('\n').FirstOrDefault(static line => line.StartsWith("data: ", StringComparison.Ordinal))?[6..] ?? body;
        return JsonDocument.Parse(line).RootElement.GetProperty("result").Clone();
    }
}