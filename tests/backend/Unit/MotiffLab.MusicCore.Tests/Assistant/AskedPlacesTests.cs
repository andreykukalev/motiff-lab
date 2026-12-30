using System.Runtime.CompilerServices;
using System.Text.Json;

using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;
using static MotiffLab.MusicCore.Tests.Assistant.Contexts;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// A question about several places, a long one or the whole piece (issue 1450; decision record 0045, sections 2 and 4): each
/// place is as much as the others, all their notes go in one compact part, under the consent that names it, and an app of
/// before 1.33 with the earlier consent is answered as before.
/// </summary>
public class AskedPlacesTests
{
    private static AssistantPiece Worked() => QuestionPlacesTests.Worked(Words.Russian);

    private static TickSpan Bars(AssistantPiece piece, int from, int to) => TickSpan.FromBounds(piece.Meter.GetBar(from).Span.Onset, piece.Meter.GetBar(to).Span.End);

    private static JsonElement About(AssistantPiece piece, string? question = null, params (int From, int To)[] places) =>
        AssistantContext.OfPlaces(piece, [.. places.Select(place => Bars(piece, place.From, place.To))], question)!.Value;

    private static int[] AttachedBars(JsonElement context) => [.. Part(context, "attached.notes").Select(static bar => bar.GetProperty("bar").GetInt32())];

    [Fact]
    public void Several_places_go_equal_in_their_order_with_their_names_and_all_their_notes()
    {
        AssistantPiece piece = Worked();
        TickSpan phrase = piece.OwnPhrases.Phrases[0].Span;

        JsonElement context = AssistantContext.OfPlaces(piece, [Bars(piece, 17, 20), phrase, Bars(piece, 17, 20)])!.Value;

        JsonElement question = context.GetProperty("question");
        Assert.Equal("places", question.GetProperty("about").GetString());
        JsonElement[] places = [.. question.GetProperty("places").EnumerateArray()];
        Assert.Equal(["""{"from":17,"to":20}""", """{"from":0,"to":4}"""], places.Select(static place => place.GetProperty("bars").GetRawText()));
        Assert.Equal(("Фраза 1", "Вопрос"), (places[1].GetProperty("own").GetString(), places[1].GetProperty("name").GetString()));
        Assert.Equal([0, 1, 2, 3, 4, 17, 18, 19, 20], AttachedBars(context));
        Assert.Equal("none", PartOf(context, "place.notes").GetProperty("state").GetString());
        Assert.Null(AssistantContext.Refusal(context, AssistantConsent.Version));
    }

    [Fact]
    public void Every_note_of_the_whole_piece_goes_once_with_its_hand_onset_and_length()
    {
        AssistantPiece piece = Worked();
        JsonElement[] bars = Part(AssistantContext.OfPiece(piece), "attached.notes");

        Assert.Equal(piece.Notes.Count, bars.Sum(static bar => Hand(bar, "R").Length + Hand(bar, "L").Length));
        Assert.Equal(["E5@0:1/16", "D♯5@1/16:1/16", "E5@1/8:1/16", "B4@3/16:1/16", "D5@1/4:1/16", "C5@5/16:1/16"], Hand(bars[1], "R"));

        static string[] Hand(JsonElement bar, string hand) => bar.TryGetProperty(hand, out JsonElement notes) ? [.. notes.EnumerateArray().Select(static note => note.GetString()!)] : [];
    }

    [Fact]
    public void Places_that_share_bars_tell_their_notes_once() =>
        Assert.Equal([5, 6, 7, 8, 9], AttachedBars(About(Worked(), null, (5, 8), (7, 9))));

    [Fact]
    public void One_place_longer_than_32_bars_goes_whole_in_the_compact_form()
    {
        JsonElement context = About(Worked(), null, (1, 40));

        Assert.Equal("place", context.GetProperty("question").GetProperty("about").GetString());
        Assert.Equal(Enumerable.Range(1, 40), AttachedBars(context));
        Assert.Equal("given", PartOf(context, "place.facts").GetProperty("state").GetString());
    }

    [Fact]
    public void The_facts_of_all_the_places_go_and_share_no_id()
    {
        string[] ids = [.. ContextFacts.Of(About(Worked(), null, (1, 4), (17, 20), (1, 40))).Select(static fact => ContextFacts.Id(fact)!)];

        Assert.Contains(ids, static id => id.StartsWith("1-4.", StringComparison.Ordinal));
        Assert.Contains(ids, static id => id.StartsWith("17-20.", StringComparison.Ordinal));
        Assert.Equal(ids.Length, ids.Distinct().Count());
    }

    [Theory]
    [InlineData(17, 18, true)]
    [InlineData(5, 6, true)]
    [InlineData(9, 10, false)]
    public void A_tool_reads_any_of_the_places_and_nothing_between_them(int from, int to, bool runs)
    {
        AssistantPiece piece = Worked();
        _ = About(piece, null, (5, 8), (17, 20));

        Assert.Equal(runs, Answer(piece, "notes.list", $$"""{"bars": {"from": {{from}}, "to": {{to}}}, "hand": "both"}""").GetProperty("ok").GetBoolean());
    }

    [Fact]
    public void A_place_named_in_the_words_goes_beside_the_places_attached()
    {
        JsonElement context = About(Worked(), "Чем они отличаются от тактов 30–31 и 18?", (5, 8), (17, 20));

        Assert.Equal("""{"from":30,"to":31}""", Assert.Single(Part(context, "question.notes")).GetProperty("bars").GetRawText());
        Assert.Equal([5, 6, 7, 8, 17, 18, 19, 20], AttachedBars(context));
    }

    /// <summary>
    /// The turns 1.31 sends (tests/contracts/assistant-turns, written by the code of its tag): the consent 2.0 and the context's
    /// version 3. The server answers them until the newer build is on every iPad.
    /// </summary>
    [Theory]
    [InlineData("place-1.31.json")]
    [InlineData("piece-1.31.json")]
    public void A_turn_of_the_app_before_is_taken_under_the_consent_it_has(string file)
    {
        string turn = File.ReadAllText(TurnPath(file));

        Assert.NotNull(TurnRequest.Read(Json(turn), out string? refusal));
        Assert.Null(refusal);

        // The earlier list never named the notes of several places or of the whole piece: a context with them needs the new one.
        string more = turn.Replace("\"part\":\"question.notes\"", "\"part\":\"attached.notes\"", StringComparison.Ordinal);
        Assert.NotEqual(turn, more);
        Assert.Null(TurnRequest.Read(Json(more), out refusal));
        Assert.Contains("attached.notes", refusal, StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("2.0", false)]
    [InlineData("2.1", true)]
    public void The_whole_piece_is_taken_only_under_the_consent_that_names_it(string consent, bool taken)
    {
        string turn = System.Text.Encoding.UTF8.GetString(AssistantSession.Start().Ask("Как она построена?").Request("ru", AssistantContext.OfPiece(Worked())).ToJson());

        Assert.Equal(taken, TurnRequest.Read(Json(turn.Replace("\"version\":\"2.1\"", $"\"version\":\"{consent}\"", StringComparison.Ordinal)), out _) is not null);
    }

    /// <summary>The whole of Für Elise with a full conversation before it stands well within what a turn may hold.</summary>
    [Fact]
    public void The_whole_of_a_piece_fits_a_turn()
    {
        byte[] turn = AssistantSession.Start().Ask("Как она построена?").Request("ru", AssistantContext.OfPiece(Worked())).ToJson();

        Assert.InRange(turn.Length, 1, TurnRequest.MaxBytes / 4);
    }

    private static string TurnPath(string file, [CallerFilePath] string source = "") =>
        Path.Combine(Path.GetDirectoryName(source)!, "..", "..", "..", "..", "contracts", "assistant-turns", file);
}