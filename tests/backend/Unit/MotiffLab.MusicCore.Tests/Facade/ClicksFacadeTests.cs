using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The metronome's clicks as the facade answers them (brief 4.4.8, 7.9): a bar for the metronome clicking on its own
/// (metronome.clicks, with no piece) and the piece's places for the engine clicking with the notes (playback.clicks).
/// </summary>
public class ClicksFacadeTests
{
    private const string FurElise = "fur-elise-original.musicxml";

    private static byte[] Fixture(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Experiments", "Fixtures", name));

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement;

    private static int[] Numbers(JsonElement answer, string name) => [.. answer.GetProperty(name).EnumerateArray().Select(static item => item.GetInt32())];

    private static bool[] Flags(JsonElement answer, string name) => [.. answer.GetProperty(name).EnumerateArray().Select(static item => item.GetBoolean())];

    [Fact]
    public void With_no_piece_open_a_bar_of_the_pattern_is_answered_for_the_metronome_on_its_own()
    {
        var facade = new MusicCoreFacade();

        JsonElement plain = Json(facade.Call(0, "metronome.clicks", """{"beats": 4}"""));
        Assert.Equal(1, plain.GetProperty("parts").GetInt32());
        Assert.Equal([3, 2, 2, 2], Numbers(plain, "levels"));
        Assert.Equal([true], Flags(plain, "cycle"));

        JsonElement between = Json(facade.Call(0, "metronome.clicks", """{"what": "between", "beats": 2, "clickBars": 2, "silentBars": 1}"""));
        Assert.Equal(2, between.GetProperty("parts").GetInt32());
        Assert.Equal([0, 2, 0, 2], Numbers(between, "levels"));
        Assert.Equal([true, true, false], Flags(between, "cycle"));
    }

    [Theory]
    [InlineData("""{"what": "fifths", "beats": 4}""")]
    [InlineData("""{"what": "beat"}""")]
    [InlineData("""{"beats": 0}""")]
    [InlineData("""{"beats": 13}""")]
    [InlineData("""{"beats": 4, "clickBars": 2}""")]
    [InlineData("""{"beats": 4, "clickBars": 2, "silentBars": 17}""")]
    [InlineData("""{"beats": 4, "clickBars": -1, "silentBars": 1}""")]
    public void A_pattern_or_a_bar_that_is_none_is_a_bad_request(string request)
    {
        Assert.Equal("badRequest", Json(new MusicCoreFacade().Call(0, "metronome.clicks", request)).GetProperty("error").GetString());
    }

    [Fact]
    public void A_pieces_clicks_follow_its_bars_from_the_pickup_on()
    {
        var facade = new MusicCoreFacade();
        Assert.Equal(1, Json(facade.Open(FurElise, Fixture(FurElise), """{"id": "p_clicks"}""")).GetProperty("piece").GetInt32());
        JsonElement playback = Json(facade.Call(1, "playback"));
        long[] beats = [.. playback.GetProperty("beats").EnumerateArray().Select(static beat => beat.GetProperty("at").GetInt64())];
        bool[] downbeats = [.. playback.GetProperty("beats").EnumerateArray().Select(static beat => beat.GetProperty("downbeat").GetBoolean())];

        // Für Elise is in 3/8, which counts eighths: every beat of the playback score clicks, the bars' first ones stronger.
        JsonElement plain = Json(facade.Call(1, "playback.clicks"));
        long[] at = [.. plain.GetProperty("at").EnumerateArray().Select(static tick => tick.GetInt64())];
        int[] levels = [.. downbeats.Select(static down => down ? 3 : 2)];
        Assert.Equal(beats, at);
        Assert.Equal(downbeats, Flags(plain, "starts"));
        Assert.Equal(levels, Numbers(plain, "levels"));
        Assert.False(downbeats[0], "the pickup starts no bar");
        Assert.Equal([true], Flags(plain, "cycle"));

        JsonElement halves = Json(facade.Call(1, "playback.clicks", """{"what": "halves", "clickBars": 1, "silentBars": 3}"""));
        Assert.Equal(2 * beats.Length, halves.GetProperty("at").GetArrayLength());
        Assert.Equal([2, 1, 3, 1], Numbers(halves, "levels")[..4]);
        Assert.Equal([true, false, false, false], Flags(halves, "cycle"));

        Assert.Equal("badRequest", Json(facade.Call(1, "playback.clicks", """{"what": "none"}""")).GetProperty("error").GetString());
    }
}