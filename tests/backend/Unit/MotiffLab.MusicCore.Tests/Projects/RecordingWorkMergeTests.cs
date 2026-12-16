using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Two devices' work on one recording merged (project file version 24, decision record 0042; 0026 S8): the segments and
/// marks entry by entry, by id, as every entity of the player's; the sound setting by setting; the same entry or the same
/// setting changed on both a conflict the copy saved last wins, the other copy kept beside; and the work following its
/// recording when the two devices know the same file by different ids.
/// </summary>
public class RecordingWorkMergeTests
{
    private const string Recording = "src_rec";

    private const long Length = 183_500;

    private static readonly DateTimeOffset s_now = new(2026, 12, 16, 9, 0, 0, TimeSpan.Zero);

    private static readonly string s_sha = PieceOriginal.Fingerprint("the sound of a take"u8);

    private static PieceOriginal Take(string id, long? durationMs = Length) =>
        new(id, OriginalKind.Audio, "Evening.m4a", OriginalKept.Device, s_now) { Sha256 = s_sha, DurationMs = durationMs };

    private static RecordingSegment Segment(string id, long startMs, long? endMs, string? name = null) => new(id, name, startMs, endMs, s_now);

    private static RecordingWork Work(RecordingSound? sound, params RecordingSegment[] segments) => new() { Segments = segments, Sound = sound ?? RecordingSound.AsRecorded };

    /// <summary>The piece both devices last agreed on: Für Elise with one recording, a segment and a mark on it, a semitone down.</summary>
    private static Project Base() => ProjectMergeTests.Piece().AddOriginal(Take(Recording), null)
        .WithRecording(Recording, Work(new RecordingSound(100, 0, -1, 0), Segment("sg_theme", 12_000, 20_000, "Theme"), Segment("sg_mark", 30_000, null)));

    private static Project With(Project project, Func<RecordingWork, RecordingWork> change, string id = Recording) => project.WithRecording(id, change(project.RecordingOf(id)));

    private static SyncResolution Resolve(Project here, Project online, Project? @base, bool hereWins = true) =>
        ProjectSync.Resolve(here, hereWins ? s_now.AddMinutes(5) : s_now, online, hereWins ? s_now : s_now.AddMinutes(5), ProjectMergeTests.CopyTitle, "p_copy", null, @base);

    private static IEnumerable<(Project? Base, bool HereWins)> Ways(Project @base) => [(@base, true), (@base, false), (null, true), (null, false)];

    [Fact]
    public void Segments_made_on_two_devices_and_different_settings_of_the_sound_are_all_kept_with_no_conflict()
    {
        Project here = With(Base(), work => work.Restore(Segment("sg_here", 60_000, 70_000, "Coda"), Length) with { Sound = new RecordingSound(70, 0, -1, 0) });
        Project online = With(Base(), work => work.Restore(Segment("sg_online", 5_000, null), Length) with { Sound = new RecordingSound(100, 2000, -1, 0) });

        foreach ((Project? before, bool hereWins) in Ways(Base()))
        {
            SyncResolution resolved = Resolve(here, online, before, hereWins);

            Assert.True(resolved.Merged);
            Assert.Empty(resolved.Conflicts);
            Assert.Null(resolved.PreviousCopy);
            Assert.True(resolved.Upload);
            RecordingWork kept = resolved.Kept.RecordingOf(Recording);
            Assert.Equal(["sg_online", "sg_theme", "sg_mark", "sg_here"], kept.Segments.Select(static segment => segment.Id));
            Assert.Equal(new RecordingSound(70, 2000, -1, 0), kept.Sound);
        }
    }

    [Fact]
    public void The_same_segment_changed_on_both_is_a_conflict_the_copy_saved_last_wins_and_the_other_is_kept_beside()
    {
        Project here = With(Base(), work => work.Change("sg_theme", kept => ("Theme, slower", kept.StartMs, kept.EndMs), Length));
        Project online = With(Base(), work => work.Change("sg_theme", kept => (kept.Name, 11_000, 21_000), Length).Restore(Segment("sg_online", 5_000, null), Length));

        foreach ((Project? before, bool hereWins) in Ways(Base()))
        {
            SyncResolution resolved = Resolve(here, online, before, hereWins);

            Assert.True(resolved.Merged);
            Assert.Equal([new MergeConflict("originals.segments", "sg_theme")], resolved.Conflicts);
            RecordingWork kept = resolved.Kept.RecordingOf(Recording);
            Assert.Equal(hereWins ? Segment("sg_theme", 12_000, 20_000, "Theme, slower") : Segment("sg_theme", 11_000, 21_000, "Theme"), kept.Find("sg_theme"));
            // What only the other copy made still comes in, and the copy that lost stays beside as a piece of its own.
            Assert.NotNull(kept.Find("sg_online"));
            Assert.NotNull(resolved.PreviousCopy);
            Assert.Equal((hereWins ? online : here).RecordingOf(Recording).Find("sg_theme"), resolved.PreviousCopy.RecordingOf(Recording).Find("sg_theme"));
        }
    }

    [Fact]
    public void The_same_setting_of_the_sound_changed_on_both_is_a_conflict_of_that_setting_alone()
    {
        Project here = With(Base(), work => work with { Sound = new RecordingSound(70, 0, -1, 0) });
        Project online = With(Base(), work => work with { Sound = new RecordingSound(85, 1000, -1, 0) });

        foreach (bool hereWins in new[] { true, false })
        {
            SyncResolution resolved = Resolve(here, online, Base(), hereWins);

            Assert.Equal([new MergeConflict("originals.sound.speedPercent", Recording)], resolved.Conflicts);
            Assert.Equal(new RecordingSound(hereWins ? 70 : 85, 1000, -1, 0), resolved.Kept.RecordingOf(Recording).Sound);
            Assert.NotNull(resolved.PreviousCopy);
        }
    }

    [Fact]
    public void A_segment_removed_or_the_pitch_reset_on_one_device_goes_while_the_other_left_it_and_stays_once_the_other_changed_it()
    {
        Project removed = With(Base(), work => work.Remove("sg_mark") with { Sound = work.Sound.WithPitchReset() });
        Project slower = With(Base(), work => work with { Sound = new RecordingSound(60, 0, -1, 0) });
        Project moved = With(Base(), work => work.Change("sg_mark", kept => (kept.Name, 31_000, kept.EndMs), Length));

        foreach (bool hereWins in new[] { true, false })
        {
            // Against the copy both agreed on, the removal and the reset go through beside the other's change of the speed.
            SyncResolution resolved = Resolve(removed, slower, Base(), hereWins);
            Assert.Empty(resolved.Conflicts);
            Assert.Equal(["sg_theme"], resolved.Kept.RecordingOf(Recording).Segments.Select(static segment => segment.Id));
            Assert.Equal(new RecordingSound(60, 0, 0, 0), resolved.Kept.RecordingOf(Recording).Sound);

            // Removed here and moved there, the mark stays as moved: nothing made is lost.
            SyncResolution kept = Resolve(removed, moved, Base(), hereWins);
            Assert.Equal(31_000, kept.Kept.RecordingOf(Recording).Find("sg_mark")!.StartMs);

            // With no copy both agreed on, the merge is a union with no deletions (0026 S4).
            SyncResolution union = Resolve(removed, slower, null, hereWins);
            Assert.NotNull(union.Kept.RecordingOf(Recording).Find("sg_mark"));
        }
    }

    [Fact]
    public void The_same_recording_added_on_two_devices_under_different_ids_keeps_both_devices_work_on_one()
    {
        Project @base = ProjectMergeTests.Piece();
        Project here = @base.AddOriginal(Take("src_here", durationMs: null), null).WithRecording("src_here", Work(new RecordingSound(70, 0, 0, 0), Segment("sg_here", 200_000, 210_000)));
        Project online = @base.AddOriginal(Take("src_online"), null).WithRecording("src_online", Work(null, Segment("sg_online", 5_000, null)));

        foreach ((Project? before, bool hereWins) in Ways(@base))
        {
            SyncResolution resolved = Resolve(here, online, before, hereWins);

            Assert.True(resolved.Merged);
            Assert.Empty(resolved.Conflicts);
            PieceOriginal recording = Assert.Single(resolved.Kept.Originals, static original => original.Kind == OriginalKind.Audio);
            Assert.Equal("src_online", recording.Id);
            RecordingWork kept = Assert.Single(resolved.Kept.Sources.Recordings).Value;
            Assert.Equal(kept, resolved.Kept.RecordingOf(recording.Id));
            Assert.Equal(["sg_online", "sg_here"], kept.Segments.Select(static segment => segment.Id));
            Assert.Equal(new RecordingSound(70, 0, 0, 0), kept.Sound);
            // This device did not know the length: its segment past the end the other knew is kept, and the file opens.
            Assert.Equal(Length, recording.DurationMs);
            Assert.False(kept.Find("sg_here")!.IsWithin(recording.DurationMs));
            Assert.Equal(kept, ProjectFile.Read(ProjectFile.Write(resolved.Kept)).RecordingOf(recording.Id));
        }
    }

    [Fact]
    public void A_recording_only_one_device_has_comes_with_its_work_and_a_pull_keeps_the_online_copys()
    {
        Project @base = ProjectMergeTests.Piece();
        Project here = ProjectMergeTests.WithIdeas(@base, ProjectMergeTests.Idea("o_here", "Here."));
        Project online = Base();

        foreach ((Project? before, bool hereWins) in Ways(@base))
        {
            SyncResolution resolved = Resolve(here, online, before, hereWins);
            Assert.Empty(resolved.Conflicts);
            Assert.Equal(online.RecordingOf(Recording), resolved.Kept.RecordingOf(Recording));
            Assert.Equal(["o_here:Here."], ProjectMergeTests.Ideas(resolved.Kept));
        }

        // A copy changed only online is pulled as it is: its segments and sound are the ones kept here.
        Project changed = With(online, work => work.Remove("sg_mark") with { Sound = RecordingSound.AsRecorded });
        Assert.Equal(changed.RecordingOf(Recording), ProjectSync.Pulled(changed, online).RecordingOf(Recording));
    }

    [Fact]
    public void A_copy_that_only_lacks_a_segment_or_a_setting_adds_nothing_and_one_with_another_does()
    {
        Project more = With(Base(), work => work.Restore(Segment("sg_more", 90_000, null), Length));
        Project faster = With(Base(), work => work with { Sound = new RecordingSound(120, 0, -1, 0) });

        Assert.True(SamePiece.AddsNothingTo(Base(), Base()));
        Assert.False(SamePiece.AddsNothingTo(more, Base()));
        Assert.False(SamePiece.AddsNothingTo(faster, Base()));
        Assert.Contains("originals.segments", SamePiece.Compared);
        Assert.Contains("originals.sound", SamePiece.Compared);
        Assert.Equal((FieldClass.Player, FieldClass.Player), (ProjectSync.Fields["originals.segments"], ProjectSync.Fields["originals.sound"]));
        Assert.Equal(("entities", "fields", FieldClass.Player), (MergeRules.MergedBy("originals.segments"), MergeRules.MergedBy("originals.sound"), MergeRules.Class("originals.sound.cents")));
    }

    [Fact]
    public void A_recording_removed_on_one_device_goes_on_both_and_its_tombstone_keeps_the_work_of_the_device_that_removed_it()
    {
        Project removed = Base().RemoveOriginal(Recording, s_now.AddMinutes(1));
        Project worked = With(Base(), work => work.Restore(Segment("sg_more", 90_000, null), Length));

        foreach (bool hereWins in new[] { true, false })
        {
            // The removal wins, as for a PDF with its page marks (0030): what the other device made on it since stays in its copy alone.
            SyncResolution resolved = Resolve(removed, worked, Base(), hereWins);

            Assert.True(resolved.Merged);
            Assert.Null(resolved.Kept.FindOriginal(Recording));
            Assert.Empty(resolved.Kept.Sources.Recordings);
            RemovedOriginal tombstone = Assert.Single(resolved.Kept.Sources.Removed);
            Assert.Equal(Base().RecordingOf(Recording), tombstone.Recording);
            // The same file added again on either device is the recording with that work.
            Project revived = resolved.Kept.AddOriginal(Take("src_again") with { AddedAt = s_now.AddHours(1) }, null);
            Assert.Equal(Base().RecordingOf(Recording), revived.RecordingOf(Recording));
        }
    }

    [Fact]
    public void A_recording_removed_on_both_and_added_again_on_one_keeps_its_work_and_what_that_device_changed_since()
    {
        Project removed = Base().RemoveOriginal(Recording, s_now.AddMinutes(1));
        Project revived = removed.AddOriginal(Take("src_again") with { AddedAt = s_now.AddHours(1) }, null);
        RecordingWork work = Base().RecordingOf(Recording);
        Assert.Equal(work, revived.RecordingOf(Recording));
        Project renamed = With(revived, each => each.Change("sg_theme", kept => ("Opening", kept.StartMs, kept.EndMs), Length) with { Sound = new RecordingSound(70, 0, -1, 0) });
        Project cleared = revived.WithRecording(Recording, RecordingWork.Empty);

        foreach ((Project? before, bool hereWins) in Ways(removed))
        {
            // The device that brought it back syncs with the copy that still has it removed, and the other way round.
            foreach (SyncResolution resolved in new[] { Resolve(revived, removed, before, hereWins), Resolve(removed, revived, before, hereWins) })
            {
                Assert.True(resolved.Merged);
                Assert.Empty(resolved.Conflicts);
                Assert.Empty(resolved.Kept.Sources.Removed);
                Assert.Equal(work, resolved.Kept.RecordingOf(Recording));
            }
        }

        // Against the copy both agreed on, what the device changed or removed of the work after bringing the recording back holds.
        foreach (bool hereWins in new[] { true, false })
        {
            foreach (SyncResolution resolved in new[] { Resolve(renamed, removed, removed, hereWins), Resolve(removed, renamed, removed, hereWins) })
            {
                Assert.Empty(resolved.Conflicts);
                Assert.Equal(renamed.RecordingOf(Recording), resolved.Kept.RecordingOf(Recording));
            }

            Assert.True(Resolve(cleared, removed, removed, hereWins).Kept.RecordingOf(Recording).IsEmpty);
            Assert.True(Resolve(removed, cleared, removed, hereWins).Kept.RecordingOf(Recording).IsEmpty);
        }

        // A pull of the copy that brought it back is that copy's.
        Assert.Equal(renamed.RecordingOf(Recording), ProjectSync.Pulled(renamed, removed).RecordingOf(Recording));
    }
}
