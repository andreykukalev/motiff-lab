using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;
using static MotiffLab.MusicCore.Tests.Facade.OwnReadingFacadeTests;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Как устроена» as the facade answers it: structure and structure.guess, and the edits of the musician's sections (brief 4.7.1, 4.7.8; canvas VP-01 to VP-12, O-06).</summary>
public class StructureFacadeTests
{
    /// <summary>The musician's five sections of canvas VP-11 in «К Элизе».</summary>
    private static readonly (int At, string Name)[] s_canvas = [(0, "Тема"), (24, "светлая середина"), (40, "Тема"), (62, "буря"), (85, "Тема")];

    /// <summary>Where a bar of «К Элизе» starts: 3/8 after a pickup of an eighth, bar 8 an eighth short before the repeat.</summary>
    private static long Bar(int number) => number == 0 ? 0 : 240 + ((number - 1) * 720) - (number > 8 ? 240 : 0);

    private static MusicCoreFacade Marked()
    {
        MusicCoreFacade facade = Elise("ru");
        foreach ((int at, string name) in s_canvas)
        {
            Call(facade, "ownReading.edit", $$"""{"sectionFrom": {{Bar(at)}}}""");
            Rename(facade, Bar(at), name);
        }

        return facade;
    }

    private static void Rename(MusicCoreFacade facade, long onset, string name)
    {
        JsonElement section = Sections(Call(facade, "ownReading")).Single(each => each.GetProperty("onset").GetInt64() == onset);
        Call(facade, "ownReading.edit", $$"""{"section": {"onset": {{onset}}, "end": {{section.GetProperty("end").GetInt64()}}, "was": {{onset}}, "name": "{{name}}"} }""");
    }

    private static JsonElement[] Sections(JsonElement answer) => [.. answer.GetProperty("sections").EnumerateArray()];

    private static string[] Texts(JsonElement list, params string[] fields) =>
        [.. list.EnumerateArray().Select(item => string.Join(" ", fields.Select(field => item.GetProperty(field).ToString())))];

    [Fact]
    public void The_keys_of_a_place_are_told_with_their_home()
    {
        MusicCoreFacade facade = Elise("ru");
        string place = Place(1, 8);

        JsonElement key = Assert.Single(Call(facade, "structure.key", $$"""{"place": {{place}} }""").GetProperty("keys").EnumerateArray());
        Assert.Equal((0, "minor"), (key.GetProperty("fifths").GetInt32(), key.GetProperty("mode").GetString()));
        Assert.EndsWith("Дом здесь нота A.", key.GetProperty("text").GetString(), StringComparison.Ordinal);

        Call(facade, "ownReading.edit", """{"key": {"fifths": 0, "mode": "major"} }""");
        JsonElement own = Assert.Single(Call(facade, "structure.key", $$"""{"place": {{place}}, "semitones": 2}""").GetProperty("keys").EnumerateArray());
        Assert.Equal(("own", "Ре мажор. Дом здесь нота D."), (own.GetProperty("state").GetString(), own.GetProperty("text").GetString()));
    }

    [Fact]
    public void Fur_Elise_states_its_key_meter_and_tempo_and_41_of_its_106_bars_are_new()
    {
        JsonElement answer = Call(Elise("ru"), "structure"), printed = answer.GetProperty("printed"), count = Call(Elise("ru"), "structure.count"), novelty = count.GetProperty("novelty");

        Assert.Equal(("ля минор", "notes"), (printed.GetProperty("key").GetProperty("text").GetString(), printed.GetProperty("key").GetProperty("state").GetString()));
        Assert.Equal(("3/8", "Poco moto"), (printed.GetProperty("meter").GetString(), printed.GetProperty("tempo").GetString()));
        Assert.Empty(printed.GetProperty("key").GetProperty("others").EnumerateArray());
        Assert.Empty(printed.GetProperty("changes").EnumerateArray());
        Assert.Equal((41, 106), (novelty.GetProperty("new").GetInt32(), novelty.GetProperty("bars").GetInt32()));
        Assert.Empty(novelty.GetProperty("sections").EnumerateArray());
        Assert.Equal(JsonValueKind.Null, answer.GetProperty("unchecked").ValueKind);
        Assert.True(count.GetProperty("guess").GetBoolean());
        // The two together are the piece's bars, none twice.
        long[] ticks = [.. new[] { "newPlaces", "repeatPlaces" }.Select(name => novelty.GetProperty(name).EnumerateArray().Sum(static run => run.GetProperty("end").GetInt64() - run.GetProperty("onset").GetInt64()))];
        Assert.Equal(Bar(106), ticks.Sum());
        Assert.Equal(Bar(24), novelty.GetProperty("newPlaces")[2].GetProperty("onset").GetInt64());
    }

    [Fact]
    public void Its_keys_are_named_in_the_key_shown()
    {
        Assert.Equal("ми минор", Call(Elise("ru"), "structure", """{"semitones": 7}""").GetProperty("printed").GetProperty("key").GetProperty("text").GetString());
    }

    [Fact]
    public void The_new_bars_are_counted_by_the_musicians_sections_too()
    {
        // Canvas O-06, whose 13 of 24–39 is 12: the 41st new bar is 61, in «Тема».
        JsonElement sections = Call(Marked(), "structure.count").GetProperty("novelty").GetProperty("sections");

        Assert.Equal(
            ["Тема 0.3–23 новых 14 из 24", "светлая середина 24–39 новых 12 из 16", "Тема 40–61 повтор начала", "буря 62–84 новых 14 из 23", "Тема 85–105 повтор начала"],
            Texts(sections, "name", "address", "text"));
        Assert.Equal("12 из 16", sections[1].GetProperty("short").GetString());
    }

    [Fact]
    public void A_section_that_comes_again_is_told_by_what_the_musician_marked()
    {
        MusicCoreFacade facade = Elise("ru");
        // 40–61 comes back to 1–23, which no section holds; 85–105 to 40–61.
        Call(facade, "ownReading.edit", $$"""{"section": {"onset": {{Bar(40)}}, "end": {{Bar(61)}} } }""");
        Call(facade, "ownReading.edit", $$"""{"section": {"onset": {{Bar(85)}}, "end": {{Bar(106)}} } }""");
        JsonElement sections = Call(facade, "structure.count").GetProperty("novelty").GetProperty("sections");

        Assert.Equal(["уже звучало раньше", "повтор: 40–60"], Texts(sections, "text"));
        Assert.Equal("повтор: такты 40–60", sections[1].GetProperty("spoken").GetString());
    }

    [Fact]
    public void Where_key_meter_and_tempo_change_is_told_at_each_place()
    {
        // As in Mozart, K. 331, I (canvas VP-03): the key alone, the tempo alone, tempo and meter together.
        var facade = new MusicCoreFacade();
        facade.Open("changes.musicxml", Encoding.UTF8.GetBytes(Score(
            "<attributes><divisions>1</divisions><key><fifths>3</fifths><mode>major</mode></key><time><beats>2</beats><beat-type>4</beat-type></time></attributes>" + Said("Andante grazioso"),
            "<attributes><key><fifths>0</fifths><mode>minor</mode></key></attributes>" + Said("cresc."),
            Said("Adagio"),
            "<attributes><time><beats>4</beats><beat-type>4</beat-type></time></attributes>" + Said("Allegro") + Said("Allegro"))), """{"language": "ru"}""");
        JsonElement printed = Call(facade, "structure").GetProperty("printed");

        Assert.Equal(("ля мажор", "2/4", "Andante grazioso"), (printed.GetProperty("key").GetProperty("text").GetString(), printed.GetProperty("meter").GetString(), printed.GetProperty("tempo").GetString()));
        Assert.Equal(["2. ля минор", "3. Adagio", "4. Allegro · 4/4"], Texts(printed.GetProperty("changes"), "address", "text"));
        Assert.Equal("Такт 2: ля минор", printed.GetProperty("changes")[0].GetProperty("spoken").GetString());
        Assert.False(Call(facade, "structure.count").GetProperty("guess").GetBoolean());
        Assert.Empty(Sections(Call(facade, "structure.guess")));
    }

    [Fact]
    public void What_the_notes_do_not_state_is_guessed_as_a_guess_or_left_out_until_the_musician_names_it()
    {
        var facade = new MusicCoreFacade();
        facade.Open("bare.musicxml", Encoding.UTF8.GetBytes(Score("<attributes><divisions>1</divisions><time><beats>2</beats><beat-type>4</beat-type></time></attributes>", "")), """{"language": "ru"}""");

        JsonElement printed = Call(facade, "structure").GetProperty("printed"), key = printed.GetProperty("key");
        Assert.Equal("guess", key.GetProperty("state").GetString());
        Assert.StartsWith("Похоже, ", key.GetProperty("text").GetString(), StringComparison.Ordinal);
        // The others to name in its place: the twelve of each mode, but the guess.
        Assert.Equal(23, key.GetProperty("others").GetArrayLength());
        Assert.DoesNotContain(key.GetProperty("name").GetString(), Texts(key.GetProperty("others"), "name"));
        Assert.Equal(JsonValueKind.Null, printed.GetProperty("tempo").ValueKind);

        Call(facade, "ownReading.edit", """{"key": {"fifths": 0, "mode": "minor"}}""");
        key = Call(facade, "structure").GetProperty("printed").GetProperty("key");
        Assert.Equal(("ля минор", "own"), (key.GetProperty("text").GetString(), key.GetProperty("state").GetString()));
        Assert.Equal(23, key.GetProperty("others").GetArrayLength());
    }

    [Fact]
    public void A_recording_with_a_bar_still_in_doubt_has_no_count_and_no_version_until_it_is_checked()
    {
        // Canvas VP-17: both stand on the bars.
        MusicCoreFacade facade = NoteDoubtFacadeTests.OnlyFlag(CheckReason.TempoUncertain);
        JsonElement answer = Call(facade, "structure"), count = Call(facade, "structure.count");

        Assert.True(answer.GetProperty("unchecked").GetProperty("end").GetInt64() > answer.GetProperty("unchecked").GetProperty("onset").GetInt64());
        Assert.Equal(JsonValueKind.Null, count.GetProperty("novelty").ValueKind);
        Assert.False(count.GetProperty("guess").GetBoolean());
        Assert.Empty(Sections(Call(facade, "structure.guess")));

        Call(facade, "check.resolve", """{"bar": 2}""");
        answer = Call(facade, "structure");
        Assert.Equal(JsonValueKind.Null, answer.GetProperty("unchecked").ValueKind);
        Assert.True(Call(facade, "structure.count").GetProperty("novelty").GetProperty("bars").GetInt32() > 0);
    }

    [Fact]
    public void A_recordings_meter_is_stated_only_once_the_musician_named_it()
    {
        MusicCoreFacade facade = NoteDoubtFacadeTests.Heard();
        JsonElement printed = Call(facade, "structure").GetProperty("printed");
        Assert.Equal(JsonValueKind.Null, printed.GetProperty("meter").ValueKind);
        Assert.Equal(JsonValueKind.Null, printed.GetProperty("tempo").ValueKind);

        Call(facade, "sources.notes.frame", """{"id": "n_1", "reference": null, "entered": {"signature": "3/8"} }""");
        Assert.Equal("3/8", Call(facade, "structure").GetProperty("printed").GetProperty("meter").GetString());
    }

    [Fact]
    public void The_apps_version_says_its_sections_and_what_they_stand_on()
    {
        // Canvas VP-10.
        JsonElement guess = Call(Elise("ru"), "structure.guess");

        Assert.Equal("Похоже, пять разделов: A B A C A.", guess.GetProperty("headline").GetString());
        Assert.Equal(
            ["С 39.3 и с 84. возвращаются первые ноты пьесы, на той же высоте.", "B и C звучат только один раз.", "Раздел C начинается там, где бас повторяет ноту A."],
            Texts(guess.GetProperty("grounds"), "text"));
        Assert.Equal("С такта 39, доли 3 и с такта 84 возвращаются первые ноты пьесы, на той же высоте.", guess.GetProperty("grounds")[0].GetProperty("spoken").GetString());
        Assert.Equal(["A 0.3–23", "B 24–39.2", "A 39.3–60", "C 61–83", "A 84–105"], Texts(guess.GetProperty("sections"), "letter", "address"));
        Assert.Empty(guess.GetProperty("differences").EnumerateArray());
    }

    [Fact]
    public void Beside_the_musicians_sections_only_the_differences_are_told_and_taking_an_edge_keeps_their_names()
    {
        // Canvas VP-11.
        MusicCoreFacade facade = Marked();
        JsonElement guess = Call(facade, "structure.guess");

        Assert.Equal("Похоже, те же пять разделов, но три границы раньше ваших.", guess.GetProperty("headline").GetString());
        Assert.Equal(
            ["40. 39.3 Возврат начинается с двух последних нот 39.", "62. 61. В 61. бас уже повторяет ноту A.", "85. 84. 84. совпадает с 1. нота в ноту."],
            Texts(guess.GetProperty("differences"), "wasAt", "at", "text"));
        Assert.Empty(guess.GetProperty("grounds").EnumerateArray());

        foreach (JsonElement difference in guess.GetProperty("differences").EnumerateArray())
        {
            Call(facade, "ownReading.edit", $$"""{"sectionEdge": {"from": {{difference.GetProperty("was")}}, "to": {{difference.GetProperty("onset")}} } }""");
        }

        Assert.Equal(["Тема 0.3–23", "светлая середина 24–39.2", "Тема 39.3–60", "буря 61–83", "Тема 84–105"], Texts(Call(facade, "ownReading").GetProperty("sections"), "name", "address"));
        Assert.Equal("Похоже, те же пять разделов, и границы те же.", Call(facade, "structure.guess").GetProperty("headline").GetString());
    }

    [Fact]
    public void A_section_the_musician_has_none_for_is_a_difference_of_its_own()
    {
        MusicCoreFacade facade = Elise("en");
        Call(facade, "ownReading.edit", $$"""{"section": {"onset": 0, "end": {{Bar(24)}}, "name": "Theme"} }""");
        JsonElement guess = Call(facade, "structure.guess");

        Assert.Equal("It seems five sections: A B A C A.", guess.GetProperty("headline").GetString());
        Assert.Equal(["B 24.", "A 39.3", "C 61.", "A 84."], Texts(guess.GetProperty("differences"), "letter", "at"));
        Assert.All(guess.GetProperty("differences").EnumerateArray(), static each => Assert.Equal(JsonValueKind.Null, each.GetProperty("was").ValueKind));
        Assert.Equal("What starts in 24. is heard nowhere outside this section.", guess.GetProperty("differences")[0].GetProperty("text").GetString());
    }

    [Fact]
    public void A_touched_bar_starts_a_section_to_the_next_start_and_every_change_goes_back_in_one_step()
    {
        MusicCoreFacade facade = Elise("ru");
        // The first bar takes its pickup; the section goes on to the piece's end until another starts.
        Assert.Equal([" 0.3–105"], Texts(Call(facade, "ownReading.edit", $$"""{"sectionFrom": {{Bar(1)}}}""").GetProperty("sections"), "name", "address"));
        Assert.Equal([" 0.3–61", " 62–105"], Texts(Call(facade, "ownReading.edit", $$"""{"sectionFrom": {{Bar(62)}}}""").GetProperty("sections"), "name", "address"));
        // Touched again, the first bar changes nothing, which the answer says.
        JsonElement same = Call(facade, "ownReading.edit", $$"""{"sectionFrom": {{Bar(1)}}}""");
        Assert.Equal(same.GetProperty("previous").GetRawText(), same.GetProperty("state").GetRawText());
        JsonElement cut = Call(facade, "ownReading.edit", $$"""{"sectionFrom": {{Bar(24)}}}""");
        Assert.Equal([" 0.3–23", " 24–61", " 62–105"], Texts(cut.GetProperty("sections"), "name", "address"));
        Assert.Empty(cut.GetProperty("gaveWay").EnumerateArray());

        JsonElement back = Call(facade, "ownReading.edit", $$"""{"restore": {{cut.GetProperty("previous")}}, "expected": {{cut.GetProperty("state")}}}""");
        Assert.Equal([" 0.3–61", " 62–105"], Texts(back.GetProperty("sections"), "name", "address"));
    }

    [Fact]
    public void An_edge_moves_the_sections_on_both_its_sides_and_goes_past_no_other()
    {
        MusicCoreFacade facade = Marked();
        JsonElement later = Call(facade, "ownReading.edit", $$"""{"sectionEdge": {"from": {{Bar(24)}}, "to": {{Bar(26)}} } }""");
        Assert.Equal(["Тема 0.3–25", "светлая середина 26–39"], Texts(later.GetProperty("sections"), "name", "address")[..2]);

        // A section taken away leaves a gap, and the last one's end moves alone.
        Call(facade, "ownReading.edit", $$"""{"removeSection": {{Bar(40)}}}""");
        JsonElement end = Call(facade, "ownReading.edit", $$"""{"sectionEdge": {"from": {{Bar(106)}}, "to": {{Bar(100)}} } }""");
        Assert.Equal(["светлая середина 26–39", "буря 62–84", "Тема 85–99"], Texts(end.GetProperty("sections"), "name", "address")[1..]);
        Assert.Equal(["буря 50–84"], Texts(Call(facade, "ownReading.edit", $$"""{"sectionEdge": {"from": {{Bar(62)}}, "to": {{Bar(50)}} } }""").GetProperty("sections"), "name", "address")[2..3]);

        foreach (string refused in new[] { $"{Bar(50)}, \"to\": {Bar(30)}", $"{Bar(26)}, \"to\": {Bar(40)}", $"{Bar(26)}, \"to\": 0", $"{Bar(7)}, \"to\": {Bar(8)}", $"{Bar(100)}, \"to\": {Bar(107)}" })
        {
            Assert.Contains("badRequest", facade.Call(1, "ownReading.edit", $$"""{"sectionEdge": {"from": {{refused}} } }"""), StringComparison.Ordinal);
        }
    }

    [Fact]
    public void The_whole_version_is_taken_in_one_step()
    {
        MusicCoreFacade facade = Elise("ru");
        string places = string.Join(",", Sections(Call(facade, "structure.guess")).Select(static section => $$"""{"onset": {{section.GetProperty("onset")}}, "end": {{section.GetProperty("end")}}, "name": "{{section.GetProperty("letter")}}"}"""));
        JsonElement taken = Call(facade, "ownReading.edit", $$"""{"sections": {"places": [{{places}}] } }""");

        Assert.Equal(["A 0.3–23", "B 24–39.2", "A 39.3–60", "C 61–83", "A 84–105"], Texts(taken.GetProperty("sections"), "name", "address"));
        Assert.Empty(taken.GetProperty("previous").GetProperty("sections").EnumerateArray());
        Assert.Contains("badRequest", facade.Call(1, "ownReading.edit", """{"sections": {"places": []}}"""), StringComparison.Ordinal);
    }

    private static string Said(string words) => $"<direction><direction-type><words>{words}</words></direction-type></direction>";

    private static string Score(params string[] bars) =>
        $"""<score-partwise version="4.0"><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list><part id="P1">{string.Concat(bars.Select(static (bar, index) => $"<measure number=\"{index + 1}\">{bar}{string.Concat(Enumerable.Repeat("<note><pitch><step>A</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type></note>", bar.Contains("<beats>4", StringComparison.Ordinal) ? 4 : 2))}</measure>"))}</part></score-partwise>""";
}