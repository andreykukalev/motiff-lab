using System.Text.Json;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// «Сыграть сразу» as the facade answers it (brief 4.7.9; canvas VP-14, B-113): playback.now says what a place offers, and
/// playback "of": "now" sounds its bass or its chords.
/// </summary>
public class PlayNowFacadeTests
{
    /// <summary>The first line of the canvas, bars 0.3 to 5: the pickup of a quaver's length twice and five bars of 3/8.</summary>
    private const string Line = """{"onset": 0, "end": 3840}""";

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement;

    private static MusicCoreFacade Open() => OwnReadingFacadeTests.Elise("ru");

    private static void Mark(MusicCoreFacade facade, string section)
    {
        string said = facade.Call(1, "ownReading.edit", section);
        Assert.False(Json(said).TryGetProperty("error", out _), said);
    }

    private static string[] Texts(JsonElement answer, string list, string field) => [.. answer.GetProperty(list).EnumerateArray().Select(each => each.GetProperty(field).GetString()!)];

    [Fact]
    public void A_line_offers_its_chords_three_basses_and_the_melodys_beginning()
    {
        JsonElement answer = Json(Open().Call(1, "playback.now", $$"""{"span": {{Line}}, "at": 0}"""));

        JsonElement place = answer.GetProperty("place");
        Assert.Equal((0, 3840, false, ""), (place.GetProperty("onset").GetInt32(), place.GetProperty("end").GetInt32(), place.GetProperty("section").GetBoolean(), place.GetProperty("name").GetString()));
        Assert.Equal(["Am", "E"], Texts(answer, "chords", "symbol"));
        Assert.Equal(["ля минор", "ми мажор"], Texts(answer, "chords", "name"));
        Assert.Equal(["one", "octave", "fifth"], Texts(answer, "basses", "kind"));
        JsonElement melody = answer.GetProperty("melody");
        Assert.Equal((0, 2, 0), (melody.GetProperty("first").GetInt32(), melody.GetProperty("last").GetInt32(), melody.GetProperty("onset").GetInt32()));
        Assert.InRange(melody.GetProperty("end").GetInt32(), 1, 3839);
    }

    [Fact]
    public void A_chord_the_musician_said_in_the_place_is_theirs()
    {
        MusicCoreFacade facade = Open();
        Mark(facade, """{"chord": {"places": [{"onset": 960, "end": 1680}], "step": 4, "alter": 0, "type": "major"}, "now": "2027-01-02T09:00:00Z"}""");

        JsonElement chords = Json(facade.Call(1, "playback.now", $$"""{"span": {{Line}}}""")).GetProperty("chords");

        Assert.Equal(["G"], chords.EnumerateArray().Where(static chord => chord.GetProperty("own").GetBoolean()).Select(static chord => chord.GetProperty("symbol").GetString()));
        Assert.True(chords.GetArrayLength() > 1, "the others are the app's");
    }

    [Fact]
    public void The_basss_picture_is_three_bars_of_one_bass_staff_the_first_with_a_chord()
    {
        JsonElement basses = Json(Open().Call(1, "playback.now", $$"""{"span": {{Line}}}""")).GetProperty("basses");

        string[] drawn = [.. basses.EnumerateArray().Select(static bass => bass.GetProperty("mei").GetString()!)];
        Assert.All(drawn, static mei =>
        {
            Assert.Single(Regex.Matches(mei, "<staffDef "));
            Assert.Contains("clef.shape=\"F\"", mei, StringComparison.Ordinal);
            Assert.Equal(["2", "3", "4"], Regex.Matches(mei, "<measure [^>]*?\\bn=\"(\\d+)\"").Select(static bar => bar.Groups[1].Value));
        });
        Assert.Equal([3, 6, 6], drawn.Select(static mei => Regex.Count(mei, "<note ")));
    }

    [Fact]
    public void The_musicians_section_that_holds_the_cursor_is_taken_in_place_of_the_line()
    {
        MusicCoreFacade facade = Open();
        Mark(facade, """{"section": {"onset": 0, "end": 9600, "name": "Тема"}}""");

        JsonElement inside = Json(facade.Call(1, "playback.now", $$"""{"span": {{Line}}, "at": 480}""")).GetProperty("place");
        Assert.Equal((0, 9600, true, "Тема"), (inside.GetProperty("onset").GetInt32(), inside.GetProperty("end").GetInt32(), inside.GetProperty("section").GetBoolean(), inside.GetProperty("name").GetString()));
        JsonElement outside = Json(facade.Call(1, "playback.now", """{"span": {"onset": 9600, "end": 12480}, "at": 9600}""")).GetProperty("place");
        Assert.Equal((9600, false), (outside.GetProperty("onset").GetInt32(), outside.GetProperty("section").GetBoolean()));
    }

    [Fact]
    public void A_section_longer_than_a_place_may_be_gives_its_first_bars()
    {
        MusicCoreFacade facade = Open();
        Mark(facade, """{"section": {"onset": 0, "end": 60000}}""");

        JsonElement place = Json(facade.Call(1, "playback.now", $$"""{"span": {{Line}}, "at": 0}""")).GetProperty("place");
        long end = place.GetProperty("end").GetInt64();
        Assert.InRange(end, 1, 59999);
        Assert.Equal(end, Json(facade.Call(1, "select", """{"bars": {"first": 0, "last": 31}}""")).GetProperty("selection").GetProperty("end").GetInt64());

        JsonElement later = Json(facade.Call(1, "playback.now", $$"""{"span": {"onset": {{end}}, "end": {{end + 1440}}}, "at": {{end}}}""")).GetProperty("place");
        Assert.Equal((end, false), (later.GetProperty("onset").GetInt64(), later.GetProperty("section").GetBoolean()));
    }

    [Fact]
    public void Playback_sounds_the_bass_named_or_the_chords_one_a_bar_with_no_pedal()
    {
        MusicCoreFacade facade = Open();
        (int Onset, int Duration)[] Sounds(string request) => [.. Json(facade.Call(1, "playback", request)).GetProperty("notes").EnumerateArray()
            .Select(static note => (note.GetProperty("onset").GetInt32(), note.GetProperty("duration").GetInt32())).Distinct()];

        (int, int)[] bass = Sounds($$"""{"of": "now", "bass": "one", "span": {{Line}}}""");
        Assert.Equal([(960, 720), (1680, 720), (2400, 720)], bass);
        Assert.Equal(bass, Sounds($$"""{"of": "now", "span": {{Line}}}"""));
        Assert.Equal(bass, Sounds($$"""{"of": "now", "bass": "octave", "span": {{Line}}}"""));
    }

    [Fact]
    public void In_another_key_the_chords_are_named_and_the_bass_sounds_in_it()
    {
        MusicCoreFacade facade = Open();
        Assert.Equal(["Bm", "F♯"], Texts(Json(facade.Call(1, "playback.now", $$"""{"span": {{Line}}, "semitones": 2}""")), "chords", "symbol"));
        int First(int semitones) => Json(facade.Call(1, "playback", $$"""{"of": "now", "bass": "one", "span": {{Line}}, "semitones": {{semitones}}}""")).GetProperty("notes")[0].GetProperty("pitch").GetInt32();
        Assert.Equal(First(0) + 2, First(2));
    }

    [Fact]
    public void Where_fewer_than_half_of_the_bars_have_a_chord_only_the_melody_is_offered()
    {
        JsonElement answer = Json(Open().Call(1, "playback.now", """{"span": {"onset": 0, "end": 960}}"""));

        Assert.Empty(answer.GetProperty("chords").EnumerateArray());
        Assert.Empty(answer.GetProperty("basses").EnumerateArray());
        Assert.Equal(960, answer.GetProperty("melody").GetProperty("end").GetInt32());
    }

    [Theory]
    [InlineData("playback.now", "{}")]
    [InlineData("playback", """{"of": "now"}""")]
    [InlineData("playback", """{"of": "now", "bass": "drum", "span": {"onset": 0, "end": 960}}""")]
    public void A_place_or_a_bass_not_named_right_is_a_bad_request(string call, string request) =>
        Assert.Equal("badRequest", Json(Open().Call(1, call, request)).GetProperty("error").GetString());
}