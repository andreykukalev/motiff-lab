using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.Projects;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// A piece build 1.32 saved, open in this build (test 34 of the assignment of 2026-12-29, without a screen): it is read,
/// shown and played, nothing in it can be changed, and the refusal says why and what to do.
/// </summary>
public class LaterBuildsPieceFacadeTests
{
    private static MusicCoreFacade Opened(string language = "en")
    {
        var facade = new MusicCoreFacade();
        JsonElement opened = Json(facade.Open("piece" + ProjectFile.Extension, GoldenFiles.Kept(LaterPhrasesFormatTests.Golden), $$"""{"language": "{{language}}"}"""));
        Assert.False(opened.TryGetProperty("error", out JsonElement error), error.ToString());
        Assert.True(opened.GetProperty("project").GetProperty("readOnly").GetBoolean());
        return facade;
    }

    [Fact]
    public void Its_phrases_are_listed_with_their_own_starts_and_ends()
    {
        JsonElement phrases = Call(Opened(), "phrases").GetProperty("phrases");

        Assert.Equal([(0L, 3840L), (5760, 9600), (9600, 15360)], phrases.EnumerateArray().Select(static phrase => (phrase.GetProperty("onset").GetInt64(), phrase.GetProperty("end").GetInt64())));
    }

    [Theory]
    [InlineData("dna", "{}")]
    [InlineData("project.drafts", null)]
    [InlineData("bookmarks", "{}")]
    [InlineData("lines", "{}")]
    [InlineData("labels", "{}")]
    [InlineData("ownReading", "{}")]
    public void What_is_read_over_the_phrases_answers_as_for_any_piece(string call, string? request)
    {
        request ??= JsonSerializer.Serialize(new { file = Encoding.UTF8.GetString(GoldenFiles.Kept(LaterPhrasesFormatTests.Golden)) });
        JsonElement answer = Json(Opened().Call(request == "{}" ? 1 : 0, call, request));

        Assert.False(answer.TryGetProperty("error", out _), answer.ToString());
    }

    [Theory]
    [InlineData("phrases.edit", """{"start": 1920}""")]
    [InlineData("bookmark.add", """{"bars": {"first": 2}, "title": "Mine", "now": "2026-12-30T10:00:00Z"}""")]
    [InlineData("labels.edit", "{}")]
    [InlineData("ink.clear", "{}")]
    [InlineData("corrections.begin", "{}")]
    public void A_change_is_refused_in_the_musicians_language_and_nothing_changes(string call, string request)
    {
        MusicCoreFacade facade = Opened("ru");
        string phrases = facade.Call(1, "phrases");
        string bookmarks = facade.Call(1, "bookmarks");

        JsonElement answer = Json(facade.Call(1, call, request));

        Assert.Equal(("readOnly", "Этот проект сохранён более новой версией Motiff Lab: здесь он открыт только для чтения и не сохраняется. Обновите приложение, чтобы работать с ним."), (answer.GetProperty("error").GetString(), answer.GetProperty("message").GetString()));
        Assert.Equal(phrases, facade.Call(1, "phrases"));
        Assert.Equal(bookmarks, facade.Call(1, "bookmarks"));
        Assert.StartsWith("This project was saved by a newer version", Json(Opened().Call(1, call, request)).GetProperty("message").GetString(), StringComparison.Ordinal);
    }

    /// <summary>The drafts go with their piece: they are listed, and nothing in them is changed, from a draft on the screen either.</summary>
    [Theory]
    [InlineData("drafts.remove", """{"draft": "d_1"}""")]
    [InlineData("drafts.rename", """{"draft": "d_1", "name": "Mine"}""")]
    [InlineData("drafts.accept", """{"draft": "d_1"}""")]
    public void A_change_of_its_drafts_is_refused_and_the_drafts_stay(string call, string request)
    {
        MusicCoreFacade facade = Opened();
        string drafts = facade.Call(1, "sources.layers");
        Assert.Contains("d_1", drafts, StringComparison.Ordinal);
        JsonElement draft = Json(facade.Call(1, "drafts.open", """{"draft": "d_1"}"""));
        Assert.False(draft.TryGetProperty("error", out JsonElement error), error.ToString());

        Assert.Equal("readOnly", Json(facade.Call(1, call, request)).GetProperty("error").GetString());
        Assert.Equal("readOnly", Json(facade.Call(draft.GetProperty("piece").GetInt32(), call, request)).GetProperty("error").GetString());
        Assert.Equal(drafts, facade.Call(1, "sources.layers"));
    }

    /// <summary>The same call on a piece this build saved is not refused so: only a later build's is held.</summary>
    [Fact]
    public void A_piece_of_this_version_is_changed_as_before()
    {
        var facade = new MusicCoreFacade();
        facade.Open("piece" + ProjectFile.Extension, GoldenFiles.Kept("v27-drafts.motiff.json"));

        Assert.False(Json(facade.Call(1, "phrases.edit", """{"start": 3840}""")).TryGetProperty("error", out _));
    }

    /// <summary>A page of a PDF without notes is held the same: its marks are the musician's work too.</summary>
    [Fact]
    public void The_marks_on_a_later_builds_pdf_are_refused_too()
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("Nocturne.pdf", Encoding.ASCII.GetBytes("%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\n%%EOF\n")));
        JsonObject file = JsonNode.Parse(facade.Call(1, "project.save"))!.AsObject();
        file["version"] = ProjectFile.Readable;
        facade = new MusicCoreFacade();
        Json(facade.Open("piece" + ProjectFile.Extension, Encoding.UTF8.GetBytes(file.ToJsonString())));

        Assert.Equal("readOnly", Json(facade.Call(1, "document.ink.clear", """{"page": 1, "language": "en"}""")).GetProperty("error").GetString());
    }
}