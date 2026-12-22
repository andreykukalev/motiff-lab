using System.Text.Json;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Подписи опорных нот» through the facade (2.0 stage 3, brief 4.5.9): reading.anchors, a call added within contract 18.</summary>
public class ReadingFacadeTests
{
    private static MusicCoreFacade Elise(string language = "en")
    {
        var facade = new MusicCoreFacade();
        byte[] data = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));
        Assert.False(Json(facade.Open("FurElise.musicxml", data, $$"""{"id": "p_reading", "language": "{{language}}", "now": "2026-12-22T10:00:00Z"}""")).TryGetProperty("error", out _));
        return facade;
    }

    private static (string Name, string Hand, string[] Reasons)[] Anchors(JsonElement answer) =>
        [.. answer.GetProperty("anchors").EnumerateArray().Select(static anchor => (
            anchor.GetProperty("name").GetString()!,
            anchor.GetProperty("hand").GetString()!,
            anchor.GetProperty("reasons").EnumerateArray().Select(static reason => reason.GetString()!).ToArray()))];

    [Fact]
    public void A_place_names_the_first_note_of_each_hand_and_only_a_few_more()
    {
        MusicCoreFacade facade = Elise();

        JsonElement answer = Call(facade, "reading.anchors", """{"bars": {"first": 1, "last": 8}}""");
        (string Name, string Hand, string[] Reasons)[] anchors = Anchors(answer);

        // Für Elise opens on the right hand's E5 and the left comes in on A2; then only the notes off the staves, the
        // right hand's middle C and the left's low E, in bars 3 and 7.
        Assert.Equal(
            ["E5 right first", "A2 left first", "C4 right ledger", "E2 left ledger", "C4 right ledger", "E2 left ledger"],
            anchors.Select(static anchor => $"{anchor.Name} {anchor.Hand} {string.Join("+", anchor.Reasons)}"));
        Call(facade, "select", """{"bars": {"first": 1, "last": 8}}""");
        Assert.False(answer.GetProperty("handsInferred").GetBoolean());

        // With a selection and no passage named, the selection's.
        Assert.Equal(answer.GetRawText(), Call(facade, "reading.anchors", "{}").GetRawText());
    }

    [Fact]
    public void The_names_follow_the_naming_asked_and_the_key_shown()
    {
        MusicCoreFacade facade = Elise("ru");

        Assert.Equal("ми²", Anchors(Call(facade, "reading.anchors", """{"bars": {"first": 1, "last": 2}}"""))[0].Name);
        Assert.Equal("E5", Anchors(Call(facade, "reading.anchors", """{"bars": {"first": 1, "last": 2}, "naming": "letters"}"""))[0].Name);
        // A semitone up the opening E is written F.
        Assert.Equal("F5", Anchors(Call(facade, "reading.anchors", """{"bars": {"first": 1, "last": 2}, "naming": "letters", "semitones": 1}"""))[0].Name);
    }

    [Fact]
    public void Without_a_place_it_is_refused()
    {
        Assert.Equal("noSelection", Error(Elise(), "reading.anchors", "{}"));
        Assert.Equal("badRequest", Error(Elise(), "reading.anchors", """{"bars": {"first": 1, "last": 2}, "semitones": 13}"""));
    }
}