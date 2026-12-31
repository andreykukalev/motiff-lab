using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>The bars of a stretch of a recording sent for its notes (brief 4.12; canvas B-154): a chord, the melody's main note and the bass, or nothing where it is unclear.</summary>
public class StretchBarsTests
{
    /// <summary>A minor, then E, a melody of A and B over them.</summary>
    private static readonly HeardKey[] s_two =
    [
        new(45, 0, 900, 80), new(60, 10, 400, 60), new(64, 20, 400, 60), new(69, 0, 800, 90), new(72, 810, 950, 90),
        new(40, 1000, 1900, 80), new(56, 1010, 1400, 60), new(64, 1020, 1400, 60), new(71, 1000, 1900, 90),
    ];

    [Fact]
    public void A_bar_has_its_chord_its_longest_top_note_and_its_bass()
    {
        IReadOnlyList<StretchBar> bars = StretchBars.Of(s_two, [0, 1000], 0, 2000);
        Assert.Equal([new StretchBar(1, 0, 1000, new ChordLabel(9, ChordQuality.Minor), 69, 45), new StretchBar(2, 1000, 2000, new ChordLabel(4, ChordQuality.Major), 71, 40)], bars);
    }

    [Fact]
    public void Without_a_beat_the_places_go_from_bass_to_bass_and_have_no_numbers()
    {
        IReadOnlyList<StretchBar> bars = StretchBars.Of(s_two, null, 0, 2000);
        Assert.Equal([(null, 0L, 1000L), (null, 1000, 2000)], bars.Select(static bar => (bar.Number, bar.StartMs, bar.EndMs)));
    }

    [Fact]
    public void An_upbeat_is_a_bar_without_a_number_and_silence_before_the_first_bar_is_none()
    {
        IReadOnlyList<StretchBar> upbeat = StretchBars.Of([new(76, 100, 300, 80), .. s_two.Select(Later)], [500, 1500], 0, 2500);
        Assert.Equal([null, 1, 2], upbeat.Select(static bar => bar.Number));
        Assert.Equal((76, (int?)null), (upbeat[0].Melody, upbeat[0].Bass));

        IReadOnlyList<StretchBar> silence = StretchBars.Of(s_two.Select(Later), [500, 1500], 0, 2500);
        Assert.Equal([(1, 500L), (2, 1500)], silence.Select(static bar => (bar.Number!.Value, bar.StartMs)));

        static HeardKey Later(HeardKey note) => note with { StartMs = note.StartMs + 500, EndMs = note.EndMs + 500 };
    }

    [Fact]
    public void A_scrap_at_either_end_is_no_bar()
    {
        IReadOnlyList<StretchBar> bars = StretchBars.Of([new(76, 0, 60, 80), .. s_two.Select(static note => note with { StartMs = note.StartMs + 60, EndMs = note.EndMs + 60 })],
            [60, 1060, 2060], 0, 2100);
        Assert.Equal([(1, 60L, 1060L), (2, 1060, 2100)], bars.Select(static bar => (bar.Number!.Value, bar.StartMs, bar.EndMs)));
    }

    [Fact]
    public void What_is_unclear_is_left_out()
    {
        StretchBar bar = Assert.Single(StretchBars.Of([new(45, 0, 900, 80), new(46, 100, 900, 80), new(47, 200, 900, 80)], [0], 0, 1000));
        Assert.Null(bar.Chord);
        Assert.Null(Assert.Single(StretchBars.Of([new(60, 0, 900, 80), new(64, 100, 900, 80), new(67, 200, 900, 80)], [0], 0, 1000)).Chord);
        Assert.Empty(StretchBars.Of([], [0], 0, 1000));
    }

    [Fact]
    public void A_note_struck_just_before_the_bar_line_is_the_next_bars() =>
        Assert.Equal(40, StretchBars.Of([.. s_two.Select(static note => note.Key == 40 ? note with { StartMs = 970 } : note)], [0, 1000], 0, 2000)[1].Bass);
}