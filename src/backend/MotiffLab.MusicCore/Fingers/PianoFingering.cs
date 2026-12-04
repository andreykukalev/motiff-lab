using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Fingers;

/// <summary>What the fingering of one hand is worked out with besides its notes (decision record 0039).</summary>
/// <param name="Fixed">The fingers the player gave notes, by note id: kept as they are, the rest worked out around them.</param>
/// <param name="PhraseStarts">Where the phrases start, for «По фразам».</param>
/// <param name="Tempos">The tempo the notes play at, for a key struck again fast.</param>
/// <param name="Tonic">The pitch class of the passage's tonic, if known, for <see cref="FingerRule.StableThumb"/>.</param>
internal sealed record FingeringContext(HandSize Size, IReadOnlyDictionary<string, int> Fixed, IReadOnlyList<Tick> PhraseStarts, IReadOnlyList<PlaybackTempo> Tempos, int? Tonic = null)
{
    /// <summary>A medium hand, nothing fixed, no phrases, the default tempo.</summary>
    public static FingeringContext Plain { get; } = new(HandSize.Medium, new Dictionary<string, int>(), [], []);
}

/// <summary>A hand's fingering under a strategy: each note's finger, what it cost and each rule that paid.</summary>
/// <param name="Fingers">Each note's finger, 1 to 5, by note id; a note of a chord of more than five has none.</param>
/// <param name="Unfingered">The notes of a chord of more than five, which no finger is left for.</param>
/// <param name="Steps">What each group of notes struck together cost on its own and from the group before, in order, with the group's notes.</param>
internal sealed record HandFingering(Hand Hand, PianoStrategy Strategy, IReadOnlyDictionary<string, int> Fingers, IReadOnlyList<string> Unfingered, long Cost, IReadOnlyList<FingerEvent> Events, IReadOnlyList<FingeringStep> Steps);

/// <summary>A group of notes struck together in the chosen way: when, its notes, and what reaching and playing it cost.</summary>
internal sealed record FingeringStep(Tick At, IReadOnlyList<string> NoteIds, long Cost);

/// <summary>
/// The piano fingering of one hand (decision record 0039): the notes struck together as groups, each group's ways to play
/// it the states of the cheapest path (<see cref="CheapestPath"/>, shared with the guitar). A single note may take any
/// finger; a chord takes fingers in the order of its keys from the thumb's side (the right hand's thumb lowest, the left
/// hand's highest), within the span table (<see cref="FingerSpans"/>, by hand size). The player's fingers are fixed. A
/// way's cost is its chord's spans and its keys' colours; a step's, every pair of a key struck and the next
/// (<see cref="Step"/>) and each key still held (busy fingers, the hand's span with them). The rules are
/// <see cref="FingerRule"/>, their weights the strategy's (<see cref="FingerWeights"/>). Pure: the same notes, hand,
/// context and strategy give the same fingers.
/// </summary>
internal static class PianoFingering
{
    /// <summary>The most fingers of a hand.</summary>
    public const int Fingers = 5;

    /// <summary>A rest a hand may move at with «По фразам»: nothing of the hand sounds for a 16th.</summary>
    public const long Rest = CanonicalTime.TicksPerQuarter / 4;

    /// <summary>How many ways to reach each way the search keeps (<see cref="CheapestPath"/>): what a key costs depends on the fingers the notes took before.</summary>
    private const int Kept = 2;

    private static readonly int[][][] s_ways = [.. Enumerable.Range(0, Fingers + 1).Select(static count => Ascending(count).ToArray())];

    /// <summary>The fingering of <paramref name="hand"/>'s <paramref name="notes"/> under <paramref name="strategy"/>.</summary>
    public static HandFingering Of(IReadOnlyList<Note> notes, Hand hand, PianoStrategy strategy, FingeringContext context)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(context);
        Group[] groups = Groups(notes, hand);
        FingerWeights weights = FingerWeights.Of(strategy);
        Way[][] ways = [.. groups.Select(group => WaysOf(group, weights, context))];
        Moment[] moments = [.. groups.Select((group, index) => index == 0 ? default : Moment.Of(groups[index - 1].At, group.At, context))];
        if (ways.Length == 0)
        {
            return new HandFingering(hand, strategy, new Dictionary<string, int>(), [], 0, [], []);
        }

        int[] path = CheapestPath.Through<Way, Carry>(
            ways,
            static way => way.Cost,
            static way => Carry.Of(way),
            (index, from, carried, to) => Step(from, carried, to, moments[index], weights, context, new FingerCosts(recording: false)),
            static (carried, way) => carried.Then(way),
            Kept);

        // The chosen way costed again with its events, for the facts.
        var costs = new FingerCosts(recording: true);
        var steps = new List<FingeringStep>(groups.Length);
        var fingers = new Dictionary<string, int>(StringComparer.Ordinal);
        Carry? before = null;
        Way? previous = null;
        for (int index = 0; index < path.Length; index++)
        {
            Way way = ways[index][path[index]];
            long start = costs.Total;
            Own(way, weights, context, costs);
            if (previous is not null)
            {
                Step(previous, before!, way, moments[index], weights, context, costs);
            }

            before = before is null ? Carry.Of(way) : before.Then(way);
            previous = way;
            steps.Add(new FingeringStep(way.Group.At, [.. way.Group.Notes.Select(static note => note.Id)], costs.Total - start));
            for (int at = 0; at < way.Fingers.Length; at++)
            {
                fingers[way.Group.Notes[at].Id] = way.Fingers[at];
            }
        }

        string[] unfingered = [.. groups.SelectMany(static group => group.Extra).Select(static note => note.Id)];
        return new HandFingering(hand, strategy, fingers, unfingered, costs.Total, costs.Events, steps);
    }

    /// <summary>
    /// The notes struck together (within <see cref="HandInference.ChordWindow"/> of the first), by onset; each group's keys
    /// from the thumb's side. A group of more than five keeps the four from the thumb's side and the last for the fifth
    /// finger; the rest are left without a finger.
    /// </summary>
    private static Group[] Groups(IReadOnlyList<Note> notes, Hand hand)
    {
        Note[] ordered = [.. notes.OrderBy(static note => note.Span.Onset).ThenBy(note => Side(note.Pitch.MidiNumber, hand)).ThenBy(static note => note.Id, StringComparer.Ordinal)];
        var groups = new List<Group>();
        int first = 0;
        while (first < ordered.Length)
        {
            int last = first;
            while (last + 1 < ordered.Length && ordered[last + 1].Span.Onset.Value - ordered[first].Span.Onset.Value <= HandInference.ChordWindow)
            {
                last++;
            }

            Note[] struck = [.. ordered[first..(last + 1)].OrderBy(note => Side(note.Pitch.MidiNumber, hand)).ThenBy(static note => note.Id, StringComparer.Ordinal)];
            Note[] played = struck.Length <= Fingers ? struck : [.. struck.Take(Fingers - 1), struck[^1]];
            groups.Add(new Group(ordered[first].Span.Onset, played, [.. struck.Except(played)], [.. played.Select(note => Side(note.Pitch.MidiNumber, hand))], [.. played.Select(static note => IsBlack(note.Pitch))], [.. played.Select(static note => note.Pitch.PitchClass)]));
            first = last + 1;
        }

        return [.. groups];
    }

    /// <summary>A key's place from the thumb's side: its pitch for the right hand, the pitch turned round for the left.</summary>
    private static int Side(int pitch, Hand hand) => hand == Hand.Right ? pitch : -pitch;

    public static bool IsBlack(Pitch pitch) => pitch.PitchClass is 1 or 3 or 6 or 8 or 10;

    /// <summary>
    /// A group's ways: its fingers in the order of its keys, those the player fixed kept. Where the player's fingers go
    /// against the keys' order, every way is taken with them in place, so the player's fingers always stand.
    /// </summary>
    private static Way[] WaysOf(Group group, FingerWeights weights, FingeringContext context)
    {
        int?[] fixedFingers = [.. group.Notes.Select(note => context.Fixed.TryGetValue(note.Id, out int finger) ? finger : (int?)null)];
        int[][] all = s_ways[group.Notes.Length];
        int[][] kept = [.. all.Where(fingers => fingers.Select((finger, at) => fixedFingers[at] is not { } given || given == finger).All(static fits => fits))];
        if (kept.Length == 0)
        {
            kept = [.. all.Select(fingers => fingers.Select((finger, at) => fixedFingers[at] ?? finger).ToArray()).DistinctBy(static fingers => string.Join(',', fingers))];
        }

        return [.. kept.Select(fingers =>
        {
            var way = new Way(group, fingers, 0);
            var costs = new FingerCosts(recording: false);
            Own(way, weights, context, costs);
            return way with { Cost = costs.Total };
        })];
    }

    /// <summary>Every way to give <paramref name="count"/> keys fingers 1 to 5 in their order, the lowest fingers first.</summary>
    private static IEnumerable<int[]> Ascending(int count, int from = 1)
    {
        if (count == 0)
        {
            yield return [];
            yield break;
        }

        for (int finger = from; finger <= Fingers - count + 1; finger++)
        {
            foreach (int[] rest in Ascending(count - 1, finger + 1))
            {
                yield return [finger, .. rest];
            }
        }
    }

    /// <summary>
    /// What a way costs on its own: each pair of its keys as a chord, the thumb on a black key, the weak fourth finger on a
    /// white key, and a single note's thumb off the primary degrees of a white-key tonic.
    /// </summary>
    private static void Own(Way way, FingerWeights weights, FingeringContext context, FingerCosts costs)
    {
        HandSize size = context.Size;
        Group group = way.Group;
        for (int low = 0; low < way.Fingers.Length; low++)
        {
            for (int high = low + 1; high < way.Fingers.Length; high++)
            {
                // The player's fingers may go against the keys' order, or give two keys one finger.
                var one = new Key(way.Fingers[low], group.Sides[low], group.Notes[low].Id);
                var other = new Key(way.Fingers[high], group.Sides[high], group.Notes[high].Id);
                if (one.Finger == other.Finger)
                {
                    costs.Add(FingerRule.Busy, FingerWeights.Busy, group.At, 0, one.Id, other.Id);
                }
                else
                {
                    Together(one.Finger < other.Finger ? one : other, one.Finger < other.Finger ? other : one, group.At, weights, size, costs);
                }
            }

            if (way.Fingers[low] == 1 && group.Black[low])
            {
                costs.Add(FingerRule.ThumbOnBlack, FingerWeights.ThumbBlack, group.At, 0, group.Notes[low].Id);
            }
        }

        int weak = Array.IndexOf(way.Fingers, 4);
        if (weak >= 0 && !group.Black[weak])
        {
            costs.Add(FingerRule.WeakFinger, FingerWeights.Weak, group.At, 0, group.Notes[weak].Id);
        }
        if (way.Fingers is [1] && context.Tonic is { } tonic && tonic is not (1 or 3 or 6 or 8 or 10) && !group.Black[0] && ((group.Classes[0] - tonic + 12) % 12) is not (0 or 5 or 7))
        {
            costs.Add(FingerRule.StableThumb, FingerWeights.Stable, group.At, 0, group.Notes[0].Id);
        }
    }

    /// <summary>
    /// What going from the way <paramref name="from"/> to the way <paramref name="to"/> costs, with what the hand still
    /// holds (<paramref name="held"/>): a held key's finger is busy and the new keys must fit the hand with it
    /// (<see cref="Together"/>); each key struck at <paramref name="from"/> and let go, with each new key, a step
    /// (<see cref="Sequence"/>), the sum over the pairs shared by the larger group's keys; the fingers 3, 4 and 5 in a run;
    /// and the thumb or the fifth finger on a black key beside a white one.
    /// </summary>
    private static long Step(Way from, Carry held, Way to, Moment moment, FingerWeights weights, FingeringContext context, FingerCosts costs)
    {
        Group group = to.Group;
        long start = costs.Total;
        Key[] sounding = Holding(held, to, weights, context.Size, costs);
        bool rest = sounding.Length == 0 && held.Held.Max(static key => key.End.Value) <= group.At.Value - Rest;
        bool boundary = weights.AtBoundaries && (rest || moment.PhraseStart);
        Key[] struck = Array.FindAll(from.Keys, key => key.End <= group.At);
        Pairs(struck, to.Keys, group.At, weights, context.Size, boundary, moment.Fast, costs);

        for (int at = 0; at < to.Fingers.Length; at++)
        {
            int was = held.Classes[group.Classes[at]];
            costs.Add(FingerRule.Consistency, was != 0 && was != to.Fingers[at] ? FingerWeights.Consistency : 0, group.At, 0, group.Notes[at].Id);
        }

        if (from.Fingers is [int middle] && to.Fingers is [int last] && held.Before is { } first
            && ((first, middle, last) is (3, 4, 5) or (5, 4, 3)))
        {
            costs.Add(FingerRule.ThreeFourFive, FingerWeights.Run, group.At, 0, group.Notes[0].Id);
        }

        return costs.Total - start;
    }

    /// <summary>The keys the hand still holds at <paramref name="to"/>: a held key's finger is busy, and the new keys must fit the hand with it.</summary>
    private static Key[] Holding(Carry held, Way to, FingerWeights weights, HandSize size, FingerCosts costs)
    {
        Group group = to.Group;
        Key[] sounding = [.. held.Held.Where(key => key.End > group.At)];
        for (int at = 0; at < to.Fingers.Length; at++)
        {
            var key = new Key(to.Fingers[at], group.Sides[at], group.Notes[at].Id);
            foreach (Key hold in sounding)
            {
                if (hold.Finger == key.Finger)
                {
                    costs.Add(FingerRule.Busy, FingerWeights.Busy, group.At, 0, hold.Id, key.Id);
                }
                else
                {
                    (Key low, Key high) = hold.Finger < key.Finger ? (hold, key) : (key, hold);
                    Together(low, high, group.At, weights, size, costs);
                }
            }
        }

        return sounding;
    }

    /// <summary>Each key let go with each next key (<see cref="Sequence"/>); between chords each rule's points shared by the larger group's keys.</summary>
    private static void Pairs(Key[] struck, Key[] next, Tick at, FingerWeights weights, HandSize size, bool boundary, bool fast, FingerCosts costs)
    {
        if (struck.Length <= 1 && next.Length == 1)
        {
            foreach (Key before in struck)
            {
                Sequence(before, next[0], at, weights, size, boundary, fast, costs);
            }

            return;
        }

        var pairs = new FingerCosts(recording: true);
        foreach (Key before in struck)
        {
            foreach (Key key in next)
            {
                Sequence(before, key, at, weights, size, boundary, fast, pairs);
            }
        }

        int shared = Math.Max(struck.Length, next.Length);
        foreach (IGrouping<FingerRule, FingerEvent> rule in pairs.Events.GroupBy(static paid => paid.Rule))
        {
            FingerEvent one = rule.First();
            costs.Add(rule.Key, rule.Sum(static paid => (long)paid.Cost) / shared, one.At, rule.Max(static paid => paid.Size), [.. one.NoteIds]);
        }
    }

    /// <summary>Two keys held by two fingers at once, the lower finger first: their span (stretch, spread, cramped) and whether the fingers cross.</summary>
    private static void Together(Key low, Key high, Tick at, FingerWeights weights, HandSize size, FingerCosts costs)
    {
        int apart = high.Side - low.Side;
        if (apart <= 0)
        {
            costs.Add(FingerRule.Crossing, FingerWeights.Crossing, at, 0, low.Id, high.Id);
            return;
        }

        Span(low, high, apart, at, weights, size, costs, together: true);
    }

    /// <summary>
    /// A key <paramref name="before"/> let go and the next key <paramref name="next"/>: the same finger on another key or on
    /// the same key struck again at a fast tempo (another finger on a key struck again is free), the thumb passing under or a finger crossing over it, two other
    /// fingers crossing, or the span of the two fingers (with a shift where the next key is out of the hand's reach).
    /// </summary>
    private static void Sequence(Key before, Key next, Tick at, FingerWeights weights, HandSize size, bool boundary, bool fast, FingerCosts costs)
    {
        int Relieved(int cost) => boundary ? cost / FingerWeights.Relief : cost;
        if (before.Finger == next.Finger)
        {
            if (before.Side != next.Side)
            {
                costs.Add(FingerRule.SameFinger, Relieved(weights.SameFinger), at, Math.Abs(next.Side - before.Side), before.Id, next.Id);
            }
            else if (fast)
            {
                costs.Add(FingerRule.FastRepeat, FingerWeights.Repeat, at, 0, before.Id, next.Id);
            }
        }
        else if (before.Side != next.Side)
        {
            (Key low, Key high) = before.Finger < next.Finger ? (before, next) : (next, before);
            int apart = high.Side - low.Side;
            if (low.Finger == 1 && apart < 1)
            {
                costs.Add(next.Finger == 1 ? FingerRule.ThumbUnder : FingerRule.CrossOver, Relieved(weights.Passing(high.Finger, low.Black, high.Black)), at, -apart, before.Id, next.Id);
                FingerSpan span = FingerSpans.Of(1, high.Finger, size);
                if (span.MinPractical - apart > FingerWeights.Reach)
                {
                    costs.Add(FingerRule.Shift, Relieved(weights.Shift), at, -apart, before.Id, next.Id);
                }
                else if (apart < span.MinComfortable)
                {
                    costs.Add(FingerRule.WidePassing, FingerWeights.Wide * (span.MinComfortable - apart), at, -apart, before.Id, next.Id);
                }
            }
            else if (apart < 1)
            {
                costs.Add(FingerRule.Crossing, FingerWeights.Crossing, at, -apart, before.Id, next.Id);
                return;
            }
            else if (Span(low, high, apart, at, weights, size, costs, together: false) is FingerRule.Shift)
            {
                costs.Add(FingerRule.Shift, Relieved(weights.Shift), at, Math.Abs(apart), before.Id, next.Id);
            }

            Colours(before, next, at, costs);
        }
    }

    /// <summary>
    /// The span of two fingers <paramref name="apart"/> semitones from the thumb's side: a stretch beyond comfortable, a
    /// spread beyond relaxed, cramped under relaxed (a passing's own cost aside). Beyond practical, two keys held together
    /// cost <see cref="FingerWeights.Impossible"/> a semitone more; two keys one after another answer
    /// <see cref="FingerRule.Shift"/>, for the hand moves.
    /// </summary>
    private static FingerRule? Span(Key low, Key high, int apart, Tick at, FingerWeights weights, HandSize size, FingerCosts costs, bool together)
    {
        FingerSpan span = FingerSpans.Of(low.Finger, high.Finger, size);
        if (apart > span.MaxPractical || apart < span.MinPractical)
        {
            if (together)
            {
                int beyond = apart > span.MaxPractical ? apart - span.MaxComfortable : span.MinComfortable - apart;
                costs.Add(FingerRule.Stretch, (weights.Stretch + FingerWeights.Impossible) * beyond, at, Math.Abs(apart), low.Id, high.Id);
                return FingerRule.Stretch;
            }

            return FingerRule.Shift;
        }

        if (apart > span.MaxComfortable)
        {
            costs.Add(FingerRule.Stretch, weights.Stretch * (apart - span.MaxComfortable), at, apart, low.Id, high.Id);
            costs.Add(FingerRule.Spread, weights.Spread * (span.MaxComfortable - span.MaxRelaxed), at, apart, low.Id, high.Id);
            return FingerRule.Stretch;
        }

        if (apart > span.MaxRelaxed)
        {
            costs.Add(FingerRule.Spread, weights.Spread * (apart - span.MaxRelaxed), at, apart, low.Id, high.Id);
            return FingerRule.Spread;
        }

        if (apart < span.MinComfortable)
        {
            costs.Add(FingerRule.Stretch, weights.Stretch * (span.MinComfortable - apart), at, -apart, low.Id, high.Id);
            return FingerRule.Stretch;
        }

        if (apart >= 1 && apart < span.MinRelaxed)
        {
            costs.Add(FingerRule.Cramped, weights.Cramped * (span.MinRelaxed - apart), at, apart, low.Id, high.Id);
            return FingerRule.Cramped;
        }

        return null;
    }

    /// <summary>The thumb or the fifth finger on a black key next to a white one, each way.</summary>
    private static void Colours(Key before, Key next, Tick at, FingerCosts costs)
    {
        if (before.Black == next.Black)
        {
            return;
        }

        Key black = before.Black ? before : next;
        if (black.Finger == 1)
        {
            costs.Add(FingerRule.ThumbOnBlack, 1, at, 0, black.Id);
        }
        else if (black.Finger == 5)
        {
            costs.Add(FingerRule.FiveOnBlack, 1, at, 0, black.Id);
        }
    }

    /// <summary>The tempo at <paramref name="at"/>: the last change at or before it, the default before any.</summary>
    private static int MicrosecondsPerQuarter(IReadOnlyList<PlaybackTempo> tempos, Tick at)
    {
        int tempo = PlaybackTempo.DefaultMicrosecondsPerQuarter;
        foreach (PlaybackTempo change in tempos)
        {
            tempo = change.At <= at ? change.MicrosecondsPerQuarter : tempo;
        }

        return tempo;
    }

    /// <summary>Notes struck together: their onset, the notes fingered from the thumb's side, the rest, each key's side and colour.</summary>
    private sealed record Group(Tick At, Note[] Notes, Note[] Extra, int[] Sides, bool[] Black, int[] Classes);

    /// <summary>A way to play a group: a finger for each of its notes, and what it costs on its own; its keys under their fingers.</summary>
    private sealed record Way(Group Group, int[] Fingers, long Cost)
    {
        public Key[] Keys { get; } = [.. Fingers.Select((finger, at) => new Key(finger, Group.Sides[at], Group.Notes[at].Id, Group.Notes[at].Span.End, Group.Black[at]))];
    }

    /// <summary>What a group's onset is from the group before: struck fast after it, or a phrase starting between them.</summary>
    private readonly record struct Moment(bool Fast, bool PhraseStart)
    {
        public static Moment Of(Tick before, Tick at, FingeringContext context) => new(
            FingerWeights.Fast(at.Value - before.Value, MicrosecondsPerQuarter(context.Tempos, at)),
            context.PhraseStarts.Any(start => start > before && start <= at));
    }

    /// <summary>A key under a finger: from the thumb's side, its note, until when it sounds, and its colour.</summary>
    private readonly record struct Key(int Finger, int Side, string Id, Tick End = default, bool Black = false);

    /// <summary>What the path carries to a way: the keys the hand still holds, and the single finger of the way before it, if it was one note.</summary>
    /// <param name="Classes">The finger each pitch class was played with last, 0 for none yet.</param>
    private sealed record Carry(Key[] Held, int? Last, int? Before, int[] Classes)
    {
        public static Carry Of(Way way) => new(way.Keys, way.Fingers is [int one] ? one : null, null, Played(new int[12], way));

        public Carry Then(Way way) => new([.. Held.Where(key => key.End > way.Group.At), .. way.Keys], way.Fingers is [int one] ? one : null, Last, Played([.. Classes], way));

        private static int[] Played(int[] classes, Way way)
        {
            for (int at = 0; at < way.Fingers.Length; at++)
            {
                classes[way.Group.Classes[at]] = way.Fingers[at];
            }

            return classes;
        }
    }
}