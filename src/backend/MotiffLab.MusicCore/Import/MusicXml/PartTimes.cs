using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Import.MusicXml;

/// <summary>The time signatures one part writes, and where it writes that there is none.</summary>
internal sealed class PartTimes
{
    public List<Timed<TimeSignature>> Written { get; } = [];

    /// <summary>Where the notes stop having a meter (<c>senza-misura</c>, or a signature that is not read), until the next signature.</summary>
    public List<(int MeasureIndex, QuarterFraction Offset)> Free { get; } = [];
}