namespace MotiffLab.MusicCore.Fingers;

/// <summary>The player's hand for the piano fingering (the setting «Моя рука», decision record 0039): it scales how far the fingers reach.</summary>
internal enum HandSize
{
    /// <summary>«Небольшая (октава с трудом)»: an octave is the most the thumb and the fifth finger reach.</summary>
    Small,

    /// <summary>«Средняя (октава)», the default: an octave is comfortable, a ninth the most.</summary>
    Medium,

    /// <summary>«Большая (нона и больше)»: a ninth is comfortable, Parncutt's table as it is.</summary>
    Large,
}

/// <summary>
/// How far apart two fingers of one hand can be, in semitones from the lower finger's key to the higher finger's (the
/// fingers counted from the thumb, the keys from the thumb's side: up for the right hand, down for the left): practical,
/// comfortable and relaxed, at the narrow and the wide end. A negative distance is a finger crossing over the thumb.
/// </summary>
/// <remarks>Fields, not properties: the search reads them millions of times, and unoptimized (Debug) code calls a property each time.</remarks>
internal readonly struct FingerSpan(int minPractical, int minComfortable, int minRelaxed, int maxRelaxed, int maxComfortable, int maxPractical)
{
    public readonly int MinPractical = minPractical;
    public readonly int MinComfortable = minComfortable;
    public readonly int MinRelaxed = minRelaxed;
    public readonly int MaxRelaxed = maxRelaxed;
    public readonly int MaxComfortable = maxComfortable;
    public readonly int MaxPractical = maxPractical;
}

/// <summary>
/// The span table of Parncutt, Sloboda, Clarke, Raekallio and Desain, «An ergonomic model of keyboard fingering for
/// melodic fragments» (Music Perception 14, 1997), table 1, for each pair of fingers; a large hand's. A medium hand reaches
/// nine tenths and a small hand eight tenths of its comfortable and practical widths (rounded, never under the relaxed
/// width); the narrow end and the crossings stay, as the fingers' crossing does not grow with the hand.
/// </summary>
internal static class FingerSpans
{
    private static readonly FingerSpan[] s_table =
    [
        new(-5, -3, 1, 5, 8, 10), // 1-2
        new(-4, -2, 3, 7, 10, 12), // 1-3
        new(-3, -1, 5, 9, 12, 14), // 1-4
        new(-1, 1, 7, 10, 13, 15), // 1-5
        new(1, 1, 1, 2, 3, 5), // 2-3
        new(1, 1, 3, 4, 5, 7), // 2-4
        new(2, 2, 5, 6, 8, 10), // 2-5
        new(1, 1, 1, 2, 2, 4), // 3-4
        new(1, 1, 3, 4, 5, 7), // 3-5
        new(1, 1, 1, 2, 3, 5), // 4-5
    ];

    private static readonly FingerSpan[][] s_sized = [.. Enum.GetValues<HandSize>().Select(static size => s_table.Select(span => Sized(span, size)).ToArray())];

    /// <summary>The span of the fingers <paramref name="lower"/> and <paramref name="upper"/> (1 to 5, lower first) for a hand of <paramref name="size"/>.</summary>
    public static FingerSpan Of(int lower, int upper, HandSize size) =>
        lower >= 1 && lower < upper && upper <= 5
            ? s_sized[(int)size][Index(lower, upper)]
            : throw new ArgumentOutOfRangeException(nameof(lower), $"Fingers {lower} and {upper}: two of 1 to 5, the lower first.");

    /// <summary>The pair's row: 1-2 … 1-5, 2-3 … 2-5, 3-4, 3-5, 4-5.</summary>
    private static int Index(int lower, int upper) => lower switch
    {
        1 => upper - 2,
        2 => upper + 1,
        3 => upper + 3,
        _ => 9,
    };

    private static FingerSpan Sized(FingerSpan span, HandSize size)
    {
        int tenths = size switch
        {
            HandSize.Small => 8,
            HandSize.Medium => 9,
            _ => 10,
        };
        int Scaled(int width) => Math.Max(span.MaxRelaxed, ((width * tenths) + 5) / 10);
        return new FingerSpan(span.MinPractical, span.MinComfortable, span.MinRelaxed, span.MaxRelaxed, Scaled(span.MaxComfortable), Math.Max(Scaled(span.MaxPractical), Scaled(span.MaxComfortable)));
    }
}