using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>The bars of the piece, and which of them are written: all of them, or an excerpt.</summary>
internal sealed class WrittenBars(Bar[] bars, int firstIndex, int lastIndex)
{
    public Bar[] Bars => bars;

    public int FirstIndex => firstIndex;

    public int LastIndex => lastIndex;

    public int Count => lastIndex - firstIndex + 1;

    /// <summary>The tick where the first bar written starts.</summary>
    public long Start => bars[firstIndex].Span.Onset.Value;

    /// <summary>The tick after the last bar written.</summary>
    public long End => bars[lastIndex].Span.End.Value;

    /// <summary>The numbers of the first and last bar written.</summary>
    public BarRange Range => new(bars[firstIndex].Number, bars[lastIndex].Number);

    public bool Holds(int index) => index >= firstIndex && index <= lastIndex;

    /// <summary>A note as it is written before the voices are told: on the grid of its bars (<see cref="Snap"/>).</summary>
    public ShownNote Shown(Note note)
    {
        long onset = Snap(bars, note.Span.Onset.Value);
        return new ShownNote(note, onset, Snap(bars, note.Span.End.Value)) { BarEnd = bars[ControlPlan.BarIndex(bars, onset)].Span.End.Value };
    }

    /// <summary>The bars up to <paramref name="last"/>, and the ones in <paramref name="bars"/> written, or all of them when it is null.</summary>
    /// <exception cref="ArgumentOutOfRangeException">The piece has none of the bars asked for.</exception>
    public static WrittenBars Of(MeterMap meter, long last, BarRange? bars)
    {
        Bar[] allBars = [.. meter.BarsBefore(new Tick(last))];
        int firstIndex = 0, lastIndex = allBars.Length - 1;
        if (bars is { } range)
        {
            firstIndex = Array.FindIndex(allBars, bar => bar.Number >= range.FirstBar);
            lastIndex = Array.FindLastIndex(allBars, bar => bar.Number <= range.LastBar);
            if (firstIndex < 0 || lastIndex < firstIndex)
            {
                throw new ArgumentOutOfRangeException(nameof(bars), $"The piece has bars {MeiWriter.Number(allBars[0].Number)} to {MeiWriter.Number(allBars[^1].Number)}.");
            }
        }

        return new WrittenBars(allBars, firstIndex, lastIndex);
    }

    /// <summary>Where the bars reach: to the <paramref name="end"/> given, or to the last of <paramref name="notes"/> as it is written (<see cref="Shown"/>).</summary>
    public static long LastTick(MeterMap meter, Tick end, IReadOnlyList<Note> notes)
    {
        long sounding = notes.Select(static note => note.Span.End.Value).Append(end.Value).Max();
        Bar[] bars = [.. meter.BarsBefore(new Tick(sounding + NotationGenerator.Grid))];
        return notes.Select(note => Math.Max(Snap(bars, note.Span.End.Value), Snap(bars, note.Span.Onset.Value) + 1)).Append(end.Value).Append(1).Max();
    }

    /// <summary>
    /// A tick on the display grid of its bar (<see cref="NotationGenerator.Grid"/>), or on its bar line where that is nearer: a
    /// pickup may begin off the grid, and a bar shorter than its meter, as one read wrong may be, may end off it, and the bars
    /// after it then stand off the grid of the first.
    /// </summary>
    private static long Snap(Bar[] bars, long tick)
    {
        Bar bar = bars[ControlPlan.BarIndex(bars, tick)];
        long start = bar.Span.Onset.Value, end = bar.Span.End.Value;
        long snapped = bar.Origin + NotationGenerator.SnapTo(tick - bar.Origin, NotationGenerator.Grid);
        return tick >= end || snapped > end || end - tick < Math.Abs(tick - snapped) ? end
            : snapped < start || tick - start < Math.Abs(tick - snapped) ? start
            : snapped;
    }
}