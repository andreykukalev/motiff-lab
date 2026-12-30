using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Tests.Analysis;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>A place made a phrase and a phrase taken away through the facade (`phrases.edit`, "make" and "unmake"; decision record 0048).</summary>
public class OwnPhraseMadeFacadeTests
{
    private readonly MusicCoreFacade _facade = new();

    /// <summary>The example the app carries, opened in Russian as piece 1.</summary>
    public OwnPhraseMadeFacadeTests() =>
        Assert.Equal(1, Json(_facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")),
            """{"id": "p_marks", "language": "ru"}""")).GetProperty("piece").GetInt32());

    private JsonElement Edit(string request) => Call(_facade, "phrases.edit", request);

    private static (int Number, long Onset, long End)[] Phrases(JsonElement answer) =>
        [.. answer.GetProperty("phrases").EnumerateArray().Select(static phrase => (phrase.GetProperty("number").GetInt32(), phrase.GetProperty("onset").GetInt64(), phrase.GetProperty("end").GetInt64()))];

    /// <summary>«Сделать фразой» and «Убрать фразу» (#1430, #1431): the place as it is, its bookmark's name, and «Вернуть» with the name.</summary>
    [Fact]
    public void A_place_is_made_a_phrase_under_its_name_and_taken_away_and_brought_back()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880));
        Call(_facade, "bookmark.add", """{"bars": {"first": 9, "last": 12}, "title": "Побочная", "now": "2026-12-30T10:00:00Z"}""");
        JsonElement place = Call(_facade, "bookmarks").GetProperty("bookmarks").EnumerateArray().Single(static each => each.GetProperty("title").GetString() == "Побочная");
        (long onset, long end) = (place.GetProperty("span").GetProperty("onset").GetInt64(), place.GetProperty("span").GetProperty("end").GetInt64());

        JsonElement made = Edit($$"""{"make": {"onset": {{onset}}, "end": {{end}} } }""");

        Assert.Equal([(1, 0L, 2880L), (2, onset, end)], Phrases(made));
        Assert.Equal("Побочная", made.GetProperty("phrases")[1].GetProperty("name").GetString());
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"make": {"onset": {{onset - 1440}}, "end": {{onset + 1440}} } }"""));

        JsonElement gone = Edit($$"""{"unmake": {{onset}}}""");
        Assert.Equal([(1, 0L, 2880L)], Phrases(gone));
        Assert.Contains(Call(_facade, "bookmarks").GetProperty("bookmarks").EnumerateArray(), static each => each.GetProperty("title").GetString() == "Побочная");
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"unmake": {{onset}}}"""));

        JsonElement back = Edit($$"""{"restore": {{gone.GetProperty("previous").GetRawText()}}, "expected": {{gone.GetProperty("state").GetRawText()}}}""");
        Assert.Equal(made.GetProperty("phrases").GetRawText(), back.GetProperty("phrases").GetRawText());
    }

    /// <summary>A boundary that makes a phrase of a named place gives it the place's name, and Undo takes it back (E-phrase-divide-6).</summary>
    [Fact]
    public void A_named_place_a_boundary_makes_a_phrase_gives_it_its_name()
    {
        Call(_facade, "bookmark.add", """{"bars": {"first": 9, "last": 12}, "title": "Побочная", "now": "2026-12-30T10:00:00Z"}""");
        JsonElement span = Call(_facade, "bookmarks").GetProperty("bookmarks").EnumerateArray().Single(static each => each.GetProperty("title").GetString() == "Побочная").GetProperty("span");
        (long onset, long end) = (span.GetProperty("onset").GetInt64(), span.GetProperty("end").GetInt64());
        Edit($$"""{"make": {"onset": 0, "end": {{end}} } }""");

        JsonElement divided = Edit($$"""{"start": {{onset}}}""");

        Assert.Equal([(1, 0L, onset), (2, onset, end)], Phrases(divided));
        Assert.Equal([null, "Побочная"], divided.GetProperty("phrases").EnumerateArray().Select(static phrase => phrase.TryGetProperty("name", out JsonElement name) ? name.GetString() : null));

        JsonElement whole = Edit($$"""{"remove": {{onset}}}""");
        Edit($$"""{"name": {"at": 0, "part": false, "name": "Всё"} }""");
        Assert.Equal([(1, 0L, end)], Phrases(whole));
        Assert.Equal("Всё", Edit($$"""{"start": {{onset}}}""").GetProperty("phrases")[0].GetProperty("name").GetString());
    }

    /// <summary>
    /// The last bar chosen whole reaches past the last note, where the piece ends: the phrase made of it ends with the
    /// piece, is told as it is kept, and the same place chosen again is that phrase.
    /// </summary>
    [Theory]
    [InlineData("Import/Transcription/Fixtures/amazing-grace.musicxml")]
    [InlineData("Import/Midi/Fixtures/scale-type0.mid")]
    public void The_last_bar_made_a_phrase_ends_with_the_piece(string file)
    {
        var facade = new MusicCoreFacade();
        Assert.Equal(1, Json(facade.Open(Path.GetFileName(file), File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, file)), """{"id": "p_last"}""")).GetProperty("piece").GetInt32());
        JsonElement unmarked = Call(facade, "phrases").GetProperty("unmarked");
        long pieceEnd = unmarked.GetProperty("end").GetInt64();
        int last = unmarked.GetProperty("lastBar").GetInt32();
        JsonElement chosen = Call(facade, "select", $$"""{"bars": {"first": {{last}}, "last": {{last}} } }""").GetProperty("selection");
        (long onset, long end) = (chosen.GetProperty("onset").GetInt64(), chosen.GetProperty("end").GetInt64());
        Assert.True(end > pieceEnd, "the bar goes on after the piece");
        string make = $$"""{"make": {"onset": {{onset}}, "end": {{end}} } }""";

        JsonElement made = Call(facade, "phrases.edit", make);

        Assert.Equal([(1, onset, pieceEnd)], Phrases(made));
        JsonElement kept = Assert.Single(made.GetProperty("state").GetProperty("spans").EnumerateArray());
        Assert.Equal((onset, pieceEnd), (kept.GetProperty("onset").GetInt64(), kept.GetProperty("end").GetInt64()));
        Assert.Equal("badRequest", Error(facade, "phrases.edit", make));
        Assert.Equal("badRequest", Error(facade, "phrases.edit", $$"""{"make": {"onset": {{end}}, "end": {{end + 480}} } }"""));
    }

    /// <summary>The ideas of a piece with one phrase away from its highest note: they come, without a card of the highest note.</summary>
    [Fact]
    public void The_ideas_come_with_one_phrase_anywhere()
    {
        JsonElement chosen = Call(_facade, "select", """{"bars": {"first": 9, "last": 16}}""").GetProperty("selection");
        Edit($$"""{"make": {"onset": {{chosen.GetProperty("onset")}}, "end": {{chosen.GetProperty("end")}} } }""");

        JsonElement ideas = Call(_facade, "dna", """{"ideas": "musical"}""").GetProperty("ideas").GetProperty("items");

        Assert.DoesNotContain(ideas.EnumerateArray(), static idea => idea.GetProperty("name").GetString() == "Вершина");
    }
}