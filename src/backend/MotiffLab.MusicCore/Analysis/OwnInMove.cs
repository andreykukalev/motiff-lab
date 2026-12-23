using MotiffLab.MusicCore.Events;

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

    /// <summary>
    /// The notes of <paramref name="chosen"/> the musician's word stands for (<see cref="MotifFact.Named"/>): those under their
    /// chords, in the move or beside it, but not those the key a bar of the move is counted in was read from.
    /// </summary>
    public static IReadOnlyList<string> Taken(PieceDna map, IReadOnlyList<Note> chosen, (int First, int Last) move)
    {
        OwnChord[] own = [.. map.Harmony.Select(static chord => chord.Own).OfType<OwnChord>()];
        DnaKey[] read = [.. Named(map, [move]).Select(chord => KeyOf(map, chord)).OfType<DnaKey>().Where(static key => key.Inferred)];
        return [.. chosen.Where(note => own.Any(chord => chord.Span.Contains(note.Span.Onset))
            && !read.Contains(KeyAt(map, map.BarStarts.LastOrDefault(start => start <= note.Span.Onset.Value)))).Select(static note => note.Id)];
    }

    /// <summary>The bars' chords a move names: an unclear one is left out of it.</summary>
    private static IEnumerable<DnaChord> Named(PieceDna map, IReadOnlyList<(int First, int Last)> passages) =>
        map.Harmony.Where(chord => chord.Clear && passages.Any(passage => chord.Bar >= passage.First && chord.Bar <= passage.Last));

    /// <summary>The stretch of the key lane the chord is spelt in: that of its bar's start, else the first.</summary>
    private static DnaKey? KeyOf(PieceDna map, DnaChord chord) => KeyAt(map, map.BarStarts[chord.Bar - map.FirstBar]);

    private static DnaKey? KeyAt(PieceDna map, long barStart) => map.Keys.LastOrDefault(key => key.Span.Onset.Value <= barStart) ?? map.Keys.FirstOrDefault();
}