using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// Two places side by side (<see cref="PlaceComparison"/>; brief 4.3.18, 4.6.8; canvas F-07, F-19…F-24): bars stand under
/// each other by what they hold, a note is the same only at the same place in the bar, as long and at the same pitch, and
/// where little is common nothing is marked.
/// </summary>
public class PlaceComparisonTests
{
    private const long Quarter = 480;
    private const long Bar = 4 * Quarter;

    private static readonly MeterMap s_pickup = new([new MeterChange(Tick.Zero, TimeSignature.CommonTime)], pickupDuration: Quarter);

    private static Note N(string id, int pitch, long onset, long duration = Quarter) => ImportedNote.Of(id, pitch, onset, duration);

    private static TickSpan Place(long onset, long end) => TickSpan.FromBounds(new Tick(onset), new Tick(end));

    /// <summary>A bar of four quarters for each word of four letters, «c» for middle C to «b», «.» for a rest; upper case an octave higher.</summary>
    private static Note[] Quarters(string bars, long from = 0) =>
        [.. bars.Replace(" ", "", StringComparison.Ordinal).Select((letter, index) => (letter, index)).Where(static each => each.letter != '.')
            .Select(each => N($"n{from + (each.index * Quarter)}", 60 + new[] { 9, 11, 0, 2, 4, 5, 7 }[char.ToLowerInvariant(each.letter) - 'a'] + (char.IsUpper(each.letter) ? 12 : 0), from + (each.index * Quarter)))];

    private static (int? First, int? Second, bool Same)[] Pairs(PlaceComparison compared) =>
        [.. compared.Bars.Select(static bar => (bar.First?.Number, bar.Second?.Number, bar.Same))];

    private static (int, int, string, string)[] Differences(PlaceComparison compared) =>
        [.. compared.Differences.Select(static each => (each.From, each.To, string.Join(' ', each.First.Select(static note => note.Pitch.MidiNumber)), string.Join(' ', each.Second.Select(static note => note.Pitch.MidiNumber))))];

    [Fact]
    public void Only_the_notes_that_differ_are_named_by_their_bar()
    {
        PlaceComparison compared = PlaceComparison.Of(Quarters("cdef gabC cdef gabb"), MeterMap.Default, Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar));

        Assert.Equal(PlacesAre.Differing, compared.Are);
        Assert.Equal([(1, 3, true), (2, 4, false)], Pairs(compared));
        Assert.Equal([(1, 1, "72", "71")], Differences(compared));
    }

    [Fact]
    public void A_note_is_other_when_moved_longer_or_only_on_one_side()
    {
        Note[] three = Quarters("cde. cde.");
        Note[] longer = [.. three[..5], three[5] with { Span = new TickSpan(three[5].Span.Onset, 2 * Quarter) }];
        Note[] more = [.. three, N("more", 48, Bar)];

        Assert.Equal([(0, 0, "64", "64")], Differences(PlaceComparison.Of(longer, MeterMap.Default, Place(0, Bar), Place(Bar, 2 * Bar))));
        Assert.Equal([(0, 0, "", "48")], Differences(PlaceComparison.Of(more, MeterMap.Default, Place(0, Bar), Place(Bar, 2 * Bar))));
        Assert.Equal([(0, 0, "64", "64")], Differences(PlaceComparison.Of(Quarters("cde. cd.e"), MeterMap.Default, Place(0, Bar), Place(Bar, 2 * Bar))));
    }

    [Fact]
    public void The_same_notes_are_the_same_whatever_their_order_or_hand()
    {
        Note[] notes = [N("a", 60, 0), N("b", 64, 0), N("c", 64, Bar), N("d", 60, Bar) with { Hand = new Attributed<Hand>(Hand.Left, Attribution.Imported) }];

        PlaceComparison compared = PlaceComparison.Of(notes, MeterMap.Default, Place(0, Bar), Place(Bar, 2 * Bar));

        Assert.Equal(PlacesAre.Same, compared.Are);
        Assert.Empty(compared.Differences);
    }

    [Fact]
    public void A_bar_more_stands_opposite_nothing_where_the_rest_meets_again()
    {
        // The first has bar 2 more (F-21): what follows it still stands under the same.
        PlaceComparison compared = PlaceComparison.Of(Quarters("cdef gggg aabb CCCC cdef aabb CCCC"), MeterMap.Default, Place(0, 4 * Bar), Place(4 * Bar, 7 * Bar));

        Assert.Equal([(1, 5, true), (2, null, false), (3, 6, true), (4, 7, true)], Pairs(compared));
        Assert.Equal([(1, 1, "67 67 67 67", "")], Differences(compared));
        PlaceDifference lone = compared.Differences[0];
        Assert.Equal((Place(0, 3 * Bar), Place(4 * Bar, 6 * Bar)), (compared.Heard(lone, first: true), compared.Heard(lone, first: false)));
    }

    [Fact]
    public void A_longer_place_goes_on_at_its_end_where_nothing_says_otherwise()
    {
        PlaceComparison compared = PlaceComparison.Of(Quarters("cccc cccc cccc cccc cccc"), MeterMap.Default, Place(0, 2 * Bar), Place(2 * Bar, 5 * Bar));

        Assert.Equal([(1, 3, true), (2, 4, true), (null, 5, false)], Pairs(compared));
    }

    [Fact]
    public void A_bar_changed_throughout_stands_beside_the_one_it_was()
    {
        PlaceComparison compared = PlaceComparison.Of(Quarters("cdef gggg aabb cdef CCCC aabb"), MeterMap.Default, Place(0, 3 * Bar), Place(3 * Bar, 6 * Bar));

        Assert.Equal([(1, 4, true), (2, 5, false), (3, 6, true)], Pairs(compared));
    }

    [Fact]
    public void A_difference_is_heard_from_the_bar_before_it_inside_its_place()
    {
        PlaceComparison compared = PlaceComparison.Of(Quarters("cdef gabC cdef gaCC"), MeterMap.Default, Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar));
        PlaceComparison start = PlaceComparison.Of(Quarters("cdef gabC cdee gabC"), MeterMap.Default, Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar));

        Assert.Equal((Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar)), (compared.Heard(compared.Differences[0], true), compared.Heard(compared.Differences[0], false)));
        Assert.Equal((Place(0, Bar), Place(2 * Bar, 3 * Bar)), (start.Heard(start.Differences[0], true), start.Heard(start.Differences[0], false)));
    }

    [Theory]
    // One bar beside each difference stays; what is left folds from three on.
    [InlineData("sssdssss", "5-7")]
    [InlineData("ssssdsssssdsss", "0-2 6-8")]
    [InlineData("sssssss", "")]
    public void Three_same_bars_in_a_row_fold_but_those_beside_a_difference(string bars, string folds)
    {
        string first = string.Concat(Enumerable.Repeat("cdef", bars.Length)), second = string.Concat(bars.Select(static bar => bar == 's' ? "cdef" : "cdea"));
        PlaceComparison compared = PlaceComparison.Of(Quarters(first + second), MeterMap.Default, Place(0, bars.Length * Bar), Place(bars.Length * Bar, 2 * bars.Length * Bar));

        Assert.Equal(folds, string.Join(' ', compared.Folds.Select(static fold => $"{fold.From}-{fold.To}")));
    }

    [Fact]
    public void A_bar_a_differing_note_is_held_into_does_not_fold()
    {
        // Ten bars twice, and a low note from the third bar through the sixth, C in the first and D in the second.
        Note[] notes = [.. Quarters(string.Concat(Enumerable.Repeat("cdef", 20))), N("low", 36, 2 * Bar, 4 * Bar), N("other", 38, 12 * Bar, 4 * Bar)];

        PlaceComparison compared = PlaceComparison.Of(notes, MeterMap.Default, Place(0, 10 * Bar), Place(10 * Bar, 20 * Bar));

        Assert.Equal([(2, 2, "36", "38")], Differences(compared));
        Assert.Equal([(7, 9)], compared.Folds);
    }

    [Fact]
    public void An_upbeat_stands_beside_an_upbeat_cut_from_a_whole_bar()
    {
        // A piece with a quarter's pickup: bar 0 and the last quarter of bar 2 are the same upbeat.
        Note[] notes = Quarters("g cdef gabg cdef");

        PlaceComparison compared = PlaceComparison.Of(notes, s_pickup, Place(0, Quarter + Bar), Place(2 * Bar, (3 * Bar) + Quarter));

        Assert.Equal([(0, 2, true), (1, 3, true)], Pairs(compared));
        Assert.Equal(PlacesAre.Same, compared.Are);
    }

    [Fact]
    public void An_upbeat_the_other_place_has_just_before_it_is_shown_and_is_no_difference()
    {
        PlaceComparison compared = PlaceComparison.Of(Quarters("g cdef gabg cdef"), s_pickup, Place(0, Quarter + Bar), Place((2 * Bar) + Quarter, (3 * Bar) + Quarter));

        Assert.Equal(PlacesAre.Same, compared.Are);
        Assert.Equal([(0, 2, true), (1, 3, true)], Pairs(compared));
        Assert.True(compared.Bars[0].Second!.Value.Before);
    }

    [Fact]
    public void An_upbeat_the_other_place_has_not_stands_opposite_nothing()
    {
        PlaceComparison compared = PlaceComparison.Of(Quarters("g cdef gabC cdef"), s_pickup, Place(0, Quarter + Bar), Place((2 * Bar) + Quarter, (3 * Bar) + Quarter));

        Assert.Equal([(0, null, false), (1, 3, true)], Pairs(compared));
        Assert.Equal([(0, 0, "67", "")], Differences(compared));
    }

    [Fact]
    public void Less_than_half_in_common_marks_nothing_and_keeps_the_bars_in_order()
    {
        PlaceComparison compared = PlaceComparison.Of(Quarters("cdef gabC eeee cfcf"), MeterMap.Default, Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar));

        Assert.Equal(PlacesAre.LittleInCommon, compared.Are);
        Assert.Empty(compared.Differences);
        Assert.Equal([(1, 3), (2, 4)], compared.Bars.Select(static bar => (bar.First?.Number, bar.Second?.Number)));
    }

    [Fact]
    public void Half_in_common_is_enough_and_a_longer_note_counts_as_common()
    {
        Note[] half = Quarters("cdef cdgg");
        Note[] rhythm = [N("a", 60, 0), N("b", 62, 2 * Quarter), N("c", 60, Bar, 2 * Quarter), N("d", 62, Bar + (2 * Quarter), 2 * Quarter)];

        Assert.Equal(PlacesAre.Differing, PlaceComparison.Of(half, MeterMap.Default, Place(0, Bar), Place(Bar, 2 * Bar)).Are);
        Assert.Equal([(0, 0, "60 62", "60 62")], Differences(PlaceComparison.Of(rhythm, MeterMap.Default, Place(0, Bar), Place(Bar, 2 * Bar))));
    }

    [Fact]
    public void A_place_in_another_key_is_compared_in_the_first_ones()
    {
        // F, G, A, B♭ | C, D, E♭ (for E), F: a fourth higher, one note apart from it.
        Note[] notes = [.. Quarters("cdef gabC"), .. new[] { 65, 67, 69, 70, 72, 74, 75, 77 }.Select(static (pitch, index) => N($"m{index}", pitch, (2 * Bar) + (index * Quarter)))];

        PlaceComparison compared = PlaceComparison.Of(notes, MeterMap.Default, Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar));
        PlaceComparison written = PlaceComparison.Of(notes, MeterMap.Default, Place(0, 2 * Bar), Place(2 * Bar, 4 * Bar), asWritten: true);

        Assert.Equal((PlacesAre.Differing, 5), (compared.Are, compared.Semitones));
        Assert.Equal([(1, 1, "71", "70")], Differences(compared));
        Assert.Equal((PlacesAre.LittleInCommon, 0), (written.Are, written.Semitones));
    }

    [Fact]
    public void Places_in_other_meters_only_begin_together()
    {
        var meter = new MeterMap([new MeterChange(Tick.Zero, TimeSignature.CommonTime), new MeterChange(new Tick(Bar), new TimeSignature(3, 4))]);

        PlaceComparison compared = PlaceComparison.Of(Quarters("cdef cde"), meter, Place(0, Bar), Place(Bar, Bar + (3 * Quarter)));

        Assert.Equal(PlacesAre.OtherMeter, compared.Are);
        Assert.Empty(compared.Differences);
    }

    [Fact]
    public void Only_the_notes_that_start_inside_a_place_count()
    {
        Note[] notes = Quarters("c..d c..d");

        Assert.Equal([(1, 2, false)], Pairs(PlaceComparison.Of(notes, MeterMap.Default, Place(0, Bar), Place(Bar, Bar + (3 * Quarter)))));
        Assert.Equal([(1, 2, true)], Pairs(PlaceComparison.Of(notes, MeterMap.Default, Place(0, 3 * Quarter), Place(Bar, Bar + (3 * Quarter)))));
    }
}