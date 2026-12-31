using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What two places have in common, by their notes (<see cref="PlaceComparison"/>).</summary>
public enum PlacesAre
{
    /// <summary>Note for note the same, in the second's own key or moved into the first's.</summary>
    Same,

    /// <summary>At least half of the notes are common; what is not is marked.</summary>
    Differing,

    /// <summary>Less than half is common: nothing is marked, or all of it would be.</summary>
    LittleInCommon,

    /// <summary>In other meters: only their first notes stand one under the other, and nothing is marked.</summary>
    OtherMeter,
}

/// <summary>A bar of a compared place: its number, what of it lies in the place, and whether it is the pickup.</summary>
/// <param name="Upbeat">The part of a bar a place starts with, half of it or less.</param>
/// <param name="Before">The upbeat the other place starts with, found just before this place: shown, but not of the place.</param>
public readonly record struct PlaceBar(int Number, TickSpan Span, bool Upbeat, bool Before)
{
    /// <summary>How far into its whole bar what is here starts, an upbeat counted from the bar's end.</summary>
    internal long At { get; init; }
}

/// <summary>Two bars that stand one under the other; null for a bar opposite nothing. <paramref name="Same"/> only where all their notes are.</summary>
public readonly record struct ComparedBar(PlaceBar? First, PlaceBar? Second, bool Same);

/// <summary>The notes of one bar that the bar beside it has not, or the bars one place has and the other has not.</summary>
/// <param name="From">The first of its pairs of bars, by index; the last is <paramref name="To"/>.</param>
/// <param name="First">The first place's notes that differ, in order.</param>
/// <param name="Second">The second place's, moved into the first's key where the places are compared so.</param>
public sealed record PlaceDifference(int From, int To, IReadOnlyList<Note> First, IReadOnlyList<Note> Second);

/// <summary>
/// Two places of a piece side by side (brief 4.3.18, 4.6.8; canvas F-07, F-19…F-24): which bars stand under which, and
/// which notes differ. A fact of the notes alone, with no reading of why (rule 15). Pure: the same notes, meter and places
/// give the same comparison.
/// </summary>
/// <remarks>
/// <para>A note is the same when it starts at the same place in its bar, sounds the same pitch and is as long; hands,
/// dynamics and marks do not count. Only notes that start inside a place are its own.</para>
/// <para>The bars are lined up by what they hold (<see cref="BarAlignment"/>): in order from the start, and a bar one place
/// has more stands opposite nothing. An upbeat stands only beside an upbeat; where the second place has none but the same
/// notes stand just before it, they are shown there (<see cref="PlaceBar.Before"/>).</para>
/// <para>Where less than half is common as written, the second place is tried in other keys, and compared moved into the
/// first's if two thirds are common then (<see cref="Semitones"/>).</para>
/// </remarks>
public sealed class PlaceComparison
{
    /// <summary>How many of the intervals found most often between the places' notes are tried.</summary>
    private const int IntervalsTried = 5;

    /// <summary>How many same bars in a row are worth folding (canvas F-21).</summary>
    private const int FoldedAtLeast = 3;

    private PlaceComparison(PlacesAre are, int semitones, IReadOnlyList<ComparedBar> bars, IReadOnlyList<PlaceDifference> differences) =>
        (Are, Semitones, Bars, Differences) = (are, semitones, bars, differences);

    public PlacesAre Are { get; }

    /// <summary>How much higher the second place is, where it is compared moved into the first's key; 0 where as written.</summary>
    public int Semitones { get; }

    /// <summary>The bars of both places in order, in the pairs they stand in.</summary>
    public IReadOnlyList<ComparedBar> Bars { get; }

    /// <summary>What differs, a bar at a time, in order; empty unless the places are <see cref="PlacesAre.Differing"/>.</summary>
    public IReadOnlyList<PlaceDifference> Differences { get; }

    /// <summary>
    /// The runs of same bars that may be shown folded where the places do not fit whole, each its first and last pair by index
    /// (canvas F-21): all but the bar beside a difference, which stays before the eyes, and those a note that differs is held into. None where nothing differs.
    /// </summary>
    public IEnumerable<(int From, int To)> Folds
    {
        get
        {
            int from = 0;
            foreach (int differs in Differences.Count == 0 ? [] : Enumerable.Range(0, Bars.Count + 1).Where(index => index == Bars.Count || !Bars[index].Same || Differences.Any(difference => HeldInto(difference, Bars[index]))))
            {
                (int first, int last) = (from == 0 ? 0 : from + 1, differs == Bars.Count ? differs - 1 : differs - 2);
                if (last - first + 1 >= FoldedAtLeast)
                {
                    yield return (first, last);
                }

                from = differs + 1;
            }
        }
    }

    /// <summary>Whether a note of <paramref name="difference"/> that starts before <paramref name="bar"/> still sounds in it.</summary>
    private static bool HeldInto(PlaceDifference difference, ComparedBar bar)
    {
        return Into(difference.First, bar.First) || Into(difference.Second, bar.Second);

        static bool Into(IReadOnlyList<Note> notes, PlaceBar? bar) => bar is { } own && notes.Any(note => note.Span.Onset < own.Span.Onset && note.Span.End > own.Span.Onset);
    }

    /// <summary>The comparison of <paramref name="first"/> and <paramref name="second"/>, never in another key when <paramref name="asWritten"/>.</summary>
    public static PlaceComparison Of(IReadOnlyList<Note> notes, MeterMap meter, TickSpan first, TickSpan second, bool asWritten = false)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ComparedPlace one = new(notes, meter, first), other = new(notes, meter, second);
        if (one.Meter != other.Meter)
        {
            return new(PlacesAre.OtherMeter, 0, [.. Ordered(one, other).Select(static pair => new ComparedBar(pair.First?.Bar, pair.Second?.Bar, false))], []);
        }

        Lined written = Lined.Of(one, other, 0);
        Lined lined = asWritten || written.Shares ? written : Intervals(one, other).Select(interval => Lined.Of(one, other, interval)).Where(static each => each.SharesMost).MaxBy(static each => each.Common) ?? written;
        if (!lined.Shares)
        {
            return new(PlacesAre.LittleInCommon, 0, [.. Ordered(one, other).Select(static pair => Compared(pair, 0))], []);
        }

        ComparedBar[] bars = [.. lined.Pairs.Select(pair => Compared(pair, lined.Semitones))];
        PlaceDifference[] differences = [.. DifferencesOf(lined)];
        return new(differences.Length == 0 ? PlacesAre.Same : PlacesAre.Differing, lined.Semitones, bars, differences);
    }

    /// <summary>
    /// What of a place is played to hear <paramref name="difference"/> (canvas F-19): from the bar before it to its end; round
    /// bars one place has not, in both places to the bar after them, so that it is heard where they are missing. Null where
    /// that place has nothing there.
    /// </summary>
    public TickSpan? Heard(PlaceDifference difference, bool first)
    {
        ArgumentNullException.ThrowIfNull(difference);
        bool lone = Bars[difference.From].First is null || Bars[difference.From].Second is null;
        int to = Math.Min(difference.To + (lone ? 1 : 0), Bars.Count - 1);
        PlaceBar[] heard = [.. Enumerable.Range(0, Bars.Count).Where(index => index >= difference.From - 1 && index <= to).Select(index => first ? Bars[index].First : Bars[index].Second).OfType<PlaceBar>()];
        return heard.Length == 0 ? null : TickSpan.FromBounds(heard[0].Span.Onset, heard[^1].Span.End);
    }

    private static ComparedBar Compared(BarPair pair, int semitones) =>
        new(pair.First?.Bar, pair.Second?.Bar, pair is { First: { } a, Second: { } b } && a.Common(b, semitones).Same == a.Notes.Length && a.Notes.Length == b.Notes.Length);

    /// <summary>The bars in order from the start whatever they hold, an upbeat only the one has opposite nothing.</summary>
    private static List<BarPair> Ordered(ComparedPlace one, ComparedPlace other) => BarAlignment.Of(one.Bars, other.Bars, static (_, _) => 0);

    /// <summary>The intervals the second place's notes most often stand at from the first's of the same place in the bar and length.</summary>
    private static IEnumerable<int> Intervals(ComparedPlace one, ComparedPlace other)
    {
        var found = new Dictionary<int, int>();
        ILookup<(long, long), int> pitches = other.Bars.SelectMany(static bar => bar.Notes).ToLookup(static note => (note.At, note.Length), static note => note.Pitch);
        foreach (PlacedNote note in one.Bars.SelectMany(static bar => bar.Notes))
        {
            foreach (int pitch in pitches[(note.At, note.Length)])
            {
                found[pitch - note.Pitch] = found.GetValueOrDefault(pitch - note.Pitch) + 1;
            }
        }

        return found.Where(static each => each.Key != 0).OrderByDescending(static each => each.Value).ThenBy(static each => Math.Abs(each.Key)).ThenBy(static each => each.Key).Take(IntervalsTried).Select(static each => each.Key);
    }

    /// <summary>What differs in each pair of bars; bars that only one place has, one after another, together.</summary>
    private static List<PlaceDifference> DifferencesOf(Lined lined)
    {
        List<PlaceDifference> found = [];
        for (int index = 0; index < lined.Pairs.Count; index++)
        {
            BarPair pair = lined.Pairs[index];
            Note[] first = [.. (pair.First?.Without(pair.Second, lined.Semitones) ?? []).Select(static note => note.Note)];
            Note[] second = [.. (pair.Second?.Without(pair.First, -lined.Semitones) ?? []).Select(note => note.Note with { Pitch = Transposition.Moved(note.Note.Pitch, -lined.Semitones) })];
            bool alone = pair.First is null || pair.Second is null;
            if (!alone && first.Length + second.Length == 0)
            {
                continue;
            }

            if (alone && found is [.., var last] && last.To == index - 1 && Lone(lined.Pairs[last.To], pair))
            {
                found[^1] = new(last.From, index, [.. last.First, .. first], [.. last.Second, .. second]);
            }
            else
            {
                found.Add(new(index, index, first, second));
            }
        }

        return found;
    }

    /// <summary>Whether both pairs are a bar of the same one place, neither of them its upbeat.</summary>
    private static bool Lone(BarPair before, BarPair after) => before is { First.Bar.Upbeat: false, Second: null } && after.Second is null
        || before is { Second.Bar.Upbeat: false, First: null } && after.First is null;

    /// <summary>The places lined up with the second moved <paramref name="Semitones"/> down, and how many notes start together then.</summary>
    private sealed record Lined(int Semitones, IReadOnlyList<BarPair> Pairs, int Common, int All)
    {
        /// <summary>Whether at least half of the notes shown start together.</summary>
        public bool Shares => Common * 4 >= All;

        /// <summary>Whether two thirds do: less is no longer the same in another key.</summary>
        public bool SharesMost => Common * 3 >= All;

        public static Lined Of(ComparedPlace one, ComparedPlace other, int semitones)
        {
            // An upbeat only one place has, that the piece has just before the other too, is lined up but counts for neither.
            (one, other) = (one.WithUpbeatOf(other, -semitones), other.WithUpbeatOf(one, semitones));
            List<BarPair> pairs = BarAlignment.Of(one.Bars, other.Bars, (a, b) => a.Alike(b, semitones));
            BarPair[] own = [.. pairs.Where(static pair => pair is not ({ First.Bar.Before: true } or { Second.Bar.Before: true }))];
            return new(semitones, pairs, own.Sum(pair => pair is { First: { } a, Second: { } b } ? a.Common(b, semitones).Starts : 0), own.Sum(static pair => (pair.First?.Notes.Length ?? 0) + (pair.Second?.Notes.Length ?? 0)));
        }
    }
}