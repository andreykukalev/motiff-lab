using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// What the musician makes on a recording (brief 4.13.10; project file version 24, decision record 0042): the saved
/// segments and the marks at a point in one list in time order, and how the recording sounds, each within its limits,
/// which music-core names in one place (<see cref="RecordingSound"/>).
/// </summary>
public class RecordingWorkTests
{
    private const long Length = 183_500;

    private static readonly DateTimeOffset s_now = new(2026, 12, 16, 10, 0, 0, TimeSpan.Zero);

    private static RecordingWork Worked() => RecordingWork.Empty
        .Add(42_000, 58_500, "  Bridge, the turn ", s_now, IdSource.Numbered, Length)
        .Add(12_000, null, null, s_now.AddMinutes(1), IdSource.Numbered, Length)
        .Add(12_000, 20_000, "Theme", s_now.AddMinutes(2), IdSource.Numbered, Length);

    [Fact]
    public void The_limits_of_the_sound_are_named_once_and_the_speed_is_the_notes_own()
    {
        Assert.Equal((ResumePoint.MinTempoPercent, ResumePoint.MaxTempoPercent), (RecordingSound.MinSpeedPercent, RecordingSound.MaxSpeedPercent));
        Assert.Equal((25, 150, 3000, 12, 50), (RecordingSound.MinSpeedPercent, RecordingSound.MaxSpeedPercent, RecordingSound.MaxPauseMs, RecordingSound.MaxSemitones, RecordingSound.MaxCents));
        Assert.Equal(new RecordingSound(100, 0, 0, 0), RecordingSound.AsRecorded);
        Assert.True(RecordingWork.Empty.IsEmpty);
        Assert.Equal(RecordingSound.AsRecorded, RecordingWork.Empty.Sound);
    }

    [Theory]
    [InlineData(24, 0, 0, 0)]
    [InlineData(151, 0, 0, 0)]
    [InlineData(100, -1, 0, 0)]
    [InlineData(100, 3001, 0, 0)]
    [InlineData(100, 0, -13, 0)]
    [InlineData(100, 0, 13, 0)]
    [InlineData(100, 0, 0, -51)]
    [InlineData(100, 0, 0, 51)]
    public void A_sound_outside_its_limits_is_refused_and_one_read_from_a_file_is_brought_into_them(int speed, int pause, int semitones, int cents)
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => new RecordingSound(speed, pause, semitones, cents));

        RecordingSound clamped = RecordingSound.Clamped(speed, pause, semitones, cents);
        Assert.InRange(clamped.SpeedPercent, 25, 150);
        Assert.InRange(clamped.PauseMs, 0, 3000);
        Assert.InRange(clamped.Semitones, -12, 12);
        Assert.InRange(clamped.Cents, -50, 50);
    }

    [Fact]
    public void The_limits_themselves_are_allowed_and_the_pitch_is_reset_without_the_speed_or_the_pause()
    {
        RecordingSound slow = new(25, 3000, -12, -50);
        RecordingSound fast = new(150, 0, 12, 50);

        Assert.Equal(new RecordingSound(25, 3000, 0, 0), slow.WithPitchReset());
        Assert.Equal(new RecordingSound(150, 0, 0, 0), fast.WithPitchReset());
        Assert.Equal(fast, RecordingSound.Clamped(150, 0, 12, 50));
    }

    [Fact]
    public void Segments_and_marks_are_one_list_in_time_order_each_with_an_id_of_its_own_and_a_cleaned_name()
    {
        RecordingWork work = Worked();

        // A mark stands before a segment from the same point; the name is cleaned as a page bookmark's is.
        Assert.Equal(["sg_0002", "sg_0003", "sg_0001"], work.Segments.Select(static segment => segment.Id));
        Assert.Equal([(12_000L, null), (12_000L, 20_000L), (42_000L, (long?)58_500L)], work.Segments.Select(static segment => (segment.StartMs, segment.EndMs)));
        Assert.Equal([null, "Theme", "Bridge, the turn"], work.Segments.Select(static segment => segment.Name));
        Assert.Equal(s_now, work.Find("sg_0001")!.CreatedAt);
        Assert.False(work.IsEmpty);
        Assert.Null(new RecordingSegment("sg_1", "   ", 0, null, s_now).Name);
        Assert.Equal(PageBookmark.MaxName, new RecordingSegment("sg_1", new string('a', 200), 0, null, s_now).Name!.Length);
        // Two with the same times are both kept, by their ids whichever was made first, so the file is the same bytes.
        RecordingWork twice = new() { Segments = [new("sg_b", null, 5_000, 9_000, s_now), new("sg_a", "Again", 5_000, 9_000, s_now), new("sg_d", null, 5_000, null, s_now), new("sg_c", null, 5_000, null, s_now)] };
        Assert.Equal(["sg_c", "sg_d", "sg_a", "sg_b"], twice.Segments.Select(static segment => segment.Id));
    }

    [Theory]
    [InlineData(-1L, null)]
    [InlineData(5_000L, 5_000L)]
    [InlineData(5_000L, 4_999L)]
    [InlineData(183_501L, null)]
    [InlineData(100_000L, 183_501L)]
    public void A_segment_before_the_start_not_after_its_own_start_or_past_the_recordings_end_is_refused(long startMs, long? endMs)
    {
        Assert.ThrowsAny<ArgumentException>(() => RecordingWork.Empty.Add(startMs, endMs, null, s_now, IdSource.Numbered, Length));
        Assert.ThrowsAny<ArgumentException>(() => Worked().Change("sg_0001", _ => (null, startMs, endMs), Length));
    }

    [Fact]
    public void A_segment_may_end_with_the_recording_and_is_not_held_to_a_length_that_is_not_known()
    {
        Assert.Equal(Length, Assert.Single(RecordingWork.Empty.Add(0, Length, null, s_now, IdSource.Numbered, Length).Segments).EndMs);
        Assert.Equal(Length, Assert.Single(RecordingWork.Empty.Add(Length, null, null, s_now, IdSource.Numbered, Length).Segments).StartMs);

        RecordingWork unknown = RecordingWork.Empty.Add(900_000, 950_000, null, s_now, IdSource.Numbered, durationMs: null);
        Assert.Equal(950_000, Assert.Single(unknown.Segments).EndMs);
        Assert.True(unknown.Segments[0].IsWithin(null));
        Assert.False(unknown.Segments[0].IsWithin(Length));
    }

    [Fact]
    public void A_segment_changed_keeps_its_id_and_time_of_making_and_takes_its_place_in_time_order()
    {
        RecordingWork changed = Worked().Change("sg_0001", kept => ("Coda", 1_000, kept.EndMs), Length);

        Assert.Equal(["sg_0001", "sg_0002", "sg_0003"], changed.Segments.Select(static segment => segment.Id));
        Assert.Equal(new RecordingSegment("sg_0001", "Coda", 1_000, 58_500, s_now), changed.Find("sg_0001"));
        // A segment becomes a mark once its end is taken away, and a mark a segment once it has one.
        Assert.Null(changed.Change("sg_0001", kept => (kept.Name, kept.StartMs, null), Length).Find("sg_0001")!.EndMs);
        Assert.Equal(15_000, changed.Change("sg_0002", kept => (kept.Name, kept.StartMs, 15_000), Length).Find("sg_0002")!.EndMs);
        Assert.Throws<KeyNotFoundException>(() => changed.Change("sg_9999", kept => (kept.Name, kept.StartMs, kept.EndMs), Length));
    }

    [Fact]
    public void A_segment_removed_is_put_back_as_it_was_under_its_own_id()
    {
        RecordingWork work = Worked();
        RecordingSegment removed = work.Find("sg_0003")!;

        RecordingWork without = work.Remove("sg_0003");

        Assert.Equal(["sg_0002", "sg_0001"], without.Segments.Select(static segment => segment.Id));
        Assert.Equal(work, without.Restore(removed, Length));
        Assert.Throws<KeyNotFoundException>(() => without.Remove("sg_0003"));
        Assert.Throws<ArgumentException>(() => work.Restore(removed, Length));
        Assert.Throws<ArgumentException>(() => new RecordingWork { Segments = [removed, removed] });
    }

    [Fact]
    public void Work_is_the_same_when_its_segments_and_its_sound_are()
    {
        Assert.Equal(Worked(), Worked());
        Assert.Equal(Worked().GetHashCode(), Worked().GetHashCode());
        Assert.NotEqual(Worked(), Worked() with { Sound = new RecordingSound(80, 0, 0, 0) });
        Assert.NotEqual(Worked(), Worked().Remove("sg_0002"));
        Assert.True((RecordingWork.Empty with { Sound = RecordingSound.AsRecorded, Segments = [] }).IsEmpty);
    }
}