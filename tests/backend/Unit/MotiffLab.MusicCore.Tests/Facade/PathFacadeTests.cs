using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The path memory through the facade (v1.16 plan item 4, decision record 0040; contract 17, calls added): "path.step" keeps
/// a door passed at a span, "path" answers the places named by the musician's names, else by their bars, in the language asked,
/// project.save keeps them, and a view only shown (a draft's, other Notes') keeps none.
/// </summary>
public class PathFacadeTests
{
    private const string FurElise = "fur-elise-original.musicxml";

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement;

    private static MusicCoreFacade Open(string fileName, byte[] data)
    {
        var facade = new MusicCoreFacade();
        JsonElement opened = Json(facade.Open(fileName, data, """{"language": "ru"}"""));
        Assert.False(opened.TryGetProperty("error", out JsonElement error), error.ToString());
        if (fileName == FurElise)
        {
            FacadePhrases.Mark(facade, opened.GetProperty("piece").GetInt32(), Analysis.Phrased.FurEliseOpening);
        }

        return facade;
    }

    private static MusicCoreFacade Open() => Open(FurElise, File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Experiments", "Fixtures", FurElise)));

    private static JsonElement Call(MusicCoreFacade facade, string name, string? request = null)
    {
        JsonElement answer = Json(facade.Call(1, name, request));
        Assert.False(answer.TryGetProperty("error", out JsonElement error), $"{name}: {error} {answer}");
        return answer;
    }

    /// <summary>The first section of the form as the map selects it: {"onset", "end"}.</summary>
    private static string Section(MusicCoreFacade facade, int index)
    {
        JsonElement selectable = Call(facade, "dna").GetProperty("form").GetProperty("sections")[index].GetProperty("selectable");
        return $$"""{"onset": {{selectable.GetProperty("onset").GetInt64()}}, "end": {{selectable.GetProperty("end").GetInt64()}}}""";
    }

    private static string Step(string span, string door, int minutes) =>
        $$"""{"span": {{span}}, "door": "{{door}}", "now": "2026-12-08T10:{{minutes:D2}}:00Z"}""";

    [Fact]
    public void A_door_passed_is_kept_with_the_place_named_by_its_bars_until_the_musician_names_it()
    {
        MusicCoreFacade facade = Open();
        string first = Section(facade, 0), second = Section(facade, 1);
        Assert.Empty(Call(facade, "path").GetProperty("places").EnumerateArray());
        Assert.Equal(JsonValueKind.Null, Call(facade, "path").GetProperty("latest").ValueKind);

        Call(facade, "path.step", Step(first, "listen", 0));
        Call(facade, "path.step", Step(second, "understand", 5));
        JsonElement path = Call(facade, "path.step", Step(first, "howToPlay", 9));

        JsonElement[] places = [.. path.GetProperty("places").EnumerateArray()];
        Assert.Equal(2, places.Length);
        Assert.Equal(0, path.GetProperty("latest").GetInt32());
        JsonElement place = places[0];
        Assert.Equal(["listen", "howToPlay"], place.GetProperty("doors").EnumerateArray().Select(static door => door.GetString()));
        Assert.Equal("howToPlay", place.GetProperty("last").GetString());
        Assert.Equal("2026-12-08T10:09:00.0000000+00:00", place.GetProperty("at").GetString());
        int firstBar = place.GetProperty("firstBar").GetInt32(), lastBar = place.GetProperty("lastBar").GetInt32();
        Assert.Equal(Words.Russian.Bars(firstBar, lastBar), place.GetProperty("bars").GetString());
        string bars = Words.Russian.Bars(firstBar, lastBar);
        Assert.Equal((Words.Capitalize(bars), bars, bars), Named(place));

        JsonElement english = Call(facade, "path", """{"language": "en"}""").GetProperty("places")[0];
        Assert.Equal(Words.English.Bars(firstBar, lastBar), english.GetProperty("bars").GetString());
        Assert.NotEqual(place.GetProperty("name").GetString(), english.GetProperty("name").GetString());

        // A place inside a phrase the musician named, said as they wrote it.
        Call(facade, "phrases.edit", """{"name":{"at":0,"name":"тема Элизы"}}""");
        Call(facade, "path.step", Step("""{"onset": 0, "end": 960}""", "listen", 20));
        Assert.Equal(("тема Элизы", "тема Элизы", "тема Элизы"), Named(Call(facade, "path").GetProperty("places").EnumerateArray().Single(static place => place.GetProperty("end").GetInt64() == 960)));

        static (string?, string?, string?) Named(JsonElement place) =>
            (place.GetProperty("name").GetString(), place.GetProperty("nameInLine").GetString(), place.GetProperty("short").GetString());
    }

    /// <summary>
    /// Version 2.0 (brief 4.3.17, excluded by the owner): the app proposes no next step, so the answer advises no door
    /// and says only what was done at each place.
    /// </summary>
    [Fact]
    public void No_next_door_is_advised()
    {
        MusicCoreFacade facade = Open();
        string first = Section(facade, 0), second = Section(facade, 1);
        Call(facade, "path.step", Step(first, "listen", 0));
        JsonElement path = Call(facade, "path.step", Step(second, "tryFirst", 5));

        Assert.False(path.TryGetProperty("tried", out _));
        Assert.All(path.GetProperty("places").EnumerateArray(), static place => Assert.False(place.TryGetProperty("next", out _)));
        Assert.Equal(["tryFirst"], path.GetProperty("places")[1].GetProperty("doors").EnumerateArray().Select(static door => door.GetString()));
    }

    [Fact]
    public void Project_save_keeps_the_places_and_the_piece_opened_again_answers_them()
    {
        MusicCoreFacade facade = Open();
        string first = Section(facade, 0);
        Call(facade, "path.step", Step(first, "own", 3));

        byte[] saved = Encoding.UTF8.GetBytes(facade.Call(1, "project.save"));
        PathPlace kept = Assert.Single(ProjectFile.Read(saved).PathPlaces);
        Assert.Equal(PathDoor.Own, kept.Last);

        JsonElement reopened = Call(Open("FurElise.motiff.json", saved), "path");
        Assert.Equal("own", Assert.Single(reopened.GetProperty("places").EnumerateArray()).GetProperty("last").GetString());
        Assert.Equal(0, reopened.GetProperty("latest").GetInt32());
    }

    [Theory]
    [InlineData("""{"door": "listen"}""")]
    [InlineData("""{"span": {"onset": 0, "end": 720}}""")]
    [InlineData("""{"span": {"onset": 0, "end": 720}, "door": "practise"}""")]
    public void A_step_without_a_span_or_one_of_the_five_doors_is_a_bad_request(string request)
    {
        MusicCoreFacade facade = Open();

        Assert.Equal("badRequest", Json(facade.Call(1, "path.step", request)).GetProperty("error").GetString());
        Assert.Empty(Call(facade, "path").GetProperty("places").EnumerateArray());
    }

    [Fact]
    public void A_drafts_view_open_only_to_be_shown_has_no_path_and_keeps_no_step()
    {
        // E-path-4 (docs/ui-edge-cases.md): a draft is not the piece, so its view remembers nothing.
        MusicCoreFacade facade = Open();
        Call(facade, "drafts.add", """{"bars": {"first": 1, "last": 4}, "now": "2026-12-08T10:00:00Z"}""");
        int view = Call(facade, "drafts.open", """{"draft": "d_0001"}""").GetProperty("piece").GetInt32();

        Assert.Equal("readOnly", Json(facade.Call(view, "path")).GetProperty("error").GetString());
        Assert.Equal("readOnly", Json(facade.Call(view, "path.step", Step("""{"onset": 0, "end": 720}""", "listen", 1))).GetProperty("error").GetString());
        Assert.Empty(Call(facade, "path").GetProperty("places").EnumerateArray());
    }
}