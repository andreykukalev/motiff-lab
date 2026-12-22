using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The map's «Знакомство» through the facade (v1.15 plan item 4; contract 17, fields added): the metre, the main chords of
/// the piece and each section, and «Сыграть сразу» on the first section, run with try once it is selected.
/// </summary>
public class DnaMapFacadeTests
{
    private const string FurElise = "fur-elise-original.musicxml";

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement;

    private static MusicCoreFacade Open()
    {
        var facade = new MusicCoreFacade();
        JsonElement opened = Json(facade.Open(FurElise, File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Experiments", "Fixtures", FurElise)), null));
        Assert.False(opened.TryGetProperty("error", out JsonElement error), error.ToString());
        FacadePhrases.Mark(facade, opened.GetProperty("piece").GetInt32(), Analysis.Phrased.FurEliseOpening);
        return facade;
    }

    private static JsonElement Call(MusicCoreFacade facade, string name, string? request = null)
    {
        JsonElement answer = Json(facade.Call(1, name, request));
        Assert.False(answer.TryGetProperty("error", out JsonElement error), $"{name}: {error} {answer}");
        return answer;
    }

    [Fact]
    public void The_map_tells_the_metre_the_chords_the_piece_is_built_on_and_what_to_play_at_once()
    {
        MusicCoreFacade facade = Open();

        JsonElement dna = Call(facade, "dna");

        JsonElement span = Assert.Single(dna.GetProperty("meter").GetProperty("spans").EnumerateArray());
        Assert.Equal("3/8", span.GetProperty("signature").GetString());
        Assert.Equal(dna.GetProperty("firstBar").GetInt32(), span.GetProperty("firstBar").GetInt32());
        Assert.Equal(dna.GetProperty("lastBar").GetInt32(), span.GetProperty("lastBar").GetInt32());

        JsonElement harmony = dna.GetProperty("harmony");
        JsonElement[] main = [.. harmony.GetProperty("main").EnumerateArray()];
        Assert.InRange(main.Length, 2, 6);
        Assert.Equal(("Am", "i", "tonic"), (main[0].GetProperty("symbol").GetString(), main[0].GetProperty("degree").GetString(), main[0].GetProperty("function").GetString()));
        Assert.Contains(main, chord => chord.GetProperty("function").GetString() == "dominant");
        Assert.All(main, chord => Assert.NotEqual(0, chord.GetProperty("bars").GetArrayLength()));

        JsonElement[] form = [.. dna.GetProperty("form").GetProperty("sections").EnumerateArray()];
        JsonElement[] sections = [.. harmony.GetProperty("sections").EnumerateArray()];
        Assert.Equal(form.Select(section => section.GetProperty("id").GetString()), sections.Select(section => section.GetProperty("id").GetString()));
        Assert.True(sections[0].GetProperty("clear").GetBoolean());
        Assert.NotEmpty(sections[0].GetProperty("main").EnumerateArray());

        // «Сыграть сразу» on the first section: the chips that run over it, in the map's order.
        JsonElement playNow = dna.GetProperty("playNow");
        Assert.Equal(form[0].GetProperty("id").GetString(), playNow.GetProperty("section").GetString());
        string[] chips = [.. playNow.GetProperty("chips").EnumerateArray().Select(chip => chip.GetString()!)];
        Assert.Equal(["v12.roots", "v12.octaves", "v12.fifth", "v2.held"], chips);

        // Selecting the section as a tap on the map does, each chip runs with try.
        Assert.Contains("noSelection", facade.Call(1, "try", """{"chip": "v12.octaves"}"""), StringComparison.Ordinal);
        JsonElement selectable = form[0].GetProperty("selectable");
        Call(facade, "select", $$$"""{"span": {"onset": {{{selectable.GetProperty("onset").GetInt64()}}}, "end": {{{selectable.GetProperty("end").GetInt64()}}}}}""");
        foreach (string chip in chips)
        {
            Assert.NotEqual(JsonValueKind.Null, Call(facade, "try", $$"""{"chip": "{{chip}}"}""").GetProperty("result").ValueKind);
        }
    }
}