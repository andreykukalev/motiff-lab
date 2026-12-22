using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// A bar's address in the sentences a screen of version 2.0 shows (kit «Полка», «Такты числами»; Andrei, 22.12.2026):
/// numerals on the screen, the same in both languages, and words for a screen reader, from one writer.
/// </summary>
public sealed class BarTextTests
{
    private static readonly MeterMap s_threeEight = new([new MeterChange(Tick.Zero, new TimeSignature(3, 8))], pickupDuration: 240);

    private static BarText Screen(Words words) => BarText.OnScreen(words, MeterMap.Default);

    [Theory]
    [InlineData(new[] { 8 }, "8.", "bar 8", "такт 8")]
    [InlineData(new[] { 5, 6, 7, 8 }, "5–8", "bars 5–8", "такты 5–8")]
    [InlineData(new[] { 5, 3, 1, 6, 8, 7, 5 }, "1., 3., 5–8", "bars 1, 3 and 5–8", "такты 1, 3 и 5–8")]
    public void On_the_screen_bars_are_numerals_alone_and_for_a_screen_reader_words(int[] bars, string screen, string english, string russian)
    {
        Assert.Equal(screen, Screen(Words.English).Bars(bars, 6));
        Assert.Equal(screen, Screen(Words.Russian).Bars(bars, 6));
        Assert.Equal(english, BarText.Spoken(Words.English).Bars(bars, 6));
        Assert.Equal(russian, BarText.Spoken(Words.Russian).Bars(bars, 6));
    }

    [Fact]
    public void After_the_preposition_the_screen_still_has_no_word_for_the_bar()
    {
        Assert.Equal("в 4.", Screen(Words.Russian).In([4], 6));
        Assert.Equal("in 2–3", Screen(Words.English).In([2, 3], 6));
        Assert.Equal("в такте 4", BarText.Spoken(Words.Russian).In([4], 6));
        Assert.Equal("in bars 2–3", BarText.Spoken(Words.English).In([2, 3], 6));
    }

    [Fact]
    public void A_long_list_is_cut_with_how_many_more()
    {
        Assert.Equal("1., 3. и ещё 2", Screen(Words.Russian).Bars([1, 3, 5, 7], 2));
        Assert.Equal("bars 1, 3 and 2 more", BarText.Spoken(Words.English).Bars([1, 3, 5, 7], 2));
    }

    [Fact]
    public void Bars_from_the_pickup_start_at_the_beat_the_pickup_starts_on()
    {
        BarText screen = BarText.OnScreen(Words.Russian, s_threeEight);

        Assert.Equal(3, screen.PickupBeat);
        Assert.Equal("0.3–4", screen.Bars([0, 1, 2, 3, 4], 6));
        Assert.Equal("0.", screen.Bars([0], 6));
        Assert.Equal("0–4", new BarText(Words.Russian, Numerals: true).Bars([0, 1, 2, 3, 4], 6));
        Assert.Null(Screen(Words.Russian).PickupBeat);
    }

    [Fact]
    public void A_position_is_bar_point_beat_on_the_screen()
    {
        Assert.Equal("6.2", Screen(Words.Russian).At(new MetricPosition(6, 2, 0)));
        Assert.Equal("после 6.2", Screen(Words.Russian).At(new MetricPosition(6, 2, 120)));
        Assert.Equal("after 6.2", Screen(Words.English).At(new MetricPosition(6, 2, 120)));
        Assert.Equal("такт 6 доля 2", BarText.Spoken(Words.Russian).At(new MetricPosition(6, 2, 0)));
        Assert.Equal("bar 6 after beat 2", BarText.Spoken(Words.English).At(new MetricPosition(6, 2, 120)));
        Assert.Equal("6.3", Screen(Words.English).Beat(6, 3));
        Assert.Equal("доли 3", BarText.Spoken(Words.Russian).Beat(6, 3));
    }

    [Fact]
    public void A_sentence_that_ends_with_a_bar_has_one_full_stop()
    {
        Assert.Equal("Растяжка в 4.", BarText.Ended("Растяжка в 4."));
        Assert.Equal("Растяжка в такте 4.", BarText.Ended("Растяжка в такте 4"));
    }
}