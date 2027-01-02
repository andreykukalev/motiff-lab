using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The rhythm tools of 2.0 stage 3 as the facade answers them (brief 4.4.12 to 4.4.14, 4.6.9): the rhythm without pitch
/// to play, the count, the two hands' lanes and how the place's rhythm is made, on the example piece (3/8 with a pickup).
/// </summary>
public class RhythmFacadeTests
{
    private const string FurElise = "fur-elise-original.musicxml";

    private static MusicCoreFacade Opened(string language = "en", string? select = """{"bars": {"first": 1, "last": 4}}""")
    {
        var facade = new MusicCoreFacade();
        Assert.Equal(1, FacadeCalls.Json(facade.Open(FurElise, FacadeCalls.Fixture(FurElise), $$"""{"id": "p_rhythm", "language": "{{language}}"}""")).GetProperty("piece").GetInt32());
        if (select is not null)
        {
            FacadeCalls.Call(facade, "select", select);
        }

        return facade;
    }

    private static long[] Numbers(JsonElement answer, string name) => [.. answer.GetProperty(name).EnumerateArray().Select(static item => item.GetInt64())];

    [Fact]
    public void The_rhythm_plays_on_two_pitches_at_the_onsets_of_the_piece_s_notes()
    {
        MusicCoreFacade facade = Opened(select: null);
        JsonElement piece = FacadeCalls.Call(facade, "playback");
        JsonElement rhythm = FacadeCalls.Call(facade, "playback", """{"of": "rhythm"}""");

        int[] pitches = [.. rhythm.GetProperty("notes").EnumerateArray().Select(static note => note.GetProperty("pitch").GetInt32()).Distinct().Order()];
        Assert.Equal([48, 84], pitches);
        static long[] Onsets(JsonElement score) => [.. score.GetProperty("notes").EnumerateArray().Select(static note => note.GetProperty("onset").GetInt64()).Distinct().Order()];
        Assert.Equal(Onsets(piece), Onsets(rhythm));
        Assert.Equal(piece.GetProperty("end").GetInt64(), rhythm.GetProperty("end").GetInt64());
        Assert.Equal(piece.GetProperty("beats").GetArrayLength(), rhythm.GetProperty("beats").GetArrayLength());
    }

    [Fact]
    public void One_hand_s_rhythm_is_heard_alone()
    {
        JsonElement left = FacadeCalls.Call(Opened(select: null), "playback", """{"of": "rhythm", "hands": "left"}""");

        Assert.All(left.GetProperty("notes").EnumerateArray(), static note => Assert.Equal(48, note.GetProperty("pitch").GetInt32()));
        Assert.NotEqual(0, left.GetProperty("notes").GetArrayLength());
    }

    [Fact]
    public void The_count_marks_every_step_of_the_place_in_the_piece_s_language()
    {
        JsonElement[] marks = [.. FacadeCalls.Call(Opened("ru"), "rhythm.count").GetProperty("marks").EnumerateArray()];

        // Four bars of 3/8 in sixteenths: three eighth beats to a bar, each with its «и».
        Assert.Equal(24, marks.Length);
        Assert.Equal(["1", "и", "2", "и", "3", "и"], marks.Take(6).Select(static mark => mark.GetProperty("text").GetString()));
        Assert.Equal(["beat", "half"], marks.Take(2).Select(static mark => mark.GetProperty("kind").GetString()));
        Assert.Equal(120, marks[1].GetProperty("at").GetInt64() - marks[0].GetProperty("at").GetInt64());
    }

    [Fact]
    public void The_whole_piece_is_counted_with_nothing_chosen_and_whatever_is_chosen()
    {
        const string Whole = """{"whole": true}""";
        JsonElement piece = FacadeCalls.Call(Opened(select: null), "rhythm.count", Whole);
        JsonElement place = FacadeCalls.Call(Opened(), "rhythm.count");

        long[] at = [.. piece.GetProperty("marks").EnumerateArray().Select(static mark => mark.GetProperty("at").GetInt64())];
        Assert.True(at.Length > place.GetProperty("marks").GetArrayLength());
        Assert.Equal(at.Order().Distinct(), at);
        Assert.Equal(piece.GetRawText(), FacadeCalls.Call(Opened(), "rhythm.count", Whole).GetRawText());
        Assert.All(Numbers(piece, "changes"), change => Assert.Contains(change, at));
    }

    /// <summary>A MIDI file of one quarter that states no time signature: its 4/4 is assumed, so nothing is counted by it.</summary>
    [Fact]
    public void Where_the_file_states_no_meter_nothing_is_counted_and_the_answer_says_why()
    {
        byte[] midi = Convert.FromHexString("4D546864" + "00000006" + "0000" + "0001" + "01E0" + "4D54726B" + "0000000D" + "00903C40" + "8360803C00" + "00FF2F00");
        var facade = new MusicCoreFacade();
        Assert.Equal(1, FacadeCalls.Json(facade.Open("no-meter.mid", midi, """{"id": "p_no_meter", "language": "en"}""")).GetProperty("piece").GetInt32());

        JsonElement count = FacadeCalls.Call(facade, "rhythm.count", """{"whole": true}""");

        Assert.Equal(0, count.GetProperty("marks").GetArrayLength());
        Assert.True(count.GetProperty("noMeter").GetBoolean());
        Assert.False(FacadeCalls.Call(Opened(), "rhythm.count").GetProperty("noMeter").GetBoolean());
    }

    [Fact]
    public void The_two_hands_lanes_tell_each_hand_s_strokes_the_beats_and_where_the_hands_meet()
    {
        JsonElement hands = FacadeCalls.Call(Opened(), "rhythm.hands");

        Assert.Equal([1, 2, 3, 4], hands.GetProperty("bars").EnumerateArray().Select(static bar => bar.GetProperty("number").GetInt32()));
        Assert.Equal(12, hands.GetProperty("beats").GetArrayLength());
        long[] right = [.. hands.GetProperty("right").EnumerateArray().Select(static stroke => stroke.GetProperty("onset").GetInt64())];
        long[] left = [.. hands.GetProperty("left").EnumerateArray().Select(static stroke => stroke.GetProperty("onset").GetInt64())];
        Assert.NotEmpty(right);
        Assert.NotEmpty(left);
        Assert.Equal(right.Intersect(left).Order(), Numbers(hands, "together"));
        Assert.All(hands.GetProperty("right").EnumerateArray(), static stroke => Assert.True(stroke.GetProperty("end").GetInt64() > stroke.GetProperty("onset").GetInt64()));
    }

    /// <summary>With no place chosen the lanes go from the red line to the piece's end; a place chosen does not narrow what is asked.</summary>
    [Fact]
    public void The_two_hands_lanes_are_of_the_span_asked_for_whatever_is_chosen()
    {
        const string ThirdBarOn = """{"span": {"onset": 1680, "end": 3120}}""";
        JsonElement chosen = FacadeCalls.Call(Opened(), "rhythm.hands");
        JsonElement hands = FacadeCalls.Call(Opened(select: null), "rhythm.hands", ThirdBarOn);

        Assert.Equal([3, 4], hands.GetProperty("bars").EnumerateArray().Select(static bar => bar.GetProperty("number").GetInt32()));
        Assert.Equal(6, hands.GetProperty("beats").GetArrayLength());
        Assert.Equal(Numbers(chosen, "together").Where(static tick => tick >= 1680), Numbers(hands, "together"));
        Assert.Equal(hands.GetRawText(), FacadeCalls.Call(Opened(), "rhythm.hands", ThirdBarOn).GetRawText());
    }

    /// <summary>A pickup's beats are the last of its full bar, and a place that begins inside a bar keeps that bar's numbers, with one beat too.</summary>
    [Theory]
    [InlineData(0, 960, new[] { 3, 1, 2, 3 })]
    [InlineData(1440, 1680, new[] { 3 })]
    [InlineData(1200, 1920, new[] { 2, 3, 1 })]
    public void The_two_hands_lanes_number_each_beat_in_its_bar(long onset, long end, int[] numbers)
    {
        JsonElement hands = FacadeCalls.Call(Opened(), "rhythm.hands", $$"""{"span": {"onset": {{onset}}, "end": {{end}} } }""");

        Assert.Equal(numbers, hands.GetProperty("beats").EnumerateArray().Select(static beat => beat.GetProperty("number").GetInt32()));
    }

    [Fact]
    public void How_the_rhythm_is_made_names_the_patterns_by_their_bars_and_counts_nothing()
    {
        JsonElement place = FacadeCalls.Call(Opened(), "rhythm.place");

        JsonElement[] patterns = [.. place.GetProperty("patterns").EnumerateArray()];
        Assert.NotEmpty(patterns);
        Assert.Equal([1, 2, 3, 4], patterns.SelectMany(static pattern => pattern.GetProperty("bars").EnumerateArray().Select(static bar => bar.GetInt32())).Order());
        Assert.All(patterns, static pattern => Assert.StartsWith("bar", pattern.GetProperty("label").GetString(), StringComparison.Ordinal));
        Assert.All(patterns, static pattern => Assert.Equal(pattern.GetProperty("bars").GetArrayLength(), pattern.GetProperty("places").GetArrayLength()));
        Assert.All(place.GetProperty("syncopations").EnumerateArray(), static held =>
        {
            Assert.DoesNotContain("bar", held.GetProperty("label").GetString(), StringComparison.Ordinal);
            Assert.StartsWith("bar ", held.GetProperty("spoken").GetString(), StringComparison.Ordinal);
            Assert.NotEqual(0, held.GetProperty("noteIds").GetArrayLength());
        });
        Assert.False(place.GetProperty("inferred").GetBoolean());
    }

    [Theory]
    [InlineData("rhythm.count")]
    [InlineData("rhythm.hands")]
    [InlineData("rhythm.place")]
    public void With_no_place_chosen_there_is_no_rhythm_to_answer(string call)
    {
        Assert.Equal("noSelection", FacadeCalls.Error(Opened(select: null), call));
    }
}