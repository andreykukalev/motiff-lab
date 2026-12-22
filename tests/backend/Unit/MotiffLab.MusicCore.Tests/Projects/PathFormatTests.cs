using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The path memory in the project file (version 22, decision record 0040; the door «Сам», "tryFirst", since version 23):
/// "workspace.path", the places the player worked at with the doors passed, read and written back; none in a file of 21 or
/// earlier; a file of 22 read as it was; a place with a later build's door kept whole as unknown; damage refused; a later
/// build's file keeping it read-only.
/// </summary>
public class PathFormatTests
{
    private const string Golden = "v25-path.motiff.json";

    private static readonly DateTimeOffset s_now = new(2026, 12, 8, 10, 0, 0, TimeSpan.Zero);

    private static readonly TickSpan s_opening = TickSpan.FromBounds(new Tick(960), new Tick(960 + (2 * 1920)));

    private static readonly TickSpan s_turn = TickSpan.FromBounds(new Tick(960 + (4 * 1920)), new Tick(960 + (4 * 1920) + 1680));

    /// <summary>
    /// The recording of <see cref="EditsAndMetersFormatTests"/> with two places worked at: its opening heard whole and taken by
    /// hand, then the first 7/8 bar opened to understand and tried first, the notes closed and opened (v1.18).
    /// </summary>
    private static Project Worked() => ProjectFile.Read(GoldenFiles.Kept("v25-edits-meters.motiff.json"))
        .WithPathStep(s_opening, PathDoor.Listen, s_now)
        .WithPathStep(s_opening, PathDoor.HowToPlay, s_now.AddMinutes(4))
        .WithPathStep(s_turn, PathDoor.Understand, s_now.AddMinutes(9))
        .WithPathStep(s_turn, PathDoor.TryFirst, s_now.AddMinutes(12));

    private static JsonObject File() => JsonNode.Parse(GoldenFiles.Kept(Golden))!.AsObject();

    private static JsonArray Places(JsonObject file) => file["workspace"]!["path"]!.AsArray();

    private static Project Read(JsonNode file) => ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_unchanged()
    {
        GoldenFiles.AssertIs(Golden, ProjectFile.Write(Worked()), ["v23-path.motiff.json", "v24-path.motiff.json"]);

        Project project = ProjectFile.Read(GoldenFiles.Kept(Golden));
        Assert.Equal(Worked().PathPlaces, project.PathPlaces);
        PathPlace opening = project.PathPlaces[0];
        Assert.Equal((s_opening, PathDoor.HowToPlay, PathDoor.Understand), (opening.Span, opening.Last, opening.Next(tried: false)));
        Assert.Equal([PathDoor.Listen, PathDoor.HowToPlay], opening.Doors);
        Assert.Equal(s_turn, PathMemory.Latest(project.PathPlaces)!.Span);
        Assert.Equal("[\"listen\",\"howToPlay\"]", Places(File())[0]!["doors"]!.ToJsonString());
        Assert.Equal(("[\"tryFirst\",\"understand\"]", "tryFirst"), (Places(File())[1]!["doors"]!.ToJsonString(), Places(File())[1]!["last"]!.GetValue<string>()));
        // «Сам» was passed on this piece, so it is advised where it was not (the 1.18 plan's default 2).
        Assert.Equal(PathDoor.TryFirst, opening.Next(PathMemory.Tried(project.PathPlaces)));
    }

    [Fact]
    public void A_file_of_version_22_reads_as_it_was_and_is_written_as_this_version()
    {
        byte[] earlier = GoldenFiles.Kept("v22-path.motiff.json");
        JsonObject written = JsonNode.Parse(ProjectFile.Write(ProjectFile.Read(earlier)))!.AsObject();
        JsonObject expected = GoldenFiles.AsThisVersion(JsonNode.Parse(earlier)!.AsObject());

        Assert.True(JsonNode.DeepEquals(expected, written), "the version 22 file is written back with only its version and its phrases changed");
        Assert.DoesNotContain(PathDoor.TryFirst, ProjectFile.Read(earlier).PathPlaces.SelectMany(static place => place.Doors));
    }

    [Fact]
    public void A_file_of_version_21_opens_with_no_places_and_a_project_with_none_writes_no_path()
    {
        Project earlier = ProjectFile.Read(GoldenFiles.Kept("v21-edits-meters.motiff.json"));

        Assert.Empty(earlier.PathPlaces);
        Assert.Null(JsonNode.Parse(ProjectFile.Write(earlier))!["workspace"]!["path"]);
    }

    [Fact]
    public void A_place_with_a_door_this_build_does_not_know_is_kept_whole_and_written_back_where_it_stood()
    {
        JsonObject file = File();
        Places(file)[0]!["doors"]!.AsArray().Add(UnknownValueTests.UnknownValue);

        Project project = Read(file);

        Assert.Equal([s_turn], project.PathPlaces.Select(static place => place.Span));
        Assert.Equal(file.ToJsonString(), JsonNode.Parse(ProjectFile.Write(project))!.ToJsonString());
    }

    [Theory]
    [InlineData("[]", "listen")]
    [InlineData("[\"listen\",\"listen\"]", "listen")]
    [InlineData("[\"listen\"]", "own")]
    [InlineData("[3]", "listen")]
    public void A_place_with_no_door_a_door_twice_or_a_last_door_not_passed_is_damage(string doors, string last)
    {
        JsonObject file = File();
        Places(file)[0]!["doors"] = JsonNode.Parse(doors);
        Places(file)[0]!["last"] = last;

        Assert.Throws<ProjectFileException>(() => Read(file));
    }

    [Fact]
    public void Two_places_on_one_span_read_as_one_with_the_doors_of_both()
    {
        JsonObject file = File();
        JsonNode again = Places(file)[0]!.DeepClone();
        again["doors"] = new JsonArray("own");
        again["last"] = "own";
        again["at"] = s_now.AddHours(1).ToString("O", System.Globalization.CultureInfo.InvariantCulture);
        Places(file).Add(again);

        PathPlace opening = Read(file).PathPlaces[0];

        Assert.Equal(2, Read(file).PathPlaces.Count);
        Assert.Equal([PathDoor.Listen, PathDoor.HowToPlay, PathDoor.Own], opening.Doors);
        Assert.Equal((PathDoor.Own, s_now.AddHours(1)), (opening.Last, opening.At));
    }

    [Fact]
    public void A_later_builds_file_keeps_its_places_read_only_and_writes_them_back()
    {
        JsonObject file = File();
        file["version"] = ProjectFile.Version + 1;

        Project later = Read(file);

        Assert.NotNull(later.Newer);
        Assert.Equal(Worked().PathPlaces, later.PathPlaces);
        Assert.Equal(file.ToJsonString(), JsonNode.Parse(ProjectFile.Write(later))!.ToJsonString());
    }
}