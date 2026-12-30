using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Two devices' labels of приёмы merged (decision record 0044): by place and name, one put on both devices kept once,
/// one taken off or renamed on one device gone from the other's copy, and never a conflict, so no «previous copy» of the
/// piece is ever made for a label.
/// </summary>
public class LabelsMergeTests
{
    private static readonly DateTimeOffset s_now = new(2026, 12, 14, 9, 0, 0, TimeSpan.Zero);

    private static readonly TickSpan s_leap = new(new Tick(0), 3840);

    private static readonly TickSpan s_episode = new(new Tick(15360), 7680);

    private static Project Labelled(Project project, TickSpan span, string name, int minutes) =>
        project with { Labels = PlaceLabels.Added(project.Labels, span, name, s_now.AddMinutes(minutes)) };

    private static SyncResolution Resolve(Project here, DateTimeOffset savedHere, Project online, DateTimeOffset savedOnline, Project? @base) =>
        ProjectSync.Resolve(here, savedHere, online, savedOnline, ProjectMergeTests.CopyTitle, "p_copy", null, @base);

    private static IEnumerable<(TickSpan, string)> Labels(Project project) => project.Labels.Select(static label => (label.Span, label.Name));

    [Fact]
    public void Labels_put_on_two_devices_are_all_kept_and_one_put_on_both_is_one()
    {
        Project @base = Labelled(ProjectMergeTests.Piece(), s_leap, "перелёт левой", 0);
        Project here = Labelled(Labelled(@base, s_episode, "сексты", 20), s_leap, "трель", 21);
        Project online = Labelled(Labelled(@base, s_episode, "Сексты", 10), s_episode, "тихие повторы", 11);

        foreach (Project? before in new[] { @base, null })
        {
            foreach (bool hereWins in new[] { true, false })
            {
                SyncResolution resolved = Resolve(here, s_now.AddMinutes(hereWins ? 30 : 0), online, s_now.AddMinutes(hereWins ? 0 : 30), before);

                Assert.True(resolved.Merged);
                Assert.Empty(resolved.Conflicts);
                Assert.Null(resolved.PreviousCopy);
                Assert.True(resolved.Upload);
                Assert.Equal(
                    [(s_leap, "перелёт левой"), (s_leap, "трель"), (s_episode, hereWins ? "сексты" : "Сексты"), (s_episode, "тихие повторы")],
                    Labels(resolved.Kept));
                // The label both put is kept once, put when the earlier was.
                Assert.Equal(s_now.AddMinutes(10), resolved.Kept.Labels.Single(static label => label.Key == "сексты").At);
            }
        }
    }

    [Fact]
    public void A_label_taken_off_on_one_device_goes_with_a_base_and_comes_back_without_one()
    {
        Project @base = Labelled(Labelled(ProjectMergeTests.Piece(), s_leap, "перелёт левой", 0), s_episode, "сексты", 1);
        Project here = @base with { Labels = PlaceLabels.Removed(@base.Labels, s_episode, "сексты") };
        Project online = Labelled(@base, s_episode, "трель", 5);

        Assert.Equal([(s_leap, "перелёт левой"), (s_episode, "трель")], Labels(Resolve(here, s_now.AddMinutes(30), online, s_now, @base).Kept));
        Assert.Equal([(s_leap, "перелёт левой"), (s_episode, "сексты"), (s_episode, "трель")], Labels(Resolve(here, s_now.AddMinutes(30), online, s_now, null).Kept));
    }

    [Fact]
    public void A_rename_on_one_device_reaches_the_places_the_other_did_not_touch()
    {
        Project @base = Labelled(Labelled(ProjectMergeTests.Piece(), s_leap, "перелёт левой", 0), s_episode, "перелёт левой", 1);
        Project here = @base with { Labels = PlaceLabels.Renamed(@base.Labels, "перелёт левой", "скачки") };
        Project online = Labelled(@base, s_leap, "сексты", 5);

        SyncResolution resolved = Resolve(here, s_now.AddMinutes(30), online, s_now, @base);

        Assert.Empty(resolved.Conflicts);
        Assert.Null(resolved.PreviousCopy);
        Assert.Equal([(s_leap, "скачки"), (s_leap, "сексты"), (s_episode, "скачки")], Labels(resolved.Kept));
    }

    [Fact]
    public void The_labels_are_the_players_field_merged_on_the_project_and_compared_between_copies_of_one_piece()
    {
        Assert.Equal(FieldClass.Player, MergeRules.Class(MergeRules.LabelsPath));
        Assert.Equal("project", MergeRules.MergedBy(MergeRules.LabelsPath));
        Assert.Contains(MergeRules.LabelsPath, SamePiece.Compared);
        // A copy whose labels the other holds adds nothing; one with a label of its own does.
        Project keeper = Labelled(Labelled(ProjectMergeTests.Piece(), s_leap, "перелёт левой", 0), s_episode, "сексты", 1);
        Assert.True(SamePiece.AddsNothingTo(Labelled(ProjectMergeTests.Piece(), s_leap, "Перелет левой", 0), keeper));
        Assert.False(SamePiece.AddsNothingTo(Labelled(ProjectMergeTests.Piece(), s_leap, "трель", 0), keeper));
    }

    [Fact]
    public void A_sign_led_on_one_device_stands_there_on_both_and_the_one_led_on_both_as_on_the_copy_kept()
    {
        Project @base = Labelled(ProjectMergeTests.Piece(), s_leap, "перелёт левой", 0);
        Project led(int above) => @base with { Labels = PlaceLabels.Moved(@base.Labels, s_leap, s_leap, new LabelSign(new Tick(960), above)) };

        LabelSign? kept(Project here, Project online) => Resolve(here, s_now.AddMinutes(30), online, s_now, @base).Kept.Labels.Single().Sign;
        Assert.Equal(300, kept(led(300), @base)?.Above);
        Assert.Equal(300, kept(@base with { Bookmarks = [] }, led(300))?.Above);
        Assert.Equal(300, kept(led(300), led(700))?.Above);
    }
}