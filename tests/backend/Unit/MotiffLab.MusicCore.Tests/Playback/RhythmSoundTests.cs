using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Playback;

/// <summary>
/// The rhythm without pitch (brief 4.4.12; canvas B-41): each hand on one sound of its own, the right high and the left
/// low, a chord one stroke.
/// </summary>
public class RhythmSoundTests
{
    private static Note Note(string id, int pitch, long onset, long duration, Hand? hand = null, int velocity = 80) => new()
    {
        Id = id,
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = velocity,
        Track = 0,
        Hand = hand is { } value ? new Attributed<Hand>(value, Attribution.Imported) : null,
        Attribution = Attribution.Imported,
    };

    private static (long Onset, long End, int Pitch)[] Strokes(params Note[] notes) =>
        [.. RhythmSound.Of(notes).Select(static stroke => (stroke.Span.Onset.Value, stroke.Span.End.Value, stroke.Pitch.MidiNumber))];

    [Fact]
    public void Each_hand_sounds_on_its_one_pitch_the_right_high_and_the_left_low()
    {
        Assert.Equal(
            [(0, 480, RhythmSound.LeftPitch), (0, 240, RhythmSound.RightPitch), (240, 480, RhythmSound.RightPitch)],
            Strokes(Note("a", 72, 0, 240, Hand.Right), Note("b", 76, 240, 240, Hand.Right), Note("c", 48, 0, 480, Hand.Left)));
        Assert.True(RhythmSound.RightPitch > RhythmSound.LeftPitch);
    }

    [Fact]
    public void A_chord_is_one_stroke_as_long_as_its_longest_note_and_as_loud_as_its_loudest()
    {
        Note stroke = Assert.Single(RhythmSound.Of([Note("a", 60, 0, 240, Hand.Right, 60), Note("b", 64, 0, 480, Hand.Right, 90), Note("c", 67, 0, 120, Hand.Right)]));

        Assert.Equal(480, stroke.Span.Duration);
        Assert.Equal(90, stroke.Velocity);
        Assert.Equal(Hand.Right, stroke.Hand?.Value);
    }

    [Fact]
    public void A_stroke_never_sounds_past_the_hand_s_next_one()
    {
        Assert.Equal(
            [(0, 240, RhythmSound.RightPitch), (240, 480, RhythmSound.RightPitch)],
            Strokes(Note("a", 60, 0, 960, Hand.Right), Note("b", 62, 240, 240, Hand.Right)));
    }

    [Fact]
    public void Notes_with_no_hand_sound_as_the_right_hand_does()
    {
        Assert.Equal([(0, 480, RhythmSound.RightPitch)], Strokes(Note("a", 40, 0, 480)));
    }

    [Fact]
    public void A_stroke_keeps_its_hand_so_one_hand_can_be_heard_alone()
    {
        Assert.Equal([Hand.Left, Hand.Right], RhythmSound.Of([Note("a", 72, 0, 240, Hand.Right), Note("c", 48, 0, 480, Hand.Left)]).Select(static stroke => stroke.Hand!.Value));
    }

    [Fact]
    public void The_same_notes_give_the_same_strokes()
    {
        Note[] notes = [Note("b", 64, 0, 480, Hand.Right), Note("a", 60, 0, 240, Hand.Right), Note("c", 48, 240, 480, Hand.Left)];

        Assert.Equal(RhythmSound.Of(notes), RhythmSound.Of(notes.Reverse()));
    }
}