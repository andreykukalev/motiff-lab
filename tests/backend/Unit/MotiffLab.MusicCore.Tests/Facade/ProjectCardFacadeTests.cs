using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>project.card (version 2.0, the library of «Полка»): a piece's key, meter, tempo and where the musician stopped, without opening it.</summary>
public class ProjectCardFacadeTests
{
    private static byte[] FurElise() => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement.Clone();

    private static JsonElement Card(object request)
    {
        JsonElement answer = Json(new MusicCoreFacade().Call(0, "project.card", JsonSerializer.Serialize(request)));
        Assert.False(answer.TryGetProperty("error", out JsonElement error), $"{error} {answer}");
        return answer.GetProperty("card");
    }

    private static string Saved(string? resume, params string[] phrases)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", FurElise(), """{"language": "ru", "id": "p_card"}"""));
        foreach (string edit in phrases)
        {
            Assert.False(Json(facade.Call(1, "phrases.edit", edit)).TryGetProperty("error", out _));
        }

        if (resume is not null)
        {
            Assert.False(Json(facade.Call(1, "resume.save", resume)).TryGetProperty("error", out _));
        }

        return facade.Call(1, "project.save");
    }

    [Fact]
    public void A_piece_says_its_key_meter_and_tempo_in_the_language_asked_as_its_file_states_them()
    {
        string file = Saved(null);
        JsonElement russian = Card(new { file, language = "ru" });
        JsonElement english = Card(new { file, language = "en" });

        Assert.Equal("ля минор", russian.GetProperty("key").GetProperty("name").GetString());
        Assert.Equal("A minor", english.GetProperty("key").GetProperty("name").GetString());
        // The fixture's key signature states its mode: the key is the file's, not inferred.
        Assert.False(russian.GetProperty("key").GetProperty("inferred").GetBoolean());
        Assert.Equal("3/8", russian.GetProperty("meter").GetString());
        Assert.Equal(72, russian.GetProperty("tempo").GetInt32());
        Assert.False(russian.GetProperty("tempoInferred").GetBoolean());
        Assert.Equal(JsonValueKind.Null, russian.GetProperty("stopped").ValueKind);
    }

    [Fact]
    public void Where_the_musician_stopped_is_the_address_of_the_latest_resume_point_its_passage_or_its_bar()
    {
        JsonElement passage = Card(new { file = Saved("""{"at": 360, "passage": {"span": {"onset": 360, "end": 5400}}, "tempoPercent": 70, "now": "2026-12-15T10:00:00Z"}""") });
        JsonElement bar = Card(new { file = Saved("""{"at": 7000, "passage": null, "tempoPercent": 100, "now": "2026-12-15T10:00:00Z"}""") });
        JsonElement start = Card(new { file = Saved("""{"at": 0, "passage": null, "tempoPercent": 100, "now": "2026-12-15T10:00:00Z"}""") });

        Assert.Equal(("1.1½–8.1½", "from bar 1, beat 1 and a half to bar 8, beat 1 and a half", false), Stopped(passage));
        Assert.Equal(70, passage.GetProperty("stopped").GetProperty("tempoPercent").GetInt32());
        Assert.Equal("both", passage.GetProperty("stopped").GetProperty("hands").GetString());
        Assert.Equal(("10.", "bar 10", false), Stopped(bar));
        Assert.True(start.GetProperty("stopped").GetProperty("start").GetBoolean());
        Assert.Equal(JsonValueKind.Null, start.GetProperty("stopped").GetProperty("tempoPercent").ValueKind);
    }

    /// <summary>Andrei, 23.12, item 4: phrase 1 of «К Элизе» is «0.3–4.2» and the next one starts «4.3», in the library as in the piece; whole bars as before.</summary>
    [Theory]
    [InlineData(0, 2880, "0.3–4.2", "с затакта по такт 4, долю 2")]
    [InlineData(2880, 5760, "4.3–8", "с такта 4, доли 3, по такт 8")]
    [InlineData(0, 3120, "0.3–4", "с затакта по такт 4")]
    [InlineData(3120, 5760, "5–8", "такты 5–8")]
    public void A_place_that_starts_or_ends_inside_a_bar_has_its_beats(int onset, int end, string address, string spoken)
    {
        JsonElement card = Card(new
        {
            file = Saved($$"""{"at": {{onset}}, "passage": {"span": {"onset": {{onset}}, "end": {{end}} } }, "tempoPercent": 100, "now": "2026-12-23T10:00:00Z"}"""),
            language = "ru",
        });

        Assert.Equal((address, spoken, false), Stopped(card));
    }

    [Fact]
    public void A_place_that_is_exactly_an_own_phrase_or_part_says_which_and_any_other_place_says_none()
    {
        // Phrase 1 «тема» 0–2880, phrase 2 2880–5760 in the parts 2а and 2б (Andrei's answer 3 of 22.12; kit rules 108).
        string[] phrases = ["""{"start": 2880}""", """{"start": 5760}""", """{"split": 4320}""", """{"name": {"at": 0, "name": "тема"}}"""];
        JsonElement Stopped(int onset, int end, string language = "ru") => Card(new
        {
            file = Saved($$"""{"at": {{onset}}, "passage": {"span": {"onset": {{onset}}, "end": {{end}} } }, "tempoPercent": 100, "now": "2026-12-22T10:00:00Z"}""", phrases),
            language,
        }).GetProperty("stopped");

        JsonElement named = Stopped(0, 2880).GetProperty("phrase");
        Assert.Equal(1, named.GetProperty("number").GetInt32());
        Assert.Equal(JsonValueKind.Null, named.GetProperty("letter").ValueKind);
        Assert.Equal("тема", named.GetProperty("name").GetString());

        JsonElement unnamed = Stopped(2880, 5760).GetProperty("phrase");
        Assert.Equal(2, unnamed.GetProperty("number").GetInt32());
        Assert.Equal(JsonValueKind.Null, unnamed.GetProperty("name").ValueKind);

        JsonElement part = Stopped(2880, 4320).GetProperty("phrase");
        Assert.Equal((2, "а"), (part.GetProperty("number").GetInt32(), part.GetProperty("letter").GetString()));
        Assert.Equal("b", Stopped(4320, 5760, "en").GetProperty("phrase").GetProperty("letter").GetString());

        // Inside a phrase, across two, and with no passage: the bars alone.
        Assert.Equal(JsonValueKind.Null, Stopped(0, 1440).GetProperty("phrase").ValueKind);
        Assert.Equal(JsonValueKind.Null, Stopped(0, 5760).GetProperty("phrase").ValueKind);
        JsonElement bar = Card(new { file = Saved("""{"at": 0, "passage": null, "tempoPercent": 100, "now": "2026-12-22T10:00:00Z"}""", phrases) });
        Assert.Equal(JsonValueKind.Null, bar.GetProperty("stopped").GetProperty("phrase").ValueKind);
    }

    [Fact]
    public void A_file_the_app_carries_is_read_from_its_source_and_has_no_resume_point()
    {
        JsonElement card = Card(new { fileName = "FurElise.musicxml", source = Convert.ToBase64String(FurElise()), language = "ru" });

        Assert.Equal("ля минор", card.GetProperty("key").GetProperty("name").GetString());
        Assert.Equal("3/8", card.GetProperty("meter").GetString());
        Assert.Equal(JsonValueKind.Null, card.GetProperty("stopped").ValueKind);
    }

    [Fact]
    public void A_piece_without_notes_says_nothing_of_its_music_and_a_file_that_is_no_project_is_refused()
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("Score.pdf", Encoding.ASCII.GetBytes("%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\n%%EOF\n"), """{"language": "en"}"""));
        JsonElement card = Card(new { file = facade.Call(1, "project.save") });

        Assert.Equal(JsonValueKind.Null, card.GetProperty("key").ValueKind);
        Assert.Equal(JsonValueKind.Null, card.GetProperty("meter").ValueKind);
        Assert.Equal(JsonValueKind.Null, card.GetProperty("tempo").ValueKind);
        Assert.Equal("badRequest", Json(new MusicCoreFacade().Call(0, "project.card", """{"file": "not a project"}""")).GetProperty("error").GetString());
        Assert.Equal("badRequest", Json(new MusicCoreFacade().Call(0, "project.card", """{"fileName": "a.musicxml", "source": "%%"}""")).GetProperty("error").GetString());
    }

    private static (string? Address, string? Spoken, bool Start) Stopped(JsonElement card)
    {
        JsonElement stopped = card.GetProperty("stopped");
        return (stopped.GetProperty("address").GetString(), stopped.GetProperty("addressSpoken").GetString(), stopped.GetProperty("start").GetBoolean());
    }
}