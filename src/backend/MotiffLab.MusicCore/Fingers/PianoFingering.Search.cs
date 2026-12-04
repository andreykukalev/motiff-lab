using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Fingers;

/// <summary>What the search through a hand's ways keeps and carries (decision record 0039): the keys, what a path carries and the pair costs worked out once.</summary>
internal static partial class PianoFingering
{
    /// <summary>
    /// What the keys let go and struck cost between each way of a group and each way of the group the search is reaching
    /// (<see cref="Pairs"/>), at a boundary or not; -1 not yet worked out. The search reaches every way of a group before it
    /// moves on (<see cref="CheapestPath"/>), so one table, cleared at each group, serves the whole search.
    /// </summary>
    private sealed class PairCosts
    {
        /// <summary>The most ways of a group: those of the most fingerings of a group's keys in their order.</summary>
        private static readonly int s_most = s_ways.Max(static ways => ways.Length);

        /// <summary>Each cost plus one, so a cleared table's zeros are those not yet worked out.</summary>
        private readonly long[] _costs = new long[s_most * s_most * 2];

        private int _group = -1;

        /// <summary>The table for reaching group <paramref name="group"/>, cleared when the search has moved on to it.</summary>
        public PairCosts At(int group)
        {
            if (group != _group)
            {
                Array.Clear(_costs);
                _group = group;
            }

            return this;
        }

        public long Of(Way from, Way to, bool boundary) => _costs[Slot(from, to, boundary)] - 1;

        public void Keep(Way from, Way to, bool boundary, long cost) => _costs[Slot(from, to, boundary)] = cost + 1;

        private static int Slot(Way from, Way to, bool boundary) => (((from.Index * s_most) + to.Index) * 2) + (boundary ? 1 : 0);
    }

    /// <summary>
    /// The <paramref name="keys"/> still <paramref name="sounding"/> at <paramref name="at"/>, or those let go by then: the
    /// array itself where all are (the usual case, so the search allocates nothing for it).
    /// </summary>
    private static Key[] Keys(Key[] keys, Tick at, bool sounding)
    {
        int count = 0;
        foreach (Key key in keys)
        {
            count += key.End > at == sounding ? 1 : 0;
        }

        if (count == keys.Length || count == 0)
        {
            return count == 0 ? [] : keys;
        }

        var kept = new Key[count];
        count = 0;
        foreach (Key key in keys)
        {
            if (key.End > at == sounding)
            {
                kept[count++] = key;
            }
        }

        return kept;
    }

    /// <summary>
    /// A key under a finger: from the thumb's side, its note, until when it sounds, and its colour. Fields, not properties:
    /// the search reads them millions of times, and unoptimized (Debug) code calls a property each time.
    /// </summary>
    private readonly struct Key(int finger, int side, string id, Tick end = default, bool black = false)
    {
        public readonly int Finger = finger;
        public readonly int Side = side;
        public readonly string Id = id;
        public readonly Tick End = end;
        public readonly bool Black = black;
    }

    /// <summary>
    /// What the path carries to a way: the keys the hand still holds, and the single finger of the way before it, if it was
    /// one note. A value, its fingers by pitch class packed in a number, so carrying it on allocates nothing but the held keys.
    /// </summary>
    /// <param name="Classes">The finger each pitch class was played with last, 0 for none yet, three bits each (<see cref="Finger"/>).</param>
    private readonly record struct Carry(Key[] Held, int? Last, int? Before, long Classes)
    {
        public static Carry Of(Way way) => new(way.Keys, way.Fingers is [int one] ? one : null, null, Played(0, way));

        public Carry Then(Way way) => new(Keys(Held, way.Group.At, sounding: true) is { Length: > 0 } held ? [.. held, .. way.Keys] : way.Keys, way.Fingers is [int one] ? one : null, Last, Played(Classes, way));

        /// <summary>The finger <paramref name="pitchClass"/> was played with last, 0 for none yet.</summary>
        public int Finger(int pitchClass) => (int)((Classes >> (3 * pitchClass)) & 7);

        private static long Played(long classes, Way way)
        {
            for (int at = 0; at < way.Fingers.Length; at++)
            {
                int shift = 3 * way.Group.Classes[at];
                classes = (classes & ~(7L << shift)) | ((long)way.Fingers[at] << shift);
            }

            return classes;
        }
    }
}