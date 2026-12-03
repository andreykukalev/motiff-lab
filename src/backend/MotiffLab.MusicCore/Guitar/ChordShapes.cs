using MotiffLab.MusicCore.Analysis;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>
/// A chord as the left hand holds it in standard tuning, as chord charts draw it: a fret for each string from the 6th
/// (the lowest) to the 1st, 0 open, null not played; counted from the capo.
/// </summary>
/// <param name="IsOpen">One of the open-position shapes a guitarist learns first, by name (the prototype's table).</param>
/// <param name="IsEasy">An open shape without a barre: what the capo search looks for.</param>
internal sealed record ChordShape(IReadOnlyList<int?> Frets, bool IsOpen, bool IsEasy)
{
    /// <summary>How many frets a chord diagram shows.</summary>
    public const int DiagramFrets = 4;

    /// <summary>
    /// The fret a chord diagram starts at, as charts draw it: the nut (1) while every finger is within the diagram's four
    /// frets of it, else the lowest fret a finger holds. The app's legend and its chord card both draw from it.
    /// </summary>
    public int BaseFret
    {
        get
        {
            int[] fretted = [.. Frets.OfType<int>().Where(fret => fret > 0)];
            return fretted.Length == 0 || fretted.Max() <= DiagramFrets ? 1 : fretted.Min();
        }
    }

    public bool Equals(ChordShape? other) => other is not null && IsOpen == other.IsOpen && IsEasy == other.IsEasy && Frets.SequenceEqual(other.Frets);

    public override int GetHashCode() => HashCode.Combine(IsOpen, IsEasy, Frets.Count);
}

/// <summary>
/// The shapes of the chords a guitar version names (decision record 0038): the open shapes of the prototype's table, and
/// for any other chord a movable barre shape with its root on the 6th or the 5th string, the lower on the neck; and the
/// capo that turns most of a piece's chords into easy open shapes.
/// </summary>
internal static class ChordShapes
{
    /// <summary>What a capo costs in the search, in hundredths of the whole piece's chord time a fret: three hundredths.</summary>
    private const int CapoCost = 3;

    /// <summary>The open shapes by root and kind, the easy ones (no barre) marked; the prototype's table.</summary>
    private static readonly Dictionary<(int Root, ChordQuality Quality), (int?[] Frets, bool Easy)> s_open = new()
    {
        [(0, ChordQuality.Major)] = ([null, 3, 2, 0, 1, 0], true),
        [(2, ChordQuality.Major)] = ([null, null, 0, 2, 3, 2], true),
        [(4, ChordQuality.Major)] = ([0, 2, 2, 1, 0, 0], true),
        [(5, ChordQuality.Major)] = ([1, 3, 3, 2, 1, 1], false),
        [(7, ChordQuality.Major)] = ([3, 2, 0, 0, 0, 3], true),
        [(9, ChordQuality.Major)] = ([null, 0, 2, 2, 2, 0], true),
        [(2, ChordQuality.Minor)] = ([null, null, 0, 2, 3, 1], true),
        [(4, ChordQuality.Minor)] = ([0, 2, 2, 0, 0, 0], true),
        [(9, ChordQuality.Minor)] = ([null, 0, 2, 2, 1, 0], true),
        [(11, ChordQuality.Minor)] = ([null, 2, 4, 4, 3, 2], false),
        [(0, ChordQuality.Dominant7)] = ([null, 3, 2, 3, 1, 0], true),
        [(2, ChordQuality.Dominant7)] = ([null, null, 0, 2, 1, 2], true),
        [(4, ChordQuality.Dominant7)] = ([0, 2, 0, 1, 0, 0], true),
        [(7, ChordQuality.Dominant7)] = ([3, 2, 0, 0, 0, 1], true),
        [(9, ChordQuality.Dominant7)] = ([null, 0, 2, 0, 2, 0], true),
        [(11, ChordQuality.Dominant7)] = ([null, 2, 1, 2, 0, 2], true),
        [(2, ChordQuality.Minor7)] = ([null, null, 0, 2, 1, 1], true),
        [(4, ChordQuality.Minor7)] = ([0, 2, 0, 0, 0, 0], true),
        [(9, ChordQuality.Minor7)] = ([null, 0, 2, 0, 1, 0], true),
        [(0, ChordQuality.Major7)] = ([null, 3, 2, 0, 0, 0], true),
        [(2, ChordQuality.Major7)] = ([null, null, 0, 2, 2, 2], true),
        [(4, ChordQuality.Major7)] = ([0, 2, 1, 1, 0, 0], true),
        [(5, ChordQuality.Major7)] = ([null, null, 3, 2, 1, 0], true),
        [(7, ChordQuality.Major7)] = ([3, 2, 0, 0, 0, 2], true),
        [(9, ChordQuality.Major7)] = ([null, 0, 2, 1, 2, 0], true),
        [(2, ChordQuality.Suspended4)] = ([null, null, 0, 2, 3, 3], true),
        [(4, ChordQuality.Suspended4)] = ([0, 2, 2, 2, 0, 0], true),
        [(9, ChordQuality.Suspended4)] = ([null, 0, 2, 2, 3, 0], true),
        [(11, ChordQuality.Diminished)] = ([null, 2, 3, 4, 3, null], false),
    };

    /// <summary>The barre shapes with the root on the 6th string, as frets above the root's.</summary>
    private static readonly Dictionary<ChordQuality, int?[]> s_onSixth = new()
    {
        [ChordQuality.Major] = [0, 2, 2, 1, 0, 0],
        [ChordQuality.Minor] = [0, 2, 2, 0, 0, 0],
        [ChordQuality.Dominant7] = [0, 2, 0, 1, 0, 0],
        [ChordQuality.Minor7] = [0, 2, 0, 0, 0, 0],
        [ChordQuality.Major7] = [0, null, 1, 1, 0, null],
        [ChordQuality.Suspended4] = [0, 2, 2, 2, 0, 0],
        [ChordQuality.Diminished] = [0, 1, 2, 0, null, null],
        [ChordQuality.Augmented] = [0, null, 2, 1, 1, 0],
        [ChordQuality.HalfDiminished7] = [0, null, 0, 0, -1, null],
        [ChordQuality.Diminished7] = [0, null, -1, 0, -1, null],
    };

    /// <summary>The barre shapes with the root on the 5th string, as frets above the root's.</summary>
    private static readonly Dictionary<ChordQuality, int?[]> s_onFifth = new()
    {
        [ChordQuality.Major] = [null, 0, 2, 2, 2, 0],
        [ChordQuality.Minor] = [null, 0, 2, 2, 1, 0],
        [ChordQuality.Dominant7] = [null, 0, 2, 0, 2, 0],
        [ChordQuality.Minor7] = [null, 0, 2, 0, 1, 0],
        [ChordQuality.Major7] = [null, 0, 2, 1, 2, 0],
        [ChordQuality.Suspended4] = [null, 0, 2, 2, 3, 0],
        [ChordQuality.Diminished] = [null, 0, 1, 2, 1, null],
        [ChordQuality.Augmented] = [null, 0, 3, 2, 2, null],
        [ChordQuality.HalfDiminished7] = [null, 0, 1, 0, 1, null],
        [ChordQuality.Diminished7] = [null, 0, 1, -1, 1, null],
    };

    /// <summary>The shape of a chord as played (after the capo): its open shape, else the lower of its two barre shapes.</summary>
    public static ChordShape Of(ChordLabel chord)
    {
        if (s_open.TryGetValue((chord.Root, chord.Quality), out (int?[] Frets, bool Easy) open))
        {
            return new ChordShape(open.Frets, IsOpen: true, open.Easy);
        }

        int?[] sixth = Movable(s_onSixth[chord.Quality], Mod12(chord.Root - 4));
        int?[] fifth = Movable(s_onFifth[chord.Quality], Mod12(chord.Root - 9));
        return new ChordShape(Highest(fifth) < Highest(sixth) ? fifth : sixth, IsOpen: false, IsEasy: false);
    }

    /// <summary>
    /// The capo from 0 to <see cref="GuitarInstrument.MaxCapo"/> under which the chords, weighed by how long they sound,
    /// are most often easy open shapes (an open shape with a barre counts 0.6), each fret of capo costing a little; no
    /// capo on a tie. 0 without chords.
    /// </summary>
    public static int BestCapo(IReadOnlyList<ChordSpan> chords)
    {
        long total = chords.Sum(static chord => chord.Span.Duration);
        int best = 0;
        long bestScore = long.MinValue;
        for (int capo = 0; capo <= GuitarInstrument.MaxCapo; capo++)
        {
            int fret = capo;
            long score = chords.Sum(chord => chord.Span.Duration * Ease(Of(Played(chord.Chord, fret)))) - (CapoCost * capo * total);
            if (score > bestScore)
            {
                (best, bestScore) = (capo, score);
            }
        }

        return best;
    }

    /// <summary>The chord the hand holds with the capo on <paramref name="capo"/>: the sounding chord that many semitones lower.</summary>
    public static ChordLabel Played(ChordLabel sounding, int capo) => sounding with { Root = Mod12(sounding.Root - capo) };

    /// <summary>How easy a shape is, in hundredths: an easy open shape 100, an open shape with a barre 60, a barre shape 0.</summary>
    private static int Ease(ChordShape shape) => shape.IsEasy ? 100 : shape.IsOpen ? 60 : 0;

    /// <summary>A barre shape with the root at <paramref name="root"/>, an octave up where a fret would fall below the nut.</summary>
    private static int?[] Movable(int?[] offsets, int root)
    {
        int at = root + offsets.Min() < 0 ? root + 12 : root;
        return [.. offsets.Select(offset => offset + at)];
    }

    /// <summary>The highest fret a shape holds: the lower it is, the nearer the nut.</summary>
    private static int Highest(int?[] frets) => frets.Max() ?? 0;

    private static int Mod12(int value) => ((value % 12) + 12) % 12;
}