namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The part of a beat a position between two beats lies after, as it is written and said (behaviour «Полка», edges of a
/// place): «4.2½» is the second sixteenth of beat 2 in 3/8. The table is tests/contracts/bar-text.json's "fractions".
/// </summary>
/// <param name="Of">How many parts lie before the position.</param>
/// <param name="In">How many such parts the beat has.</param>
internal sealed record BeatPart(int Of, int In, char Sign, string English, string Russian)
{
    /// <summary>What every <see cref="In"/> divides, so that distances are compared in whole numbers.</summary>
    private const int Common = 24;

    /// <summary>Every sign, for a pattern of an address.</summary>
    public const string Signs = "⅛⅙¼⅓⅜½⅝⅔¾⅚⅞";

    /// <summary>The parts that have a sign, from the least to the largest.</summary>
    public static IReadOnlyList<BeatPart> All { get; } =
    [
        new(1, 8, '⅛', "and an eighth", "и одна восьмая"),
        new(1, 6, '⅙', "and a sixth", "и одна шестая"),
        new(1, 4, '¼', "and a quarter", "с четвертью"),
        new(1, 3, '⅓', "and a third", "с третью"),
        new(3, 8, '⅜', "and three eighths", "и три восьмых"),
        new(1, 2, '½', "and a half", "с половиной"),
        new(5, 8, '⅝', "and five eighths", "и пять восьмых"),
        new(2, 3, '⅔', "and two thirds", "и две трети"),
        new(3, 4, '¾', "and three quarters", "и три четверти"),
        new(5, 6, '⅚', "and five sixths", "и пять шестых"),
        new(7, 8, '⅞', "and seven eighths", "и семь восьмых"),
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
