using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A stretch of the piece in one time signature: the map's metre (v1.15 plan item 4, «Знакомство» point 2).</summary>
public sealed record DnaMeter(TimeSignature Signature, int FirstBar, int LastBar);

/// <summary>Piece DNA's metre lane (v1.15): the time signatures the piece is written in, where each holds. The tempo and its changes are the <c>tempo</c> answer's (<see cref="TempoProfile"/>), not copied here.</summary>
public sealed partial record PieceDna
{
    /// <summary>The time signatures, in bar order, covering the map's bars; a pickup bar is in the first. Empty without notes.</summary>
    public IReadOnlyList<DnaMeter> Meter { get; init; } = [];

    /// <summary>
    /// The time signatures of the meter as stretches of bars <paramref name="firstBar"/> to <paramref name="lastBar"/>: each
    /// change from the bar it starts, a change to the signature in force joined to the stretch before.
    /// </summary>
    private static List<DnaMeter> MeterLane(MeterMap meter, int firstBar, int lastBar)
    {
        var lane = new List<DnaMeter>();
        IReadOnlyList<MeterChange> changes = meter.Changes;
        for (int i = 0; i < changes.Count; i++)
        {
            int from = Math.Max(firstBar, meter.BarAt(changes[i].Position).Number);
            int to = Math.Min(lastBar, i + 1 < changes.Count ? meter.BarAt(changes[i + 1].Position).Number - 1 : lastBar);
            if (to < from)
            {
                continue;
            }

            if (lane.Count > 0 && lane[^1].Signature == changes[i].Signature)
            {
                lane[^1] = lane[^1] with { LastBar = to };
                continue;
            }

            lane.Add(new DnaMeter(changes[i].Signature, from, to));
        }

        return lane;
    }
}