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
}