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
    [InlineData("""{"startMs": 0, "notes": []}""")]
    [InlineData("""{"startMs": 1000, "endMs": 1000, "notes": []}""")]
    [InlineData("""{"startMs": 0, "endMs": 1000, "notes": [60, 0, 400]}""")]
    [InlineData("""{"startMs": 0, "endMs": 1000, "notes": [], "home": 12}""")]
    public void A_stretch_notes_or_a_home_that_are_none_are_a_bad_request(string request) =>
        Assert.Equal("badRequest", Hints(request).GetProperty("error").GetString());
}