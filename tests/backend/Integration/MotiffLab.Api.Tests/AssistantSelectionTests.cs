using System.Net;
using System.Net.Http.Headers;
using System.Runtime.CompilerServices;
using System.Text;
using System.Text.Json;

using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;

using MotiffLab.Api.Assistant;
using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.Api.Tests;

/// <summary>
/// The 0.6 bug "the assistant answers but does not see the selected bars" (#582 item 1), traced end to end: the selection
/// on the device, the context music-core makes of it, the turn's body, the relay, and the request the model's provider
/// receives (the Azure OpenAI adapter, as on the dev environment). The selected bars' notes and facts must stand in the
/// model's input next to the question about them, also when the conversation asked about other bars or the whole piece first.
/// </summary>
public sealed class AssistantSelectionTests(AssistantSelectionTests.WithAzure api) : IClassFixture<AssistantSelectionTests.WithAzure>
{
    /// <summary>Four bars of 3/4, a melody over a bass.</summary>
    private static ImportedPiece Piece()
    {
        static string N(string step, int octave, int duration, int staff) =>
            $"<note><pitch><step>{step}</step><octave>{octave}</octave></pitch><duration>{duration}</duration><staff>{staff}</staff></note>";
        const string Back = "<backup><duration>6</duration></backup>";
        const string Head = "<attributes><divisions>2</divisions><key><fifths>0</fifths></key><staves>2</staves><time><beats>3</beats><beat-type>4</beat-type></time></attributes>";
        string xml = "<score-partwise><part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list><part id=\"P1\">"
            + $"<measure number=\"1\">{Head}{N("E", 5, 2, 1)}{N("D", 5, 2, 1)}{N("C", 5, 2, 1)}{Back}{N("C", 3, 6, 2)}</measure>"
            + $"<measure number=\"2\">{N("D", 5, 2, 1)}{N("E", 5, 2, 1)}{N("F", 5, 2, 1)}{Back}{N("G", 2, 6, 2)}</measure>"
            + $"<measure number=\"3\">{N("G", 5, 2, 1)}{N("A", 5, 2, 1)}{N("B", 5, 2, 1)}{Back}{N("G", 2, 6, 2)}</measure>"
            + $"<measure number=\"4\">{N("C", 6, 6, 1)}{Back}{N("C", 3, 6, 2)}</measure></part></score-partwise>";
        return PieceImporter.Import("score.musicxml", Encoding.UTF8.GetBytes(xml)).Piece!;
    }

    [Fact]
    public async Task The_selected_bars_notes_and_facts_reach_the_models_input_beside_the_question()
    {
        (AssistantPiece piece, TurnRequest turn) = SelectedTurn();
        await AskAsync(turn.ToJson());

        // The context stands just before the question it belongs to, after the earlier one, and says which bars were selected.
        JsonElement given = ContextBeside("What happens here?", "What is the form?", "The player selected bars 3-4 in the score");

        // Every note of bars 3-4, by address and pitch, and every fact of theirs, by id.
        string[] addresses = [.. piece.Notes.Select(note => piece.Addresses.AddressOf(note.Id)!.Value).Where(static address => address.Bar is 3 or 4).Select(static address => address.ToString())];
        Assert.Equal(6, addresses.Length);
        Assert.Equal(addresses.Order(StringComparer.Ordinal), ModelTurns.Part(given, "place.notes").Select(static note => note.GetProperty("address").GetString()!).Order(StringComparer.Ordinal));
        Assert.Contains(ModelTurns.Part(given, "place.notes"), static note => note.GetProperty("pitch").GetString() == "C6");
        string[] ids = [.. ModelTurns.Part(AssistantContext.OfRange(piece, 3, 4), "place.facts").Select(static fact => fact.GetProperty("id").GetString()!)];
        Assert.NotEmpty(ids);
        Assert.Equal(ids, ModelTurns.Part(given, "place.facts").Select(static fact => fact.GetProperty("id").GetString()!));
        Assert.Contains("never ask which bars are meant", api.Provider.Body.GetProperty("instructions").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public async Task Several_places_stand_beside_the_question_with_all_their_notes()
    {
        (AssistantPiece piece, _) = SelectedTurn();
        JsonElement context = AssistantContext.OfPlaces(piece, [piece.Meter.GetBar(1).Span, piece.Meter.GetBar(3).Span])!.Value;

        await AskAsync(AssistantSession.Start().Ask("How do these places differ?").Request("en", context).ToJson());

        string seen = Beside("How do these places differ?");
        Assert.StartsWith("The player attached 2 places, bar 1, bar 3, and the next question is about all of them", seen, StringComparison.Ordinal);
        Assert.Contains("E5@0:1/4", seen, StringComparison.Ordinal);
        Assert.Contains("G5@0:1/4", seen, StringComparison.Ordinal);
    }

    [Fact]
    public async Task The_whole_piece_is_named_as_such_with_all_its_notes()
    {
        (AssistantPiece piece, _) = SelectedTurn();

        await AskAsync(AssistantSession.Start().Ask("How is it made?").Request("en", AssistantContext.OfPiece(piece)).ToJson());

        Assert.StartsWith("The next question is about the whole piece: all its notes in attached.notes", Beside("How is it made?"), StringComparison.Ordinal);
    }

    /// <summary>The app installed before 1.33 keeps being answered by the server released ahead of it (issue 1450): turns written by the code of the tag v1.31.</summary>
    [Theory]
    [InlineData("place-1.31.json", "Why is it calm?", "The player selected bars 1-2 in the score, and the next question is about them (\"here\", \"this\", \"these bars\" mean them): place.notes")]
    [InlineData("piece-1.31.json", "How is it built?", "The next question is about the whole piece: piece.facts")]
    public async Task A_turn_of_the_app_before_is_answered_as_before(string file, string question, string about)
    {
        await AskAsync(await File.ReadAllBytesAsync(TurnPath(file)));

        Assert.StartsWith(about, Beside(question), StringComparison.Ordinal);
    }

    private static string TurnPath(string file, [CallerFilePath] string source = "") =>
        Path.Combine(Path.GetDirectoryName(source)!, "..", "..", "..", "contracts", "assistant-turns", file);

    private async Task AskAsync(byte[] turn)
    {
        HttpResponseMessage response = await Client().PostAsync("/assistant/turn", new ByteArrayContent(turn) { Headers = { ContentType = new MediaTypeHeaderValue("application/json") } });
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    /// <summary>
    /// The turn the device sends: the assistant opened with nothing selected and asked about the whole piece, then the
    /// player selected bars 3-4 on the score, mid-bar to mid-bar, with the assistant still open, and asked about them.
    /// </summary>
    private static (AssistantPiece Piece, TurnRequest Turn) SelectedTurn()
    {
        ImportedPiece imported = Piece();
        var piece = new AssistantPiece(imported, imported.Notes, []);

        AssistantSession session = AssistantSession.Start().Ask("What is the form?").Answered("One phrase [[x]].");

        var selection = TickSpan.FromBounds(new Tick(imported.Meter.GetBar(3).Span.Onset.Value + 240), new Tick(imported.Meter.GetBar(4).Span.End.Value - 240));
        return (piece, session.Ask("What happens here?").Request("en", AssistantContext.OfPlaces(piece, [selection])!.Value));
    }

    /// <summary>
    /// The context as the provider received it: the input item just before <paramref name="question"/>, after the earlier
    /// question, starting with <paramref name="about"/>; the JSON music-core wrote.
    /// </summary>
    private JsonElement ContextBeside(string question, string earlier, string about)
    {
        string[] texts = Texts();
        Assert.True(Array.LastIndexOf(texts, question) > Array.IndexOf(texts, earlier));
        string seen = Beside(question);
        Assert.StartsWith(about, seen, StringComparison.Ordinal);
        JsonElement given = JsonDocument.Parse(seen[(seen.IndexOf('\n', StringComparison.Ordinal) + 1)..]).RootElement.Clone();
        Assert.Equal(3, given.GetProperty("question").GetProperty("bars").GetProperty("from").GetInt32());
        Assert.Equal(4, given.GetProperty("question").GetProperty("bars").GetProperty("to").GetInt32());
        return given;
    }

    /// <summary>What the model was told just before <paramref name="question"/>.</summary>
    private string Beside(string question)
    {
        string[] texts = Texts();
        return texts[Array.LastIndexOf(texts, question) - 1];
    }

    private string[] Texts() =>
        [.. api.Provider.Body.GetProperty("input").EnumerateArray().Select(static item => item.TryGetProperty("content", out JsonElement content) ? content[0].GetProperty("text").GetString()! : "")];

    private HttpClient Client()
    {
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token("allowed-sel", "Projects.ReadWrite", ["Pro"]));
        return client;
    }

    /// <summary>The API with the Azure OpenAI adapter of the dev environment, its provider played by a fake that keeps the request.</summary>
    public sealed class WithAzure : ProjectApiTests.Api
    {
        private const string Reply = """
            {"id": "resp_1", "object": "response", "created_at": 1763200000, "status": "completed", "model": "gpt-5-mini",
             "output": [{"type": "message", "id": "msg_1", "role": "assistant", "status": "completed",
                         "content": [{"type": "output_text", "text": "It climbs to C6.", "annotations": []}]}],
             "usage": {"input_tokens": 12, "input_tokens_details": {"cached_tokens": 0},
                       "output_tokens": 7, "output_tokens_details": {"reasoning_tokens": 0}, "total_tokens": 19}}
            """;

        internal FakeProvider Provider { get; } = new(Reply);

        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            base.ConfigureWebHost(builder);
            builder.UseSetting("Assistant:Allowed", "allowed-sel");
            var settings = new Dictionary<string, string?>
            {
                ["Assistant:Provider"] = "azure-openai",
                ["Assistant:Key"] = "azure-key",
                ["Assistant:Endpoint"] = "motifflab-ai",
                ["Assistant:Model"] = "gpt-5-mini",
            };
            AssistantModelChoice model = AssistantModels.Create(new ConfigurationBuilder().AddInMemoryCollection(settings).Build(), NullLogger.Instance, Provider);
            builder.ConfigureTestServices(services => services.AddSingleton(model));
        }
    }
}