using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Assembly;

/// <summary>Bars printed longer than their signature (decision record 0047) in a version put together from a piece's sources.</summary>
public class LongBarsTests
{
    /// <summary>A bar printed longer than its signature is no pickup and no short bar: the numbers of a version put together are the printed ones.</summary>
    [Theory]
    [InlineData(0, new long[] { 6, 4, 4, 4 }, 1)]
    [InlineData(1, new long[] { 6, 4, 4 }, 0)]
    [InlineData(0, new long[] { 4, 4, 4, 6 }, 1)]
    public void A_bar_longer_than_its_signature_keeps_its_number_and_its_place(int pickup, long[] quarters, int first)
    {
        List<TickSpan> spans = [];
        long at = pickup * 480;
        foreach (long length in quarters)
        {
            spans.Add(new TickSpan(new Tick(at), length * 480));
            at += length * 480;
        }

        var meter = new MeterMap([new MeterChange(Tick.Zero, TimeSignature.CommonTime)], pickup * 480, spans.Where(static span => span.Duration > 1920));
        SourceMusic music = SourceMusic.Of([], meter, new Tick(at), [], []);
        Bar[] written = [.. AssemblyBars.ToMeter(music.Bars).BarsBefore(new Tick(at))];

        Assert.Equal(first == 0, music.HasPickup);
        Assert.Equal(first, music.NumberOf(0));
        Assert.Equal(meter.BarsBefore(new Tick(at)).Select(static bar => (bar.Number, bar.Span)), written.Select(static bar => (bar.Number, bar.Span)));
    }

    /// <summary>A long bar beside a carry, and one a carry brings, stay whole; a carry inside one leaves one bar (lengths in quarters).</summary>
    [Theory]
    [InlineData(new long[] { 6, 4 }, 6, 6, 1, new long[] { 6, 1, 4 })]
    [InlineData(new long[] { 6, 4 }, 2, 3, 1, new long[] { 6, 4 })]
    [InlineData(new long[] { 4, 6, 4 }, 5, 6, 2, new long[] { 4, 7, 4 })]
    [InlineData(new long[] { 4, 6, 4 }, 4, 6, 1, new long[] { 4, 5, 4 })]
    [InlineData(new long[] { 1, 4, 4, 4 }, 1, 5, 6, new long[] { 1, 6, 4, 4 })]
    [InlineData(new long[] { 4, 4, 4, 2 }, 8, 12, 6, new long[] { 4, 4, 6, 2 })]
    [InlineData(new long[] { 4, 4, 4 }, 2, 4, 6, new long[] { 2, 6, 4, 4 })]
    public void A_carry_keeps_long_bars_whole(long[] quarters, long start, long end, long fragment, long[] expected)
    {
        List<AssemblyBar> bars = [];
        foreach (long length in quarters)
        {
            bars.Add(new AssemblyBar(new TickSpan(bars.Count == 0 ? Tick.Zero : bars[^1].Span.End, length * 480), TimeSignature.CommonTime));
        }

        IReadOnlyList<AssemblyBar> carried = AssemblyBars.Splice(bars, new Tick(start * 480), new Tick(end * 480), [new(new TickSpan(new Tick(start * 480), fragment * 480), TimeSignature.CommonTime)]);

        Assert.Equal(expected, carried.Select(static bar => bar.Span.Duration / 480));
        Assert.All(carried.Skip(1).Zip(carried), static pair => Assert.Equal(pair.Second.Span.End, pair.First.Span.Onset));
    }
}