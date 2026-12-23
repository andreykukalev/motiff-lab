namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// What of the musician's a move read from the map's harmony lane stands on (decision record 0046, section 5): the chords
/// of theirs the bars it names hold, and their key where one of those bars is counted in it. Bars of the selection the
/// move leaves out give nothing. Pure.
/// </summary>
internal static class OwnInMove
{
    /// <summary>The fact with what the bars its text names stand on.</summary>
    /// <param name="passages">The move's bars, and those of each other place the fact lists.</param>
    public static MotifFact On(MotifFact fact, PieceDna map, IReadOnlyList<(int First, int Last)> passages)
    {
        DnaChord[] chords = [.. Named(map, passages)];
        return fact with
        {
            OwnChords = [.. chords.Select(static chord => chord.Own).OfType<OwnChord>()],
            InOwnKey = chords.Any(chord => KeyOf(map, chord) is { Own: true }),
        };
    }

    /// <summary>The musician's chords there whose steps no note was read for: their key is the musician's too, or the file's.</summary>
    public static IEnumerable<OwnChord> Certain(PieceDna map, IReadOnlyList<(int First, int Last)> passages) =>
        Named(map, passages).Where(chord => KeyOf(map, chord) is not { Inferred: true }).Select(static chord => chord.Own).OfType<OwnChord>();

    /// <summary>The bars' chords a move names: an unclear one is left out of it.</summary>
    private static IEnumerable<DnaChord> Named(PieceDna map, IReadOnlyList<(int First, int Last)> passages) =>
        map.Harmony.Where(chord => chord.Clear && passages.Any(passage => chord.Bar >= passage.First && chord.Bar <= passage.Last));

    /// <summary>The stretch of the key lane the chord is spelt in: that of its bar's start, else the first.</summary>
    private static DnaKey? KeyOf(PieceDna map, DnaChord chord) =>
        map.Keys.LastOrDefault(key => key.Span.Onset.Value <= map.BarStarts[chord.Bar - map.FirstBar]) ?? map.Keys.FirstOrDefault();
}