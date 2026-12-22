using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// «Аккорды по кругу» as the facade answers it (brief 4.4.15; canvas B-49): playback.chords names the bars of a place,
/// and playback "of": "chords" sounds them on the piece's own timeline, in the key shown.
/// </summary>
public class ChordsFacadeTests
{
    private const string FurElise = "fur-elise-original.musicxml";

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement;

    private static MusicCoreFacade Open()
    {
        var facade = new MusicCoreFacade();
        byte[] file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Experiments", "Fixtures", FurElise));
        Assert.Equal(1, Json(facade.Open(FurElise, file, """{"id": "p_chords", "language": "ru"}""")).GetProperty("piece").GetInt32());
        return facade;
    }

    /// <summary>The span of the piece's bars from the first printed <paramref name="first"/> to <paramref name="last"/>, as a request's "span".</summary>
    private static string Span(MusicCoreFacade facade, int first, int last)
    {
        JsonElement playback = Json(facade.Call(1, "playback"));
        JsonElement[] bars = [.. playback.GetProperty("bars").EnumerateArray()];
        long onset = bars.First(bar => bar.GetProperty("number").GetInt32() == first).GetProperty("onset").GetInt64();
        int next = Array.FindIndex(bars, bar => bar.GetProperty("number").GetInt32() == last) + 1;
        long end = next < bars.Length ? bars[next].GetProperty("onset").GetInt64() : playback.GetProperty("end").GetInt64();
        return $$"""{"onset": {{onset}}, "end": {{end}}}""";
    }

    [Fact]
    public void The_bars_of_a_place_are_answered_with_what_each_does_in_the_round()
    {
        MusicCoreFacade facade = Open();
        JsonElement answer = Json(facade.Call(1, "playback.chords", $$"""{"span": {{Span(facade, 1, 8)}}}"""));

        JsonElement[] bars = [.. answer.GetProperty("bars").EnumerateArray()];
        Assert.Equal([1, 2, 3, 4, 5, 6, 7, 8], bars.Select(static bar => bar.GetProperty("bar").GetInt32()));
        Assert.True(answer.GetProperty("sounds").GetBoolean());
        Assert.All(bars, static bar =>
        {
            string state = bar.GetProperty("state").GetString()!;
            Assert.Contains(state, new[] { "chord", "silent", "unnamed" });
            Assert.Equal(state == "chord", bar.GetProperty("symbol").GetString()!.Length > 0);
            Assert.True(bar.GetProperty("end").GetInt64() > bar.GetProperty("onset").GetInt64());
        });
        JsonElement second = bars[1];
        Assert.Equal(("chord", "Am", "ля минор"), (second.GetProperty("state").GetString(), second.GetProperty("symbol").GetString(), second.GetProperty("name").GetString()));
        JsonElement english = Json(facade.Call(1, "playback.chords", $$"""{"span": {{Span(facade, 2, 2)}}, "language": "en"}""")).GetProperty("bars")[0];
        Assert.Equal("A minor", english.GetProperty("name").GetString());
    }

    [Fact]
    public void Playback_of_chords_sounds_only_the_round_on_the_pieces_timeline_without_its_pedal()
    {
        MusicCoreFacade facade = Open();
        string span = Span(facade, 2, 4);
        JsonElement piece = Json(facade.Call(1, "playback"));
        JsonElement round = Json(facade.Call(1, "playback", $$"""{"of": "chords", "span": {{span}}}"""));
        JsonElement[] named = [.. Json(facade.Call(1, "playback.chords", $$"""{"span": {{span}}}""")).GetProperty("bars").EnumerateArray()
            .Where(static bar => bar.GetProperty("state").GetString() == "chord")];

        Assert.Equal(piece.GetProperty("bars").GetRawText(), round.GetProperty("bars").GetRawText());
        Assert.Equal(piece.GetProperty("beats").GetRawText(), round.GetProperty("beats").GetRawText());
        Assert.Equal(piece.GetProperty("end").GetInt64(), round.GetProperty("end").GetInt64());
        JsonElement[] notes = [.. round.GetProperty("notes").EnumerateArray()];
        Assert.NotEmpty(notes);
        long first = named[0].GetProperty("onset").GetInt64(), last = named[^1].GetProperty("end").GetInt64();
        Assert.All(notes, note =>
        {
            long onset = note.GetProperty("onset").GetInt64();
            Assert.InRange(onset, first, last - 1);
            Assert.True(onset + note.GetProperty("duration").GetInt64() <= last, "no pedal holds a chord past its bars");
            Assert.Contains(named, bar => bar.GetProperty("onset").GetInt64() == onset);
        });
    }

    [Fact]
    public void In_another_key_the_round_is_named_and_sounds_in_it()
    {
        MusicCoreFacade facade = Open();
        string span = Span(facade, 2, 2);
        JsonElement moved = Json(facade.Call(1, "playback.chords", $$"""{"span": {{span}}, "semitones": 2}""")).GetProperty("bars")[0];
        Assert.Equal("Bm", moved.GetProperty("symbol").GetString());

        int[] written = [.. Json(facade.Call(1, "playback", $$"""{"of": "chords", "span": {{span}}}""")).GetProperty("notes").EnumerateArray().Select(static note => note.GetProperty("pitch").GetInt32() % 12).Order()];
        int[] heard = [.. Json(facade.Call(1, "playback", $$"""{"of": "chords", "span": {{span}}, "semitones": 2}""")).GetProperty("notes").EnumerateArray().Select(static note => note.GetProperty("pitch").GetInt32() % 12).Order()];
        Assert.Equal([.. written.Select(static tone => (tone + 2) % 12).Order()], heard);
    }

    [Theory]
    [InlineData("playback.chords", "{}")]
    [InlineData("playback", """{"of": "chords"}""")]
    [InlineData("playback", """{"of": "drums"}""")]
    public void A_round_without_its_place_is_a_bad_request(string call, string request)
    {
        Assert.Equal("badRequest", Json(Open().Call(1, call, request)).GetProperty("error").GetString());
    }
}