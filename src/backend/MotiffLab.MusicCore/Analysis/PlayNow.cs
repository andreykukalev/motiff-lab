using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What the left hand holds under each chord of «Сыграть сразу» (<see cref="PlayNow"/>).</summary>
public enum PlayNowBass
{
    /// <summary>The chord's root.</summary>
    One,

    /// <summary>The root with the root an octave above it.</summary>
    Octave,

    /// <summary>The root with the chord's own fifth above it.</summary>
    Fifth,
}

/// <summary>
/// «Сыграть сразу» (brief 4.7.9; canvas VP-14, B-113): what a musician plays of a place before reading its notes. The bass
/// and the chords are read off the chords' round (<see cref="ChordRound"/>), taken and held, one a bar, so a bar with no
/// chord or with one too unsure to name stays silent; the melody's beginning is the piece's own first bars of the place.
/// Unlike the variation V12 (a bass pattern) it replaces no note of the piece and needs none in the bass. Pure.
/// </summary>
internal static class PlayNow
{
    /// <summary>The bars a small picture of the bass shows and the melody's beginning holds.</summary>
    public const int FirstBars = 3;

    /// <summary>The lowest key a root is held on, C2: the bass then reads in the bass clef, its octave under middle C.</summary>
    private const int Lowest = 36;

    /// <summary>What sounds over <paramref name="bars"/>: the <paramref name="bass"/> under each chord, or the chords themselves where it is null.</summary>
    public static IReadOnlyList<Note> Notes(IReadOnlyList<ChordRoundBar> bars, PlayNowBass? bass)
    {
        ArgumentNullException.ThrowIfNull(bars);
        return [.. bars.Where(static bar => bar.State == ChordRoundState.Sounds)
            .SelectMany(bar => ChordRound.Struck(bar, bass is { } kind ? Under(bar.Chord, kind) : bar.Pitches, bar.Span))];
    }

    /// <summary>The bars a picture of the bass shows: the first <see cref="FirstBars"/> from the first that sounds; null where none does.</summary>
    public static (int First, int Last)? Pictured(IReadOnlyList<ChordRoundBar> bars)
    {
        ArgumentNullException.ThrowIfNull(bars);
        return bars.FirstOrDefault(static bar => bar.State == ChordRoundState.Sounds) is { } first
            ? (first.Bar, Math.Min(first.Bar + FirstBars - 1, bars[^1].Bar))
            : null;
    }

    /// <summary>The place's beginning, where its melody does: its first <see cref="FirstBars"/> bars, a pickup one of them.</summary>
    public static TickSpan Beginning(IReadOnlyList<ChordRoundBar> bars) =>
        TickSpan.FromBounds(bars[0].Span.Onset, bars[Math.Min(FirstBars, bars.Count) - 1].Span.End);

    private static IReadOnlyList<int> Under(ChordLabel chord, PlayNowBass kind)
    {
        int root = Lowest + (((chord.Root - Lowest) % 12) + 12) % 12;
        return kind switch
        {
            PlayNowBass.One => [root],
            PlayNowBass.Octave => [root, root + 12],
            PlayNowBass.Fifth => [root, root + chord.Intervals[2]],
            _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, "Unknown bass."),
        };
    }
}