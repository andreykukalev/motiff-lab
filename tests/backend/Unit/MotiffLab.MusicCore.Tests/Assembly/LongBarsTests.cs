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

    /// <summary>A carry beside a long bar leaves it whole; one inside it joins the halves again.</summary>
    [Fact]
    public void A_carry_beside_a_long_bar_leaves_it_as_it_is()
    {
        AssemblyBar[] bars = [new(new TickSpan(Tick.Zero, 2880), TimeSignature.CommonTime), new(new TickSpan(new Tick(2880), 1920), TimeSignature.CommonTime)];
        AssemblyBar[] beat = [new(new TickSpan(new Tick(2880), 480), TimeSignature.CommonTime)];
        AssemblyBar[] inside = [new(new TickSpan(new Tick(960), 480), TimeSignature.CommonTime)];

        Assert.Equal([2880, 480, 1920], AssemblyBars.Splice(bars, new Tick(2880), new Tick(2880), beat).Select(static bar => bar.Span.Duration));
        Assert.Equal([2880, 1920], AssemblyBars.Splice(bars, new Tick(960), new Tick(1440), inside).Select(static bar => bar.Span.Duration));
    }
}