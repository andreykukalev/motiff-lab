using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Assistant.Observations;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.Projects;

namespace MotiffLab.MusicCore.Tests.Assistant.Observations;

/// <summary>The file of the musician's own observations (docs/observations-file.md): its layout, its golden files, the tolerant reader and a later version read-only.</summary>
public class ObservationsFileTests
{
    private static OwnObservations Read(string file) => ObservationsFile.Read(Encoding.UTF8.GetBytes(file));

    private static byte[] Golden(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Golden", name));

    private static JsonObject Kept(string name) => JsonNode.Parse(Golden(name))!.AsObject();

    [Fact]
    public void The_writer_makes_the_golden_file_and_reads_it_back_the_same()
    {
        byte[] written = ObservationsFile.Write(OwnObservationsTests.Two());
        if (Environment.GetEnvironmentVariable("MOTIFF_UPDATE_SNAPSHOTS") == "1")
        {
            File.WriteAllBytes(Path.Combine(Path.GetDirectoryName(Path.GetDirectoryName(Path.GetDirectoryName(SourcePath()))!)!, "Golden", "v1-worked.observations.json"), written);
            return;
        }

        Assert.Equal(GoldenFiles.Text(Golden("v1-worked.observations.json")), GoldenFiles.Text(written));
        Assert.Equal(OwnObservationsTests.Two(), ObservationsFile.Read(written));
        Assert.Equal(written, ObservationsFile.Save(ObservationsFile.Read(written)));
    }

    /// <summary>The future file: the golden with version 2 and unknown fields at the top and in an observation; a test checks it is exactly that.</summary>
    [Fact]
    public void A_later_version_this_build_may_read_opens_read_only_and_is_written_back_whole_but_never_saved()
    {
        JsonObject expected = Kept("v1-worked.observations.json");
        expected["version"] = 2;
        expected["observations"]![0]!["future"] = new JsonObject { ["piece"] = "p_a" };
        expected["future"] = new JsonArray(1, 2);
        Assert.Equal(expected.ToJsonString(), Kept("v2-future.observations.json").ToJsonString());

        OwnObservations future = ObservationsFile.Read(Golden("v2-future.observations.json"));

        Assert.Equal(new NewerFile(2, 1), future.Newer);
        Assert.Equal(GoldenFiles.Text(Golden("v2-future.observations.json")), GoldenFiles.Text(ObservationsFile.Write(future)));
        Assert.True(Assert.Throws<ProjectFileException>(() => ObservationsFile.Save(future)).ReadOnly);
    }

    [Fact]
    public void Unknown_fields_of_this_version_stay_through_an_edit()
    {
        JsonObject file = Kept("v1-worked.observations.json");
        file["observations"]![1]!["future"] = true;
        file["future"] = "later";
        OwnObservations read = Read(file.ToJsonString());
        Assert.Equal([new UnknownField("future", "true")], read.Find("obs_0002")!.Unknown);

        JsonNode saved = JsonNode.Parse(ObservationsFile.Save(read.Edited("obs_0002", "Иначе", OwnObservationsTests.Later)))!;

        Assert.True(saved["observations"]![1]!["future"]!.GetValue<bool>());
        Assert.Equal("later", saved["future"]!.GetValue<string>());
    }

    [Fact]
    public void A_file_a_later_build_may_not_read_is_refused_in_both_languages()
    {
        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => Read("""{"format":"motiff-lab-observations","version":3,"minReader":2,"observations":[]}"""));

        Assert.Contains("These observations were saved by a newer version", refused.Message, StringComparison.Ordinal);
        Assert.Contains("Эти наблюдения сохранены более новой версией", refused.Text(Words.Russian), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("""{"format":"motiff-lab-playlists","version":1,"minReader":1,"observations":[]}""", "not a Motiff Lab observations file")]
    [InlineData("""{"format":"motiff-lab-observations","version":1,"minReader":1}""", "observations")]
    [InlineData("""{"format":"motiff-lab-observations","version":1,"minReader":1,"observations":["words"]}""", "observations")]
    [InlineData("""{"format":"motiff-lab-observations","version":1,"minReader":1,"observations":[{"id":"","text":"a","createdAt":"2026-12-22T10:00:00Z","updatedAt":"2026-12-22T10:00:00Z"}]}""", "ids")]
    [InlineData("""{"format":"motiff-lab-observations","version":1,"minReader":1,"observations":[{"id":"obs_1","text":" ","createdAt":"2026-12-22T10:00:00Z","updatedAt":"2026-12-22T10:00:00Z"}]}""", "texts")]
    [InlineData("""{"format":"motiff-lab-observations","version":1,"minReader":1,"observations":[{"id":"obs_1","text":"a","createdAt":"soon","updatedAt":"2026-12-22T10:00:00Z"}]}""", "createdAt")]
    [InlineData("""{"format":"motiff-lab-observations","version":1,"minReader":1,"observations":[{"id":"obs_1","text":"a","createdAt":"2026-12-22T10:00:00Z"}]}""", "updatedAt")]
    [InlineData("not json", "not valid JSON")]
    public void A_damaged_file_is_refused_with_what_cannot_be_read(string text, string reason)
    {
        Assert.Contains(reason, Assert.Throws<ProjectFileException>(() => Read(text)).Message, StringComparison.Ordinal);
    }

    private static string SourcePath([System.Runtime.CompilerServices.CallerFilePath] string source = "") => source;
}