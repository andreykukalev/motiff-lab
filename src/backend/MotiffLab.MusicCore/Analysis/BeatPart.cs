namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The part of a beat a position between two beats lies after, as it is written and said (behaviour «Полка», edges of a
/// place): «4.2½» is the second sixteenth of beat 2 in 3/8. The table is tests/contracts/bar-text.json's "fractions".
/// </summary>
/// <param name="Of">How many parts lie before the position.</param>
/// <param name="In">How many such parts the beat has.</param>
/// <param name="Key">The key of its words after the beat's number: "and a half"; «с половиной».</param>
internal sealed record BeatPart(int Of, int In, char Sign, string Key)
{
    /// <summary>What every <see cref="In"/> divides, so that distances are compared in whole numbers.</summary>
    private const int Common = 24;

    /// <summary>Every sign, for a pattern of an address.</summary>
    public const string Signs = "⅛⅙¼⅓⅜½⅝⅔¾⅚⅞";

    /// <summary>The parts that have a sign, from the least to the largest.</summary>
    public static IReadOnlyList<BeatPart> All { get; } =
    [
        new(1, 8, '⅛', "analysis.beatPart.oneEighth"),
        new(1, 6, '⅙', "analysis.beatPart.oneSixth"),
        new(1, 4, '¼', "analysis.beatPart.oneQuarter"),
        new(1, 3, '⅓', "analysis.beatPart.oneThird"),
        new(3, 8, '⅜', "analysis.beatPart.threeEighths"),
        new(1, 2, '½', "analysis.beatPart.oneHalf"),
        new(5, 8, '⅝', "analysis.beatPart.fiveEighths"),
        new(2, 3, '⅔', "analysis.beatPart.twoThirds"),
        new(3, 4, '¾', "analysis.beatPart.threeQuarters"),
        new(5, 6, '⅚', "analysis.beatPart.fiveSixths"),
        new(7, 8, '⅞', "analysis.beatPart.sevenEighths"),
    ];

    /// <summary>
    /// The part of a beat of <paramref name="beatTicks"/> that has passed at <paramref name="offset"/>: the exact one, else
    /// the nearest inside the beat (a recording's notes lie off the grid, E-edge-3); null on the beat itself.
    /// </summary>
    public static BeatPart? At(long offset, long beatTicks) =>
        offset <= 0 ? null : All.MinBy(part => Math.Abs((offset * part.In) - (part.Of * beatTicks)) * (Common / part.In));

    /// <summary>The part written by <paramref name="sign"/>; null for none.</summary>
    public static BeatPart? Signed(char? sign) => All.FirstOrDefault(part => part.Sign == sign);

    /// <summary>How many ticks of a beat of <paramref name="beatTicks"/> have passed.</summary>
    public long Ticks(long beatTicks) => Of * beatTicks / In;
}