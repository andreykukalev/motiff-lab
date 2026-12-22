using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The path memory through the facade (v1.16 plan item 4, decision record 0040; contract 17, calls added): "path.step" keeps
/// a door passed at a span, "path" answers the places named by their role in the form by music-core, in the language asked,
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
    public void A_door_passed_is_kept_with_the_place_named_by_its_role_in_the_form_and_its_next_door()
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
        Assert.Equal(("howToPlay", "understand"), (place.GetProperty("last").GetString(), place.GetProperty("next").GetString()));
        Assert.Equal("2026-12-08T10:09:00.0000000+00:00", place.GetProperty("at").GetString());
        int firstBar = place.GetProperty("firstBar").GetInt32(), lastBar = place.GetProperty("lastBar").GetInt32();
        Assert.Equal(Words.Russian.Bars(firstBar, lastBar), place.GetProperty("bars").GetString());
        Assert.NotEmpty(place.GetProperty("name").GetString()!);
        string inLine = place.GetProperty("nameInLine").GetString()!;
        Assert.Equal(place.GetProperty("name").GetString(), Words.Capitalize(inLine));
        Assert.True(char.IsLower(inLine[0]), $"said after other words: {inLine}");
        Assert.NotEmpty(place.GetProperty("short").GetString()!);

        JsonElement english = Call(facade, "path", """{"language": "en"}""").GetProperty("places")[0];
        Assert.Equal(Words.English.Bars(firstBar, lastBar), english.GetProperty("bars").GetString());
        Assert.NotEqual(place.GetProperty("name").GetString(), english.GetProperty("name").GetString());
    }

    /// <summary>
    /// «Сам» (v1.18, the plan's default 2): "tried" says whether some place passed it, the rule "next" follows, so the app
    /// reads it rather than working it out again (`DoorPath.tried`).
    /// </summary>
    [Fact]
    public void Tried_says_whether_some_place_passed_try_first_as_next_advises_it()
    {
        MusicCoreFacade facade = Open();
        string first = Section(facade, 0), second = Section(facade, 1);
        Assert.False(Call(facade, "path").GetProperty("tried").GetBoolean(), "no place yet");

        JsonElement path = Call(facade, "path.step", Step(first, "listen", 0));
        Assert.False(path.GetProperty("tried").GetBoolean());
        Assert.Equal("howToPlay", path.GetProperty("places")[0].GetProperty("next").GetString());

        path = Call(facade, "path.step", Step(second, "tryFirst", 5));
        Assert.True(path.GetProperty("tried").GetBoolean());
        Assert.Equal("tryFirst", path.GetProperty("places")[0].GetProperty("next").GetString());
        Assert.Equal("howToPlay", path.GetProperty("places")[1].GetProperty("next").GetString());
        Assert.True(Call(facade, "path").GetProperty("tried").GetBoolean());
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