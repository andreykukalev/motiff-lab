using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Названия» through the facade (brief 4.5.9; canvas IN-28): reading.anchors.</summary>
public class ReadingFacadeTests
{
    private static MusicCoreFacade Elise(string language = "en")
    {
        var facade = new MusicCoreFacade();
        byte[] data = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
        Assert.False(Json(facade.Open("FurElise.musicxml", data, $$"""{"id": "p_reading", "language": "{{language}}", "now": "2026-12-22T10:00:00Z"}""")).TryGetProperty("error", out _));
        return facade;
    }

    private static (string Name, bool Anchor)[] Names(JsonElement answer) =>
        [.. answer.GetProperty("notes").EnumerateArray().Select(static note => (note.GetProperty("name").GetString()!, note.GetProperty("anchor").GetBoolean()))];

    [Fact]
    public void Every_note_of_a_place_is_named_without_its_octave_and_the_few_reference_notes_are_told()
    {
        MusicCoreFacade facade = Elise();

        JsonElement answer = Call(facade, "reading.anchors", """{"bars": {"first": 1, "last": 8}}""");
        (string Name, bool Anchor)[] names = Names(answer);

        Assert.Equal(["E", "D♯", "E", "B", "D", "C", "A", "A"], names.Take(8).Select(static note => note.Name));
        // Für Elise opens on the right hand's E and the left comes in on A; then only the notes off the staves, the
        // right hand's middle C and the left's low E, in bars 3 and 7.
        Assert.Equal(["E", "A", "C", "E", "C", "E"], names.Where(static note => note.Anchor).Select(static note => note.Name));
        Call(facade, "select", """{"bars": {"first": 1, "last": 8}}""");

        // With a selection and no passage named, the selection's.
        Assert.Equal(answer.GetRawText(), Call(facade, "reading.anchors", "{}").GetRawText());
    }

    [Fact]
    public void The_names_follow_the_naming_chosen_and_the_key_shown()
    {
        MusicCoreFacade facade = Elise("ru");
        string First(string request = """{"bars": {"first": 1, "last": 2}}""") => Names(Call(facade, "reading.anchors", request))[0].Name;

        Assert.Equal("E", First());
        // A semitone up the opening E is written F.
        Assert.Equal("F", First("""{"bars": {"first": 1, "last": 2}, "semitones": 1}"""));
        Call(facade, "language", """{"language": "ru", "naming": "syllables"}""");
        Assert.Equal("ми", First());
    }

    [Fact]
    public void Without_a_place_the_whole_piece_is_named()
    {
        MusicCoreFacade facade = Elise();
        int whole = Call(facade, "reading.anchors", "{}").GetProperty("notes").GetArrayLength();
        int first = Call(facade, "reading.anchors", """{"bars": {"first": 1, "last": 2}}""").GetProperty("notes").GetArrayLength();
        Assert.True(whole > first && first > 0);
        Assert.Equal("badRequest", Error(Elise(), "reading.anchors", """{"bars": {"first": 1, "last": 2}, "semitones": 13}"""));
    }
}