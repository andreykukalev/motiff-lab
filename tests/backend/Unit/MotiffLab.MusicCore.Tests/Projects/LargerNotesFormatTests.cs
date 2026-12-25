using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The «Ноты крупнее» step in the project file (version 1.7, project file 19, the score-reading spec 4.3;
/// docs/project-file.md, "Workspace"): "workspace"."largerNotes", left out at 0, brought into -4 to 10 on reading (below 0 since version 26, #1332).
/// </summary>
public class LargerNotesFormatTests
{
    private static JsonObject Worked() => JsonNode.Parse(GoldenFiles.Kept("v26-worked.motiff.json"))!.AsObject();

    private static Project Read(JsonObject file) => ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

    private static JsonObject Written(Project project) => JsonNode.Parse(ProjectFile.Write(project))!.AsObject();

    [Fact]
    public void The_step_is_written_in_the_workspace_before_the_motifs_and_reads_back_the_same()
    {
        Project project = Read(Worked()) with { LargerNotes = 7 };

        JsonObject workspace = Written(project)["workspace"]!.AsObject();

        Assert.Equal(7, workspace["largerNotes"]!.GetValue<int>());
        List<string> fields = [.. workspace.Select(static field => field.Key)];
        Assert.Equal(fields.IndexOf("motifs") - 1, fields.IndexOf("largerNotes"));
        Assert.Equal(7, ProjectFile.Read(ProjectFile.Write(project)).LargerNotes);
        Assert.Equal(26, Written(project)["version"]!.GetValue<int>());
    }

    [Fact]
    public void At_step_0_the_file_has_no_step_and_the_piece_shows_the_a4_layout()
    {
        Project project = Read(Worked());

        Assert.Equal(0, project.LargerNotes);
        Assert.False(Written(project)["workspace"]!.AsObject().ContainsKey("largerNotes"));
        Assert.False(Written(project with { LargerNotes = 3 } with { LargerNotes = 0 })["workspace"]!.AsObject().ContainsKey("largerNotes"));
    }

    /// <summary>Smaller notes than the A4 layout's (#1332): the step below 0 is kept as the others are.</summary>
    [Fact]
    public void A_step_below_the_a4_layout_is_written_and_reads_back_the_same()
    {
        Project project = Read(Worked()).WithLargerNotes(-2);

        Assert.Equal(-2, Written(project)["workspace"]!["largerNotes"]!.GetValue<int>());
        Assert.Equal(-2, ProjectFile.Read(ProjectFile.Write(project)).LargerNotes);
    }

    /// <summary>A whole number outside -4 to 10 is brought into it on reading: a later build's larger step reads as the largest here.</summary>
    [Theory]
    [InlineData(-9, -4)]
    [InlineData(-4, -4)]
    [InlineData(0, 0)]
    [InlineData(10, 10)]
    [InlineData(25, 10)]
    public void A_step_out_of_range_is_clamped_on_reading(int step, int read)
    {
        JsonObject file = Worked();
        file["workspace"]!["largerNotes"] = step;

        Assert.Equal(read, Read(file).LargerNotes);
    }

    [Theory]
    [InlineData("2.5")]
    [InlineData("7.0")]
    [InlineData("1e20")]
    [InlineData("\"big\"")]
    [InlineData("null")]
    [InlineData("true")]
    public void A_step_that_is_not_a_whole_number_makes_the_file_damaged(string value)
    {
        JsonObject file = Worked();
        file["workspace"]!["largerNotes"] = JsonNode.Parse(value);

        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => Read(file));

        Assert.Equal("This project file is damaged: its largerNotes cannot be read.", refused.Message);
    }

    /// <summary>
    /// A later version's file opens read-only: its step reads into -4 to 10 here (0 when it is not a whole number) and is
    /// written back as the file held it, as its other fields are (0026 S6), until the player sets one here.
    /// </summary>
    [Theory]
    [InlineData("25", 10)]
    [InlineData("7.5", 0)]
    [InlineData("\"big\"", 0)]
    public void A_later_versions_step_is_read_into_range_and_written_back_as_its_file_held_it(string value, int read)
    {
        JsonObject file = JsonNode.Parse(GoldenFiles.Kept("v27-future.motiff.json"))!.AsObject();
        file["workspace"]!["largerNotes"] = JsonNode.Parse(value);

        Project project = Read(file);

        Assert.True(project.IsReadOnly);
        Assert.Equal(read, project.LargerNotes);
        Assert.Equal(value, Written(project)["workspace"]!["largerNotes"]!.ToJsonString());
        Assert.Equal("3", Written(project.WithLargerNotes(3))["workspace"]!["largerNotes"]!.ToJsonString());
        Assert.False(Written(project.WithLargerNotes(0))["workspace"]!.AsObject().ContainsKey("largerNotes"));
    }

    /// <summary>A file of version 18 or earlier has no step: it opens at 100 %, as the build that wrote it showed it.</summary>
    [Theory]
    [InlineData("v18-worked.motiff.json")]
    [InlineData("v17-worked.motiff.json")]
    [InlineData("v15-worked.motiff.json")]
    public void A_file_before_version_19_reads_with_no_step(string golden) =>
        Assert.Equal(0, ProjectFile.Read(GoldenFiles.Kept(golden)).LargerNotes);

    /// <summary>A choice of how the piece is shown, as whether the corrections are off: in a merge the copy saved last says it, never a conflict.</summary>
    [Fact]
    public void The_step_is_bookkeeping_for_the_sync() =>
        Assert.Equal(FieldClass.Bookkeeping, MergeRules.Class("workspace.largerNotes"));

    [Fact]
    public void The_steps_go_by_ten_per_cent_from_60_to_200_of_the_a4_layout()
    {
        Assert.Equal((60, 100, 170, 200), (LargerNotes.Percent(LargerNotes.MinStep), LargerNotes.Percent(0), LargerNotes.Percent(7), LargerNotes.Percent(LargerNotes.MaxStep)));
        Assert.True(LargerNotes.IsValid(-4) && LargerNotes.IsValid(0) && LargerNotes.IsValid(10));
        Assert.False(LargerNotes.IsValid(-5) || LargerNotes.IsValid(11));
    }
}