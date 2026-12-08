using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// Where a hand jumps (v1.15, «Где рука прыгает», <see cref="HandLeaps"/>): the hand's middle moves an octave or more, the
/// two positions do not lie within one octave, within a beat: the places the work places (<see cref="WorkPlaces"/>) count.
/// </summary>
public class HandLeapsTests
{
    private const long Quarter = 480;
    private const long Eighth = 240;

    private static int s_id;

    private static Note N(int pitch, long onset, long duration, Hand? hand = Hand.Left) => new()
    {
        Id = $"n{Interlocked.Increment(ref s_id):D4}",
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = 80,
        Track = 0,
        Hand = hand is { } given ? new Attributed<Hand>(given, Attribution.Imported) : null,
        Attribution = Attribution.Imported,
    };

    /// <summary>A note or a chord of the left hand at each step of <paramref name="step"/> ticks.</summary>
    private static Note[] Line(long step, params int[][] onsets) =>
        [.. onsets.SelectMany((pitches, i) => pitches.Select(pitch => N(pitch, i * step, step)))];

    private static IReadOnlyList<LeapPlace> Places(Note[] notes) =>
        HandLeaps.Places(notes, StaffHands.Of(notes), MeterMap.Default);

    [Fact]
    public void An_octave_passage_by_step_stays_under_the_palm()
    {
        // C3–C4, D3–D4, … up and down by step in eighths: the octave moves, the hand does not jump.
        int[] steps = [48, 50, 52, 53, 55, 53, 52, 50];
        Assert.Empty(Places(Line(Eighth, [.. steps.Select(low => new[] { low, low + 12 })])));
    }

    [Fact]
    public void A_broken_chord_an_Alberti_bass_and_an_octave_in_turn_stay_under_the_palm()
    {
        Assert.Empty(Places(Line(Eighth, [48], [55], [52], [55], [48], [55], [52], [55])));
        Assert.Empty(Places(Line(Eighth, [48], [52], [55], [60], [55], [52], [48], [52])));
        Assert.Empty(Places(Line(Eighth, [48], [60], [48], [60], [50], [62], [50], [62])));
    }

    [Fact]
    public void A_stride_bass_jumps_from_the_low_note_to_the_chord_and_back_within_a_beat()
    {
        // C2, then E3 G3 C4 a beat later, for two bars of 4/4: every move is one jump, its middle 20 semitones.
        Note[] stride = Line(Quarter, [36], [52, 55, 60], [36], [52, 55, 60], [36], [52, 55, 60], [36], [52, 55, 60]);

        LeapPlace place = Assert.Single(Places(stride));
        Assert.Equal((Hand.Left, 1, 2, 7, 20, false), (place.Hand, place.FirstBar, place.LastBar, place.Count, place.Largest, place.Inferred));
        Assert.Equal(stride.Length, place.NoteIds.Count);
        Assert.Equal(new TickSpan(Tick.Zero, 8 * Quarter), place.Span);
        Assert.Equal("7 jumps, the widest an octave and a minor 6th", HandLeaps.What(place.Count, place.Largest, default));
        Assert.Equal("7 прыжков, самый большой — на октаву и малую сексту", HandLeaps.What(place.Count, place.Largest, Words.For("ru")));
    }

    [Fact]
    public void Slow_jumps_are_not_called_jumps()
    {
        // The same stride in whole and half notes: the hand has a bar or two beats to get there.
        Assert.Empty(Places(Line(4 * Quarter, [36], [52, 55, 60], [36], [52, 55, 60])));
        Assert.Empty(Places(Line(2 * Quarter, [36], [52, 55, 60], [36], [52, 55, 60])));
    }

    [Fact]
    public void In_a_compound_metre_the_time_limit_is_the_felt_beat()
    {
        // A stride a dotted quarter apart: within the beat felt in 6/8, not within a written 3/4 beat.
        Note[] stride = Line(3 * Eighth, [36], [52, 55, 60], [36], [52, 55, 60]);
        var sixEight = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(6, 8))]);
        var threeFour = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(3, 4))]);

        Assert.Equal(3, Assert.Single(HandLeaps.Places(stride, StaffHands.Of(stride), sixEight)).Count);
        Assert.Empty(HandLeaps.Places(stride, StaffHands.Of(stride), threeFour));
    }

    [Fact]
    public void A_chord_moved_an_octave_jumps_and_one_moved_a_sixth_does_not()
    {
        Note[] octave = [.. Line(Eighth, [60, 64, 67], [72, 76, 79]).Select(note => note with { Hand = new Attributed<Hand>(Hand.Right, Attribution.Imported) })];
        LeapPlace place = Assert.Single(Places(octave));
        Assert.Equal((Hand.Right, 1, 12), (place.Hand, place.Count, place.Largest));
        Assert.Equal("a jump of an octave", HandLeaps.What(place.Count, place.Largest, default));

        Assert.Empty(Places(Line(Eighth, [60, 64, 67], [69, 72, 76])));
    }

    [Fact]
    public void Each_hand_is_measured_on_its_own_and_a_hand_given_by_no_staff_is_inferred()
    {
        // The right hand plays C4 and C6 in turn; the left holds C2 under it: no jump from one hand's note to the other's.
        Note[] right = Line(Eighth, [60], [84], [60], [84]);
        Note[] both = [.. right.Select(note => note with { Hand = new Attributed<Hand>(Hand.Right, Attribution.Imported) }), N(36, 0, 4 * Quarter)];
        LeapPlace place = Assert.Single(Places(both));
        Assert.Equal((Hand.Right, 3, 24, false), (place.Hand, place.Count, place.Largest, place.Inferred));

        // One track with no hands: the staves split it at middle C, and every place says the hands are the app's.
        Note[] guessed = [.. Line(Quarter, [36], [52, 55, 60], [36], [52, 55, 60]).Select(note => note with { Hand = null })];
        Assert.True(Assert.Single(Places(guessed)).Inferred);
    }

    [Fact]
    public void Jumps_more_than_a_bar_apart_are_two_places()
    {
        // Bar 1 jumps three times, bar 2 has none, bar 5 jumps once: two places.
        Note[] notes =
        [
            .. Line(Quarter, [36], [52, 55, 60], [36], [52, 55, 60]),
            N(36, 16 * Quarter, Quarter),
            N(60, 17 * Quarter, Quarter),
        ];

        IReadOnlyList<LeapPlace> places = Places(notes);
        Assert.Equal([(1, 1, 3), (5, 5, 1)], places.Select(place => (place.FirstBar, place.LastBar, place.Count)));
    }
}