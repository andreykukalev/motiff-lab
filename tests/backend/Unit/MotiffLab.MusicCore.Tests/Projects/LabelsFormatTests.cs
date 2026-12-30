using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The labels of приёмы in the project file (version 25 in place, decision record 0044): "labels" of the workspace as it
/// is written and read back, left out while the piece has none so every file without labels stays as it was, what makes
/// the file damaged, and the labels following the music into other working notes.
/// </summary>
public class LabelsFormatTests
{
    private const string Golden = "v28-labels.motiff.json";

    private static readonly DateTimeOffset s_now = new(2026, 12, 14, 9, 0, 0, TimeSpan.Zero);

    private static readonly PlaceLabel[] s_labels =
    [
        new(new TickSpan(new Tick(2880), 2880), "перелёт левой", s_now),
        new(new TickSpan(new Tick(2880), 2880), "сексты", s_now.AddDays(1)),
        new(new TickSpan(new Tick(7200), 1440), "перелёт левой", s_now.AddDays(3)),
    ];

    private static Project Worked() => ProjectFile.Read(GoldenFiles.Kept("v28-worked.motiff.json"));

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static byte[] With(string labels)
    {
        JsonObject file = Node(ProjectFile.Write(Worked()));
        file["workspace"]!["labels"] = JsonNode.Parse(labels);
        return Encoding.UTF8.GetBytes(file.ToJsonString());
    }

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_as_the_same_labels()
    {
        byte[] written = ProjectFile.Write(Worked() with { Labels = s_labels });

        GoldenFiles.AssertIs(Golden, written, ["v25-labels.motiff.json", "v26-labels.motiff.json", "v27-labels.motiff.json"]);
        Project read = ProjectFile.Read(written);
        Assert.Equal(s_labels, read.Labels);
        Assert.Equal(written, ProjectFile.Write(read));
        Assert.Equal((ProjectFile.Version, ProjectFile.MinReader), (Node(written)["version"]!.GetValue<int>(), Node(written)["minReader"]!.GetValue<int>()));
        Assert.Equal(
            """[{"onset":2880,"duration":2880,"name":"перелёт левой","at":"2026-12-14T09:00:00.0000000+00:00"},{"onset":2880,"duration":2880,"name":"сексты","at":"2026-12-15T09:00:00.0000000+00:00"},{"onset":7200,"duration":1440,"name":"перелёт левой","at":"2026-12-17T09:00:00.0000000+00:00"}]""",
            Node(written)["workspace"]!["labels"]!.ToJsonString(new() { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
    }

    [Fact]
    public void A_piece_with_no_labels_writes_none_so_a_file_without_them_is_as_it_was()
    {
        byte[] kept = GoldenFiles.Kept("v28-worked.motiff.json");

        Assert.Empty(ProjectFile.Read(kept).Labels);
        Assert.Null(Node(ProjectFile.Write(Worked()))["workspace"]!["labels"]);
        Assert.Equal(GoldenFiles.Text(kept), GoldenFiles.Text(ProjectFile.Write(ProjectFile.Read(kept))));
        // The last label taken off leaves the file with no "labels" again.
        Project cleared = ProjectFile.Read(ProjectFile.Write(Worked() with { Labels = s_labels })) with { Labels = [] };
        Assert.Equal(GoldenFiles.Text(kept), GoldenFiles.Text(ProjectFile.Write(cleared)));
    }

    [Fact]
    public void Two_entries_of_one_place_and_name_as_a_merge_can_leave_read_as_one()
    {
        Project read = ProjectFile.Read(With(
            """[{"onset":0,"duration":960,"name":"Перелет левой","at":"2026-12-15T09:00:00.0000000+00:00"},{"onset":0,"duration":960,"name":"перелёт левой","at":"2026-12-14T09:00:00.0000000+00:00"}]"""));

        PlaceLabel label = Assert.Single(read.Labels);
        Assert.Equal(("Перелет левой", s_now), (label.Name, label.At));
    }

    [Theory]
    [InlineData("""{"onset":0}""")]
    [InlineData("""[{"onset":0,"duration":960,"name":"  ","at":"2026-12-14T09:00:00.0000000+00:00"}]""")]
    [InlineData("""[{"onset":0,"duration":0,"name":"сексты","at":"2026-12-14T09:00:00.0000000+00:00"}]""")]
    [InlineData("""[{"onset":-1,"duration":960,"name":"сексты","at":"2026-12-14T09:00:00.0000000+00:00"}]""")]
    [InlineData("""[{"onset":0,"duration":960,"name":"сексты"}]""")]
    [InlineData("""[{"onset":0,"duration":960,"name":7,"at":"2026-12-14T09:00:00.0000000+00:00"}]""")]
    [InlineData("""["сексты"]""")]
    public void Labels_that_are_no_labels_are_damage(string labels)
    {
        Assert.Throws<ProjectFileException>(() => ProjectFile.Read(With(labels)));
    }

    [Fact]
    public void The_copy_saved_online_carries_the_labels()
    {
        Project online = (Worked() with { Labels = s_labels }).ForOnline()!;

        Assert.Equal(s_labels, ProjectFile.Read(ProjectFile.Write(online)).Labels);
    }

    [Fact]
    public void A_sign_the_musician_led_is_kept_and_one_that_is_no_place_is_damage()
    {
        PlaceLabel led = s_labels[0] with { Sign = new LabelSign(new Tick(3360), -250) };
        byte[] written = ProjectFile.Write(Worked() with { Labels = [led] });

        Assert.Equal("""{"tick":3360,"above":-250}""", Node(written)["workspace"]!["labels"]![0]!["sign"]!.ToJsonString());
        Assert.Equal([led], ProjectFile.Read(written).Labels);
        Assert.Throws<ProjectFileException>(() => ProjectFile.Read(With(
            """[{"onset":0,"duration":960,"name":"трель","at":"2026-12-15T09:00:00.0000000+00:00","sign":{"tick":-1,"above":0}}]""")));
    }

    [Fact]
    public void A_sign_goes_with_its_place_into_other_notes_and_back_to_the_pages_where_the_place_no_longer_holds_it()
    {
        PlaceLabel led = s_labels[0] with { Sign = new LabelSign(new Tick(5000), 300) };

        Assert.Equal(new LabelSign(new Tick(6920), 300), led.Following(new TickSpan(new Tick(4800), 2880)).Sign);
        Assert.Null(led.Following(new TickSpan(new Tick(4800), 960)).Sign);
    }
}