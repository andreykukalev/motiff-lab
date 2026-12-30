using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The file build 1.32 begins to write (version 28, decision record 0048; docs/project-file.md, "Version 28") as this build
/// reads it: read-only, its phrases with the music between them, the exact tempo as the nearest percent, a trial in its
/// place as a field it keeps, and all of it written back as it came. v28-phrases.motiff.json was made by hand from
/// v27-drafts.motiff.json (Golden/README.md).
/// </summary>
public class LaterPhrasesFormatTests
{
    internal const string Golden = "v28-phrases.motiff.json";

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static Project Read(JsonNode file) => ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

    /// <summary>The golden with <paramref name="value"/> as <paramref name="field"/> of the object at <paramref name="of"/>.</summary>
    private static JsonObject With(Func<JsonNode, JsonNode> of, string field, string value)
    {
        JsonObject file = Node(GoldenFiles.Kept(Golden));
        of(file["workspace"]!)[field] = JsonNode.Parse(value);
        return file;
    }

    [Fact]
    public void Its_phrases_are_read_with_the_music_between_them_and_numbered_in_a_row()
    {
        Project project = ProjectFile.Read(GoldenFiles.Kept(Golden));

        Assert.Equal(new NewerFile(28, 28), project.Newer);
        OwnPhrases own = project.Phrases;
        Assert.True(own.HasGaps);
        Assert.True(own.ToEnd);
        Assert.Equal([(1, 0L, 3840L, null), (2, 5760, 9600, "Ответ"), (3, 9600, 15360, null)], own.Phrases.Select(static phrase => (phrase.Number, phrase.Span.Onset.Value, phrase.Span.End.Value, phrase.Name)));
        Assert.Equal([2, 2, 0], own.Phrases.Select(static phrase => phrase.Parts.Count));
        Assert.Equal(1, own.PlaceAt(new Tick(3839))?.Phrase.Number);
        Assert.Null(own.PlaceAt(new Tick(3840)));
        Assert.Null(own.PlaceAt(new Tick(5759)));
        Assert.Equal(2, own.PlaceAt(new Tick(5760))?.Phrase.Number);
    }

    [Fact]
    public void It_is_written_back_as_it_came_and_never_saved()
    {
        Project project = ProjectFile.Read(GoldenFiles.Kept(Golden));

        byte[] written = ProjectFile.Write(project);

        Assert.True(JsonNode.DeepEquals(Node(GoldenFiles.Kept(Golden)), Node(written)), Encoding.UTF8.GetString(written));
        Assert.Equal(written, ProjectFile.Write(ProjectFile.Read(written)));
        Assert.True(Assert.Throws<ProjectFileException>(() => ProjectFile.Save(project)).ReadOnly);
    }

    /// <summary>What a still later build adds to the phrases, or an order of its own, is kept with them.</summary>
    [Fact]
    public void What_it_does_not_know_of_the_phrases_is_written_back_too()
    {
        JsonObject file = With(static work => work["phrases"]!, "colours", """[{"at": 0, "colour": "blue"}]""");
        file["version"] = 29;

        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Write(Read(file)))));
    }

    [Theory]
    [InlineData("0.625", 63)]
    [InlineData("1", 100)]
    [InlineData("0.1", ResumePoint.MinTempoPercent)]
    [InlineData("1.504", ResumePoint.MaxTempoPercent)]
    public void The_exact_tempo_is_read_as_the_nearest_percent_this_build_plays_and_written_back_exactly(string share, int percent)
    {
        JsonObject file = With(static work => work["resumePoints"]![0]!, "tempoShare", share);

        Project project = Read(file);

        Assert.Equal(percent, Assert.Single(project.ResumePoints).TempoPercent);
        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Write(project))));
    }

    [Theory]
    [InlineData("""[{"onset":0,"duration":3840},{"onset":1920,"duration":3840}]""")]
    [InlineData("""[{"onset":0}]""")]
    [InlineData("""[{"onset":0,"duration":0}]""")]
    [InlineData("""{"onset":0,"duration":3840}""")]
    [InlineData("null")]
    public void Phrases_over_each_other_or_without_both_ends_or_a_length_are_damage(string spans) =>
        Assert.StartsWith("This project file is damaged", Assert.Throws<ProjectFileException>(() => Read(With(static work => work["phrases"]!, "spans", spans))).Message, StringComparison.Ordinal);

    [Theory]
    [InlineData("0")]
    [InlineData("-1")]
    [InlineData("11")]
    [InlineData("\"0.6\"")]
    public void A_tempo_that_is_no_share_is_damage(string share) =>
        Assert.StartsWith("This project file is damaged", Assert.Throws<ProjectFileException>(() => Read(With(static work => work["resumePoints"]![0]!, "tempoShare", share))).Message, StringComparison.Ordinal);

    /// <summary>This build writes version 27 as before: its phrases in a row, no place for the new ones.</summary>
    [Fact]
    public void Neither_field_is_read_or_written_in_a_file_of_this_version()
    {
        JsonObject file = Node(GoldenFiles.Kept("v27-phrases.motiff.json"));
        JsonNode phrases = Node(ProjectFile.Save(Read(file)))["workspace"]!["phrases"]!;

        Assert.Null(phrases["spans"]);
        Assert.NotNull(phrases["ends"]);
        phrases["spans"] = new JsonArray();
        phrases.AsObject().Remove("ends");
        file["workspace"]!["phrases"] = phrases.DeepClone();
        Assert.Throws<ProjectFileException>(() => Read(file));
    }

    /// <summary>
    /// Every kept piece of the versions before opens as it did, to be worked on, and is saved with nothing of version 28:
    /// what this build learned to read changes no older piece. The future files, pictured rather than written by a build, are ProjectFileGoldenTests'.
    /// </summary>
    [Fact]
    public void No_piece_of_an_earlier_version_is_read_or_saved_differently()
    {
        string[] earlier = [.. Directory.GetFiles(Path.Combine(AppContext.BaseDirectory, "Golden"), "v*.motiff.json").Where(static path => !Path.GetFileName(path).StartsWith("v28", StringComparison.Ordinal) && !path.Contains("-future", StringComparison.Ordinal))];
        Assert.True(earlier.Length > 90);
        foreach (string path in earlier)
        {
            Project project = ProjectFile.Read(File.ReadAllBytes(path));
            string saved = Encoding.UTF8.GetString(ProjectFile.Save(project));
            Assert.False(project.IsReadOnly || project.Phrases.HasGaps, path);
            Assert.Empty(project.UnknownFieldsAt(ProjectFile.PhrasesPath));
            Assert.False(saved.Contains("\"spans\"", StringComparison.Ordinal) || saved.Contains("\"tempoShare\"", StringComparison.Ordinal), path);
            Assert.Equal(27, ProjectFile.ReadEnvelope(Encoding.UTF8.GetBytes(saved)).Version);
        }
    }
}