using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Fingers;
using MotiffLab.MusicCore.Tests.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Fingers;

/// <summary>The piano fingering's rules, constraints, hand sizes and strategies (decision record 0039).</summary>
public class PianoFingeringTests
{
    private const long Eighth = FingeringFixtures.Eighth;

    /// <summary>A right-hand line of eighths, or of the given lengths; the fingers fixed where given (0 for free).</summary>
    private static HandFingering Line(int[] pitches, int[]? fingers = null, Hand hand = Hand.Right, PianoStrategy strategy = PianoStrategy.FewerShifts, HandSize size = HandSize.Medium, long step = Eighth, IReadOnlyList<PlaybackTempo>? tempos = null, IReadOnlyList<Tick>? phrases = null)
    {
        Note[] notes = [.. pitches.Select((pitch, index) => NotationParts.Note($"n{index}", pitch, index * step, step, hand: hand))];
        var fixedFingers = (fingers ?? []).Select((finger, index) => (Id: $"n{index}", Finger: finger)).Where(static pair => pair.Finger > 0).ToDictionary(static pair => pair.Id, static pair => pair.Finger);
        return PianoFingering.Of(notes, hand, strategy, new FingeringContext(size, fixedFingers, phrases ?? [], tempos ?? []));
    }

    private static HandFingering Chord(int[] pitches, int[]? fingers = null, HandSize size = HandSize.Medium)
    {
        Note[] notes = [.. pitches.Select((pitch, index) => NotationParts.Note($"n{index}", pitch, 0, Eighth, hand: Hand.Right))];
        var fixedFingers = (fingers ?? []).Select((finger, index) => (Id: $"n{index}", Finger: finger)).Where(static pair => pair.Finger > 0).ToDictionary(static pair => pair.Id, static pair => pair.Finger);
        return PianoFingering.Of(notes, Hand.Right, PianoStrategy.FewerShifts, FingeringContext.Plain with { Size = size, Fixed = fixedFingers });
    }

    private static bool Paid(HandFingering fingering, FingerRule rule) => fingering.Events.Any(paid => paid.Rule == rule);

    [Theory]
    [InlineData(nameof(FingerRule.Stretch), new[] { 60, 69 }, new[] { 1, 2 })]
    [InlineData(nameof(FingerRule.Spread), new[] { 60, 66 }, new[] { 1, 2 })]
    [InlineData(nameof(FingerRule.Cramped), new[] { 60, 62 }, new[] { 1, 5 })]
    [InlineData(nameof(FingerRule.Shift), new[] { 60, 84 }, new[] { 1, 5 })]
    [InlineData(nameof(FingerRule.ThumbUnder), new[] { 64, 65 }, new[] { 3, 1 })]
    [InlineData(nameof(FingerRule.CrossOver), new[] { 65, 64 }, new[] { 1, 3 })]
    [InlineData(nameof(FingerRule.Crossing), new[] { 64, 62 }, new[] { 2, 3 })]
    [InlineData(nameof(FingerRule.WeakFinger), new[] { 60, 65 }, new[] { 1, 4 })]
    [InlineData(nameof(FingerRule.ThreeFourFive), new[] { 60, 62, 64 }, new[] { 3, 4, 5 })]
    [InlineData(nameof(FingerRule.ThumbOnBlack), new[] { 61, 62 }, new[] { 1, 2 })]
    [InlineData(nameof(FingerRule.FiveOnBlack), new[] { 60, 70 }, new[] { 1, 5 })]
    [InlineData(nameof(FingerRule.SameFinger), new[] { 60, 62 }, new[] { 2, 2 })]
    [InlineData(nameof(FingerRule.Consistency), new[] { 60, 62, 60 }, new[] { 1, 2, 2 })]
    public void Each_rule_is_paid_where_the_fingers_break_it_and_named(string rule, int[] pitches, int[] fingers)
    {
        HandFingering fingering = Line(pitches, fingers);

        Assert.Equal(fingers, pitches.Select((_, index) => fingering.Fingers[$"n{index}"]));
        Assert.True(Paid(fingering, Enum.Parse<FingerRule>(rule)), string.Join(", ", fingering.Events.Select(static paid => paid.Rule)));
    }

    [Fact]
    public void A_key_struck_again_fast_with_the_same_finger_costs_and_slow_it_does_not()
    {
        Assert.True(Paid(Line([60, 60], [2, 2], step: 60), FingerRule.FastRepeat));
        Assert.False(Paid(Line([60, 60], [2, 2], step: 960), FingerRule.FastRepeat));
        Assert.False(Paid(Line([60, 60], [3, 2], step: 60), FingerRule.FastRepeat));
    }

    [Fact]
    public void Fast_repeats_change_fingers_and_slow_repeats_keep_one()
    {
        HandFingering fast = Line([64, 64, 64], step: 60);
        HandFingering slow = Line([64, 64, 64], step: 960);

        Assert.NotEqual(fast.Fingers["n0"], fast.Fingers["n1"]);
        Assert.NotEqual(fast.Fingers["n1"], fast.Fingers["n2"]);
        Assert.Single(new[] { "n0", "n1", "n2" }.Select(id => slow.Fingers[id]).Distinct());
    }

    [Fact]
    public void A_finger_holding_a_key_is_busy()
    {
        Note held = NotationParts.Note("held", 60, 0, 4 * Eighth, hand: Hand.Right);
        Note next = NotationParts.Note("next", 67, Eighth, Eighth, hand: Hand.Right);
        HandFingering free = PianoFingering.Of([held, next], Hand.Right, PianoStrategy.FewerShifts, FingeringContext.Plain);
        HandFingering forced = PianoFingering.Of([held, next], Hand.Right, PianoStrategy.FewerShifts, FingeringContext.Plain with { Fixed = new Dictionary<string, int> { ["held"] = 1, ["next"] = 1 } });

        Assert.NotEqual(free.Fingers["held"], free.Fingers["next"]);
        Assert.True(Paid(forced, FingerRule.Busy));
    }

    [Fact]
    public void The_engine_keeps_the_thumb_off_black_keys_and_chords_in_the_order_of_their_keys()
    {
        HandFingering line = Line([61, 63, 64, 66, 68, 70, 71]);
        Assert.Equal(1, line.Fingers["n2"]);
        Assert.DoesNotContain(new[] { "n0", "n1", "n3", "n4", "n5" }, id => line.Fingers[id] == 1);

        HandFingering chord = Chord([60, 64, 67]);
        Assert.Equal([1, 3, 5], new[] { "n0", "n1", "n2" }.Select(id => chord.Fingers[id]));
        HandFingering left = PianoFingering.Of([.. new[] { 48, 52, 55 }.Select((pitch, index) => NotationParts.Note($"n{index}", pitch, 0, Eighth, hand: Hand.Left))], Hand.Left, PianoStrategy.FewerShifts, FingeringContext.Plain);
        Assert.Equal([5, 3, 1], new[] { "n0", "n1", "n2" }.Select(id => left.Fingers[id]));
    }

    [Fact]
    public void A_chord_of_more_than_five_leaves_the_inner_keys_without_a_finger()
    {
        HandFingering chord = Chord([60, 62, 64, 65, 67, 69]);

        Assert.Equal(5, chord.Fingers.Count);
        Assert.Single(chord.Unfingered);
    }

    [Fact]
    public void The_hand_size_scales_what_is_comfortable()
    {
        Assert.False(Paid(Chord([60, 72]), FingerRule.Stretch));
        Assert.True(Paid(Chord([60, 72], size: HandSize.Small), FingerRule.Stretch));
        Assert.True(Paid(Chord([60, 74]), FingerRule.Stretch));
        Assert.False(Paid(Chord([60, 73], size: HandSize.Large), FingerRule.Stretch));
    }

    [Fact]
    public void The_players_fingers_stay_and_the_rest_is_worked_out_around_them()
    {
        int[] scale = FingeringFixtures.Scale(60, minor: false)[..8];
        HandFingering free = Line(scale);
        HandFingering around = Line(scale, [0, 0, 0, 4]);

        Assert.Equal(1, free.Fingers["n3"]);
        Assert.Equal(4, around.Fingers["n3"]);
        Assert.Equal([1, 2, 3, 4, 1, 2, 3, 4], scale.Select((_, index) => around.Fingers[$"n{index}"]));
    }

    [Fact]
    public void Fingers_the_player_gave_against_the_keys_order_still_stand()
    {
        HandFingering chord = Chord([60, 64, 67], [5, 0, 1]);

        Assert.Equal((5, 1), (chord.Fingers["n0"], chord.Fingers["n2"]));
    }

    [Fact]
    public void The_same_notes_give_the_same_fingers()
    {
        Note[] elise = [.. GuitarFixtures().Notes.Where(static note => note.Hand?.Value == Hand.Right)];

        HandFingering first = PianoFingering.Of(elise, Hand.Right, PianoStrategy.Phrases, FingeringContext.Plain);
        HandFingering second = PianoFingering.Of(elise, Hand.Right, PianoStrategy.Phrases, FingeringContext.Plain);

        Assert.Equal(first.Fingers, second.Fingers);
        Assert.Equal(first.Events.Select(static paid => (paid.Rule, paid.Cost, paid.At, string.Join(',', paid.NoteIds))), second.Events.Select(static paid => (paid.Rule, paid.Cost, paid.At, string.Join(',', paid.NoteIds))));
    }

    [Fact]
    public void By_phrases_a_shift_at_a_phrase_start_or_after_a_rest_is_nearly_free()
    {
        HandFingering inside = Line([60, 84], [1, 1], strategy: PianoStrategy.Phrases);
        HandFingering atPhrase = Line([60, 84], [1, 1], strategy: PianoStrategy.Phrases, phrases: [new Tick(Eighth)]);
        HandFingering fewer = Line([60, 84], [1, 1], strategy: PianoStrategy.FewerShifts, phrases: [new Tick(Eighth)]);

        Assert.True(inside.Cost > atPhrase.Cost);
        Assert.Equal(inside.Cost, fewer.Cost);
    }

    [Fact]
    public void Positions_stretches_less_than_fewer_shifts()
    {
        int[] arpeggio = FingeringFixtures.Arpeggio(60, minor: false);

        int Stretches(PianoStrategy strategy) => Line(arpeggio, strategy: strategy).Events.Count(static paid => paid.Rule is FingerRule.Stretch or FingerRule.Spread);

        Assert.True(Stretches(PianoStrategy.Positions) <= Stretches(PianoStrategy.FewerShifts));
    }

    private static Pieces.ImportedPiece GuitarFixtures() => MotiffLab.MusicCore.Tests.Guitar.GuitarFixtures.FurElise;
}