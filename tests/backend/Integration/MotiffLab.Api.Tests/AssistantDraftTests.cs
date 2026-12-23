using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Facade;

namespace MotiffLab.Api.Tests;

/// <summary>
/// The assistant in a draft (decision records 0034, section 6, and 0045, section 6): the relay serves a question about a
/// draft's place with the same instructions as any other and the draft's own tools, and the turn the device sends for a
/// place holds the notes of its base and of the variant built from, never a file's name.
/// </summary>
public sealed class AssistantDraftTests(AssistantApiTests.WithModel api) : IClassFixture<AssistantApiTests.WithModel>
{
    /// <summary>The context of the draft's place made by music-core as the iPad asks for it: Für Elise, a place of bars 1 to <paramref name="last"/> and the bars after them as its variant.</summary>
    private static JsonElement PlaceContext(int last = 4)
    {
        var facade = new MusicCoreFacade();
        byte[] data = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "CheckQuestions", "FurElise.musicxml"));
        int piece = JsonDocument.Parse(facade.Open("FurElise.musicxml", data, """{"language": "en"}""")).RootElement.GetProperty("piece").GetInt32();
        string[] calls =
        [
            facade.Call(piece, "drafts.add", $$"""{"device": "ipad", "here": [], "bars": {"first": 1, "last": {{last}}}, "now": "2026-11-20T10:00:00Z"}"""),
            facade.Call(piece, "drafts.add", $$"""{"device": "ipad", "here": [], "bars": {"first": {{last + 1}}, "last": {{2 * last}}}, "draft": "d_0001", "drop": "variant", "place": "pl_0001", "now": "2026-11-20T10:05:00Z"}"""),
        ];
        Assert.All(calls, static answer => Assert.DoesNotContain("\"error\"", answer, StringComparison.Ordinal));
        return JsonDocument.Parse(facade.Call(piece, "drafts.context", """{"draft": "d_0001", "place": "pl_0001"}""")).RootElement.GetProperty("context").Clone();
    }

    private static TurnRequest Turn(string question, JsonElement context) =>
        AssistantSession.Start().Ask(question).Request("en", context);

    private static TurnRequest WithHistory(JsonElement context, string history) =>
        TurnRequest.Read(JsonDocument.Parse($$"""{"version": 2, "consent": {"version": "2.0", "provider": null}, "language": "en", "context": {{context.GetRawText()}}, "history": [{{history}}]}""").RootElement, out _)!;

    private HttpClient Client(string player)
    {
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token(player, "Projects.ReadWrite", ["Pro"]));
        return client;
    }

    private static async Task<JsonElement> PostAsync(HttpClient client, TurnRequest turn)
    {
        HttpResponseMessage response = await client.PostAsync("/assistant/turn", new ByteArrayContent(turn.ToJson()) { Headers = { ContentType = new MediaTypeHeaderValue("application/json") } });
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        return JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.Clone();
    }

    private static JsonElement Arguments(string json) => JsonDocument.Parse(json).RootElement.Clone();

    [Fact]
    public async Task A_question_in_a_drafts_place_is_offered_the_drafts_tools_and_stands_beside_the_place()
    {
        const string asked = "What differs in this place?";
        api.Model.Script(asked, new ModelReply([], "The variant is another source: [[source.variant]].\n\n{notes}"));
        JsonElement answer = await PostAsync(Client("allowed-d1"), Turn(asked, PlaceContext()));

        Assert.Equal("answer", answer.GetProperty("kind").GetString());
        ModelTurn seen = api.Model.Seen(asked);
        Assert.Equal(OfferedTools.Of(inDraft: true).Select(static tool => tool.Name), seen.Tools.GetProperty("tools").EnumerateArray().Select(static tool => tool.GetProperty("name").GetString()));
        Assert.Equal(AssistantPrompts.For("en"), seen.Instructions);
        Assert.StartsWith("The player is assembling a draft, and the next question is about one place of it", seen.ContextText, StringComparison.Ordinal);
    }

    [Fact]
    public async Task A_take_is_proposed_through_the_device_and_what_is_said_of_it_needs_no_source()
    {
        HttpClient client = Client("allowed-d4");
        JsonElement context = PlaceContext();
        const string asked = "Assemble place 1 as on the recording, without improvisation.";
        JsonElement take = Arguments("""{"techniques": [1], "bar": null}""");
        api.Model.Script(asked, new ModelReply([new ToolCall("c1", "place.take", take)], null));
        JsonElement called = await PostAsync(client, Turn(asked, context));
        Assert.Equal("toolCalls", called.GetProperty("kind").GetString());
        Assert.Equal("place.take", called.GetProperty("entry").GetProperty("calls")[0].GetProperty("name").GetString());

        api.Model.Script(asked, new ModelReply([], "I asked to take technique 1."));
        string history = $$$"""
            {"kind": "question", "text": "{{{asked}}}"},
            {"kind": "toolCalls", "calls": [{"id": "c1", "name": "place.take", "arguments": {{{take.GetRawText()}}}}]},
            {"kind": "toolResults", "results": [{"id": "c1", "name": "place.take", "content": {"tool": "place.take", "kind": "proposeDraft", "ok": true, "drafts": [{"tool": "place.take", "applied": false}]}}]}
            """;
        JsonElement answered = await PostAsync(client, WithHistory(context, history));

        Assert.Equal("I asked to take technique 1.\n\n{plain}", answered.GetProperty("text").GetString());
        Assert.Empty(answered.GetProperty("answer").GetProperty("sources").EnumerateArray());
    }

    [Fact]
    public void A_place_of_32_bars_with_a_variant_of_32_fits_one_turn_and_names_no_file()
    {
        JsonElement context = PlaceContext(last: 32);
        Assert.Equal(32, ModelTurns.Part(context, "place.facts").First(static fact => fact.GetProperty("id").GetString() == "place").GetProperty("bars").GetProperty("to").GetInt32());
        Assert.True(ModelTurns.Part(context, "draft.notes").Length > 0);

        byte[] turn = Turn("Assemble this place.", context).ToJson();
        // About 60 KB for 536 notes: a quarter of the turn is left for the conversation and the tools' results.
        Assert.True(turn.Length < TurnRequest.MaxBytes * 3 / 4, $"{turn.Length} bytes");
        string text = Encoding.UTF8.GetString(turn);
        Assert.DoesNotContain("musicxml", text, StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>A part or a tool the instructions name wrongly is one the model looks for in vain.</summary>
    [Fact]
    public void Every_part_and_tool_the_instructions_name_exists()
    {
        IEnumerable<string> parts = PlaceContext().GetProperty("layers").EnumerateObject().SelectMany(static layer => layer.Value.EnumerateArray()).Select(static part => part.GetProperty("part").GetString()!);
        HashSet<string> known = [.. parts, .. OfferedTools.Of(inDraft: false).Concat(OfferedTools.Of(inDraft: true)).Select(static tool => tool.Name)];

        string[] named = [.. Regex.Matches(Regex.Replace(AssistantPrompts.For("en"), @"\[\[.*?\]\]", ""), @"\b[a-z]+\.[a-z]+\b").Select(static match => match.Value).Distinct()];

        Assert.Contains("question.notes", named);
        Assert.All(named, name => Assert.Contains(name, known));
    }
}