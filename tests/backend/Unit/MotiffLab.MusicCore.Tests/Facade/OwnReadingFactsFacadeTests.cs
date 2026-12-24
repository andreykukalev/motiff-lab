using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;
using static MotiffLab.MusicCore.Tests.Facade.OwnReadingFacadeTests;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The facts standing on what the musician said (rule 19, brief 4.6.4 and 4.7.8; decision record 0046, section 5; canvas O-05
/// to O-07): read with their chords, key and sections, each naming what of theirs it stands on, and the app's own reading
/// back word for word once theirs is taken away.
/// </summary>
public class OwnReadingFactsFacadeTests
{
    private readonly MusicCoreFacade _facade = Elise("ru");

    private void Edit(params string[] requests)
    {
        foreach (string request in requests)
        {
            Call(_facade, "ownReading.edit", request);
        }
    }

    private JsonElement Understood(int first, int last)
    {
        Call(_facade, "select", $$"""{"bars": {"first": {{first}}, "last": {{last}} } }""");
        return Call(_facade, "understand");
    }

    private JsonElement Novelty() => Call(_facade, "dna").GetProperty("newBySections");

    /// <summary>The fact of <paramref name="id"/>, wherever the answer holds it.</summary>
    private static JsonElement Fact(JsonElement answer, string id) => answer.ValueKind switch
    {
        JsonValueKind.Object when answer.TryGetProperty("id", out JsonElement each) && each.ValueEquals(id) && answer.TryGetProperty("lens", out _) => answer,
        JsonValueKind.Object => answer.EnumerateObject().Select(field => Fact(field.Value, id)).FirstOrDefault(static found => found.ValueKind == JsonValueKind.Object),
        JsonValueKind.Array => answer.EnumerateArray().Select(item => Fact(item, id)).FirstOrDefault(static found => found.ValueKind == JsonValueKind.Object),
        _ => default,
    };

    private static string[] Supports(JsonElement fact, string text = "text") =>
        fact.TryGetProperty("supports", out JsonElement supports) ? [.. supports.EnumerateArray().Select(support => support.GetProperty(text).GetString()!)] : [];

    private static (string?, string)[] Told(JsonElement novelty) =>
        [.. novelty.GetProperty("sections").EnumerateArray().Select(static section => (section.GetProperty("name").GetString(), section.GetProperty("text").GetString()!))];

    [Fact]
    public void The_move_of_the_chords_goes_through_the_musicians_own_and_names_it()
    {
        // The app is not sure of 13., two notes of it, so its reading of the move stops before it.
        Assert.Equal("Один аккорд: Am · T.", Fact(Understood(12, 14), "tryFirst.chords").GetProperty("text").GetString());

        Edit(Set("E", "major", 13));

        JsonElement understood = Understood(12, 14);
        JsonElement chords = Fact(understood, "tryFirst.chords"), returns = Fact(understood, "harmony.returns");
        Assert.Equal("Am → E · T → D.", chords.GetProperty("text").GetString());
        Assert.StartsWith("Am → E · T → D звучит ещё", returns.GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.All([chords, returns, Fact(understood, "harmony.motion"), Fact(understood, "harmony.chords")], static fact =>
        {
            Assert.Equal(["ваш аккорд, 13."], Supports(fact));
            Assert.Equal(["ваш аккорд, такт 13"], Supports(fact, "spoken"));
        });
        Assert.Equal(Bars(13, 13), (chords.GetProperty("supports")[0].GetProperty("onset").GetInt64(), chords.GetProperty("supports")[0].GetProperty("end").GetInt64()));
        // The bass is read from the notes alone.
        Assert.Empty(Supports(Fact(understood, "harmony.bass")));
    }

    [Fact]
    public void The_move_of_9_to_15_is_answered_with_the_musicians_chord_in_13()
    {
        // O-05: «Am → C → G → Am → E», it stands on «ваш аккорд, 13.».
        Edit(Set("E", "major", 13));

        JsonElement chords = Fact(Understood(9, 15), "tryFirst.chords");
        Assert.StartsWith("Am → C → G → Am → E · ", chords.GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.Equal(["ваш аккорд, 13."], Supports(chords));
        Assert.Equal([(51, null), (95, null)], Call(_facade, "ownReading.chord", $$"""{"place": {{Place(13, 13)}} }""").GetProperty("same").EnumerateArray()
            .Select(static place => (place.GetProperty("firstBar").GetInt32(), place.GetProperty("app").GetString())));
    }

    [Fact]
    public void Stops_are_counted_from_the_musicians_key_and_chords_and_marked_theirs()
    {
        static (int, string)[] Stops(JsonElement map) => [.. map.GetProperty("harmony").GetProperty("cadences").EnumerateArray().Select(static stop => (stop.GetProperty("bar").GetInt32(), stop.GetProperty("kind").GetString()!))];
        JsonElement app = Call(_facade, "dna");
        Assert.Contains((8, "full"), Stops(app));
        Assert.All(app.GetProperty("harmony").GetProperty("cadences").EnumerateArray(), static stop => Assert.Empty(Supports(stop)));

        // In E minor the melody's A is no home, its E is.
        Edit("""{"key": {"fifths": 1, "mode": "minor"}}""");
        JsonElement theirs = Call(_facade, "dna");
        Assert.DoesNotContain((8, "full"), Stops(theirs));
        Assert.Contains((4, "full"), Stops(theirs));
        Assert.All(theirs.GetProperty("harmony").GetProperty("cadences").EnumerateArray(), static stop => Assert.Equal(["ваша тональность"], Supports(stop)));

        // A chord named under a stop is the harmony it is read from.
        Edit("""{"clearKey": {}}""", Set("F", "major", 61));
        Assert.Contains((61, "full"), Stops(app));
        Assert.DoesNotContain((61, "full"), Stops(Call(_facade, "dna")));
        Edit(Set("A", "minor", 61));
        JsonElement stop = Assert.Single(Call(_facade, "dna").GetProperty("harmony").GetProperty("cadences").EnumerateArray(), static stop => stop.GetProperty("bar").GetInt32() == 61);
        Assert.Equal(("full", "ваш аккорд, 61."), (stop.GetProperty("kind").GetString(), Assert.Single(Supports(stop))));
    }

    [Fact]
    public void How_a_phrase_ends_is_read_in_the_musicians_key()
    {
        // The first phrase ends on the E of bar 4: the dominant of A minor, the tonic of E minor.
        JsonElement first = Call(_facade, "phrases.edit", """{"start": 2761}""").GetProperty("phrases")[0];
        JsonElement Close()
        {
            Call(_facade, "select", $$"""{"span": {"onset": {{first.GetProperty("onset")}}, "end": {{first.GetProperty("end")}} } }""");
            return Fact(Call(_facade, "understand"), "phrase.close.1");
        }

        Assert.Contains("доминанте", Close().GetProperty("text").GetString(), StringComparison.Ordinal);
        Edit("""{"key": {"fifths": 1, "mode": "minor"}}""");
        Assert.Contains("тонике", Close().GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.Contains("ми минор (её назвали вы)", Close().GetProperty("basis").GetString(), StringComparison.Ordinal);
        Assert.Equal(["ваша тональность"], Supports(Close()));
    }

    [Fact]
    public void A_place_no_phrase_names_is_named_by_the_musicians_section()
    {
        Edit(Set("E", "major", 13), Section(40, 61, "Возвращение"));

        string[] places = [.. Fact(Understood(12, 14), "harmony.returns").GetProperty("places").EnumerateArray().Select(static place => place.GetProperty("label").GetString()!)];
        Assert.Contains("Возвращение", places);
        Assert.Contains("Такты 2–3", places);
        Assert.Contains(Call(_facade, "dna").GetProperty("harmony").GetProperty("cadences").EnumerateArray(), static stop => stop.GetProperty("title").GetString() == "Возвращение: половинный каданс");
    }

    [Fact]
    public void The_chord_of_a_bar_the_musician_set_is_the_one_the_map_shows_and_is_marked_theirs()
    {
        Edit(Set("E", "minor", 13));

        JsonElement[] bars = [.. Call(_facade, "dna").GetProperty("harmony").GetProperty("bars").EnumerateArray()];
        JsonElement own = Assert.Single(bars, static bar => bar.TryGetProperty("own", out _));
        Assert.Equal((13, "Em", true), (own.GetProperty("bar").GetInt32(), own.GetProperty("symbol").GetString()!, own.GetProperty("clear").GetBoolean()));
    }

    [Fact]
    public void Degrees_are_counted_from_the_musicians_key_and_marked_theirs()
    {
        JsonElement app = Understood(1, 2);
        Assert.Empty(Supports(Fact(app, "melody.degrees")));

        Edit("""{"key": {"fifths": 0, "mode": "major"}}""");

        JsonElement understood = Understood(1, 2);
        Assert.Contains("до мажор", Fact(understood, "melody.degrees").GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.Equal("Тональность: до мажор.", Fact(understood, "key").GetProperty("text").GetString());
        Assert.Equal("detected", Fact(understood, "key").GetProperty("certainty").GetString());
        Assert.All(["key", "melody.degrees", "tryFirst.key"], id => Assert.Equal(["ваша тональность"], Supports(Fact(understood, id))));
        JsonElement span = Assert.Single(Call(_facade, "dna").GetProperty("keys").GetProperty("spans").EnumerateArray());
        Assert.Equal(("до мажор", true), (span.GetProperty("label").GetString(), span.GetProperty("own").GetBoolean()));
    }

    [Fact]
    public void A_key_from_a_place_on_leaves_what_is_before_it_to_the_app()
    {
        Edit($$"""{"key": {"from": {{Bars(24, 24).Onset}}, "fifths": -1, "mode": "major"} }""");

        Assert.Equal([("ля минор", 0, 23, false), ("фа мажор", 24, 105, true)], Call(_facade, "dna").GetProperty("keys").GetProperty("spans").EnumerateArray().Select(static span => (
            span.GetProperty("label").GetString()!,
            span.GetProperty("passage").GetProperty("firstBar").GetInt32(),
            span.GetProperty("passage").GetProperty("lastBar").GetInt32(),
            span.TryGetProperty("own", out _))));
        Assert.Empty(Supports(Fact(Understood(1, 2), "key")));
        Assert.Equal(["ваша тональность"], Supports(Fact(Understood(24, 26), "key")));
    }

    [Fact]
    public void A_key_that_starts_inside_the_selection_is_named_only_by_what_is_read_in_it()
    {
        Edit($$"""{"key": {"from": {{Bars(24, 24).Onset}}, "fifths": -2, "mode": "major"} }""");

        JsonElement understood = Understood(22, 26);

        // Steps are counted from the key of the selection's start, the app's; the move takes each bar's chord in the bar's key.
        Assert.All(["key", "melody.degrees", "harmony.motion", "tryFirst.key"], id => Assert.Empty(Supports(Fact(understood, id))));
        Assert.Equal(["ваша тональность"], Supports(Fact(understood, "tryFirst.chords")));
        Assert.Equal(["ваша тональность"], Supports(Fact(understood, "harmony.returns")));
        Assert.Contains("Тональность назвали вы.", Fact(Understood(24, 26), "melody.degrees").GetProperty("basis").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_move_names_only_what_the_bars_it_goes_through_stand_on()
    {
        // The app is not sure of 13., so the move of 12–16 is the Am of 12., before their key and chord.
        Edit($$"""{"key": {"from": {{Bars(15, 15).Onset}}, "fifths": 3, "mode": "major"} }""", Set("D", "minor", 16));

        JsonElement chords = Fact(Understood(12, 16), "tryFirst.chords");
        Assert.Equal("Один аккорд: Am · T.", chords.GetProperty("text").GetString());
        Assert.Empty(Supports(chords));
        Assert.All(["tryFirst.chords", "harmony.returns"], id => Assert.Empty(Supports(Fact(Understood(9, 15), id))));
        Assert.Equal(["ваш аккорд, 16.", "ваша тональность"], Supports(Fact(Understood(16, 18), "tryFirst.chords")));
    }

    [Fact]
    public void A_chord_is_written_on_the_musicians_letter_in_what_a_hand_plays_too()
    {
        Edit("""{"chord": {"places": [""" + Place(3, 3) + """], "step": 1, "alter": 1, "type": "major"}, "now": "2026-12-23T09:00:00Z"}""");

        Assert.Contains("D♯", Fact(Understood(2, 4), "character.figures").GetProperty("text").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void Every_fact_read_from_a_chord_of_the_musicians_names_it()
    {
        Edit(Set("F", "major", 3));

        JsonElement understood = Understood(2, 4);

        Assert.Contains("F", Fact(understood, "harmony.shared").GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.All(["harmony.chords", "harmony.motion", "harmony.rhythm", "harmony.voicing", "harmony.shared", "character.figures"], id => Assert.Equal(["ваш аккорд, 3."], Supports(Fact(understood, id))));
        Assert.Contains("F", Fact(understood, "character.figures").GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.DoesNotContain("по нотам", Fact(understood, "harmony.chords").GetProperty("text").GetString(), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData(55800, 55920, "right")]
    [InlineData(56040, 56100, null)]
    public void A_chord_where_no_note_sounds_is_read_as_any_other(int onset, int end, string? hand)
    {
        Edit($$"""{"chord": {"places": [{"onset": {{onset}}, "end": {{end}} }], "step": 5, "alter": 0, "type": "minor"}, "now": "2026-12-23T09:00:00Z"}""");
        Call(_facade, "select", $$"""{"bars": {"first": 78, "last": 79}{{(hand is null ? "" : $", \"hand\": \"{hand}\"")}} }""");

        Assert.Contains("Am", Fact(Call(_facade, "understand"), "harmony.chords").GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.All(["dna", "circle"], call => Call(_facade, call));
    }

    [Fact]
    public void What_the_musician_named_is_not_doubted_for_the_notes_still_to_check_under_it()
    {
        MusicCoreFacade heard = NoteDoubtFacadeTests.Heard("ru");
        int bar = Call(heard, "check").GetProperty("flags")[0].GetProperty("bar").GetInt32();
        JsonElement span = Call(heard, "select", $$"""{"bars": {"first": {{bar}}, "last": {{bar}} } }""").GetProperty("selection");
        string[] named = ["key", "tryFirst.key", "harmony.chords", "tryFirst.chords"];
        JsonElement app = Call(heard, "understand");
        Assert.All(["key", "tryFirst.key"], id => Assert.Equal("uncertain", Fact(app, id).GetProperty("certainty").GetString()));

        Call(heard, "ownReading.edit", $$"""{"chord": {"places": [{"onset": {{span.GetProperty("onset")}}, "end": {{span.GetProperty("end")}} }], "step": 5, "alter": 0, "type": "minor"}, "now": "2026-12-23T09:00:00Z"}""");
        Call(heard, "ownReading.edit", """{"key": {"fifths": 0, "mode": "minor"}}""");

        JsonElement theirs = Call(heard, "understand");
        Assert.All(named, id =>
        {
            Assert.False(Fact(theirs, id).TryGetProperty("doubt", out _), id);
            Assert.NotEqual("uncertain", Fact(theirs, id).GetProperty("certainty").GetString());
        });
        // What is measured on the notes themselves still is.
        Assert.True(Fact(theirs, "melody.range").TryGetProperty("doubt", out _));
    }

    [Fact]
    public void Steps_counted_in_a_key_read_from_notes_still_to_check_keep_the_doubt_under_the_musicians_chord()
    {
        MusicCoreFacade heard = NoteDoubtFacadeTests.Heard("ru");
        int bar = Call(heard, "check").GetProperty("flags")[0].GetProperty("bar").GetInt32();
        JsonElement span = Call(heard, "select", $$"""{"bars": {"first": {{bar}}, "last": {{bar}} } }""").GetProperty("selection");
        Call(heard, "ownReading.edit", $$"""{"chord": {"places": [{"onset": {{span.GetProperty("onset")}}, "end": {{span.GetProperty("end")}} }], "step": 5, "alter": 0, "type": "minor"}, "now": "2026-12-23T09:00:00Z"}""");

        JsonElement understood = Call(heard, "understand");
        Assert.All(["harmony.motion", "tryFirst.chords"], id => Assert.True(Fact(understood, id).TryGetProperty("doubt", out _), id));
        Assert.False(Fact(understood, "harmony.chords").TryGetProperty("doubt", out _));

        Call(heard, "ownReading.edit", """{"key": {"fifths": 0, "mode": "minor"}}""");
        understood = Call(heard, "understand");
        Assert.All(["harmony.motion", "tryFirst.chords"], id => Assert.False(Fact(understood, id).TryGetProperty("doubt", out _), id));
    }

    [Theory]
    // The move of 24–29 starts after 24., whose chord and key are the musician's; in 24–25 their key starts only at 25.
    [InlineData(24, 24, 29, false)]
    [InlineData(25, 25, 25, true)]
    public void A_move_is_doubted_only_for_the_notes_the_key_it_counts_in_was_read_from(int lastOfChord, int keyFrom, int last, bool doubted)
    {
        MusicCoreFacade heard = NoteDoubtFacadeTests.Heard("ru");
        const int bar = 24;
        Assert.Equal(bar, Call(heard, "check").GetProperty("flags")[0].GetProperty("bar").GetInt32());
        JsonElement Selected(int from, int to) => Call(heard, "select", $$"""{"bars": {"first": {{from}}, "last": {{to}} } }""").GetProperty("selection");
        JsonElement chord = Selected(bar, lastOfChord);
        string from = keyFrom == bar ? "" : $"\"from\": {Selected(keyFrom, keyFrom).GetProperty("onset")}, ";
        Call(heard, "ownReading.edit", $$"""{"chord": {"places": [{"onset": {{chord.GetProperty("onset")}}, "end": {{chord.GetProperty("end")}} }], "step": 5, "alter": 0, "type": "minor"}, "now": "2026-12-23T09:00:00Z"}""");
        Call(heard, "ownReading.edit", $$"""{"key": { {{from}}"fifths": 0, "mode": "minor"} }""");

        Selected(bar, last);

        Assert.Equal(doubted, Fact(Call(heard, "understand"), "tryFirst.chords").TryGetProperty("doubt", out _));
    }

    [Fact]
    public void The_assistant_is_told_which_chord_and_key_are_the_musicians_and_what_stands_on_them()
    {
        JsonElement[] Items(string request) => [.. Call(_facade, "assistant.digest", request).GetProperty("digest").GetProperty("items").EnumerateArray()];
        static JsonElement Item(JsonElement[] items, string id) => Assert.Single(items, item => item.GetProperty("id").ValueEquals(id));
        static string[] On(JsonElement item) => item.TryGetProperty("supports", out JsonElement supports) ? [.. supports.EnumerateArray().Select(static each => each.GetString()!)] : [];
        Assert.All([.. Items("""{"bars": {"from": 2, "to": 4}}"""), .. Items("{}")], static item => Assert.False(item.TryGetProperty("own", out _) || item.TryGetProperty("supports", out _)));

        Edit(Set("F", "major", 3), """{"key": {"fifths": 1, "mode": "minor"}}""");

        JsonElement[] range = Items("""{"bars": {"from": 2, "to": 4}}"""), piece = Items("{}");
        Assert.Equal("chord.3.1", Assert.Single(range, static item => item.TryGetProperty("own", out _)).GetProperty("id").GetString());
        Assert.Equal(["ваш аккорд, 3.", "ваша тональность"], On(Item(range, "harmony.motion")));
        Assert.True(Item(piece, "key.1").GetProperty("own").GetBoolean());
        Assert.Contains("ваша тональность", On(Item(piece, "summary")));
        Assert.All(piece.Where(static item => item.GetProperty("kind").ValueEquals("cadence")), static item => Assert.Contains("ваша тональность", On(item)));
        Assert.Contains("ваш аккорд, 3.", On(Item(piece, "chords.piece")));
    }

    [Fact]
    public void Everything_the_musician_said_taken_away_leaves_the_apps_reading_word_for_word()
    {
        string understood = Understood(9, 15).GetRawText(), map = Call(_facade, "dna").GetRawText();

        Edit(Set("E", "major", 13), """{"key": {"fifths": 1, "mode": "minor"}}""", Section(1, 23, "Тема"), Section(24, 39, null));
        Assert.NotEqual(understood, Understood(9, 15).GetRawText());
        Assert.NotEqual(map, Call(_facade, "dna").GetRawText());

        Edit($$"""{"clearChord": {{Place(13, 13)}} }""", """{"clearKey": {}}""", $$"""{"removeSection": {{Bars(1, 1).Onset}} }""", $$"""{"removeSection": {{Bars(24, 24).Onset}} }""");
        Assert.Equal(understood, Understood(9, 15).GetRawText());
        Assert.Equal(map, Call(_facade, "dna").GetRawText());
    }

    [Fact]
    public void What_is_new_is_counted_by_the_musicians_sections_under_their_names()
    {
        // O-06, its numbers.
        Edit(Section(1, 23, "Тема"), Section(24, 39, "светлая середина"), Section(40, 61, "Тема"), Section(62, 84, "буря"), Section(85, 105, "Тема"));

        JsonElement novelty = Novelty();
        Assert.Equal("Новое только в двух.", novelty.GetProperty("headline").GetString());
        Assert.Equal(["ваши разделы"], Supports(novelty));
        Assert.Equal([("Тема", "начало пьесы"), ("светлая середина", "все новые"), ("Тема", "повтор начала"), ("буря", "новые, 22 из 23"), ("Тема", "повтор начала")], Told(novelty));
    }

    [Fact]
    public void The_same_is_said_in_English()
    {
        MusicCoreFacade english = Elise("en");
        foreach (string edit in new[] { Set("E", "major", 13), Section(1, 23, "Theme"), Section(24, 39, null), Section(40, 61, "Theme"), Section(62, 84, "Storm"), Section(85, 105, null) })
        {
            Call(english, "ownReading.edit", edit);
        }

        JsonElement novelty = Call(english, "dna").GetProperty("newBySections");
        Assert.Equal("Only two bring something new.", novelty.GetProperty("headline").GetString());
        Assert.Equal(["the piece opens with it", "all new", "the opening again", "new, 22 of 23", "the opening again"], Told(novelty).Select(static told => told.Item2));
        Assert.Equal(["your sections"], Supports(novelty));
        Call(english, "select", """{"bars": {"first": 12, "last": 14} }""");
        Assert.Equal(["your chord, 13."], Supports(Fact(Call(english, "understand"), "tryFirst.chords")));
    }

    [Fact]
    public void With_fewer_than_two_sections_nothing_is_compared()
    {
        Assert.False(Call(_facade, "dna").TryGetProperty("newBySections", out _));
        Edit(Section(24, 39, "Середина"));
        Assert.False(Call(_facade, "dna").TryGetProperty("newBySections", out _));
    }

    [Fact]
    public void A_repeat_of_a_section_without_a_name_is_told_by_its_bars_and_one_of_music_outside_the_sections_as_heard_before()
    {
        // 40–61 comes back to 1–23, which no section holds; 85–105 to 40–61.
        Edit(Section(40, 61, null), Section(85, 105, null));

        JsonElement novelty = Novelty();
        Assert.Equal("Нового нет: всё уже звучало раньше.", novelty.GetProperty("headline").GetString());
        Assert.Equal([(null, "уже звучало раньше"), (null, "повтор: 40–61")], Told(novelty));
        Assert.Equal("повтор: такты 40–61", novelty.GetProperty("sections")[1].GetProperty("spoken").GetString());
    }

    [Fact]
    public void The_tempo_the_musician_set_is_named_as_theirs()
    {
        Assert.Empty(Supports(Fact(Understood(1, 4), "character.tempo")));
        Call(_facade, "tempo.set", """{"perMinute": 60}""");
        Assert.Equal(["ваш темп"], Supports(Fact(Understood(1, 4), "character.tempo")));
    }

    [Fact]
    public void The_library_names_the_musicians_key()
    {
        Edit("""{"key": {"fifths": 0, "mode": "major"}}""");

        JsonElement card = Json(new MusicCoreFacade().Call(0, "project.card", JsonSerializer.Serialize(new { file = _facade.Call(1, "project.save"), language = "ru" }))).GetProperty("card");
        Assert.Equal(("до мажор", false), (card.GetProperty("key").GetProperty("name").GetString(), card.GetProperty("key").GetProperty("inferred").GetBoolean()));
    }
}