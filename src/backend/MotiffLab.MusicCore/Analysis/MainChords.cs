namespace MotiffLab.MusicCore.Analysis;

/// <summary>A chord a stretch of the map holds, with the bars it holds: one entry of <see cref="MainChords"/>.</summary>
/// <param name="Symbol">As the harmony lane spells it: "Am", "E7".</param>
/// <param name="Degree">Its step of the key as a Roman numeral: "i", "V7".</param>
/// <param name="Function">What it does in the key, as the lane reads it in the first bar that holds it.</param>
/// <param name="Bars">The bars of the lane that hold it, in order.</param>
internal sealed record MainChord(string Symbol, string Degree, HarmonicFunction Function, IReadOnlyList<int> Bars)
{
    /// <summary>The first bar that holds it.</summary>
    public int FirstBar => Bars[0];
}

/// <summary>
/// The chords a piece or a section is built on (v1.15 plan item 4, lead decision 2): the harmony lane's chords, one a bar,
/// grouped by symbol and step and counted by the bars they hold, the most held first, then the earliest. One rule for the
/// map's «Аккорды» line and the assistant's digest (each section's chords). Holds no state and reads nothing but the lane.
/// </summary>
internal static class MainChords
{
    /// <summary>The most chords the map names for the piece or a section.</summary>
    public const int Max = 6;

    /// <summary>Every chord the given bars of the lane hold, the most held first, then the one held first.</summary>
    public static IReadOnlyList<MainChord> Held(IEnumerable<DnaChord> chords) =>
        [.. chords
            .GroupBy(static chord => (chord.Symbol, chord.Degree))
            .Select(static group => new MainChord(group.Key.Symbol, group.Key.Degree, group.First().Function, [.. group.Select(static chord => chord.Bar).Order()]))
            .OrderByDescending(static chord => chord.Bars.Count).ThenBy(static chord => chord.FirstBar)];

    /// <summary>
    /// The chords bars <paramref name="first"/> to <paramref name="last"/> of the map are built on: only the clear ones (a
    /// chord drawn as uncertain, or resting on notes still to check, is not named), at most <see cref="Max"/>.
    /// </summary>
    public static IReadOnlyList<MainChord> Of(PieceDna dna, int first, int last)
    {
        ArgumentNullException.ThrowIfNull(dna);
        return [.. Held(dna.Harmony.Where(chord => chord.Clear && chord.Bar >= first && chord.Bar <= last)).Take(Max)];
    }

    /// <summary>
    /// Whether the chords of bars <paramref name="first"/> to <paramref name="last"/> are read surely enough to play over
    /// (the map's «Сыграть сразу» offers a bass or chords only then): at least half of the bars hold a clear chord.
    /// </summary>
    public static bool AreClear(PieceDna dna, int first, int last)
    {
        ArgumentNullException.ThrowIfNull(dna);
        int bars = last - first + 1;
        int clear = dna.Harmony.Count(chord => chord.Clear && chord.Bar >= first && chord.Bar <= last);
        return bars > 0 && clear * 2 >= bars;
    }
}