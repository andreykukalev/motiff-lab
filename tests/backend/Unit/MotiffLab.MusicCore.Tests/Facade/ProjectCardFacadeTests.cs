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

    private static string Saved(string? resume)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", FurElise(), """{"language": "ru", "id": "p_card"}"""));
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
    public void Where_the_musician_stopped_is_the_bars_of_the_latest_resume_point_its_passage_or_its_bar()
    {
        JsonElement passage = Card(new { file = Saved("""{"at": 360, "passage": {"span": {"onset": 360, "end": 5400}}, "tempoPercent": 70, "now": "2026-12-15T10:00:00Z"}""") });
        JsonElement bar = Card(new { file = Saved("""{"at": 7000, "passage": null, "tempoPercent": 100, "now": "2026-12-15T10:00:00Z"}""") });
        JsonElement start = Card(new { file = Saved("""{"at": 0, "passage": null, "tempoPercent": 100, "now": "2026-12-15T10:00:00Z"}""") });

        Assert.Equal((1, 8, false), Stopped(passage));
        Assert.Equal(70, passage.GetProperty("stopped").GetProperty("tempoPercent").GetInt32());
        Assert.Equal("both", passage.GetProperty("stopped").GetProperty("hands").GetString());
        Assert.Equal((10, 10, false), Stopped(bar));
        Assert.True(start.GetProperty("stopped").GetProperty("start").GetBoolean());
        Assert.Equal(JsonValueKind.Null, start.GetProperty("stopped").GetProperty("tempoPercent").ValueKind);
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

    private static (int First, int Last, bool Start) Stopped(JsonElement card)
    {
        JsonElement stopped = card.GetProperty("stopped");
        return (stopped.GetProperty("firstBar").GetInt32(), stopped.GetProperty("lastBar").GetInt32(), stopped.GetProperty("start").GetBoolean());
    }
}