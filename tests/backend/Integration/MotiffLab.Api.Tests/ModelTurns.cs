using System.Net;
using System.Text;
using System.Text.Json;

using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Tests;

/// <summary>What the model adapters' tests share: a turn with a refused tool call in its history, and the model the settings give.</summary>
internal static class ModelTurns
{
    private static readonly JsonElement s_context = Json(Context("""{"id": "chord.6.1", "text": "Am, bar 6, beat 1"}"""));

    public static JsonElement Json(string json) => JsonDocument.Parse(json).RootElement.Clone();

    /// <summary>A context whose app layer holds these facts (JSON objects) and nothing else.</summary>
    public static string Context(string facts) => $$"""
        {"version": 3, "question": {"about": "piece"}, "title": null, "composer": null, "bars": {"from": 1, "to": 40, "beats": [{"fromBar": 1, "beats": 3}]},
         "layers": {"notes": [], "app": [{"part": "piece.facts", "about": "", "state": "given", "items": [{{facts}}] }], "musician": [] } }
        """;

    /// <summary>The items of a context's part.</summary>
    public static JsonElement[] Part(JsonElement context, string name) =>
        [.. context.GetProperty("layers").EnumerateObject().SelectMany(static layer => layer.Value.EnumerateArray()).Single(part => part.GetProperty("part").GetString() == name).GetProperty("items").EnumerateArray()];

    /// <summary>A turn about the piece: the question, a call of harmony.chords and its refused result.</summary>
    public static ModelTurn Turn() => new("You are the assistant.", "en", Tools(), s_context, History());

    /// <summary>The model the settings give, its provider's requests answered by <paramref name="provider"/>.</summary>
    public static IAssistantModel? Model(Dictionary<string, string?> settings, HttpMessageHandler? provider = null) =>
        AssistantModels.Create(new ConfigurationBuilder().AddInMemoryCollection(settings).Build(), NullLogger.Instance, provider).Model;

    /// <summary>The model's next step for <paramref name="turn"/>, and the text it wrote.</summary>
    public static async Task<(ModelReply Reply, string Text)> StepAsync(this IAssistantModel model, ModelTurn? turn = null, CancellationToken cancel = default)
    {
        var text = new StringBuilder();
        ModelReply reply = await model.NextAsync(turn ?? Turn(), piece => { text.Append(piece); return ValueTask.CompletedTask; }, cancel);
        return (reply, text.ToString());
    }

    private static IReadOnlyList<TurnEntry> History() =>
    [
        TurnEntry.Question("Why does bar 6 sound so dark?"),
        TurnEntry.Called([new ToolCall("toolu_1", "harmony.chords", Json("""{"bars": {"from": 6, "to": 6}}"""))]),
        TurnEntry.Resulted([new ToolOutcome("toolu_1", "harmony.chords", Json("""{"tool": "harmony.chords", "ok": false, "refusal": "No bar 6."}"""))]),
    ];

    private static JsonElement Tools()
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            json.WriteStartObject();
            OfferedTools.WriteCatalogue(json, inDraft: false);
            json.WriteEndObject();
        }

        return Json(Encoding.UTF8.GetString(buffer.ToArray()));
    }
}

/// <summary>A provider that answers every request with one reply, an event stream (<see cref="ProviderStreams"/>) or an error's JSON, and keeps the last request.</summary>
internal sealed class FakeProvider(string reply, HttpStatusCode status = HttpStatusCode.OK) : HttpMessageHandler
{
    private readonly Dictionary<string, string> _headers = new(StringComparer.OrdinalIgnoreCase);

    public Uri? Uri { get; private set; }

    public JsonElement Body { get; private set; }

    public int Requests { get; private set; }

    public string Header(string name) => _headers.GetValueOrDefault(name, "");

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        Requests++;
        Uri = request.RequestUri;
        foreach ((string name, IEnumerable<string> values) in request.Headers)
        {
            _headers[name] = string.Join(",", values);
        }

        Body = ModelTurns.Json(await request.Content!.ReadAsStringAsync(cancellationToken));
        return new HttpResponseMessage(status) { Content = new StringContent(reply, Encoding.UTF8, status == HttpStatusCode.OK ? "text/event-stream" : "application/json") };
    }
}