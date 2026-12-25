using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The labels' words kept beside the pieces (brief 4.11.10; decision record 0044; docs/labels-file.md): their edits, the
/// file's layout, its golden files, the tolerant reader and a later version read-only.
/// </summary>
public class LabelWordsTests
{
    private static readonly DateTimeOffset s_day = new(2026, 12, 14, 9, 0, 0, TimeSpan.Zero);

    private static LabelWord Word(string name, int day) => new(name, s_day.AddDays(day));

    private static LabelWords Two() => LabelWords.None.With([Word("перелёт левой", 0), Word("сексты", 1)]);

    private static byte[] Golden(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Golden", name));

    private static JsonObject Kept(string name) => JsonNode.Parse(Golden(name))!.AsObject();

    private static LabelWords Read(string file) => LabelWordsFile.Read(Encoding.UTF8.GetBytes(file));

    [Fact]
    public void A_word_put_again_keeps_its_first_spelling_and_takes_the_later_time()
    {
        LabelWords words = Two().With([Word("ПЕРЕЛЕТ  левой", 3), Word("трель", 2), Word("сексты", 0)]);

        Assert.Equal([Word("перелёт левой", 3), Word("сексты", 1), Word("трель", 2)], words.All);
        Assert.Same(words, words.With([Word("трель", 1)]));
    }

    [Fact]
    public void A_word_is_renamed_onto_another_as_one_and_goes_when_it_is_deleted()
    {
        Assert.Equal([Word("скачки", 0), Word("сексты", 1)], Two().Renamed("ПЕРЕЛЕТ левой", " скачки ").All);
        Assert.Equal([Word("Сексты", 1)], Two().Renamed("перелёт левой", "Сексты").All);
        Assert.Equal([Word("Перелет левой", 0), Word("сексты", 1)], Two().Renamed("перелёт левой", "Перелет левой").All);
        Assert.Equal([Word("сексты", 1)], Two().Deleted("перелет левой").All);
        LabelWords words = Two();
        Assert.Same(words, words.Renamed("трель", "скачки"));
        Assert.Same(words, words.Deleted("трель"));
        Assert.Throws<ArgumentException>(() => Two().Renamed("сексты", " "));
    }

    [Fact]
    public void The_writer_makes_the_golden_file_and_reads_it_back_the_same()
    {
        byte[] written = LabelWordsFile.Write(Two());
        if (Environment.GetEnvironmentVariable("MOTIFF_UPDATE_SNAPSHOTS") == "1")
        {
            File.WriteAllBytes(Path.Combine(Path.GetDirectoryName(Path.GetDirectoryName(SourcePath()))!, "Golden", "v1-worked.labels.json"), written);
            return;
        }

        Assert.Equal(GoldenFiles.Text(Golden("v1-worked.labels.json")), GoldenFiles.Text(written));
        Assert.Equal(Two(), LabelWordsFile.Read(written));
        Assert.Equal(written, LabelWordsFile.Save(LabelWordsFile.Read(written)));
    }

    /// <summary>The future file: the golden with version 2 and unknown fields at the top and in a word; a test checks it is exactly that.</summary>
    [Fact]
    public void A_later_version_this_build_may_read_opens_read_only_and_is_written_back_whole_but_never_saved()
    {
        JsonObject expected = Kept("v1-worked.labels.json");
        expected["version"] = 2;
        expected["labels"]![0]!["future"] = new JsonObject { ["colour"] = "brass" };
        expected["future"] = new JsonArray(1, 2);
        Assert.Equal(expected.ToJsonString(), Kept("v2-future.labels.json").ToJsonString());

        LabelWords future = LabelWordsFile.Read(Golden("v2-future.labels.json"));

        Assert.Equal(new NewerFile(2, 1), future.Newer);
        Assert.Equal(GoldenFiles.Text(Golden("v2-future.labels.json")), GoldenFiles.Text(LabelWordsFile.Write(future)));
        Assert.True(Assert.Throws<ProjectFileException>(() => LabelWordsFile.Save(future)).ReadOnly);
    }

    [Fact]
    public void Unknown_fields_of_this_version_stay_through_an_edit()
    {
        JsonObject file = Kept("v1-worked.labels.json");
        file["labels"]![1]!["future"] = true;
        file["future"] = "later";
        LabelWords read = Read(file.ToJsonString());
        Assert.Equal([new UnknownField("future", "true")], read.All[1].Unknown);

        JsonNode saved = JsonNode.Parse(LabelWordsFile.Save(read.With([Word("сексты", 9)]).Renamed("сексты", "терции")))!;

        Assert.Equal("терции", saved["labels"]![1]!["name"]!.GetValue<string>());
        Assert.True(saved["labels"]![1]!["future"]!.GetValue<bool>());
        Assert.Equal("later", saved["future"]!.GetValue<string>());
    }

    [Theory]
    [InlineData("""{"format":"motiff-lab-playlists","version":1,"minReader":1,"labels":[]}""", "not a Motiff Lab labels file")]
    [InlineData("""{"format":"motiff-lab-labels","version":3,"minReader":2,"labels":[]}""", "saved by a newer version")]
    [InlineData("""{"format":"motiff-lab-labels","version":1,"minReader":1}""", "labels")]
    [InlineData("""{"format":"motiff-lab-labels","version":1,"minReader":1,"labels":[{"name":" ","at":"2026-12-14T09:00:00Z"}]}""", "names")]
    [InlineData("""{"format":"motiff-lab-labels","version":1,"minReader":1,"labels":[{"name":"трель","at":"soon"}]}""", "at")]
    [InlineData("""{"format":"motiff-lab-labels","version":1,"minReader":1,"labels":[{"name":"перелёт","at":"2026-12-14T09:00:00Z"},{"name":"Перелет","at":"2026-12-14T09:00:00Z"}]}""", "ids")]
    [InlineData("not json", "not valid JSON")]
    public void A_file_that_cannot_be_read_is_refused_with_why(string text, string reason)
    {
        Assert.Contains(reason, Assert.Throws<ProjectFileException>(() => Read(text)).Message, StringComparison.Ordinal);
    }

    private static string SourcePath([System.Runtime.CompilerServices.CallerFilePath] string source = "") => source;
}