using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>`recording.hints` on piece 0 (brief 4.13.11): what it refuses, and the notes moved with the sound. Its answer is kept in tests/contracts/facade-answers.</summary>
public class RecordingHintsFacadeTests
{
    private static JsonElement Hints(string request) => FacadeCalls.Json(new MusicCoreFacade().Call(0, "recording.hints", request));

    [Fact]
    public void The_notes_move_with_the_sound()
    {
        const string Notes = "\"startMs\": 0, \"endMs\": 1000, \"notes\": [60, 0, 400, 80]";
        Assert.Equal(60, Hints($$"""{{{Notes}}}""").GetProperty("first").GetProperty("keys")[0].GetInt32());
        Assert.Equal(58, Hints($$"""{{{Notes}}, "moved": -2}""").GetProperty("first").GetProperty("keys")[0].GetInt32());
    }

    [Theory]
    [InlineData(8)]
    [InlineData(12)]
    [InlineData(-12)]
    public void The_same_basses_are_found_however_the_sound_is_moved(int moved)
    {
        const string Stretch = "\"startMs\": 0, \"endMs\": 3000, \"notes\": [45,0,400,80,57,100,500,80,60,200,600,80,64,300,700,80,40,1000,1400,80,56,1100,1500,80,59,1200,1600,80,64,1300,1700,80,45,2000,2400,80,57,2100,2500,80,60,2200,2600,80]";
        static int[] Basses(JsonElement hints) => [.. hints.GetProperty("bass").GetProperty("places").EnumerateArray().Select(static place => place.GetProperty("key").GetInt32())];
        Assert.Equal([45, 40, 45], Basses(Hints($$"""{{{Stretch}}}""")));
        Assert.Equal([45 + moved, 40 + moved, 45 + moved], Basses(Hints($$"""{{{Stretch}}, "moved": {{moved}} }""")));
    }

    [Theory]
    [InlineData(2, "D")]
    [InlineData(-1, "B")]
    public void The_home_the_musician_chose_moves_with_the_sound(int moved, string name)
    {
        JsonElement home = Hints($$"""{"startMs": 0, "endMs": 4000, "notes": [67,0,400,80,69,500,900,80,71,1000,1400,80,72,1500,1900,80], "home": 0, "moved": {{moved}}, "language": "en"}""").GetProperty("home");
        Assert.EndsWith($"Home is {name}", home.GetProperty("text").GetString(), StringComparison.Ordinal);
        Assert.Equal((moved + 12) % 12, home.GetProperty("home").GetInt32());
        JsonElement chosen = Assert.Single(home.GetProperty("choices").EnumerateArray(), static choice => choice.GetProperty("chosen").GetBoolean());
        Assert.Equal(0, chosen.GetProperty("home").GetInt32());
    }

    [Theory]
    [InlineData("""{"startMs": 0, "notes": []}""")]
    [InlineData("""{"startMs": 1000, "endMs": 1000, "notes": []}""")]
    [InlineData("""{"startMs": 0, "endMs": 1000, "notes": [60, 0, 400]}""")]
    [InlineData("""{"startMs": 0, "endMs": 1000, "notes": [], "home": 12}""")]
    public void A_stretch_notes_or_a_home_that_are_none_are_a_bad_request(string request) =>
        Assert.Equal("badRequest", Hints(request).GetProperty("error").GetString());
}