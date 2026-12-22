using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Playback;

/// <summary>
/// The metronome's click pattern (brief 4.4.8, 7.9; canvas B-44): what of the bar clicks, the beat each meter counts,
/// and bars of clicks followed by bars of silence.
/// </summary>
public class ClickPatternTests
{
    private const ClickLevel Silent = ClickLevel.Silent;
    private const ClickLevel Part = ClickLevel.Part;
    private const ClickLevel Beat = ClickLevel.Beat;
    private const ClickLevel First = ClickLevel.First;

    private static MeterMap Meter(int numerator, int denominator, long pickup = 0) =>
        new([new MeterChange(Tick.Zero, new TimeSignature(numerator, denominator))], pickup);

    private static (long At, ClickLevel Level, bool StartsBar)[] Clicks(ClickPattern pattern, MeterMap meter, long end) =>
        [.. pattern.Clicks(meter, new Tick(end)).Select(click => (click.At.Value, click.Level, click.StartsBar))];

    [Fact]
    public void Until_the_musician_changes_it_every_beat_clicks_and_the_first_is_stronger()
    {
        var pattern = new ClickPattern();

        Assert.Equal(1, pattern.Parts);
        Assert.Equal([First, Beat], pattern.Bar(2));
        Assert.Equal([First, Beat, Beat], pattern.Bar(3));
        Assert.Equal([First, Beat, Beat, Beat], pattern.Bar(4));
        Assert.Equal([true], pattern.Cycle);
    }

    [Theory]
    [InlineData(2)]
    [InlineData(3)]
    [InlineData(4)]
    public void A_beat_cut_in_parts_clicks_its_parts_between_the_beats(int parts)
    {
        var pattern = new ClickPattern(parts switch { 2 => ClickWhat.Halves, 3 => ClickWhat.Thirds, _ => ClickWhat.Quarters });

        ClickLevel[] bar = pattern.Bar(3);

        Assert.Equal(parts, pattern.Parts);
        Assert.Equal(3 * parts, bar.Length);
        Assert.Equal(First, bar[0]);
        Assert.All(Enumerable.Range(1, 2), beat => Assert.Equal(Beat, bar[beat * parts]));
        Assert.All(Enumerable.Range(0, bar.Length).Where(place => place % parts != 0), place => Assert.Equal(Part, bar[place]));
    }

    [Fact]
    public void Only_the_first_beat_leaves_the_other_beats_silent()
    {
        Assert.Equal([First, Silent, Silent, Silent], new ClickPattern(ClickWhat.First).Bar(4));
    }

    [Fact]
    public void Only_between_the_beats_clicks_the_and_of_each_beat_and_no_beat()
    {
        var pattern = new ClickPattern(ClickWhat.Between);

        Assert.Equal(2, pattern.Parts);
        Assert.Equal([Silent, Beat, Silent, Beat, Silent, Beat], pattern.Bar(3));
    }

    [Fact]
    public void Bars_of_clicks_are_followed_by_bars_of_silence_round_again()
    {
        Assert.Equal([true, true, false], new ClickPattern(ClickWhat.Beat, ClickBars: 2, SilentBars: 1).Cycle);
        Assert.Equal([true], new ClickPattern(ClickWhat.Beat, ClickBars: 2, SilentBars: 0).Cycle);
    }

    [Theory]
    [InlineData(2, 4, 480)]
    [InlineData(3, 4, 480)]
    [InlineData(4, 4, 480)]
    [InlineData(2, 2, 960)]
    [InlineData(3, 8, 240)]
    [InlineData(5, 8, 240)]
    [InlineData(6, 8, 720)]
    [InlineData(9, 8, 720)]
    [InlineData(12, 8, 720)]
    public void The_beat_is_the_meters_and_the_dotted_quarter_in_compound_meters_of_eighths(int numerator, int denominator, long ticks)
    {
        Assert.Equal(ticks, ClickPattern.BeatTicks(new TimeSignature(numerator, denominator)));
    }

    [Fact]
    public void A_piece_in_three_four_clicks_each_quarter_and_starts_a_bar_on_the_first()
    {
        (long, ClickLevel, bool)[] clicks = Clicks(new ClickPattern(), Meter(3, 4), end: 2880);

        Assert.Equal(
            [(0, First, true), (480, Beat, false), (960, Beat, false), (1440, First, true), (1920, Beat, false), (2400, Beat, false)],
            clicks);
    }

    [Fact]
    public void Six_eight_clicks_two_dotted_quarters_to_the_bar_and_cuts_them_as_asked()
    {
        MeterMap meter = Meter(6, 8);

        Assert.Equal([(0, First, true), (720, Beat, false)], Clicks(new ClickPattern(), meter, end: 1440));
        Assert.Equal(
            [(0, First, true), (240, Part, false), (480, Part, false), (720, Beat, false), (960, Part, false), (1200, Part, false)],
            Clicks(new ClickPattern(ClickWhat.Thirds), meter, end: 1440));
    }

    [Fact]
    public void A_pickups_places_fall_where_its_full_bars_last_ones_do_and_start_no_bar()
    {
        // One quarter before the first full bar of 4/4.
        (long, ClickLevel, bool)[] clicks = Clicks(new ClickPattern(ClickWhat.Halves), Meter(4, 4, pickup: 480), end: 480 + 1920);

        Assert.Equal([(0, Beat, false), (240, Part, false), (480, First, true), (720, Part, false)], clicks[..4]);
        Assert.Equal(2 + 8, clicks.Length);
    }

    [Fact]
    public void A_pickup_shorter_than_a_beat_keeps_the_part_that_falls_in_it()
    {
        // An eighth before the bar: the «и» of the last beat.
        (long, ClickLevel, bool)[] clicks = Clicks(new ClickPattern(ClickWhat.Between), Meter(2, 4, pickup: 240), end: 240 + 960);

        Assert.Equal([(0, Beat, false), (240, Silent, true), (480, Beat, false), (720, Silent, false), (960, Beat, false)], clicks);
    }

    [Fact]
    public void Nothing_clicks_at_or_after_the_end()
    {
        Assert.Equal([(0, First, true), (480, Beat, false)], Clicks(new ClickPattern(), Meter(4, 4), end: 960));
        Assert.Empty(Clicks(new ClickPattern(), Meter(4, 4), end: 0));
    }

    [Fact]
    public void The_same_pattern_and_bars_give_the_same_clicks()
    {
        var pattern = new ClickPattern(ClickWhat.Quarters, 2, 2);

        Assert.Equal(Clicks(pattern, Meter(3, 4), 4000), Clicks(pattern, Meter(3, 4), 4000));
    }
}