using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The library's title, composer, tags and playlists through the facade (contract 12): the summary, project.metadata and project.save.</summary>
public class ProjectMetadataFacadeTests
{
    private const string FurElise = "fur-elise-original.musicxml";

    private static byte[] Fixture(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Experiments", "Fixtures", name));

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement;

    private static JsonElement Answer(MusicCoreFacade facade, int piece, string name, string? request = null)
    {
        JsonElement answer = Json(facade.Call(piece, name, request));
        Assert.False(answer.TryGetProperty("error", out JsonElement error), $"{name}: {error} {answer}");
        return answer;
    }

    private static string[] Tags(JsonElement project) => Names(project, "tags");

    private static string[] Playlists(JsonElement project) => Names(project, "playlists");

    private static string[] Names(JsonElement project, string field) => [.. project.GetProperty(field).EnumerateArray().Select(name => name.GetString()!)];

    private static (string? Title, string? TitleFrom, string? Composer, string? ComposerFrom) Shown(JsonElement project) => (
        project.GetProperty("title").GetString(), project.GetProperty("titleFrom").GetString(),
        project.GetProperty("composer").GetString(), project.GetProperty("composerFrom").GetString());

    private static string Request(string file, string fields) => $"{{\"file\": {JsonSerializer.Serialize(file)}, {fields}}}";

    [Fact]
    public void The_summary_shows_the_score_title_and_composer_from_the_file_and_no_tags()
    {
        var facade = new MusicCoreFacade();
        JsonElement project = Json(facade.Open(FurElise, Fixture(FurElise), """{"id": "p_fur", "now": "2026-11-11T09:00:00Z"}""")).GetProperty("project");

        Assert.Equal(("Fur Elise, opening", "file", "Ludwig van Beethoven", "file"), Shown(project));
        Assert.Empty(Tags(project));
        Assert.Empty(Playlists(project));

        JsonElement midi = Json(facade.Open("Scale.mid", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "Midi", "Fixtures", "two-hands-type1.mid")))).GetProperty("project");
        Assert.Equal(("Scale", "fileName", null, null), Shown(midi));
    }

    [Fact]
    public void Project_metadata_sets_and_clears_the_title_composer_and_tags_and_project_save_keeps_them()
    {
        var facade = new MusicCoreFacade();
        Assert.False(Json(facade.Open(FurElise, Fixture(FurElise), """{"id": "p_fur"}""")).TryGetProperty("error", out _));

        JsonElement set = Answer(facade, 1, "project.metadata", """{"title": " Für  Elise ", "composer": "Бетховен", "tags": ["Экзамен", "экзамен", " Romantic ", ""]}""").GetProperty("project");
        Assert.Equal(("Für Elise", "player", "Бетховен", "player"), Shown(set));
        Assert.Equal(["Экзамен", "Romantic"], Tags(set));

        // A field left out stays; null clears it, and the file's own title shows again.
        JsonElement cleared = Answer(facade, 1, "project.metadata", """{"title": null}""").GetProperty("project");
        Assert.Equal(("Fur Elise, opening", "file", "Бетховен", "player"), Shown(cleared));
        Assert.Equal(["Экзамен", "Romantic"], Tags(cleared));

        string saved = facade.Call(1, "project.save");
        JsonElement file = Json(saved);
        Assert.Equal(MotiffLab.MusicCore.Projects.ProjectFile.Version, file.GetProperty("version").GetInt32());
        Assert.Equal("""{"composer":"Бетховен","tags":["Экзамен","Romantic"]}""", JsonSerializer.Serialize(file.GetProperty("workspace").GetProperty("metadata"), new JsonSerializerOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));

        var again = new MusicCoreFacade();
        JsonElement reopened = Json(again.Open("fur.motiff.json", Encoding.UTF8.GetBytes(saved))).GetProperty("project");
        Assert.Equal(Shown(cleared), Shown(reopened));
        Assert.Equal(Tags(cleared), Tags(reopened));
        Assert.Equal(saved, again.Call(1, "project.save"));

        JsonElement none = Answer(facade, 1, "project.metadata", """{"composer": "", "tags": null}""").GetProperty("project");
        Assert.Empty(Playlists(none));
        Assert.Equal(("Fur Elise, opening", "file", "Ludwig van Beethoven", "file"), Shown(none));
        Assert.False(Json(facade.Call(1, "project.save")).TryGetProperty("metadata", out _));
    }

    [Fact]
    public void A_project_file_gets_its_metadata_without_opening_the_piece()
    {
        var facade = new MusicCoreFacade();
        Assert.False(Json(facade.Open(FurElise, Fixture(FurElise), """{"id": "p_fur"}""")).TryGetProperty("error", out _));
        string saved = facade.Call(1, "project.save");

        var library = new MusicCoreFacade();
        JsonElement answer = Answer(library, 0, "project.metadata", Request(saved, """ "tags": ["Exam"], "composer": "L. van Beethoven" """));
        Assert.Equal(("Fur Elise, opening", "file", "L. van Beethoven", "player"), Shown(answer.GetProperty("project")));
        Assert.Equal(0, library.Count);

        string changed = answer.GetProperty("file").GetString()!;
        JsonElement summary = Answer(library, 0, "project.summary", Request(changed, "\"language\": \"en\"")).GetProperty("project");
        Assert.Equal(Shown(answer.GetProperty("project")), Shown(summary));
        Assert.Equal(["Exam"], Tags(summary));
        Assert.Equal("p_fur", summary.GetProperty("id").GetString());
    }

    [Fact]
    public void Project_metadata_keeps_playlists_only_in_the_open_piece_and_the_save_writes_none()
    {
        var facade = new MusicCoreFacade();
        Assert.False(Json(facade.Open(FurElise, Fixture(FurElise), """{"id": "p_fur"}""")).TryGetProperty("error", out _));
        Answer(facade, 1, "project.metadata", """{"tags": ["Exam"]}""");

        JsonElement listed = Answer(facade, 1, "project.metadata", """{"playlists": [" Recital ", "recital", "Экзамен 2027", ""]}""").GetProperty("project");
        Assert.Equal(["Recital", "Экзамен 2027"], Playlists(listed));
        Assert.Equal(["Exam"], Tags(listed));

        // A request that sends only the tags or the title leaves the playlists, as an older app's properties sheet does.
        JsonElement retagged = Answer(facade, 1, "project.metadata", """{"title": "Für Elise", "tags": ["Bagatelle"]}""").GetProperty("project");
        Assert.Equal(["Recital", "Экзамен 2027"], Playlists(retagged));

        // Since version 1.7 (p-4) the playlists are the library's playlists file: the project file names none.
        string saved = facade.Call(1, "project.save");
        Assert.False(Json(saved).GetProperty("workspace").GetProperty("metadata").TryGetProperty("playlists", out _));
        var library = new MusicCoreFacade();
        Assert.Empty(Playlists(Answer(library, 0, "project.summary", Request(saved, "\"language\": \"en\"")).GetProperty("project")));

        JsonElement moved = Answer(library, 0, "project.metadata", Request(saved, """ "playlists": ["Экзамен 2027"] """));
        Assert.Empty(Playlists(Answer(library, 0, "project.summary", Request(moved.GetProperty("file").GetString()!, "\"language\": \"en\"")).GetProperty("project")));
        Assert.Equal(["Bagatelle"], Tags(moved.GetProperty("project")));

        JsonElement off = Answer(facade, 1, "project.metadata", """{"playlists": null}""").GetProperty("project");
        Assert.Empty(Playlists(off));
        Assert.Equal(["Bagatelle"], Tags(off));
    }

    [Fact]
    public void A_pdf_piece_keeps_its_metadata_too()
    {
        var facade = new MusicCoreFacade();
        byte[] pdf = Encoding.ASCII.GetBytes("%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\n%%EOF\n");
        JsonElement opened = Json(facade.Open("Nocturne Op. 9.pdf", pdf, """{"id": "p_pdf"}""")).GetProperty("project");
        Assert.Equal(("Nocturne Op. 9", "fileName", null, null), Shown(opened));

        JsonElement set = Answer(facade, 1, "project.metadata", """{"composer": "Chopin", "tags": ["Nocturnes"]}""").GetProperty("project");
        Assert.Equal(("Nocturne Op. 9", "fileName", "Chopin", "player"), Shown(set));

        JsonElement reopened = Json(new MusicCoreFacade().Open("p_pdf.motiff.json", Encoding.UTF8.GetBytes(facade.Call(1, "project.save")))).GetProperty("project");
        Assert.Equal(Shown(set), Shown(reopened));
        Assert.Equal(["Nocturnes"], Tags(reopened));
    }

    [Theory]
    [InlineData("""{"tags": "Exam"}""")]
    [InlineData("""{"tags": [1]}""")]
    [InlineData("""{"title": 3}""")]
    [InlineData("""{"playlists": "Recital"}""")]
    [InlineData("""{"playlists": [true]}""")]
    public void Metadata_of_the_wrong_shape_is_a_bad_request_and_changes_nothing(string request)
    {
        var facade = new MusicCoreFacade();
        Assert.False(Json(facade.Open(FurElise, Fixture(FurElise))).TryGetProperty("error", out _));
        string before = facade.Call(1, "project.save");

        Assert.Equal("badRequest", Json(facade.Call(1, "project.metadata", request)).GetProperty("error").GetString());
        Assert.Equal(before, facade.Call(1, "project.save"));
        Assert.Equal("badRequest", Json(facade.Call(0, "project.metadata", """{"title": "No file"}""")).GetProperty("error").GetString());
    }
}