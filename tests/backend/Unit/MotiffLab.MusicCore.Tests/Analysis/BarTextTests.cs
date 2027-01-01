using System.Text.Json;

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

    /// <summary>The cases the app's BarBeat.swift answers alike (tests/contracts/bar-text.json, also run by BarCaptionsTests.swift).</summary>
    [Fact]
    public void The_shared_case_table_answers_as_the_app_does()
    {
        JsonElement table = Table();
        static string Text(JsonElement entry, string name) => entry.GetProperty(name).GetString()!;
        static BarText Written(JsonElement entry) => new(Words.Russian, Numerals: true, entry.GetProperty("pickupBeat") is { ValueKind: JsonValueKind.Number } beat ? new BeatPlace(0, beat.GetInt32()) : null);

        Assert.All(table.GetProperty("spans").EnumerateArray(), span =>
        {
            int first = span.GetProperty("first").GetInt32();
            int[] bars = [.. Enumerable.Range(first, span.GetProperty("last").GetInt32() - first + 1)];
            Assert.Equal(Text(span, "screen"), Written(span).Bars(bars, 6));
            Assert.Equal(Text(span, "en"), BarText.Spoken(Words.English).Bars(bars, 6));
            Assert.Equal(Text(span, "ru"), BarText.Spoken(Words.Russian).Bars(bars, 6));
        });
        Assert.All(table.GetProperty("lists").EnumerateArray(), list =>
            Assert.Equal(Text(list, "screen"), Written(list).Bars([.. list.GetProperty("bars").EnumerateArray().Select(static bar => bar.GetInt32())], 6)));
        Assert.All(table.GetProperty("positions").EnumerateArray(), position =>
        {
            var at = new MetricPosition(position.GetProperty("bar").GetInt32(), position.GetProperty("beat").GetInt32(), 0);
            Assert.Equal(Text(position, "screen"), Screen(Words.Russian).At(at));
            Assert.Equal(Text(position, "en"), BarText.Spoken(Words.English).At(at));
            Assert.Equal(Text(position, "ru"), BarText.Spoken(Words.Russian).At(at));
        });
        // The pickups, those that start between two beats too: the bars and beats the app reads are music-core's own.
        Assert.All(table.GetProperty("pickups").EnumerateArray(), pickup =>
        {
            int[] signature = [.. pickup.GetProperty("meter").EnumerateArray().Select(static part => part.GetInt32())];
            var meter = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(signature[0], signature[1]))], pickup.GetProperty("pickupTicks").GetInt64());
            Assert.Equal(Text(pickup, "fromPickupToBar4"), BarText.OnScreen(Words.Russian, meter).Bars([0, 1, 2, 3, 4], 6));
            Assert.All(pickup.GetProperty("bars").EnumerateArray(), bar =>
                Assert.Equal((bar.GetProperty("number").GetInt32(), bar.GetProperty("firstBeat").GetInt32()), Place(meter, bar.GetProperty("onset"))));
            Assert.All(pickup.GetProperty("beats").EnumerateArray(), beat =>
                Assert.Equal((beat.GetProperty("bar").GetInt32(), beat.GetProperty("beat").GetInt32()), Place(meter, beat.GetProperty("at"))));
        });
    }

    /// <summary>
    /// The places of the shared table (Andrei, 23.12.2026: «0.3–4.2», «4.3–8», «9–15.2»), written and said from their ticks,
    /// and the same ticks found again by the address.
    /// </summary>
    [Fact]
    public void A_place_that_starts_or_ends_inside_a_bar_is_written_by_its_beats_and_found_by_them()
    {
        Assert.All(Table().GetProperty("places").EnumerateArray(), piece =>
        {
            int[] signature = [.. piece.GetProperty("meter").EnumerateArray().Select(static part => part.GetInt32())];
            var meter = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(signature[0], signature[1]))], piece.GetProperty("pickupTicks").GetInt64());
            var end = new Tick(piece.GetProperty("end").GetInt64());
            Assert.All(piece.GetProperty("stretches").EnumerateArray(), stretch =>
            {
                var span = TickSpan.FromBounds(new Tick(stretch.GetProperty("onset").GetInt64()), new Tick(stretch.GetProperty("end").GetInt64()));
                var address = BarSpan.Of(meter, end, span);
                Assert.Equal(stretch.GetProperty("screen").GetString(), BarText.OnScreen(Words.Russian, meter).Span(address));
                Assert.Equal(stretch.GetProperty("en").GetString(), BarText.Spoken(Words.English).Span(address));
                Assert.Equal(stretch.GetProperty("ru").GetString(), BarText.Spoken(Words.Russian).Span(address));
                if (!stretch.TryGetProperty("rounded", out _))
                {
                    Assert.Equal(span, address.Ticks(meter, end));
                }
            });
        });
    }

    [Fact]
    public void A_fraction_has_its_sign_and_its_words()
    {
        JsonElement[] table = [.. Table().GetProperty("fractions").EnumerateArray()];
        Assert.Equal(BeatPart.All.Select(static part => (part.Of, part.In, $"{part.Sign}", Words.English.Say(part.Key), Words.Russian.Say(part.Key))), table.Select(static part =>
            (part.GetProperty("of")[0].GetInt32(), part.GetProperty("of")[1].GetInt32(), part.GetProperty("sign").GetString()!, part.GetProperty("en").GetString()!, part.GetProperty("ru").GetString()!)));
        Assert.Equal(BeatPart.Signs, string.Concat(BeatPart.All.Select(static part => part.Sign)));
        Assert.All(BeatPart.All, static part => Assert.Equal(part, BeatPart.At(part.Ticks(480), 480)));
        Assert.Null(BeatPart.At(0, 480));
    }

    [Theory]
    [InlineData(4, 4, null)]
    [InlineData(4, 0, 9)]
    public void An_address_the_bars_do_not_have_finds_nothing(int bar, int from, int? to)
    {
        var address = new BarSpan(bar, bar, from == 0 ? null : new BeatPlace(bar, from), to is { } beat ? new BeatPlace(bar, beat) : null);
        Assert.Null(address.Ticks(s_threeEight, new Tick(16800)));
        Assert.Null(new BarSpan(4, 4, new BeatPlace(4, 3), new BeatPlace(4, 1)).Ticks(s_threeEight, new Tick(16800)));
    }

    private static JsonElement Table() => JsonDocument.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Contracts", "bar-text.json"))).RootElement;

    private static (int Bar, int Beat) Place(MeterMap meter, JsonElement tick)
    {
        MetricPosition at = meter.ToPosition(new Tick(tick.GetInt64()));
        return (at.Bar, at.Beat);
    }

    [Fact]
    public void Several_bars_inside_a_sentence_are_joined_by_a_word_and_in_a_list_by_commas()
    {
        // The kit: «остановки в 4. и 8.»; canvas B-92: «в 1. и 3.»; a list after a colon: «1., 3., 5–8».
        Assert.Equal("в 4. и 8.", Screen(Words.Russian).In([4, 8], 6));
        Assert.Equal("in 2. and 6.", Screen(Words.English).In([2, 6], 6));
        Assert.Equal("в 1., 3. и 5–8", Screen(Words.Russian).In([1, 3, 5, 6, 7, 8], 6));
        Assert.Equal("в 1., 3. и ещё 2", Screen(Words.Russian).In([1, 3, 5, 7], 2));
        Assert.Equal("в тактах 4 и 8", BarText.Spoken(Words.Russian).In([4, 8], 6));
        Assert.Equal("4., 8.", Screen(Words.Russian).Bars([4, 8], 6));
    }

    [Fact]
    public void A_pickup_is_said_by_its_name_never_as_bar_0()
    {
        BarText russian = BarText.Spoken(Words.Russian);
        BarText english = BarText.Spoken(Words.English);

        Assert.Equal("в затакте", russian.In([0], 6));
        Assert.Equal("in the pickup", english.In([0], 6));
        Assert.Equal("с затакта по такт 4", russian.In([0, 1, 2, 3, 4], 6));
        Assert.Equal("в затакте, в тактах 3 и 5", russian.In([0, 3, 5], 6));
        Assert.Equal("from the pickup to bar 2, bar 5", english.Bars([0, 1, 2, 5], 6));
        Assert.Equal("затакт, такты 2, 4 и ещё 1", russian.Bars([0, 2, 4, 6], 3));
        Assert.Equal("затакт, после доли 4", russian.At(new MetricPosition(0, 4, 240)));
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

        Assert.Equal(new BeatPlace(0, 3), screen.Pickup);
        Assert.Equal("0.3–4", screen.Bars([0, 1, 2, 3, 4], 6));
        Assert.Equal("0.", screen.Bars([0], 6));
        Assert.Equal("0–4", new BarText(Words.Russian, Numerals: true).Bars([0, 1, 2, 3, 4], 6));
        Assert.Null(Screen(Words.Russian).Pickup);
    }

    [Fact]
    public void A_position_is_bar_point_beat_on_the_screen()
    {
        Assert.Equal("6.2", Screen(Words.Russian).At(new MetricPosition(6, 2, 0)));
        Assert.Equal("после 6.2", Screen(Words.Russian).At(new MetricPosition(6, 2, 120)));
        Assert.Equal("after 6.2", Screen(Words.English).At(new MetricPosition(6, 2, 120)));
        Assert.Equal("такт 6, доля 2", BarText.Spoken(Words.Russian).At(new MetricPosition(6, 2, 0)));
        Assert.Equal("bar 6, after beat 2", BarText.Spoken(Words.English).At(new MetricPosition(6, 2, 120)));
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