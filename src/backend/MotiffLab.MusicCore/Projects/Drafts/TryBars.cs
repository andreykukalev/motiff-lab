using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>The bars of a try whose rhythm changes them: twice as many, half as many, or other bar lines over the same time.</summary>
internal static class TryBars
{
    /// <summary>
    /// The bars of music twice as long: each whole bar becomes two, «станет 1–16». A short bar twice as long stays one while
    /// it fits its signature; past it, what is over is a short bar on the outer side of a whole one, before it for a pickup.
    /// </summary>
    public static IReadOnlyList<AssemblyBar> Longer(IReadOnlyList<AssemblyBar> bars) => Laid(bars.SelectMany((bar, index) =>
    {
        long whole = bar.Signature.BarTicks;
        long length = bar.Span.Duration * 2;
        long[] parts = bar.IsLong || length <= whole ? [length] : index == 0 && bars.Count > 1 ? [length - whole, whole] : [whole, length - whole];
        return parts.Select(part => (part, bar.Signature));
    }));

    /// <summary>
    /// The bars of music half as long: a whole bar and the next of its signature, whole or cut short, become one, «станет
    /// 1–4»; a bar left without a pair, a pickup and a long bar are half their length.
    /// </summary>
    public static IReadOnlyList<AssemblyBar> Shorter(IReadOnlyList<AssemblyBar> bars)
    {
        List<(long, TimeSignature)> halves = [];
        for (int index = 0; index < bars.Count; index++)
        {
            AssemblyBar bar = bars[index];
            bool pair = !bar.IsShort && !bar.IsLong && index + 1 < bars.Count && !bars[index + 1].IsLong && bars[index + 1].Signature == bar.Signature;
            halves.Add(((bar.Span.Duration + (pair ? bars[index + 1].Span.Duration : 0)) / 2, bar.Signature));
            index += pair ? 1 : 0;
        }

        return Laid(halves);
    }

    /// <summary>The bars of <paramref name="signature"/> over the same time: a pickup stays one, as far as it goes over whole bars, and the last bar ends where the music does.</summary>
    public static IReadOnlyList<AssemblyBar> InMeter(SourceMusic music, TimeSignature signature)
    {
        long whole = signature.BarTicks;
        long pickup = music.HasPickup ? music.Bars[0].Span.Duration % whole : 0;
        long left = music.End.Value - pickup;
        List<(long, TimeSignature)> bars = pickup > 0 ? [(pickup, signature)] : [];
        for (; left > 0; left -= whole)
        {
            bars.Add((Math.Min(whole, left), signature));
        }

        return Laid(bars);
    }

    private static List<AssemblyBar> Laid(IEnumerable<(long Length, TimeSignature Signature)> bars)
    {
        List<AssemblyBar> laid = [];
        long at = 0;
        foreach ((long length, TimeSignature signature) in bars)
        {
            laid.Add(new AssemblyBar(new TickSpan(new Tick(at), length), signature));
            at += length;
        }

        return laid;
    }
}