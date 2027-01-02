using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The piano fingering through the facade (version 1.10, decision record 0039, contract 17, calls and fields added).</summary>
public class FingeringFacadeTests
{
    private static MusicCoreFacade Elise()
    {
        var facade = new MusicCoreFacade();
        byte[] data = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
        Assert.False(Json(facade.Open("FurElise.musicxml", data, """{"id": "p_fingers", "now": "2026-12-04T10:00:00Z"}""")).TryGetProperty("error", out _));
        return facade;
    }

    private static Dictionary<string, int> Fingers(JsonElement strategy) =>
        strategy.GetProperty("fingers").EnumerateArray().ToDictionary(static finger => finger.GetProperty("noteId").GetString()!, static finger => finger.GetProperty("finger").GetInt32());

    /// <summary>«Вся пьеса» of «Пальцы» (canvas IN-29): with nothing selected, and whatever is.</summary>
    [Fact]
    public void The_whole_piece_is_fingered_with_nothing_selected()
    {
        MusicCoreFacade facade = Elise();

        int all = Fingers(Call(facade, "fingering.suggest", """{"whole": true}""").GetProperty("strategies")[0]).Count;
        int bars = Fingers(Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 8}}""").GetProperty("strategies")[0]).Count;
        Call(facade, "select", """{"bars": {"first": 1, "last": 8}}""");

        Assert.True(all > bars, $"{all} notes of the piece, {bars} of bars 1 to 8");
        Assert.Equal(all, Fingers(Call(facade, "fingering.suggest", """{"whole": true}""").GetProperty("strategies")[0]).Count);
    }

    [Fact]
    public void A_passage_gets_each_strategy_that_differs_inferred_with_its_facts_in_both_languages()
    {
        MusicCoreFacade facade = Elise();

        JsonElement answer = Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 8}}""");

        Assert.Equal(("both", "medium"), (answer.GetProperty("hand").GetString(), answer.GetProperty("handSize").GetString()));
        Assert.Equal("Chosen by the app for a medium-sized hand.", answer.GetProperty("basis").GetString());
        JsonElement[] strategies = [.. answer.GetProperty("strategies").EnumerateArray()];
        Assert.InRange(strategies.Length, 1, 3);
        // «По фразам» stands on the musician's phrases: the example has none, so two ways are worked out.
        Assert.Equal(2, strategies.Sum(static strategy => 1 + strategy.GetProperty("same").GetArrayLength()));
        Assert.False(answer.GetProperty("ownPhrases").GetBoolean());
        foreach (JsonElement strategy in strategies)
        {
            JsonElement[] fingers = [.. strategy.GetProperty("fingers").EnumerateArray()];
            Assert.NotEmpty(fingers);
            Assert.All(fingers, static finger => Assert.Equal("inferred", finger.GetProperty("provenance").GetString()));
            Assert.All(fingers, static finger => Assert.InRange(finger.GetProperty("finger").GetInt32(), 1, 5));
            Assert.Contains(fingers, static finger => finger.GetProperty("hand").GetString() == "left");
            Assert.False(string.IsNullOrEmpty(strategy.GetProperty("summary").GetString()));
            // The screen's texts name no bar by the word; the screen reader's do (kit «Такты числами»).
            Assert.DoesNotContain("bar", strategy.GetProperty("summary").GetString(), StringComparison.Ordinal);
            Assert.Contains("bar", strategy.GetProperty("summarySpoken").GetString(), StringComparison.Ordinal);
            Assert.All(strategy.GetProperty("facts").EnumerateArray(), static fact =>
            {
                Assert.DoesNotContain("bar", fact.GetProperty("text").GetString(), StringComparison.Ordinal);
                Assert.Contains("bar", fact.GetProperty("spoken").GetString(), StringComparison.Ordinal);
            });
            Assert.All(strategy.GetProperty("facts").EnumerateArray(), static fact => Assert.StartsWith("fingering.", fact.GetProperty("id").GetString(), StringComparison.Ordinal));
        }

        for (int index = 1; index < strategies.Length; index++)
        {
            Assert.NotEqual(Fingers(strategies[0]), Fingers(strategies[index]));
        }

        Call(facade, "language", """{"language": "ru"}""");
        JsonElement russian = Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 8}, "strategy": "fewerShifts"}""");
        Assert.Equal("Подобрано приложением для руки среднего размера.", russian.GetProperty("basis").GetString());
        Assert.Equal(Fingers(strategies.Single(static strategy => strategy.GetProperty("strategy").GetString() == "fewerShifts" || strategy.GetProperty("same").EnumerateArray().Any(static same => same.GetString() == "fewerShifts"))), Fingers(russian.GetProperty("strategies")[0]));
    }

    [Fact]
    public void The_players_fingers_are_kept_in_one_step_and_fixed_in_the_next_suggestion_and_the_notation_writes_none()
    {
        MusicCoreFacade facade = Elise();
        JsonElement suggested = Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 2}, "hand": "right", "strategy": "positions"}""")
            .GetProperty("strategies")[0];
        Dictionary<string, int> fingers = Fingers(suggested);
        string first = fingers.Keys.First();
        int changed = fingers[first] == 5 ? 4 : fingers[first] + 1;

        JsonElement fixedAnswer = Call(facade, "fingering.suggest", $$"""{"bars": {"first": 1, "last": 2}, "hand": "right", "strategy": "positions", "fixed": [{"noteId": "{{first}}", "finger": {{changed}}}]}""");
        JsonElement mine = fixedAnswer.GetProperty("strategies")[0].GetProperty("fingers").EnumerateArray().First(finger => finger.GetProperty("noteId").GetString() == first);
        Assert.Equal((changed, true, "userEdited"), (mine.GetProperty("finger").GetInt32(), mine.GetProperty("own").GetBoolean(), mine.GetProperty("provenance").GetString()));

        string list = string.Join(", ", fingers.Select(static pair => $$"""{"noteId": "{{pair.Key}}", "finger": {{pair.Value}}}"""));
        JsonElement marks = Call(facade, "fingering.set", $$"""{"fingers": [{{list}}]}""");
        Assert.Equal(fingers.Count, marks.GetProperty("fingering").GetArrayLength());
        Assert.Equal(fingers.Count, Saved(facade).Marks.Fingering.Count);

        // The digits are the page's layer (2.0, decision record 0039's note of 22 December 2026): the notation writes none,
        // so setting or taking a finger never engraves the notes again.
        Assert.DoesNotContain("<fing", Call(facade, "notation", "{}").GetProperty("mei").GetString(), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("""{"bars": {"first": 1, "last": 2}, "hand": "middle"}""")]
    [InlineData("""{"bars": {"first": 1, "last": 2}, "strategy": "fastest"}""")]
    [InlineData("""{"bars": {"first": 1, "last": 2}, "handSize": "huge"}""")]
    [InlineData("""{"bars": {"first": 1, "last": 2}, "semitones": 13}""")]
    [InlineData("""{"bars": {"first": 1, "last": 2}, "fixed": [{"noteId": "n_0001", "finger": 6}]}""")]
    [InlineData("""{"bars": {"first": 1, "last": 2}, "fixed": [{"noteId": "nowhere", "finger": 2}]}""")]
    public void A_request_it_cannot_answer_is_refused(string request)
    {
        Assert.Equal("badRequest", Error(Elise(), "fingering.suggest", request));
        Assert.Equal("noSelection", Error(Elise(), "fingering.suggest", "{}"));
    }

    [Fact]
    public void A_list_with_a_bad_finger_changes_nothing()
    {
        MusicCoreFacade facade = Elise();

        Assert.Equal("badRequest", Error(facade, "fingering.set", """{"fingers": [{"noteId": "n_0001", "finger": 2}, {"noteId": "n_0002", "finger": 7}]}"""));
        Assert.Equal("badRequest", Error(facade, "fingering.set", """{"fingers": []}"""));
        Assert.Empty(Saved(facade).Marks.Fingering);
    }

    [Fact]
    public void Semitones_finger_the_notes_moved()
    {
        MusicCoreFacade facade = Elise();

        JsonElement moved = Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 4}, "hand": "right", "strategy": "fewerShifts", "semitones": 1}""");
        JsonElement asWritten = Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 4}, "hand": "right", "strategy": "fewerShifts"}""");

        Assert.Equal(Fingers(asWritten.GetProperty("strategies")[0]).Keys, Fingers(moved.GetProperty("strategies")[0]).Keys);
        Assert.NotEqual(Fingers(asWritten.GetProperty("strategies")[0]), Fingers(moved.GetProperty("strategies")[0]));
    }

    [Fact]
    public void In_another_key_the_suggestion_holds_only_the_fingers_the_request_fixes()
    {
        MusicCoreFacade facade = Elise();
        Call(facade, "fingering.set", """{"fingers": [{"noteId": "n_0003", "finger": 1}]}""");

        Dictionary<string, (int Finger, bool Own)> written = Own(Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 2}, "strategy": "fewerShifts"}"""));
        Dictionary<string, (int Finger, bool Own)> moved = Own(Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 2}, "strategy": "fewerShifts", "semitones": 2}"""));
        Dictionary<string, (int Finger, bool Own)> fixedMoved = Own(Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 2}, "strategy": "fewerShifts", "semitones": 2, "fixed": [{"noteId": "n_0003", "finger": 1}]}"""));

        Assert.Equal((1, true), written["n_0003"]);
        Assert.False(moved["n_0003"].Own);
        Assert.NotEqual(1, moved["n_0003"].Finger);
        Assert.Equal((1, true), fixedMoved["n_0003"]);
    }

    [Fact]
    public void The_way_by_phrases_is_worked_out_only_with_the_musicians_own_phrases_and_never_changes_their_fingers()
    {
        MusicCoreFacade facade = Elise();
        Call(facade, "fingering.set", """{"fingers": [{"noteId": "n_0003", "finger": 4}]}""");
        JsonElement without = Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 8}}""");
        Assert.False(without.GetProperty("ownPhrases").GetBoolean());
        Assert.DoesNotContain("phrases", Ways(without));

        // A boundary after bar 4 (3/8 with a pickup of an eighth... the fifth bar's first note): two phrases of their own.
        Call(facade, "phrases.edit", """{"start": 2880}""");
        JsonElement with = Call(facade, "fingering.suggest", """{"bars": {"first": 1, "last": 8}}""");

        Assert.True(with.GetProperty("ownPhrases").GetBoolean());
        Assert.Contains("phrases", Ways(with));
        foreach (JsonElement way in with.GetProperty("strategies").EnumerateArray())
        {
            JsonElement mine = way.GetProperty("fingers").EnumerateArray().Single(static finger => finger.GetProperty("noteId").GetString() == "n_0003");
            Assert.Equal((4, true), (mine.GetProperty("finger").GetInt32(), mine.GetProperty("own").GetBoolean()));
        }
    }

    [Fact]
    public void A_digit_is_written_only_at_the_points_of_the_way_where_each_hand_starts_and_where_it_shifts_passes_or_stretches()
    {
        JsonElement way = Call(Elise(), "fingering.suggest", """{"bars": {"first": 1, "last": 8}, "strategy": "fewerShifts"}""").GetProperty("strategies")[0];
        JsonElement[] fingers = [.. way.GetProperty("fingers").EnumerateArray()];
        string[] points = [.. fingers.Where(static finger => finger.GetProperty("key").GetBoolean()).Select(static finger => finger.GetProperty("noteId").GetString()!)];

        // Fewer than the notes, and among them the first note of each hand.
        Assert.InRange(points.Length, 2, fingers.Length - 1);
        Assert.Contains(fingers.First(static finger => finger.GetProperty("hand").GetString() == "right").GetProperty("noteId").GetString(), points);
        Assert.Contains(fingers.First(static finger => finger.GetProperty("hand").GetString() == "left").GetProperty("noteId").GetString(), points);
        // Every note a fact of a shift, a passing or the stretch names is one.
        string[] named = [.. way.GetProperty("facts").EnumerateArray()
            .Where(static fact => fact.GetProperty("id").GetString() is "fingering.shifts" or "fingering.passings" or "fingering.stretch")
            .SelectMany(static fact => fact.GetProperty("places").EnumerateArray())
            .SelectMany(static place => place.GetProperty("noteIds").EnumerateArray())
            .Select(static id => id.GetString()!)];
        Assert.NotEmpty(named);
        Assert.All(named, id => Assert.Contains(id, points));
    }

    /// <summary>Every strategy an answer worked out, those that came out as another too.</summary>
    private static string[] Ways(JsonElement answer) =>
        [.. answer.GetProperty("strategies").EnumerateArray().SelectMany(static way => way.GetProperty("same").EnumerateArray().Select(static same => same.GetString()!).Prepend(way.GetProperty("strategy").GetString()!))];

    private static Dictionary<string, (int Finger, bool Own)> Own(JsonElement answer) =>
        answer.GetProperty("strategies")[0].GetProperty("fingers").EnumerateArray()
            .ToDictionary(static finger => finger.GetProperty("noteId").GetString()!, static finger => (finger.GetProperty("finger").GetInt32(), finger.GetProperty("own").GetBoolean()));
}