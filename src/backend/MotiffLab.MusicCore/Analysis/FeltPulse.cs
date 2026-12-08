using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The felt pulse of a time signature (decision record 0004: the written beat is the denominator's value; grouping beats into
/// a felt pulse is analysis): the dotted value in compound meters (6/8, 9/8, 12/16), the written beat otherwise. One rule
/// for the score's note values and beams (<c>Notation.BarValues</c>, <c>Beaming</c>) and the hand leaps' time limit.
/// </summary>
internal static class FeltPulse
{
    /// <summary>Whether the beats group in threes: six, nine or twelve eighths or shorter, not 3/8.</summary>
    public static bool IsCompound(TimeSignature signature) =>
        signature.Denominator >= 8 && signature.Numerator > 3 && signature.Numerator % 3 == 0;

    /// <summary>The felt pulse in canonical ticks: three written beats in compound meters, else the written beat.</summary>
    public static long Ticks(TimeSignature signature) =>
        IsCompound(signature) ? 3 * signature.BeatTicks : signature.BeatTicks;
}