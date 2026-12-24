using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// Places the events of one bar in time and in voices. Engraving puts everything that starts at one moment in one column, on
/// every staff, so the columns are taken left to right and the next column starts when the earliest of the notes still
/// sounding ends. A voice is a line of events each starting where the one before ends, a stem direction kept where it can be.
/// Nothing is stretched to make a bar fit: a bar that does not add up to its meter is reported.
/// </summary>
internal static class BarTiming
{
    /// <summary>
    /// Times the bar and numbers its voices, four a staff (staff 1 has voices 1 to 4, staff 2 from 5). A whole rest that
    /// fills the bar lasts as long as the bar is read on the other staves, or its meter when it is alone.
    /// </summary>
    /// <param name="bar">The bar.</param>
    /// <param name="space">The staff space.</param>
    /// <param name="runs">Whether its runs are timed each on its own, not column by column with the other notes.</param>
    /// <returns>Where each staff's longest voice ends: how long the bar is on that staff, 0 for an empty one.</returns>
    public static int[] Place(VectorBar bar, double space, bool runs = false)
    {
        List<VectorEvent> all = [.. bar.Staves.SelectMany(events => events)];
        // What a tuplet's notes leave of a tick goes on to the next, so that seven in the time of four last exactly four.
        var left = new Dictionary<(int, bool?, (int, int)), int>();
        foreach (VectorEvent item in all)
        {
            (int, bool?, (int, int)) voice = (item.Staff, item.StemUp, item.Tuplet);
            int length = item.Grace || item.WholeBar ? 0 : (NoteValue.Dotted(item.Written, item.Dots) * item.Tuplet.Normal) + left.GetValueOrDefault(voice);
            (item.Ticks, left[voice]) = Math.DivRem(length, item.Tuplet.Actual);
            item.Onset = 0;
        }

        List<VectorEvent[]> apart = runs ? Runs(all) : [];
        int read = Sweep(Columns([.. all.Except(apart.SelectMany(run => run.Skip(1)))], space), apart.ToDictionary(run => run[0], run => run.Sum(item => item.Ticks)));
        foreach (VectorEvent[] run in apart)
        {
            for (int index = 1; index < run.Length; index++)
            {
                run[index].Onset = run[index - 1].Onset + run[index - 1].Ticks;
            }
        }

        foreach (VectorEvent rest in all.Where(item => item.WholeBar))
        {
            rest.Ticks = read > 0 ? read : bar.InForce?.Ticks ?? 1920;
        }

        return [.. bar.Staves.Select((events, staff) => Voices(events, staff))];
    }

    /// <summary>The events that start together, column by column from the left; grace notes and whole-bar rests stand apart.</summary>
    private static List<List<VectorEvent>> Columns(List<VectorEvent> all, double space)
    {
        var columns = new List<List<VectorEvent>>();
        foreach (VectorEvent item in all.Where(item => !item.Grace && !item.WholeBar).OrderBy(item => item.Anchor))
        {
            if (columns.Count > 0 && (item.Anchor - columns[^1][0].Anchor < 1.2 * space || Shifted(columns[^1], item, all, space)))
            {
                columns[^1].Add(item);
            }
            else
            {
                columns.Add([item]);
            }
        }

        return columns;
    }

    /// <summary>
    /// The runs of the bar, five like notes or more on one beam in the time of others: inside one no note need start with
    /// another staff's, so it stands in its first note's column and each note starts where the one before ends.
    /// </summary>
    private static List<VectorEvent[]> Runs(List<VectorEvent> all) =>
        [.. all.Where(item => item.Beam >= 0 && item.Tuplet.Actual >= 5).GroupBy(item => item.Beam).Select(beam => beam.OrderBy(item => item.X).ToArray())
            .Where(run => run.Length == run[0].Tuplet.Actual && run.All(item => item.Tuplet == run[0].Tuplet && item.Written == run[0].Written && item.Dots == 0))];

    /// <summary>Gives each column its onset: the next starts when the earliest of the notes still sounding ends.</summary>
    /// <param name="columns">What starts together, left to right.</param>
    /// <param name="runs">The first note of each run, and how long the whole run lasts.</param>
    /// <returns>Where the last note ends.</returns>
    private static int Sweep(List<List<VectorEvent>> columns, Dictionary<VectorEvent, int> runs)
    {
        int time = 0, read = 0;
        var sounding = new List<int>();
        foreach (List<VectorEvent> column in columns)
        {
            foreach (VectorEvent item in column)
            {
                int end = time + runs.GetValueOrDefault(item, item.Ticks);
                item.Onset = time;
                sounding.Add(end);
                read = Math.Max(read, end);
            }

            sounding.RemoveAll(end => end <= time);
            time = sounding.Count > 0 ? sounding.Min() : time;
        }

        return read;
    }

    /// <summary>
    /// Whether a note stands beside another of the same staff only because the two voices would collide: the engraver moves
    /// one voice a notehead aside when its stem points the other way and its heads are not clear of the other's, so the two
    /// start together though their x differ. A column that holds a note of the item's own voice is over, the item being that
    /// voice's next; so is one whose voice has its next note where the item stands. A minim's next never stands so close: a
    /// note beside it with its stem the same way is of a third voice, set aside too. So stand two whole notes a second apart.
    /// </summary>
    private static bool Shifted(List<VectorEvent> column, VectorEvent item, List<VectorEvent> all, double space)
    {
        List<VectorEvent> beside = [.. column.Where(other => other.Staff == item.Staff && (other.StemUp is null) == (item.StemUp is null))];
        return (item.StemUp is null || beside.TrueForAll(other => other.StemUp != item.StemUp || other.Written >= 960))
            && !all.Any(other => other.Staff == item.Staff && !other.Grace && other.StemUp is bool up && up != item.StemUp && Math.Abs(other.Anchor - item.Anchor) < 0.5 * space)
            && beside.Exists(other => item.Anchor - other.Anchor < 2 * space && (other.Beam < 0 || other.Beam != item.Beam) && InTheWay(other, item, space));
    }

    /// <summary>
    /// Whether a note is set aside from another in its column: two whole notes a second apart, two with their stems the same
    /// way, or two voices, the one with its stem up not clear above the other. Voices that cross further apart are told
    /// only beside a crotchet or longer: after a shorter note, one so close may be the next.
    /// </summary>
    private static bool InTheWay(VectorEvent other, VectorEvent item, double space)
    {
        if (item.StemUp is not { } up)
        {
            return item.Heads.Exists(head => other.Heads.Exists(its => Math.Abs(its.Y - head.Y) < 0.7 * space));
        }

        (VectorEvent upper, VectorEvent lower) = up ? (item, other) : (other, item);
        double above = lower.Heads.Min(head => head.Y) - upper.Heads.Max(head => head.Y), below = upper.Heads.Min(head => head.Y) - lower.Heads.Max(head => head.Y);
        return other.StemUp == up || (above < 1.2 * space && (below < 1.2 * space || other.Written >= 480));
    }

    /// <summary>
    /// The voice an event goes on: one ending where it starts with its stem direction, else one ending there with no
    /// direction to keep, else one that ended earlier (a voice resting); -1 for a new voice.
    /// </summary>
    private static int VoiceFor(List<(int End, bool? Up, int Number)> voices, VectorEvent item)
    {
        int found = voices.FindIndex(voice => voice.End == item.Onset && voice.Up == item.StemUp);
        if (found < 0)
        {
            found = voices.FindIndex(voice => voice.End == item.Onset && (voice.Up is null || item.StemUp is null));
        }

        return found >= 0 ? found : voices.FindIndex(voice => voice.End <= item.Onset && (voice.Up == item.StemUp || item.StemUp is null));
    }

    /// <summary>Gives each event of a staff its voice; a grace note joins the voice of the note it leads to.</summary>
    /// <returns>Where the staff's longest voice ends.</returns>
    private static int Voices(List<VectorEvent> events, int staff)
    {
        var voices = new List<(int End, bool? Up, int Number)>();
        foreach (VectorEvent item in events.Where(item => !item.Grace).OrderBy(item => item.Onset).ThenBy(item => item.X))
        {
            int found = VoiceFor(voices, item);
            if (found < 0)
            {
                voices.Add((0, item.StemUp, (staff * 4) + voices.Count + 1));
                found = voices.Count - 1;
            }

            item.Voice = voices[found].Number;
            voices[found] = (item.Onset + item.Ticks, item.StemUp ?? voices[found].Up, voices[found].Number);
        }

        foreach (VectorEvent grace in events.Where(item => item.Grace))
        {
            VectorEvent? next = events.Where(item => !item.Grace && item.X > grace.X).MinBy(item => item.X);
            grace.Onset = next?.Onset ?? voices.Select(voice => voice.End).DefaultIfEmpty(0).Max();
            grace.Voice = next?.Voice ?? (staff * 4) + 1;
        }

        return voices.Select(voice => voice.End).DefaultIfEmpty(0).Max();
    }
}