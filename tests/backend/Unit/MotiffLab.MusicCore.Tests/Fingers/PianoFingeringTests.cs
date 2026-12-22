using MotiffLab.MusicCore.Analysis;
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
        return PianoFingering.Of(notes, hand, [strategy], new FingeringContext(size, fixedFingers, phrases ?? [], tempos ?? []))[0];
    }

    private static HandFingering Chord(int[] pitches, int[]? fingers = null, HandSize size = HandSize.Medium)
    {
        Note[] notes = [.. pitches.Select((pitch, index) => NotationParts.Note($"n{index}", pitch, 0, Eighth, hand: Hand.Right))];
        var fixedFingers = (fingers ?? []).Select((finger, index) => (Id: $"n{index}", Finger: finger)).Where(static pair => pair.Finger > 0).ToDictionary(static pair => pair.Id, static pair => pair.Finger);
        return PianoFingering.Of(notes, Hand.Right, [PianoStrategy.FewerShifts], FingeringContext.Plain with { Size = size, Fixed = fixedFingers })[0];
    }

    private static bool Paid(HandFingering fingering, FingerRule rule) => fingering.Events.Any(paid => paid.Rule == rule);

    [Theory]
    [InlineData(nameof(FingerRule.Stretch), new[] { 60, 69 }, new[] { 1, 2 })]
    [InlineData(nameof(FingerRule.Spread), new[] { 60, 66 }, new[] { 1, 2 })]
    [InlineData(nameof(FingerRule.Cramped), new[] { 60, 62 }, new[] { 1, 5 })]
    [InlineData(nameof(FingerRule.Shift), new[] { 60, 84 }, new[] { 1, 5 })]
    [InlineData(nameof(FingerRule.ThumbUnder), new[] { 64, 65 }, new[] { 3, 1 })]
    [InlineData(nameof(FingerRule.CrossOver), new[] { 65, 64 }, new[] { 1, 3 })]
    [InlineData(nameof(FingerRule.WidePassing), new[] { 67, 72 }, new[] { 3, 1 })]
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
    public void A_passing_wider_than_practical_by_two_semitones_at_most_is_wide_and_wider_still_shifts()
    {
        Assert.True(Paid(Line([67, 72], [3, 1]), FingerRule.WidePassing));
        Assert.False(Paid(Line([67, 72], [3, 1]), FingerRule.Shift));
        Assert.True(Paid(Line([60, 67], [3, 1]), FingerRule.Shift));
    }

    [Fact]
    public void A_wide_passing_costs_alike_in_every_strategy_so_an_arpeggio_passes_the_thumb_rather_than_shifts()
    {
        Assert.All(Enum.GetValues<PianoStrategy>(), strategy => Assert.Equal(
            Line([67, 72], [3, 1], strategy: strategy).Events.Where(static paid => paid.Rule == FingerRule.WidePassing).Sum(static paid => paid.Cost),
            Line([67, 72], [3, 1]).Events.Where(static paid => paid.Rule == FingerRule.WidePassing).Sum(static paid => paid.Cost)));
        Assert.All(new[] { PianoStrategy.FewerShifts, PianoStrategy.Positions }, strategy => Assert.Equal(
            [1, 2, 3, 1, 2, 3, 5],
            FingeringFixtures.FingersOf(FingeringFixtures.Line([60, 64, 67, 72, 76, 79, 84], Hand.Right), Hand.Right, strategy)));
    }

    [Fact]
    public void A_fourth_finger_crossing_the_thumb_costs_more_than_the_third()
    {
        FingerWeights weights = FingerWeights.Of(PianoStrategy.FewerShifts);

        Assert.True(weights.Passing(4, thumbBlack: false, fingerBlack: true) > weights.Passing(3, thumbBlack: false, fingerBlack: true));
    }

    [Theory]
    [InlineData(0, 64, true)]
    [InlineData(0, 65, false)]
    [InlineData(0, 67, false)]
    [InlineData(0, 60, false)]
    [InlineData(1, 65, false)]
    public void On_a_white_key_tonic_the_thumb_keeps_to_the_primary_degrees(int tonic, int pitch, bool paid)
    {
        Note[] note = [NotationParts.Note("n0", pitch, 0, Eighth, hand: Hand.Right)];
        HandFingering fingering = PianoFingering.Of(note, Hand.Right, [PianoStrategy.FewerShifts], FingeringContext.Plain with { Tonic = tonic, Fixed = new Dictionary<string, int> { ["n0"] = 1 } })[0];

        Assert.Equal(paid, Paid(fingering, FingerRule.StableThumb));
    }

    [Fact]
    public void A_minor_scale_starts_on_the_finger_its_pattern_needs()
    {
        // F sharp harmonic minor, right hand: 3-4 at the start as in every octave (a path dearer at first, cheaper later).
        int[] up = [66, 68, 69, 71, 73, 74, 77, 78];

        Assert.Equal([3, 4, 1, 2, 3, 1, 2, 3], FingeringFixtures.FingersOf(FingeringFixtures.Line([.. up, .. up[1..].Select(static pitch => pitch + 12)], Hand.Right), Hand.Right).Take(8));
    }

    [Fact]
    public void Odd_passages_still_give_every_note_a_finger_or_say_it_has_none()
    {
        Assert.Empty(Line([]).Fingers);
        Assert.Single(Line([60]).Fingers);
        Assert.Equal(2, Line([0, 127], hand: Hand.Left).Fingers.Count);
        Assert.Equal(3, Chord([60, 60, 60]).Fingers.Count);
        HandFingering oneFinger = Chord([60, 72], [1, 1]);
        Assert.Equal([1, 1], new[] { oneFinger.Fingers["n0"], oneFinger.Fingers["n1"] });

        HandFingering ten = PianoFingering.Of([.. Enumerable.Range(0, 10).Select(static at => NotationParts.Note($"c{at}", 36 + (at * 2), 0, Eighth, hand: Hand.Left))], Hand.Left, [PianoStrategy.Phrases], FingeringContext.Plain)[0];
        Assert.Equal(5, ten.Fingers.Count);
        Assert.Equal(5, ten.Unfingered.Count);
    }

    [Fact]
    public void A_finger_holding_a_key_is_busy()
    {
        Note held = NotationParts.Note("held", 60, 0, 4 * Eighth, hand: Hand.Right);
        Note next = NotationParts.Note("next", 67, Eighth, Eighth, hand: Hand.Right);
        HandFingering free = PianoFingering.Of([held, next], Hand.Right, [PianoStrategy.FewerShifts], FingeringContext.Plain)[0];
        HandFingering forced = PianoFingering.Of([held, next], Hand.Right, [PianoStrategy.FewerShifts], FingeringContext.Plain with { Fixed = new Dictionary<string, int> { ["held"] = 1, ["next"] = 1 } })[0];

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
        HandFingering left = PianoFingering.Of([.. new[] { 48, 52, 55 }.Select((pitch, index) => NotationParts.Note($"n{index}", pitch, 0, Eighth, hand: Hand.Left))], Hand.Left, [PianoStrategy.FewerShifts], FingeringContext.Plain)[0];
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

        HandFingering first = PianoFingering.Of(elise, Hand.Right, [PianoStrategy.Phrases], FingeringContext.Plain)[0];
        HandFingering second = PianoFingering.Of(elise, Hand.Right, [PianoStrategy.Phrases], FingeringContext.Plain)[0];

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
    public void A_passing_at_a_phrase_start_costs_nothing_by_phrases_and_is_still_told()
    {
        Note[] notes = [NotationParts.Note("n0", 70, 0, Eighth, hand: Hand.Right), NotationParts.Note("n1", 72, Eighth, Eighth, hand: Hand.Right)];
        FingeringSuggestion suggestion = FingeringSuggestion.Of(notes, new Dictionary<string, int> { ["n0"] = 3, ["n1"] = 1 }, HandSize.Medium, [new Tick(Eighth)], [], [PianoStrategy.Phrases]);
        StrategyFingering phrases = Assert.Single(suggestion.Strategies);

        Assert.Contains(phrases.Events, static paid => paid.Rule == FingerRule.ThumbUnder && paid.Cost == 0);
        Assert.Contains(suggestion.Facts(phrases, notes, MeterMap.Default, Words.English), static fact => fact.Id == "fingering.passings");
        Assert.DoesNotContain("No thumb passings", FingeringSuggestion.Summary(phrases, MeterMap.Default, BarText.Spoken(Words.English)), StringComparison.Ordinal);
    }

    [Fact]
    public void A_way_is_told_with_its_bars_in_numerals_on_the_screen_and_in_words_for_a_screen_reader()
    {
        // Two octaves up with the thumb, then the little finger: the hand moves to another position in bar 1.
        Note[] notes = [NotationParts.Note("n0", 60, 0, Eighth, hand: Hand.Right), NotationParts.Note("n1", 84, Eighth, Eighth, hand: Hand.Right)];
        FingeringSuggestion suggestion = FingeringSuggestion.Of(notes, new Dictionary<string, int> { ["n0"] = 1, ["n1"] = 5 }, HandSize.Medium, [], [], [PianoStrategy.FewerShifts]);
        StrategyFingering way = Assert.Single(suggestion.Strategies);

        PlacedFact english = Assert.Single(suggestion.Facts(way, notes, MeterMap.Default, Words.English), static fact => fact.Id == "fingering.shifts");
        PlacedFact russian = Assert.Single(suggestion.Facts(way, notes, MeterMap.Default, Words.Russian), static fact => fact.Id == "fingering.shifts");

        Assert.Equal("The hand moves to another position 1 time: in 1.", english.Text);
        Assert.Equal("The hand moves to another position 1 time: in bar 1.", english.Spoken);
        Assert.Equal("Рука меняет позицию: 1 раз, в 1.", russian.Text);
        Assert.Equal("Рука меняет позицию: 1 раз, в такте 1.", russian.Spoken);
        Assert.Equal("1 смена позиции (в 1.).", FingeringSuggestion.Summary(way, MeterMap.Default, BarText.OnScreen(Words.Russian, MeterMap.Default)));
        Assert.Equal("1 смена позиции (в такте 1).", FingeringSuggestion.Summary(way, MeterMap.Default, BarText.Spoken(Words.Russian)));
        Assert.Equal("1 position shift (in 1.).", FingeringSuggestion.Summary(way, MeterMap.Default, BarText.OnScreen(Words.English, MeterMap.Default)));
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