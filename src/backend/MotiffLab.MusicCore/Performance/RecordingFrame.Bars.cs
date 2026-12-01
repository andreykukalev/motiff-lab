using System.Numerics;

using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Performance;

internal static partial class RecordingFrame
{
    /// <summary>
    /// A written bar of the frame: its number in the Notes, its signature, when each of its beats falls (microseconds from
    /// the start of the stretch heard), its typical beat and the Notes' bar it writes, null for one inserted or outside them.
    /// </summary>
    private sealed record WrittenBar(GridBarNumber Number, TimeSignature Signature, long[] Times, long Beat, Bar? Printed);

    /// <summary>
    /// The bars laid for the frame, in the order played, all of whole beats of <paramref name="Unit"/> ticks; their key
    /// signatures from the Notes; and whether they were laid by the metre or pickup the player entered.
    /// </summary>
    private sealed record LaidBars(IReadOnlyList<WrittenBar> Bars, long Unit, IReadOnlyList<KeySignature> Keys, bool Entered)
    {
        /// <summary>The grid of the bars: from the engine's tick of the first beat, a beat for each beat laid.</summary>
        public BarGrid Grid(RecordingBars.Clock clock, GridReference reference)
        {
            long[] times = [.. Bars.SelectMany(bar => bar.Times)];
            for (int i = 1; i < times.Length; i++)
            {
                times[i] = Math.Max(times[i], times[i - 1] + 1);
            }

            Tick origin = clock.TickAt(times[0]);
            long start = clock.Units(origin) / RecordingBars.Clock.UnitsPerMicrosecond;
            long[] beats = [0, .. times.Skip(1).Select(time => time - start)];
            int perBeat = (int)(Unit / BarGrid.StepTicks);
            long[] gaps = [.. beats.Zip(beats.Skip(1), (a, b) => b - a).Order()];
            long typical = gaps.Length == 0 ? Bars[0].Beat : gaps[gaps.Length / 2];
            int sixteenth = (int)Math.Clamp(typical / perBeat, BarGrid.ShortestSixteenth, BarGrid.LongestSixteenth);
            (TimeSignature signature, int[] starts, GridMeter[] meters) = Starts(perBeat);
            return new BarGrid(origin, sixteenth, signature, starts, beats, perBeat) { Meters = meters, Reference = reference };
        }

        /// <summary>The grid's signature, bar starts and metre changes: a short first bar a pickup, a bar after a short one or in another signature starting the bars afresh.</summary>
        private (TimeSignature Signature, int[] Starts, GridMeter[] Meters) Starts(int perBeat)
        {
            int Full(WrittenBar bar) => (int)(bar.Signature.BarTicks / Unit);
            bool pickup = Bars.Count > 1 && Bars[0].Times.Length < Full(Bars[0]) && Bars[0].Times.Length < Full(Bars[1]);
            TimeSignature signature = pickup ? Bars[1].Signature : Bars[0].Signature;
            var starts = new List<int> { pickup ? Bars[0].Times.Length * perBeat : 0 };
            var meters = new List<GridMeter>();
            TimeSignature current = signature;
            int step = starts[0];
            for (int i = pickup ? 2 : 1; i < Bars.Count; i++)
            {
                WrittenBar before = Bars[i - 1];
                step += before.Times.Length * perBeat;
                if (before.Times.Length == Full(before) && Bars[i].Signature == before.Signature)
                {
                    continue;
                }

                starts.Add(step);
                if (Bars[i].Signature != current)
                {
                    meters.Add(new GridMeter(step, Bars[i].Signature));
                    current = Bars[i].Signature;
                }
            }

            return (signature, [.. starts], [.. meters]);
        }
    }

    /// <summary>
    /// The bars of the runs in the order played, the stretches between them filled; laid again by the player's metre and
    /// pickup where they differ from the Notes'. Null when the Notes' bars are not of whole 16ths.
    /// </summary>
    private static LaidBars? Lay(List<Anchor[]> runs, ImportedPiece notes, PlayedNote[] played, GridHint? entered)
    {
        Bar[] bars = [.. notes.Meter.BarsBefore(notes.End)];
        long unit = Unit(bars, entered);
        if (unit == 0)
        {
            return null;
        }

        // Where there are no anchors, the tempo the player entered, a beat of the unit; else the beat beside the stretch.
        long? tempo = entered?.QuarterNotesPerMinute is int perMinute and > 0 ? 60_000_000L * unit / (CanonicalTime.TicksPerQuarter * perMinute) : null;
        var written = new List<WrittenBar>();
        long end = 0;
        foreach (Anchor[] run in runs)
        {
            PerformanceAlignment alignment = PerformanceAlignment.FromAnchors(run);
            WrittenBar[] laid = [.. bars
                .Where(bar => bar.Span.End.Value > run[0].Score.Value && bar.Span.Onset.Value <= run[^1].Score.Value)
                .Select(bar => Printed(bar, alignment, unit))
                .SkipWhile(bar => written.Count > 0 && bar.Times[0] < end - (written[^1].Beat / 2))];
            if (laid.Length == 0)
            {
                continue;
            }

            written.AddRange(written.Count == 0 ? Before(laid[0], played, unit, tempo) : Between(written[^1], end, laid[0].Times[0], played, unit, tempo));
            written.AddRange(laid);
            end = alignment.MicrosecondsAt(laid[^1].Printed!.Value.Span.End);
        }

        written = [.. written.SkipWhile(bar => bar.Times[0] < 0)];
        if (written.Count == 0)
        {
            return null;
        }

        written.AddRange(After(written[^1], end, played, unit, tempo));
        IReadOnlyList<KeySignature> keys = Keys(written, notes.Keys, unit);
        return Entered(notes.Meter, entered) is { } given
            ? new LaidBars(Relaid(written, given.Metre, given.Pickup, unit), unit, keys, true)
            : new LaidBars(written, unit, keys, false);
    }

    /// <summary>The metre and pickup (16ths) the player entered when either differs from the Notes', the other the Notes'; null when they agree.</summary>
    private static (TimeSignature Metre, int Pickup)? Entered(MeterMap printed, GridHint? entered)
    {
        TimeSignature metre = printed.BarAt(new Tick(printed.PickupDuration)).Signature;
        int pickup = (int)(printed.PickupDuration / BarGrid.StepTicks);
        (TimeSignature Metre, int Pickup) given = (entered?.Signature ?? metre, entered?.Pickup ?? pickup);
        return given == (metre, pickup) ? null : given;
    }

    /// <summary>
    /// The beat the frame counts in, in ticks: the greatest that divides every bar of the Notes, their beats, and the
    /// player's metre and pickup; 0 when that is not a whole number of 16ths.
    /// </summary>
    private static long Unit(Bar[] bars, GridHint? entered)
    {
        IEnumerable<long> lengths = bars.SelectMany(bar => new[] { bar.Span.Duration, bar.Signature.BeatTicks });
        if (entered?.Signature is { } metre)
        {
            lengths = lengths.Append(metre.BeatTicks);
        }

        if (entered?.Pickup is int pickup and > 0)
        {
            lengths = lengths.Append(pickup * BarGrid.StepTicks);
        }

        long unit = lengths.Aggregate(0L, (a, b) => (long)BigInteger.GreatestCommonDivisor(a, b));
        return unit > 0 && unit % BarGrid.StepTicks == 0 && unit / BarGrid.StepTicks <= BarGrid.MostStepsPerBeat ? unit : 0;
    }

    /// <summary>How many beats of <paramref name="unit"/> a whole bar of a signature holds.</summary>
    private static int Full(TimeSignature signature, long unit) => (int)(signature.BarTicks / unit);

    /// <summary>A bar of the Notes as played: each beat when the alignment says it sounds; a bar longer than its signature written in 16ths, as read.</summary>
    private static WrittenBar Printed(Bar bar, PerformanceAlignment alignment, long unit)
    {
        int count = (int)(bar.Span.Duration / unit);
        long[] times = [.. Enumerable.Range(0, count).Select(k => alignment.MicrosecondsAt(new Tick(bar.Span.Onset.Value + (k * unit))))];
        long beat = Math.Max(1, (alignment.MicrosecondsAt(bar.Span.End) - times[0]) / count);
        TimeSignature signature = bar.Span.Duration > bar.Signature.BarTicks ? new TimeSignature((int)(bar.Span.Duration / BarGrid.StepTicks), 16) : bar.Signature;
        return new WrittenBar(new GridBarNumber(bar.Number), signature, times, beat, bar);
    }

    private static PlayedNote[] Inside(PlayedNote[] played, long from, long to) => [.. played.Where(note => note.Onset >= from && note.Onset < to)];

    /// <summary>
    /// What is played before the first bar of the Notes, so that no note falls before the grid: up to a bar, a short bar by
    /// the recording, its beats counted back from the first bar's; longer, its own grid. A beat of <paramref name="tempo"/>
    /// when the player entered one, else the first bar's.
    /// </summary>
    private static List<WrittenBar> Before(WrittenBar first, PlayedNote[] played, long unit, long? tempo)
    {
        long beat = tempo ?? first.Beat;
        long from = played[0].Onset, gap = first.Times[0] - from;
        if (gap <= 0)
        {
            return [];
        }

        if (gap > beat * Full(first.Signature, unit))
        {
            return Outside(first.Signature, from, first.Times[0], Inside(played, from, first.Times[0]), beat, unit);
        }

        long count = (gap + beat - 1) / beat;
        long[] times = [.. Enumerable.Range(0, (int)count).Select(k => first.Times[0] - ((count - k) * beat))];
        times[0] = Math.Max(0, times[0]);
        return [new WrittenBar(new GridBarNumber(null), first.Signature, times, beat, null)];
    }

    /// <summary>
    /// What is played between two runs: nothing written when nothing is played or for less than half a bar; bars the
    /// performer inserted, numbered after the bar before, up to <see cref="MostBarsOutside"/> bars; longer, its own grid. Bars
    /// of <paramref name="tempo"/> when the player entered one, else of the bar before's beat.
    /// </summary>
    private static List<WrittenBar> Between(WrittenBar before, long end, long next, PlayedNote[] played, long unit, long? tempo)
    {
        PlayedNote[] inside = Inside(played, end, next);
        int beats = Full(before.Signature, unit);
        long bar = (tempo ?? before.Beat) * beats, gap = next - end;
        if (inside.Length == 0 || 2 * gap < bar)
        {
            return [];
        }

        if (gap > MostBarsOutside * bar)
        {
            return Outside(before.Signature, end, next, inside, tempo ?? before.Beat, unit);
        }

        int count = (int)Math.Max(1, (gap + (bar / 2)) / bar);
        long beat = Math.Max(1, gap / (count * beats));
        return [.. Enumerable.Range(1, count).Select(k => new WrittenBar(
            before.Number.Printed is null ? before.Number : before.Number with { Inserted = before.Number.Inserted + k },
            before.Signature, [.. Enumerable.Range(0, beats).Select(i => end + ((((k - 1) * beats) + i) * beat))], beat, null))];
    }

    /// <summary>What is played after the last run: on its own grid when longer than <see cref="MostBarsOutside"/> bars; else the last beat goes on.</summary>
    private static List<WrittenBar> After(WrittenBar last, long end, PlayedNote[] played, long unit, long? tempo)
    {
        long beat = tempo ?? last.Beat;
        PlayedNote[] inside = Inside(played, end, long.MaxValue);
        return inside.Length == 0 || inside[^1].Onset - end <= MostBarsOutside * beat * Full(last.Signature, unit)
            ? []
            : Outside(last.Signature, end, long.MaxValue, inside, beat, unit);
    }

    /// <summary>
    /// A stretch «вне опоры»: its beat followed from <paramref name="from"/> through its onsets as 0016 follows a recording
    /// (<see cref="RecordingBars.Track(long[], long)"/>), at <paramref name="beat"/>: the tempo the player entered, else the
    /// beat of the bars beside it; in bars of their signature.
    /// </summary>
    private static List<WrittenBar> Outside(TimeSignature signature, long from, long to, PlayedNote[] inside, long beat, long unit)
    {
        long[] onsets = [0, .. inside.Select(note => note.Onset - from).Where(time => time > 0).Distinct()];
        long[] times = [.. RecordingBars.Track(onsets, beat).Select(time => from + time).Where(time => time < to - (beat / 2))];
        return [.. (times.Length == 0 ? [from] : times).Chunk(Full(signature, unit)).Select(chunk => new WrittenBar(
            new GridBarNumber(null), signature, chunk, chunk.Length > 1 ? (chunk[^1] - chunk[0]) / (chunk.Length - 1) : beat, null))];
    }

    /// <summary>The bars laid again in the player's metre after the player's pickup, on the same beats: their numbers by the recording.</summary>
    private static List<WrittenBar> Relaid(List<WrittenBar> written, TimeSignature metre, int pickup, long unit)
    {
        long[] times = [.. written.SelectMany(bar => bar.Times)];
        int first = (int)(pickup * BarGrid.StepTicks / unit) % Full(metre, unit);
        IEnumerable<long[]> chunks = first > 0 ? [times[..Math.Min(first, times.Length)], .. times.Skip(first).Chunk(Full(metre, unit))] : times.Chunk(Full(metre, unit));
        long beat = written[0].Beat;
        return [.. chunks.Where(chunk => chunk.Length > 0).Select(chunk => new WrittenBar(
            new GridBarNumber(null), metre, chunk, chunk.Length > 1 ? (chunk[^1] - chunk[0]) / (chunk.Length - 1) : beat, null))];
    }

    /// <summary>
    /// The Notes' key signatures at the ticks the bars are written at: the one in force at the first bar of the Notes
    /// written from the start, then each change within the bars written from the Notes.
    /// </summary>
    private static List<KeySignature> Keys(List<WrittenBar> written, IReadOnlyList<KeySignature> printed, long unit)
    {
        var keys = new List<KeySignature>();
        long step = 0;
        foreach (WrittenBar bar in written)
        {
            if (bar.Printed is { Span: var span })
            {
                KeySignature[] over = [.. printed.Where(key => key.At.Value <= span.Onset.Value).TakeLast(1), .. printed.Where(key => key.At > span.Onset && key.At < span.End)];
                foreach (KeySignature key in over)
                {
                    long at = keys.Count == 0 ? 0 : step + ((Math.Max(key.At.Value, span.Onset.Value) - span.Onset.Value) / BarGrid.StepTicks);
                    if (keys.Count == 0 || keys[^1].Fifths != key.Fifths || keys[^1].Mode != key.Mode)
                    {
                        keys.Add(key with { At = new Tick(at * BarGrid.StepTicks) });
                    }
                }
            }

            step += bar.Times.Length * (unit / BarGrid.StepTicks);
        }

        return keys;
    }
}