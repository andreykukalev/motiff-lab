using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Two devices' path memory merged (decision record 0040, the 1.16 plan's lead decision 1): place by place, the doors of
/// one place united and the later time saying the last door, never a conflict; a place with a later build's door on the
/// copy that lost stops the merge, as a draft's would (<see cref="ProjectMergeTests"/>).
/// </summary>
public class PathMergeTests
{
    private static readonly DateTimeOffset s_now = new(2026, 12, 8, 9, 0, 0, TimeSpan.Zero);

    private static readonly TickSpan s_opening = new(new Tick(0), 3840);

    private static SyncResolution Resolve(Project here, DateTimeOffset savedHere, Project online, DateTimeOffset savedOnline, Project? @base) =>
        ProjectSync.Resolve(here, savedHere, online, savedOnline, ProjectMergeTests.CopyTitle, "p_copy", null, @base);

    [Fact]
    public void Two_devices_places_of_the_path_merge_their_doors_united_and_the_later_time_says_the_last_door()
    {
        TickSpan middle = new(new Tick(15360), 7680);
        Project @base = ProjectMergeTests.Piece().WithPathStep(s_opening, PathDoor.Listen, s_now);
        Project here = @base.WithPathStep(s_opening, PathDoor.HowToPlay, s_now.AddMinutes(20));
        Project online = @base.WithPathStep(s_opening, PathDoor.Understand, s_now.AddMinutes(10)).WithPathStep(middle, PathDoor.Own, s_now.AddMinutes(11));

        foreach (Project? before in new[] { @base, null })
        {
            // The online copy, saved last, wins the file; the later step, made here, still says the last door.
            SyncResolution resolved = Resolve(online, s_now.AddMinutes(30), here, s_now, before);
            Assert.True(resolved.Merged);
            Assert.Empty(resolved.Conflicts);
            Assert.Null(resolved.PreviousCopy);
            Assert.Equal([s_opening, middle], resolved.Kept.PathPlaces.Select(static place => place.Span));
            PathPlace first = resolved.Kept.PathPlaces[0];
            Assert.Equal([PathDoor.Listen, PathDoor.HowToPlay, PathDoor.Understand], first.Doors);
            Assert.Equal((PathDoor.HowToPlay, s_now.AddMinutes(20)), (first.Last, first.At));
        }
    }

    [Fact]
    public void A_place_with_a_later_builds_door_on_the_copy_that_lost_stops_the_merge_and_stays_beside()
    {
        // Decision record 0040, consequences: as for a draft, such a place is not merged in, so the merge is not sent.
        Project @base = ProjectMergeTests.Piece();
        Project here = @base.WithPathStep(s_opening, PathDoor.Listen, s_now);
        JsonObject file = JsonNode.Parse(ProjectFile.Write(@base.WithPathStep(s_opening, PathDoor.Own, s_now)))!.AsObject();
        file["workspace"]!["path"]![0]!["doors"]!.AsArray().Add(UnknownValueTests.UnknownValue);
        Project online = ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

        Assert.Null(ProjectMerge.Merged(here, online, @base));
        SyncResolution resolved = Resolve(here, s_now.AddMinutes(5), online, s_now, @base);
        Assert.False(resolved.Upload);
        Assert.NotNull(resolved.PreviousCopy);
    }
}