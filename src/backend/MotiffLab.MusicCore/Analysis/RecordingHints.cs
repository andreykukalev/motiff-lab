using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A note a machine heard in a recording, in milliseconds of it, which has no ticks: heard, never known to be there.</summary>
/// <param name="Key">The key to press now, by its MIDI number: a sound moved by semitones has moved it already.</param>
internal readonly record struct HeardKey(int Key, long StartMs, long EndMs, int Velocity)
{
    public int PitchClass => Key % 12;
}

/// <summary>«Где играют»: where on the keyboard to look, from one white key to another, wider than the notes heard.</summary>
/// <param name="Doubtful">A lone short soft key far past the rest, perhaps an echo: left out of every hint and told apart; null for none.</param>
internal sealed record HintRegion(int Low, int High, int? Doubtful);

/// <summary>«Клавиши и дом»: the pitch classes heard and the key they fit.</summary>
/// <param name="Classes">The pitch classes heard, in order from C.</param>
/// <param name="Keys">The key they fit; two where they fit nearly as well, best first; none where nothing fits.</param>
/// <param name="Own">The musician named the home, and <paramref name="Keys"/> is theirs alone.</param>
/// <param name="Rivals">The two homes to choose from where the ear cannot tell, also once one is chosen; else none.</param>
/// <param name="Homes">How often the bass comes to the home of the first key.</param>
internal sealed record HintHome(IReadOnlyList<int> Classes, IReadOnlyList<MusicalKey> Keys, bool Own, IReadOnlyList<MusicalKey> Rivals, int Homes);

/// <summary>A place where the bass changes, up to the next one, with the chord over it.</summary>
/// <param name="Chord">Null where it is unclear.</param>
/// <param name="ChordKeys">The keys heard over this bass that belong to the chord; the bass alone where it is unclear.</param>
internal sealed record HintBass(long StartMs, int Key, ChordLabel? Chord, IReadOnlyList<int> ChordKeys);

/// <summary>«Бас и аккорды».</summary>
/// <param name="Places">Where the bass changes, in time order, but in the places the musician named.</param>
/// <param name="Named">The musician named a place in the stretch, whose bass is theirs to say.</param>
internal sealed record HintBasses(IReadOnlyList<HintBass> Places, bool Named);

/// <summary>
/// The four hints to a stretch of a recording (brief 4.13.11; canvas ZV-18 to ZV-24), from the notes a machine heard in it: where it is
/// played, its first sound, its keys and home, its bass and chords. Each narrows where the musician looks and claims nothing more; one
/// with nothing to say is null. The rules and their numbers are the trial's of 30 December 2026, on a hundred stretches of another piano.
/// Pure.
/// </summary>
/// <param name="First">The keys struck first, from the lowest; more than one for a chord.</param>
/// <param name="Bass">The bass however the musician named its places: what the home's words stand on.</param>
internal sealed partial record RecordingHints(HintRegion? Region, IReadOnlyList<int> First, HintHome? Home, HintBasses? Basses, IReadOnlyList<HintBass> Bass)
{
    /// <summary>A note struck so little before the stretch is its own: its edge was put at the note's start.</summary>
    private const long EdgeMs = 30;

    /// <summary>Notes struck within this of one another are one sound.</summary>
    private const long TogetherMs = 30;

    /// <summary>The region's room past the keys heard: so widened it held every note in 99 stretches of 100.</summary>
    private const int RoomKeys = 3;

    /// <summary>The bass: the lowest key within this time on both sides, no higher than E under middle C.</summary>
    private const long BassMs = 900;
    internal const int HighestBass = 52;

    /// <summary>A chord takes the notes struck so little before its bass.</summary>
    internal const long ChordEdgeMs = 50;

    /// <summary>The home: the fewest notes to name one by, the least fit, and how near a second key is a rival.</summary>
    private const int LeastForHome = 3;
    private const double LeastFit = 0.5;
    private const double RivalFit = 0.06;

    /// <summary>What is perhaps an echo: an octave past the rest, struck once, short, and half as loud as the middle of the stretch.</summary>
    private const int EchoKeys = 12;
    private const long EchoMs = 300;

    private const int LowestKey = 21;
    private const int HighestKey = 108;

    /// <summary>The hints to the stretch from <paramref name="startMs"/> to <paramref name="endMs"/>.</summary>
    /// <param name="heard">The notes heard, in any order; those struck outside the stretch are left out.</param>
    /// <param name="names">What the musician named in the recording; a name that is neither a chord nor a note says nothing.</param>
    /// <param name="chosen">The home the musician chose of two, a pitch class; null for none.</param>
    /// <param name="moved">The semitones the keys are moved by from the recording's own: what is a bass goes by its own.</param>
    public static RecordingHints Of(IEnumerable<HeardKey> heard, long startMs, long endMs, IReadOnlyList<OwnSoundName> names, int? chosen, int moved = 0)
    {
        HeardKey[] notes = [.. heard
            .Where(note => note.StartMs >= startMs - EdgeMs && note.StartMs < endMs && note.Key - moved is >= LowestKey and <= HighestKey)
            .OrderBy(static note => note.StartMs).ThenBy(static note => note.Key)];
        if (notes.Length == 0)
        {
            return new RecordingHints(null, [], null, null, []);
        }

        int? echo = Echo(notes);
        notes = [.. notes.Where(note => note.Key != echo)];
        HintBass[] basses = BassesOf(notes, endMs, HighestBass + moved);
        OwnSoundName? whole = names.FirstOrDefault(name => Math.Abs(name.StartMs - startMs) <= ChordEdgeMs && Math.Abs(name.EndMs - endMs) <= ChordEdgeMs);
        HintBass[] unnamed = [.. basses.Where(bass => !names.Any(name => name.Holds(bass.StartMs + ChordEdgeMs)))];
        bool named = names.Any(name => name.StartMs < endMs && name.EndMs > startMs);
        return new RecordingHints(
            RegionOf(notes, echo),
            FirstOf(notes),
            HomeOf(notes, basses, whole, chosen),
            basses.Length > 0 || named ? new HintBasses(unnamed, named) : null,
            basses);
    }

    private static HintRegion RegionOf(HeardKey[] notes, int? echo)
    {
        int low = Math.Max(LowestKey, notes.Min(static note => note.Key) - RoomKeys);
        int high = Math.Min(HighestKey, notes.Max(static note => note.Key) + RoomKeys);
        return new HintRegion(IsBlack(low) ? low - 1 : low, IsBlack(high) ? high + 1 : high, echo);
    }

    /// <summary>The lowest or the highest key where it is perhaps an echo.</summary>
    private static int? Echo(HeardKey[] notes)
    {
        int[] keys = [.. notes.Select(static note => note.Key).Distinct().Order()];
        if (keys.Length < LeastForHome)
        {
            return null;
        }

        int middle = notes.Select(static note => note.Velocity).Order().ElementAt(notes.Length / 2);
        bool IsEcho(int key, int next) => Math.Abs(next - key) >= EchoKeys
            && notes.Where(note => note.Key == key).ToArray() is [var only] && only.EndMs - only.StartMs <= EchoMs && only.Velocity * 2 <= middle;
        return IsEcho(keys[0], keys[1]) ? keys[0] : IsEcho(keys[^1], keys[^2]) ? keys[^1] : null;
    }

    private static int[] FirstOf(HeardKey[] notes)
    {
        int count = 1;
        while (count < notes.Length && notes[count].StartMs - notes[count - 1].StartMs <= TogetherMs)
        {
            count++;
        }

        return [.. notes.Take(count).Select(static note => note.Key).Distinct().Order()];
    }

    private static HintHome? HomeOf(HeardKey[] notes, HintBass[] basses, OwnSoundName? whole, int? chosen)
    {
        if (notes.Length < LeastForHome)
        {
            return null;
        }

        // How long each sounds, no more than a second and no less than a sixth; what the bass comes to counts more.
        double[] weights = new double[12];
        foreach (HeardKey note in notes)
        {
            weights[note.PitchClass] += Math.Clamp((note.EndMs - note.StartMs) / 1000.0, 0.15, 1.0);
        }

        int[] classes = [.. Enumerable.Range(0, 12).Where(pitchClass => weights[pitchClass] > 0)];
        foreach (HintBass bass in basses)
        {
            weights[bass.Key % 12] += 0.6;
        }

        IReadOnlyList<(MusicalKey Key, double Score)> ranked = KeyFinder.RankShort(weights);
        MusicalKey[] fitting = ranked[0].Score < LeastFit ? [] : [.. ranked.Take(2).Where(each => ranked[0].Score - each.Score < RivalFit).Select(static each => each.Key)];
        MusicalKey[] rivals = fitting is [var one, var other] && one.TonicPitchClass != other.TonicPitchClass ? fitting : [];
        MusicalKey? own = whole is { } name ? name.Quality is { } quality ? MusicalKey.OnTonic(name.PitchClass, ModeOf(quality)) : Best(name.PitchClass)
            : chosen is { } home ? Best(home) : null;
        MusicalKey[] keys = own is { } said ? [said] : fitting;
        return new HintHome(classes, keys, own is not null, whole is null ? rivals : [], keys.Length == 0 ? 0 : basses.Count(bass => bass.Key % 12 == keys[0].TonicPitchClass));

        MusicalKey Best(int tonic) => ranked.First(each => each.Key.TonicPitchClass == tonic).Key;
    }

    private static KeyMode ModeOf(ChordQuality quality) => new ChordLabel(0, quality).Contains(3) ? KeyMode.Minor : KeyMode.Major;

    private static HintBass[] BassesOf(HeardKey[] notes, long endMs, int highest)
    {
        var starts = new List<HeardKey>();
        foreach (HeardKey note in notes.Where(note => note.Key <= highest))
        {
            if (!notes.Any(other => other.Key < note.Key && Math.Abs(other.StartMs - note.StartMs) <= BassMs)
                && (starts.Count == 0 || starts[^1].PitchClass != note.PitchClass))
            {
                starts.Add(note);
            }
        }

        return [.. starts.Select((bass, index) =>
        {
            long until = index + 1 < starts.Count ? starts[index + 1].StartMs - ChordEdgeMs : endMs;
            HeardKey[] over = [.. notes.Where(note => note.StartMs >= bass.StartMs - ChordEdgeMs && note.StartMs < until)];
            ChordLabel? chord = ChordOf(over);
            return new HintBass(bass.StartMs, bass.Key, chord,
                chord is { } label ? [.. over.Select(static note => note.Key).Append(bass.Key).Where(key => label.Contains(key) || key == bass.Key).Distinct().Order()] : [bass.Key]);
        })];
    }

    /// <summary>The kinds of chord told by ear alone, the plainer first.</summary>
    private static readonly ChordQuality[] s_kinds =
        [ChordQuality.Major, ChordQuality.Minor, ChordQuality.Diminished, ChordQuality.Dominant7, ChordQuality.Minor7, ChordQuality.Major7];

    /// <summary>
    /// The chord the notes struck over a bass make, each pitch class counted twice at most; null with fewer than three of them or where no
    /// chord fits. A recording has no beats and its notes' ends are guesses, so it is not the score's finder (<see cref="HarmonyAnalyzer"/>), which weighs by ticks.
    /// </summary>
    internal static ChordLabel? ChordOf(HeardKey[] notes)
    {
        int[] struck = [.. Enumerable.Range(0, 12).Select(pitchClass => Math.Min(2, notes.Count(note => note.PitchClass == pitchClass)))];
        if (struck.Count(static count => count > 0) < 3)
        {
            return null;
        }

        (ChordLabel chord, int fit) = Enumerable.Range(0, 12)
            .SelectMany(static root => s_kinds.Select(kind => new ChordLabel(root, kind)))
            .Select(label => (label, Fit(label, struck)))
            .MaxBy(static each => each.Item2);
        return fit > 0 ? chord : null;
    }

    /// <summary>In tenths of a note: what belongs, less what does not, what is missing, and a seventh.</summary>
    private static int Fit(ChordLabel chord, int[] struck)
    {
        int inside = chord.PitchClasses.Sum(tone => struck[tone]);
        int missing = chord.PitchClasses.Count(tone => struck[tone] == 0);
        return (10 * inside) - (8 * (struck.Sum() - inside)) - (12 * missing) - (chord.IsSeventh ? 3 : 0);
    }

    private static bool IsBlack(int key) => (key % 12) is 1 or 3 or 6 or 8 or 10;
}