using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Fingers;

/// <summary>The ways the piano fingering weighs its rules (decision record 0039), as the player compares them.</summary>
internal enum PianoStrategy
{
    /// <summary>«Меньше перемещений»: the hand keeps its place and stretches rather than moves.</summary>
    FewerShifts,

    /// <summary>«По позициям»: no stretches; the hand moves to a new position where that is easy.</summary>
    Positions,

    /// <summary>«По фразам»: the hand moves at the phrases' boundaries and at rests, and keeps its place inside a phrase.</summary>
    Phrases,
}

/// <summary>A rule of the fingering's cost, each named so a fact can say what made a way costly.</summary>
internal enum FingerRule
{
    /// <summary>Two fingers further apart than is comfortable.</summary>
    Stretch,

    /// <summary>Two fingers further apart than relaxed, still comfortable.</summary>
    Spread,

    /// <summary>Two fingers closer than relaxed: too cramped.</summary>
    Cramped,

    /// <summary>The hand moves to another position: the next key is out of reach of where it is.</summary>
    Shift,

    /// <summary>The thumb passes under a finger.</summary>
    ThumbUnder,

    /// <summary>A finger crosses over the thumb.</summary>
    CrossOver,

    /// <summary>
    /// The thumb passing, or a finger crossing over it, wider than comfortable for the two fingers, alike in every strategy
    /// (the thumb turns under the hand, it does not stretch it); wider than practical by more than
    /// <see cref="FingerWeights.Reach"/>, the hand shifts instead.
    /// </summary>
    WidePassing,

    /// <summary>Two fingers other than the thumb cross, or a chord's fingers go against its keys.</summary>
    Crossing,

    /// <summary>The weak fourth finger on a white key (on a black key, raised, it is not weak).</summary>
    WeakFinger,

    /// <summary>The fingers 3, 4 and 5 one after another, either way.</summary>
    ThreeFourFive,

    /// <summary>The thumb on a black key, more beside white keys.</summary>
    ThumbOnBlack,

    /// <summary>The fifth finger on a black key between white keys.</summary>
    FiveOnBlack,

    /// <summary>The same finger on another key next.</summary>
    SameFinger,

    /// <summary>A key struck again at once with the same finger, at a fast tempo: fast repeats change fingers (3-2-1); slow ones need not.</summary>
    FastRepeat,

    /// <summary>A finger still holding a key asked to play another.</summary>
    Busy,

    /// <summary>A key taken with another finger than the last time its note came (the same pitch in any octave).</summary>
    Consistency,

    /// <summary>
    /// In a passage on a white-key tonic, the thumb on a white key other than the tonic, the subdominant or the dominant:
    /// the methods turn the hand on the scale's primary degrees.
    /// </summary>
    StableThumb,
}

/// <summary>
/// What each rule costs under a strategy, in whole points (Parncutt et al. 1997 weigh their rules alike; the weights here
/// were set on the scales, the arpeggios and Für Elise, decision record 0039). «По позициям» makes a stretch dear and a
/// position shift cheap; the other two the other way round; «По фразам» makes a shift, a thumb passing and the same finger
/// on another key nearly free (<see cref="Relief"/>) at a phrase's start or after a rest.
/// </summary>
internal sealed record FingerWeights(int Stretch, int Spread, int Cramped, int Shift, int Pass, int EasyPass, int SameFinger, bool AtBoundaries)
{
    /// <summary>A passing or a stretch beyond what the fingers can reach still costs this much more a semitone.</summary>
    public const int Impossible = 40;

    /// <summary>Two fingers other than the thumb crossing.</summary>
    public const int Crossing = 30;

    /// <summary>The weak fourth finger on a white key.</summary>
    public const int Weak = 1;

    /// <summary>The fingers 3, 4 and 5 one after another.</summary>
    public const int Run = 1;

    /// <summary>The thumb on a black key; each white key beside it one more.</summary>
    public const int ThumbBlack = 3;

    /// <summary>A key struck again at once with the same finger at a fast tempo.</summary>
    public const int Repeat = 3;

    /// <summary>A key taken with another finger than the last time its note came.</summary>
    public const int Consistency = 2;

    /// <summary>A passing wider than comfortable, a semitone.</summary>
    public const int Wide = 2;

    /// <summary>How many semitones beyond the practical span the thumb still passes (it turns under the hand) before the hand shifts.</summary>
    public const int Reach = 2;

    /// <summary>The thumb off the primary degrees of a white-key tonic.</summary>
    public const int Stable = 4;

    /// <summary>A finger still holding a key cannot play another.</summary>
    public const long Busy = 1_000_000;

    /// <summary>What a shift, a passing or the same finger costs at a boundary with «По фразам»: a tenth.</summary>
    public const int Relief = 10;

    /// <summary>Notes closer than this are fast for <see cref="FingerRule.FastRepeat"/>: 0.18 s.</summary>
    public const int FastMicroseconds = 180_000;

    public static FingerWeights Of(PianoStrategy strategy) => strategy switch
    {
        PianoStrategy.Positions => new(Stretch: 8, Spread: 2, Cramped: 2, Shift: 6, Pass: 6, EasyPass: 3, SameFinger: 10, AtBoundaries: false),
        PianoStrategy.Phrases => new(Stretch: 2, Spread: 1, Cramped: 2, Shift: 12, Pass: 10, EasyPass: 6, SameFinger: 14, AtBoundaries: true),
        _ => new(Stretch: 2, Spread: 1, Cramped: 2, Shift: 12, Pass: 10, EasyPass: 6, SameFinger: 14, AtBoundaries: false),
    };

    /// <summary>
    /// What the thumb passing under <paramref name="finger"/>, or the finger crossing over it, costs: less with the thumb on a
    /// white key and the finger on a black one; more under the second finger (the hand hardly turns), and a little more under
    /// the fourth on a white key than under the third.
    /// </summary>
    public int Passing(int finger, bool thumbBlack, bool fingerBlack) =>
        (!thumbBlack && fingerBlack ? EasyPass : Pass) + finger switch
        {
            2 => SecondFingerPass,
            4 => 1,
            _ => 0,
        };

    /// <summary>What a passing under or over the second finger costs more.</summary>
    public const int SecondFingerPass = 3;

    /// <summary>Whether the notes <paramref name="ticks"/> apart are fast at <paramref name="microsecondsPerQuarter"/>.</summary>
    public static bool Fast(long ticks, int microsecondsPerQuarter) =>
        ticks * microsecondsPerQuarter < (long)FastMicroseconds * CanonicalTime.TicksPerQuarter;
}

/// <summary>One cost the chosen way paid: the rule, the points, where and on which notes, and how wide (semitones) where it says.</summary>
internal sealed record FingerEvent(FingerRule Rule, int Cost, Tick At, IReadOnlyList<string> NoteIds, int Size);

/// <summary>
/// The points a step of the search adds up, and, when recording, each rule that paid them, for the facts: the search sums
/// alone, the chosen way is costed again with its events. A rule broken is an event even where it costs nothing (a passing
/// at a phrase's start with «По фразам», a chord's share rounded down), so the facts still name it.
/// </summary>
internal sealed class FingerCosts(bool recording, bool byRule = false)
{
    private static readonly int s_rules = Enum.GetValues<FingerRule>().Length;

    private readonly List<FingerEvent>? _events = recording ? [] : null;

    /// <summary>Each rule's points, by rule, when asked to: the search's chord pairs (<see cref="AddShares"/>).</summary>
    private readonly long[]? _byRule = byRule ? new long[s_rules] : null;

    private FingerCosts? _shares;

    public long Total { get; private set; }

    public bool Recording => _events is not null;

    public IReadOnlyList<FingerEvent> Events => _events ?? [];

    /// <summary>Adds <paramref name="cost"/> (0 or more) for <paramref name="rule"/> broken, and records it when recording.</summary>
    public void Add(FingerRule rule, long cost, Tick at, int size, params ReadOnlySpan<string> noteIds)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(cost);
        Total += cost;
        if (_byRule is not null)
        {
            _byRule[(int)rule] += cost;
        }

        _events?.Add(new FingerEvent(rule, (int)Math.Min(cost, int.MaxValue), at, noteIds.ToArray(), size));
    }

    /// <summary>
    /// An empty set of costs counted by rule, for a chord's pairs (<see cref="AddShares"/>): the same one each time it is asked
    /// for, cleared, so the search allocates it once.
    /// </summary>
    public FingerCosts Shares()
    {
        _shares ??= new FingerCosts(recording: false, byRule: true);
        _shares.Total = 0;
        Array.Clear(_shares._byRule!);
        return _shares;
    }

    /// <summary>
    /// Adds each rule's points of <paramref name="pairs"/> (counted by rule) shared by <paramref name="shared"/> keys, each
    /// rounded down, as a chord's pairs cost: the search's sum alone, the same as the events a recording adds.
    /// </summary>
    public void AddShares(FingerCosts pairs, int shared)
    {
        ArgumentNullException.ThrowIfNull(pairs);
        foreach (long points in pairs._byRule!)
        {
            Total += points / shared;
        }
    }
}