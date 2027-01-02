using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// What version 28 of the project file changed (decision record 0048; docs/project-file.md, "Version 28"): phrases with
/// music between them, the exact tempo, a variant tried in the piece; and every file of the versions before read without
/// loss. v28-phrases-apart.motiff.json was made by hand from v28-drafts.motiff.json before any build wrote the version
/// (Golden/README.md), so it says what both 1.31, which reads it, and this build agreed on.
/// </summary>
public class PhrasesApartFormatTests
{
    internal const string Golden = "v28-phrases-apart.motiff.json";

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static Project Read(JsonNode file) => ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

    /// <summary>The golden with <paramref name="value"/> as <paramref name="field"/> of the object at <paramref name="of"/>.</summary>
    private static JsonObject With(Func<JsonNode, JsonNode> of, string field, string value)
    {
        JsonObject file = Node(GoldenFiles.Kept(Golden));
        of(file["workspace"]!)[field] = JsonNode.Parse(value);
        return file;
    }

    private static void AssertDamaged(JsonObject file) =>
        Assert.StartsWith("This project file is damaged", Assert.Throws<ProjectFileException>(() => Read(file)).Message, StringComparison.Ordinal);

    [Fact]
    public void Its_phrases_are_read_with_the_music_between_them_and_numbered_in_a_row()
    {
        Project project = ProjectFile.Read(GoldenFiles.Kept(Golden));

        Assert.Null(project.Newer);
        OwnPhrases own = project.Phrases;
        Assert.True(own.ToEnd);
        Assert.Equal([(1, 0L, 3840L, null), (2, 5760, 9600, "Ответ"), (3, 9600, 15360, null)], own.Phrases.Select(static phrase => (phrase.Number, phrase.Span.Onset.Value, phrase.Span.End.Value, phrase.Name)));
        Assert.Equal([2, 2, 0], own.Phrases.Select(static phrase => phrase.Parts.Count));
        Assert.Equal(1, own.PlaceAt(new Tick(3839))?.Phrase.Number);
        Assert.Null(own.PlaceAt(new Tick(3840)));
        Assert.Null(own.PlaceAt(new Tick(5759)));
        Assert.Equal(2, own.PlaceAt(new Tick(5760))?.Phrase.Number);
        Assert.Equal(new TickSpan(Tick.Zero, 7680), Assert.Single(project.Tries).Span);
    }

    /// <summary>The file 1.31 was shown is the file this build saves, field for field.</summary>
    [Fact]
    public void It_is_saved_as_it_was_drawn_up_before_any_build_wrote_it()
    {
        byte[] saved = ProjectFile.Save(ProjectFile.Read(GoldenFiles.Kept(Golden)));

        Assert.True(JsonNode.DeepEquals(Node(GoldenFiles.Kept(Golden)), Node(saved)), Encoding.UTF8.GetString(saved));
        Assert.Equal(saved, ProjectFile.Save(ProjectFile.Read(saved)));
    }

    /// <summary>What a still later build adds to the phrases, or an order of its own, is kept with them.</summary>
    [Fact]
    public void What_a_later_version_adds_to_the_phrases_is_written_back_too()
    {
        JsonObject file = With(static work => work["phrases"]!, "colours", """[{"at": 0, "colour": "blue"}]""");
        file["version"] = ProjectFile.Newest + 1;

        Project read = Read(file);

        Assert.True(read.IsReadOnly);
        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Write(read))));
    }

    [Theory]
    [InlineData("0.625")]
    [InlineData("1")]
    [InlineData("0.1")]
    [InlineData("0.876543")]
    public void The_exact_tempo_is_read_and_written_exactly(string share)
    {
        JsonObject file = With(static work => work["resumePoints"]![0]!, "tempoShare", share);

        Project project = Read(file);

        Assert.Equal(decimal.Parse(share, System.Globalization.CultureInfo.InvariantCulture), Assert.Single(project.ResumePoints).TempoShare);
        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Save(project))));
    }

    [Theory]
    [InlineData("""[{"onset":0,"duration":3840},{"onset":1920,"duration":3840}]""")]
    [InlineData("""[{"onset":0}]""")]
    [InlineData("""[{"onset":0,"duration":0}]""")]
    [InlineData("""[{"onset":0.5,"duration":10}]""")]
    [InlineData("""[{"onset":9000000000000000000,"duration":9000000000000000000}]""")]
    [InlineData("""{"onset":0,"duration":3840}""")]
    [InlineData("null")]
    public void Phrases_over_each_other_or_without_both_ends_or_a_length_are_damage(string spans) =>
        AssertDamaged(With(static work => work["phrases"]!, "spans", spans));

    [Theory]
    [InlineData("0")]
    [InlineData("-1")]
    [InlineData("11")]
    [InlineData("\"0.6\"")]
    public void A_tempo_that_is_no_share_is_damage(string share) =>
        AssertDamaged(With(static work => work["resumePoints"]![0]!, "tempoShare", share));

    [Theory]
    [InlineData("""{}""")]
    [InlineData("""[7]""")]
    [InlineData("""[{"onset":0,"duration":0}]""")]
    [InlineData("""[{"onset":0,"duration":960},{"onset":480,"duration":960}]""")]
    public void Trials_without_a_place_or_over_each_other_are_damage(string tries) =>
        AssertDamaged(With(static work => work, "tries", tries));

    /// <summary>A trial is only kept until the build that shows it: whatever it holds is saved as it came.</summary>
    [Fact]
    public void A_trial_is_saved_with_all_it_holds_and_a_piece_with_none_has_no_field()
    {
        JsonObject file = With(static work => work, "tries", """[{"onset":0,"duration":960,"draft":"d_1","place":"pl_1","variant":"va_1","at":"2027-01-02T09:00:00Z","later":{"kept":[1,2]}}]""");

        Project read = Read(file);

        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Save(read))));
        Assert.False(Node(ProjectFile.Save(read with { Tries = [] }))["workspace"]!.AsObject().ContainsKey("tries"));
    }

    /// <summary>A file of version 27 with a field of version 28, or the other way round, is one no build wrote.</summary>
    [Fact]
    public void The_shape_of_the_other_version_is_damage()
    {
        JsonObject ends = Node(GoldenFiles.Kept(Golden));
        ends["workspace"]!["phrases"]!.AsObject().Remove("spans");
        ends["workspace"]!["phrases"]!["ends"] = new JsonArray(3840);
        AssertDamaged(ends);

        JsonObject spans = Node(GoldenFiles.Kept("v27-phrases.motiff.json"));
        spans["workspace"]!["phrases"]!.AsObject().Remove("ends");
        spans["workspace"]!["phrases"]!["spans"] = new JsonArray();
        AssertDamaged(spans);
    }

    /// <summary>
    /// Every kept piece of the versions before opens with nothing of the musician's lost and is saved as version 28: the
    /// phrases one after another where their boundaries stood, names, parts, bookmarks and the place left off with its
    /// tempo; reading the saved file again changes nothing. The future files are ProjectFileGoldenTests'.
    /// </summary>
    [Fact]
    public void Every_piece_of_an_earlier_version_is_converted_without_loss()
    {
        string[] earlier = [.. Directory.GetFiles(Path.Combine(AppContext.BaseDirectory, "Golden"), "v*.motiff.json").Where(static path => ProjectFile.ReadEnvelope(File.ReadAllBytes(path)).Version < 28 && !path.Contains("-future", StringComparison.Ordinal))];
        Assert.True(earlier.Length > 100);
        int withPhrases = 0;
        foreach (string path in earlier)
        {
            JsonObject before = Node(File.ReadAllBytes(path));
            Project project = ProjectFile.Read(File.ReadAllBytes(path));
            byte[] saved = ProjectFile.Save(project);
            Project again = ProjectFile.Read(saved);

            Assert.False(project.IsReadOnly, path);
            Assert.Empty(project.UnknownFieldsAt(ProjectFile.PhrasesPath));
            Assert.Equal(28, ProjectFile.ReadEnvelope(saved).Version);
            Assert.Equal(saved, ProjectFile.Save(again));
            Assert.Equal(project.Phrases, again.Phrases);
            Assert.Equal(project.Bookmarks, again.Bookmarks);
            if (before["workspace"]?["phrases"]?["ends"] is JsonArray ends && ends.Count > 0)
            {
                withPhrases++;
                Assert.Equal(ends.Select(static end => end!.GetValue<long>()), again.Phrases.Phrases.Select(static phrase => phrase.Span.End.Value));
                Assert.Equal(ends.Select(static end => end!.GetValue<long>()).SkipLast(1).Prepend(0), again.Phrases.Phrases.Select(static phrase => phrase.Span.Onset.Value));
            }

            if (before["workspace"]?["resumePoints"] is JsonArray points)
            {
                Assert.Equal(points.Select(static point => point!["tempoPercent"]!.GetValue<int>() / 100m), again.ResumePoints.Select(static point => point.TempoShare));
            }
        }

        Assert.True(withPhrases >= 3, $"{withPhrases}");
    }

    /// <summary>
    /// The old piece of the acceptance of 1.32: three phrases in a row as 1.30 saved them, two of them named, and bookmarks
    /// with the categories they once had. It opens with the same numbers, names and edges, and the category stays in the file.
    /// </summary>
    [Fact]
    public void An_old_piece_with_touching_phrases_names_and_bookmarks_with_categories_opens_as_it_was()
    {
        JsonObject old = Node(GoldenFiles.Kept("v27-phrases.motiff.json"));
        old["workspace"]!["bookmarks"] = Node(GoldenFiles.Kept("v27-worked.motiff.json"))["workspace"]!["bookmarks"]!.DeepClone();
        Assert.NotEqual("""{"all":[],"current":null}""", old["workspace"]!["bookmarks"]!.ToJsonString());

        Project read = Read(old);

        Assert.Equal([(1, 0L, 2880L, "Вопрос"), (2, 2880, 5760, "Ответ"), (3, 5760, 10560, null)], read.Phrases.Phrases.Select(static phrase => (phrase.Number, phrase.Span.Onset.Value, phrase.Span.End.Value, phrase.Name)));
        Assert.True(JsonNode.DeepEquals(old["workspace"]!["bookmarks"], Node(ProjectFile.Save(read))["workspace"]!["bookmarks"]));

        // The line two touching phrases share moves both, as before.
        OwnPhrases moved = read.Phrases.Move(new Tick(2880), new Tick(3840));
        Assert.Equal([(0L, 3840L), (3840, 5760), (5760, 10560)], moved.Spans.Select(static span => (span.Onset.Value, span.End.Value)));
        Assert.Equal(["Вопрос", "Ответ", null], moved.Phrases.Select(static phrase => phrase.Name));
    }
}