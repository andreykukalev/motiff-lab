using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Tests.Facade;

namespace MotiffLab.MusicCore.Tests.Guitar;

/// <summary>
/// What the guitar view sounds (version 1.9, и-1): <c>playback</c> with "of": "guitar" plays the guitar version's notes, the
/// same ones <c>guitar.view</c> writes, as the guitar plays them, on the piece's timeline, with no pedal, one voice alone
/// when asked.
/// </summary>
public class GuitarPlaybackTests
{
    private readonly MusicCoreFacade _facade = new();

    public GuitarPlaybackTests() =>
        _facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language":"en"}""");

    private static (long Onset, int Pitch)[] Notes(JsonElement answer, string onset, string pitch) =>
        [.. answer.GetProperty("notes").EnumerateArray().Select(note => (note.GetProperty(onset).GetInt64(), note.GetProperty(pitch).GetInt32())).Order()];

    [Fact]
    public void The_guitar_version_sounds_the_notes_the_view_writes_on_the_piece_timeline()
    {
        const string Asked = """{"of": "guitar", "level": "melodyAndBass", "capo": 2, "strategy": "low"}""";
        JsonElement piece = FacadeCalls.Call(_facade, "playback");
        JsonElement guitar = FacadeCalls.Call(_facade, "playback", Asked);
        JsonElement view = FacadeCalls.Call(_facade, "guitar.view", """{"level": "melodyAndBass", "capo": 2, "strategy": "low"}""");

        Assert.Equal(Notes(view, "onset", "pitch"), Notes(guitar, "onset", "pitch"));
        Assert.NotEqual(piece.GetProperty("notes").GetArrayLength(), guitar.GetProperty("notes").GetArrayLength());
        Assert.Equal(piece.GetProperty("end").GetInt64(), guitar.GetProperty("end").GetInt64());
        Assert.Equal(piece.GetProperty("bars").GetArrayLength(), guitar.GetProperty("bars").GetArrayLength());
        Assert.True(piece.GetProperty("hands").GetProperty("right").GetBoolean(), "the piece's hands are still said");

        // No pedal: each note sounds as long as the guitar holds it.
        var held = view.GetProperty("notes").EnumerateArray().ToDictionary(note => (note.GetProperty("onset").GetInt64(), note.GetProperty("pitch").GetInt32()), note => note.GetProperty("end").GetInt64() - note.GetProperty("onset").GetInt64());
        Assert.All(guitar.GetProperty("notes").EnumerateArray(), note =>
            Assert.Equal(held[(note.GetProperty("onset").GetInt64(), note.GetProperty("pitch").GetInt32())], note.GetProperty("duration").GetInt64()));
    }

    [Fact]
    public void One_voice_sounds_alone_and_a_wrong_voice_is_refused()
    {
        const string Level = "\"of\": \"guitar\", \"level\": \"melodyAndBass\"";
        int all = FacadeCalls.Call(_facade, "playback", $$"""{{{Level}}}""").GetProperty("notes").GetArrayLength();
        int melody = FacadeCalls.Call(_facade, "playback", $$"""{{{Level}}, "voice": "melody"}""").GetProperty("notes").GetArrayLength();
        int bass = FacadeCalls.Call(_facade, "playback", $$"""{{{Level}}, "voice": "bass"}""").GetProperty("notes").GetArrayLength();

        Assert.InRange(bass, 1, all - 1);
        Assert.Equal(all, melody + bass);
        Assert.Equal(all, FacadeCalls.Call(_facade, "playback", $$"""{{{Level}}, "voice": "all"}""").GetProperty("notes").GetArrayLength());
        Assert.Equal("badRequest", FacadeCalls.Error(_facade, "playback", $$"""{{{Level}}, "voice": "chords"}"""));
        Assert.Equal("badRequest", FacadeCalls.Error(_facade, "playback", """{"of": "guitar", "capo": 9}"""));
    }
}
