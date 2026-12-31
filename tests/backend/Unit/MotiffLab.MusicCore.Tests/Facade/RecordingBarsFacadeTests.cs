using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>`recording.bars` on piece 0 (brief 4.12): its times, what the musician knows, and what it refuses. Its answer is kept in tests/contracts/facade-answers.</summary>
public class RecordingBarsFacadeTests
{
    private static readonly string s_midi = Convert.ToBase64String(File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "Transcription", "Fixtures", "transkun-fur-elise-played.mid")));

    private static JsonElement Bars(string more = "") =>
        FacadeCalls.Json(new MusicCoreFacade().Call(0, "recording.bars", $$"""{"milliseconds": 200000, "parts": [{"index": 0, "midi": "{{s_midi}}"}], "tempo": "live"{{more}}}"""));

    [Fact]
    public void The_times_are_the_recordings()
    {
        JsonElement at = Bars().GetProperty("bars")[1], later = Bars(""", "sentFromMs": 7000""").GetProperty("bars")[1];
        Assert.Equal(at.GetProperty("startMs").GetInt64() + 7000, later.GetProperty("startMs").GetInt64());
        Assert.Equal(at.GetProperty("endMs").GetInt64() + 7000, later.GetProperty("endMs").GetInt64());
    }

    [Fact]
    public void What_the_musician_knows_is_taken_as_given()
    {
        JsonElement guessed = Bars(), told = Bars(""", "entered": {"signature": "2/4"}, "key": {"fifths": 1, "mode": "minor"}""");
        Assert.True(guessed.GetProperty("signature").GetProperty("inferred").GetBoolean());
        Assert.True(guessed.GetProperty("key").GetProperty("inferred").GetBoolean());
        Assert.Equal(("2/4", false), (told.GetProperty("signature").GetProperty("text").GetString(), told.GetProperty("signature").GetProperty("inferred").GetBoolean()));
        Assert.Equal((1, false), (told.GetProperty("key").GetProperty("fifths").GetInt32(), told.GetProperty("key").GetProperty("inferred").GetBoolean()));
    }

    [Theory]
    [InlineData(""", "sentFromMs": -1""")]
    [InlineData(""", "key": {"fifths": 8}""")]
    [InlineData(""", "key": {"mode": "minor"}""")]
    [InlineData(""", "entered": {"signature": "2/2"}""")]
    public void A_place_a_key_or_a_metre_that_is_none_is_a_bad_request(string more) => Assert.Equal("badRequest", Bars(more).GetProperty("error").GetString());
}
