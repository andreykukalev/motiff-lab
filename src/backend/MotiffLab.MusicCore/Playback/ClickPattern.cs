using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Playback;

/// <summary>What of the bar the metronome clicks (brief 4.4.8 as added on 14 December 2026, section 7.9; canvas B-44).</summary>
internal enum ClickWhat
{
    /// <summary>Every beat, the bar's first one stronger: the metronome until the musician changes it.</summary>
    Beat,

    /// <summary>The beat in two.</summary>
    Halves,

    /// <summary>The beat in three.</summary>
    Thirds,

    /// <summary>The beat in four.</summary>
    Quarters,

    /// <summary>Only the bar's first beat.</summary>
    First,

    /// <summary>Only the «и» between the beats.</summary>
    Between,
}

/// <summary>How a place of the bar clicks; the numbers are what the facade answers.</summary>
internal enum ClickLevel
{
    /// <summary>No click.</summary>
    Silent = 0,

    /// <summary>A part of a beat.</summary>
    Part = 1,

    /// <summary>A beat.</summary>
    Beat = 2,

    /// <summary>The bar's first beat.</summary>
    First = 3,
}

/// <summary>A place of a piece the pattern has a click for, silent ones too; <paramref name="StartsBar"/> at a full bar's start.</summary>
internal readonly record struct Click(Tick At, ClickLevel Level, bool StartsBar);

/// <summary>
/// The metronome's click pattern (brief 4.4.8, 7.9): what of the bar clicks, and bars of clicks followed by bars of
/// silence. The one rule both clicks follow: the metronome clicking on its own gets a bar of it (<see cref="Bar"/>),
/// the playback engine clicking with the notes the piece's places (<see cref="Clicks"/>); the apps only sound what it
/// answers. Pure: the same pattern and bars give the same clicks.
/// </summary>
/// <param name="What">What of the bar clicks.</param>
/// <param name="ClickBars">Bars that click before the silent ones; 0, with <paramref name="SilentBars"/> 0, for no silence.</param>
/// <param name="SilentBars">Bars of silence after them.</param>
internal sealed record ClickPattern(ClickWhat What = ClickWhat.Beat, int ClickBars = 0, int SilentBars = 0)
{
    /// <summary>The most bars of clicks, and of silence, a pattern takes.</summary>
    public const int MostBars = 16;

    /// <summary>The places a beat is cut into.</summary>
    public int Parts => What switch
    {
        ClickWhat.Halves or ClickWhat.Between => 2,
        ClickWhat.Thirds => 3,
        ClickWhat.Quarters => 4,
        _ => 1,
    };

    /// <summary>
    /// Which bars click, in turn and round again: <see cref="ClickBars"/> that do, then <see cref="SilentBars"/> that do
    /// not; one clicking bar with no silence. The bars are counted by whoever sounds them, from where the clicks start.
    /// </summary>
    public bool[] Cycle => ClickBars > 0 && SilentBars > 0
        ? [.. Enumerable.Repeat(true, ClickBars), .. Enumerable.Repeat(false, SilentBars)]
        : [true];

    /// <summary>
    /// The beat the metronome counts in a meter, in ticks: the meter's own, and the dotted quarter in 6/8 and the other
    /// compound meters of eighths (brief 4.4.8), as a tempo is counted there (<see cref="TempoBeats.Of"/>).
    /// </summary>
    public static long BeatTicks(TimeSignature signature) =>
        TempoBeats.Of(signature) == TempoBeat.DottedQuarter ? 3 * signature.BeatTicks : signature.BeatTicks;

    /// <summary>How part <paramref name="part"/> of beat <paramref name="beat"/> of a bar clicks, both from 0.</summary>
    public ClickLevel Level(int beat, int part) => What switch
    {
        ClickWhat.First => beat == 0 && part == 0 ? ClickLevel.First : ClickLevel.Silent,
        ClickWhat.Between => part == 0 ? ClickLevel.Silent : ClickLevel.Beat,
        _ => part != 0 ? ClickLevel.Part : beat == 0 ? ClickLevel.First : ClickLevel.Beat,
    };

    /// <summary>A bar of <paramref name="beats"/> beats: <see cref="Parts"/> places to a beat, evenly spaced.</summary>
    public ClickLevel[] Bar(int beats)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(beats);
        int parts = Parts;
        return [.. Enumerable.Range(0, beats * parts).Select(place => Level(place / parts, place % parts))];
    }

    /// <summary>
    /// The places of a piece's bars before <paramref name="end"/>, in order, each bar in the beat its meter counts
    /// (<see cref="BeatTicks"/>). A pickup's places count from where its full bar would start, so they fall where that
    /// bar's last ones do; only a full bar starts one (<see cref="Click.StartsBar"/>).
    /// </summary>
    public IReadOnlyList<Click> Clicks(MeterMap meter, Tick end)
    {
        ArgumentNullException.ThrowIfNull(meter);
        int parts = Parts;
        var clicks = new List<Click>();
        foreach (Bar bar in meter.BarsBefore(end))
        {
            long beat = BeatTicks(bar.Signature);
            for (int place = 0; ; place++)
            {
                long at = bar.Origin + (place * beat / parts);
                if (at >= bar.Span.End.Value || at >= end.Value)
                {
                    break;
                }

                if (at >= bar.Span.Onset.Value)
                {
                    clicks.Add(new Click(new Tick(at), Level(place / parts, place % parts), StartsBar: !bar.IsPickup && place == 0));
                }
            }
        }

        return clicks;
    }
}