using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The count over the notes (brief 4.4.14, 7.18; canvas B-43): the beat's number on the beat, «и» on its half, a dot
/// for every finer part, by where a place stands in the beat and never by a note's look.
/// </summary>
public class BeatCountTests
{
    private static MeterMap Meter(int numerator, int denominator, long pickup = 0) =>
        new([new MeterChange(Tick.Zero, new TimeSignature(numerator, denominator))], pickup);

    private static Note[] At(params long[] onsets) => [.. onsets.Select((onset, i) => ImportedNote.Of($"n{i}", 60, onset, 60))];

    private static string Said(Note[] notes, MeterMap meter, long from, long to, Words words = default) =>
        string.Join(" ", BeatCount.Of(notes, meter, TickSpan.FromBounds(new Tick(from), new Tick(to)), words).Select(static mark => mark.Text));

    [Fact]
    public void Quarters_are_counted_by_the_beats_alone()
    {
        Assert.Equal("1 2 3 1 2 3", Said(At(0, 480, 960, 1440), Meter(3, 4), 0, 2880));
    }

    [Fact]
    public void Eighths_anywhere_in_the_place_put_an_and_between_every_two_beats()
    {
        Assert.Equal("1 и 2 и 3 и 4 и", Said(At(0, 480, 720, 960), Meter(4, 4), 0, 1920, Words.Russian));
        Assert.Equal("1 & 2 & 3 & 4 &", Said(At(0, 480, 720, 960), Meter(4, 4), 0, 1920, Words.English));
    }

    [Fact]
    public void Sixteenths_are_the_beat_and_three_dots_with_no_syllables()
    {
        Assert.Equal("1 · · · 2 · · ·", Said(At(0, 120, 240, 480), Meter(2, 4), 0, 960, Words.Russian));
    }

    [Fact]
    public void A_triplet_beat_keeps_its_three_parts_among_beats_in_two()
    {
        Assert.Equal("1 и 2 · · 3 и", Said(At(0, 240, 480, 640, 800, 960), Meter(3, 4), 0, 1440, Words.Russian));
    }

    [Fact]
    public void Six_eight_counts_two_dotted_quarters_with_a_dot_for_each_eighth()
    {
        Assert.Equal("1 · · 2 · ·", Said(At(0, 240, 480, 720), Meter(6, 8), 0, 1440));
        Assert.Equal("1 2", Said(At(0, 720), Meter(6, 8), 0, 1440));
    }

    [Fact]
    public void A_place_all_in_triplets_gives_every_beat_its_three_parts()
    {
        Assert.Equal("1 · · 2 · · 3 · ·", Said(At(0, 160, 320, 480, 960), Meter(3, 4), 0, 1440));
    }

    [Fact]
    public void Three_eight_counts_its_three_eighths()
    {
        Assert.Equal("1 2 3", Said(At(0, 240, 480), Meter(3, 8), 0, 720));
        Assert.Equal("1 & 2 & 3 &", Said(At(0, 120), Meter(3, 8), 0, 720, Words.English));
    }

    [Fact]
    public void The_mark_stands_where_the_place_is_in_the_beat_whatever_note_is_there()
    {
        // One long note and one off-beat eighth: every half of every beat is still marked.
        IReadOnlyList<CountMark> marks = BeatCount.Of(At(0, 1200), Meter(4, 4), TickSpan.FromBounds(Tick.Zero, new Tick(1920)));

        Assert.Equal([0, 240, 480, 720, 960, 1200, 1440, 1680], marks.Select(static mark => mark.At.Value));
        Assert.Equal([CountKind.Beat, CountKind.Half], marks.Take(2).Select(static mark => mark.Kind));
    }

    [Fact]
    public void A_pickup_is_counted_as_the_end_of_its_full_bar()
    {
        // A quarter of pickup before bars of 3/4: it is beat 3.
        Assert.Equal("3 1 2 3", Said(At(0, 480), Meter(3, 4, pickup: 480), 0, 1920));
    }

    [Fact]
    public void A_place_that_starts_inside_a_bar_is_counted_from_there()
    {
        Assert.Equal("3 4 1", Said(At(960), Meter(4, 4), 960, 2400));
    }

    [Fact]
    public void A_beat_whose_notes_fit_no_division_shows_its_number_alone()
    {
        // Five in a beat.
        Assert.Equal("1 2", Said(At(0, 96, 192, 288, 384, 480), Meter(2, 4), 0, 960));
    }
}