using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// Two places side by side (<see cref="PlaceComparison"/>; brief 4.3.18, 4.6.8): the bars are paired in order from each
/// place's start, and a pair is the same only when its notes stand at the same place in the bar, as long and at the same
/// pitch.
/// </summary>
public class PlaceComparisonTests
{
    private const long Quarter = 480;
    private const long Bar = 4 * Quarter;

    private static Note N(string id, int pitch, long onset, long duration = Quarter) => ImportedNote.Of(id, pitch, onset, duration);

    private static TickSpan Place(long onset, long end) => TickSpan.FromBounds(new Tick(onset), new Tick(end));

    private static (int? First, int? Second, bool Same)[] Pairs(Note[] notes, TickSpan first, TickSpan second, MeterMap? meter = null) =>
        [.. PlaceComparison.Of(notes, meter ?? MeterMap.Default, first, second).Select(static bar => (bar.First, bar.Second, bar.Same))];

    [Fact]
    public void The_bars_are_paired_in_order_and_a_bar_with_another_note_is_not_the_same()
    {
        // Bars 1–2 and 3–4: the first of each alike, the second ends on another note.
        Note[] notes =
        [
            N("a1", 60, 0), N("a2", 64, Quarter), N("b1", 67, Bar), N("b2", 72, Bar + Quarter),
            N("c1", 60, 2 * Bar), N("c2", 64, (2 * Bar) + Quarter), N("d1", 67, 3 * Bar), N("d2", 71, (3 * Bar) + Quarter),
        ];

        Assert.Equal([(1, 3, true), (2, 4, false)], Pairs(notes, Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar)));
    }

    [Fact]
    public void A_note_elsewhere_in_the_bar_or_of_another_length_makes_the_bar_other()
    {
        Note[] moved = [N("a", 60, 0), N("b", 60, Bar + Quarter)];
        Note[] longer = [N("a", 60, 0), N("b", 60, Bar, 2 * Quarter)];
        Note[] more = [N("a", 60, 0), N("b", 60, Bar), N("c", 64, Bar)];

        Assert.All(new[] { moved, longer, more }, notes => Assert.Equal([(1, 2, false)], Pairs(notes, Place(0, Bar), Place(Bar, 2 * Bar))));
    }

    [Fact]
    public void A_chord_is_the_same_whatever_the_order_of_its_notes()
    {
        Note[] notes = [N("a", 60, 0), N("b", 64, 0), N("c", 64, Bar), N("d", 60, Bar)];

        Assert.Equal([(1, 2, true)], Pairs(notes, Place(0, Bar), Place(Bar, 2 * Bar)));
    }

    [Fact]
    public void The_longer_place_has_bars_with_no_partner_which_are_never_the_same()
    {
        Note[] notes = [N("a", 60, 0), N("b", 60, Bar)];

        Assert.Equal([(1, 2, true), (null, 3, false)], Pairs(notes, Place(0, Bar), Place(Bar, 3 * Bar)));
        Assert.Equal([(2, 1, true), (3, null, false)], Pairs(notes, Place(Bar, 3 * Bar), Place(0, Bar)));
    }

    [Fact]
    public void Only_the_notes_inside_each_place_count()
    {
        // The second place ends before its bar's last note, which the first place holds: the bars differ; ended after it, the same.
        Note[] notes = [N("a", 60, 0), N("b", 62, 3 * Quarter), N("c", 60, Bar), N("d", 62, Bar + (3 * Quarter))];

        Assert.Equal([(1, 2, false)], Pairs(notes, Place(0, Bar), Place(Bar, Bar + (3 * Quarter))));
        Assert.Equal([(1, 2, true)], Pairs(notes, Place(0, 3 * Quarter), Place(Bar, Bar + (3 * Quarter))));
    }

    [Fact]
    public void A_pickup_beside_an_upbeat_in_a_whole_bar_is_placed_from_the_bars_end()
    {
        // A piece with a quarter's pickup: the pickup (bar 0) and the upbeat at the end of bar 2 are the same upbeat.
        var meter = new MeterMap([new MeterChange(Tick.Zero, TimeSignature.CommonTime)], pickupDuration: Quarter);
        long second = Quarter + (2 * Bar) - Quarter;
        Note[] notes =
        [
            N("up1", 67, 0), N("a", 60, Quarter),
            N("up2", 67, second), N("b", 60, second + Quarter),
        ];

        Assert.Equal([(0, 2, true), (1, 3, true)], Pairs(notes, Place(0, Quarter + Bar), Place(second, second + Quarter + Bar), meter));
    }

    [Fact]
    public void The_same_notes_and_places_give_the_same_pairs()
    {
        Note[] notes = [N("a", 60, 0), N("b", 61, Bar)];

        Assert.Equal(Pairs(notes, Place(0, Bar), Place(Bar, 2 * Bar)), Pairs(notes, Place(0, Bar), Place(Bar, 2 * Bar)));
    }
}
