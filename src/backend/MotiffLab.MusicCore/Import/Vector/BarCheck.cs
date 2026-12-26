namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// Times the bars of a page and checks that each adds up: every staff with notes lasts as long as the others, and as long
/// as the meter asks. A bar may be short when it is the piece's pickup or the bar that completes it; a bar every staff
/// reads alike but at another length than its meter is a bar the notation program was told to make longer or shorter, and
/// is kept as printed.
/// </summary>
internal static class BarCheck
{
    /// <summary>Times the bars and marks as doubtful those that do not last as their meter asks or may have lost notes.</summary>
    /// <returns>How many bars do not add up.</returns>
    public static int Check(List<VectorBar> bars, List<string> issues, ReadingState state, double space)
    {
        int wrong = 0;
        for (int index = 0; index < bars.Count; index++, state.Bars++)
        {
            VectorBar bar = bars[index];
            int wanted = bar.InForce?.Ticks ?? 1920;
            // Asked before its other half is put in: that one's notes stand on another line.
            bool small = bar.HasSmallNotesOfTheirOwn;
            // A bar joined of two halves is timed: by where its notes stand it could not be timed again.
            (int[] ends, string? retimed) = TornBars.Joined(bars, index, space, wanted) is { } joined ? (joined, null) : Time(bar, space, wanted, state);
            if (retimed is not null)
            {
                bar.Doubtful |= retimed.EndsWith('?');
                issues.Add($"bar {index + 1}: {retimed}");
            }

            if (Judge(bar, ends, wanted, state) is { } issue)
            {
                bool counts = !issue.StartsWith('~');
                wrong += counts ? 1 : 0;
                bar.Doubtful = true;
                issues.Add($"bar {index + 1} {issue.TrimStart('~')}");
            }

            if (small)
            {
                bar.Doubtful = true;
                issues.Add($"bar {index + 1} has small notes that may not be grace notes");
            }
        }

        return wrong;
    }

    /// <summary>Times a bar, and once more where it does not add up as printed: where its staves end, and what was read into it, null for nothing; a guess ends with "?".</summary>
    private static (int[] Ends, string? Retimed) Time(VectorBar bar, double space, int wanted, ReadingState state)
    {
        int[] ends = BarTiming.Place(bar, space);
        bool alike = Agree(ends, out int read), off = !alike || (read != wanted && !IsPart(read, wanted, state)) || bar.Staves.Any(RunsIntoNext);
        if (off && RunsApart(bar, space, wanted, [(1, 1)]) is { } apart)
        {
            return (apart, "its runs were timed on their own");
        }

        if (off && BrevesAsRests(bar, space, wanted))
        {
            return (BarTiming.Place(bar, space), "a double whole note longer than the bar was read as a half rest?");
        }

        if ((!alike || read > wanted) && UnmarkedTriplets(bar, space, wanted))
        {
            return (BarTiming.Place(bar, space), "groups of three with no number were read as triplets");
        }

        return off && RunsApart(bar, space, wanted, [(1, 2), (2, 1)]) is { } other
            ? (other, $"its runs were timed on their own, in half or twice the time their number usually takes{(bar.Staves.Any(HasOtherGroups) ? "?" : "")}")
            : (ends, bar.Staves.Any(RunsIntoNext) ? "a run lasts into the notes after it?" : null);
    }

    /// <summary>Whether a run of a staff still sounds when a further note of its voice starts, its stem the same way: it was timed too slow.</summary>
    private static bool RunsIntoNext(List<VectorEvent> events) => events.Where(item => item.Tuplet.Actual >= 5 && !item.Grace).Any(item => events.Exists(next =>
        !next.Grace && next.StemUp is not null && next.StemUp == item.StemUp && next.X > item.X && next.Onset < item.Onset + item.Ticks));

    /// <summary>Whether a staff has beside a run other beamed notes, which may be a run printed without its number: the bar may add up by that too.</summary>
    private static bool HasOtherGroups(List<VectorEvent> events) =>
        events.Exists(item => item.Tuplet.Actual >= 5) && events.Exists(item => item.Beam >= 0 && !item.Grace && item.Tuplet == (1, 1));

    /// <summary>Whether a short bar is the piece's pickup, or completes it: one whose runs were mistimed ends off the semiquavers.</summary>
    private static bool IsPart(int read, int wanted, ReadingState state) =>
        read < wanted && read % 120 == 0 && (state.Bars == 0 || read + (state.Pickup ?? 0) == wanted);

    /// <summary>What is wrong with a timed bar, null for nothing; a note that does not count as wrong starts with "~".</summary>
    private static string? Judge(VectorBar bar, int[] ends, int wanted, ReadingState state)
    {
        if (!Agree(ends, out int length))
        {
            return $"has staves lasting {string.Join(", ", ends)} ticks, not alike";
        }

        if (length < wanted && state.Bars == 0)
        {
            state.Pickup = length;
            return Silent(bar);
        }

        if (length == wanted || length + (state.Pickup ?? 0) == wanted)
        {
            return Silent(bar);
        }

        // Every staff alike at a whole number of beats: a bar made longer or shorter on purpose.
        bool alike = ends.Count(end => end > 0) > 1 && length % (1920 / (bar.InForce?.BeatType ?? 4)) == 0;
        return alike
            ? $"~is printed {length} ticks long, every staff alike, where its meter needs {wanted}"
            : $"adds up to {length} ticks where its meter needs {wanted}";
    }

    /// <summary>What to say of a bar that adds up though a staff of it has neither a note nor a rest for a while; null for none such.</summary>
    private static string? Silent(VectorBar bar) =>
        bar.Staves.Any(IsBroken) && !CrossesStaves(bar) ? "~adds up, but a staff has neither a note nor a rest for a while" : null;

    /// <summary>
    /// Whether a staff is silent for a part of the bar with no rest printed: a note there may have been read too early or too
    /// short. One left blank all along is so printed: its music is on the other staff, as in the bars before the end of op. 18.
    /// </summary>
    private static bool IsBroken(List<VectorEvent> events)
    {
        int end = 0;
        foreach (VectorEvent item in events.Where(item => !item.Grace).OrderBy(item => item.Onset))
        {
            if (item.Onset > end)
            {
                return true;
            }

            end = Math.Max(end, item.Onset + item.Ticks);
        }

        return false;
    }

    /// <summary>Whether a beam of the bar has notes on two staves: such a voice leaves the one staff silent while it is on the other.</summary>
    private static bool CrossesStaves(VectorBar bar) => bar.Staves.SelectMany(events => events).Where(item => item.Beam >= 0)
        .GroupBy(item => item.Beam).Any(beam => beam.Any(item => item.Staff != beam.First().Staff));

    /// <summary>Whether every staff with notes lasts as long; the length they share.</summary>
    public static bool Agree(int[] ends, out int length)
    {
        int[] read = [.. ends.Where(end => end > 0)];
        length = read.Length > 0 ? read[0] : 0;
        return read.All(end => end == read[0]);
    }

    /// <summary>
    /// Reads a bar again with each run timed on its own, where its notes stand too close to the other staff's to tell which
    /// start together, in the time its number usually takes times one of the shares: an engraver may write a run of
    /// thirteen in the time of four as quavers, not semiquavers. Kept only when the bar then adds up on every staff, and
    /// another time than the usual only when a staff with notes and no run tells the bar's length.
    /// </summary>
    /// <returns>Where the staves end, null when the bar does not add up so either.</returns>
    private static int[]? RunsApart(VectorBar bar, double space, int wanted, (int Times, int Over)[] shares)
    {
        List<(VectorEvent Item, (int Actual, int Normal) Usual)> runs = [.. bar.Staves.SelectMany(events => events)
            .Where(item => item.Tuplet.Actual >= 5).Select(item => (item, item.Tuplet))];
        foreach ((int times, int over) in runs.Count == 0 ? [] : shares)
        {
            runs.ForEach(run => run.Item.Tuplet = (run.Usual.Actual, run.Usual.Normal * times / over));
            int[] ends = BarTiming.Place(bar, space, runs: true);
            if (Agree(ends, out int length) && length == wanted && !bar.Staves.Any(RunsIntoNext) && (times == over || bar.Staves.Any(IsWithoutRuns)))
            {
                return ends;
            }
        }

        runs.ForEach(run => run.Item.Tuplet = run.Usual);
        BarTiming.Place(bar, space);
        return null;
    }

    private static bool IsWithoutRuns(List<VectorEvent> events) => events.Exists(item => !item.Rest && !item.Grace) && events.TrueForAll(item => item.Tuplet.Actual < 5);

    /// <summary>
    /// Reads a bar again with each double whole note of a meter shorter than one as a half rest: a font of Sibelius has that sign
    /// where the notes ask for the rest, as before the pickup of the waltz op. 69 no. 1. Kept only when the bar then adds up.
    /// </summary>
    private static bool BrevesAsRests(VectorBar bar, double space, int wanted)
    {
        List<VectorEvent>[] printed = [.. bar.Staves.Select(static events => events.ToList())];
        if (wanted >= MusicGlyph.NoteheadDoubleWhole.HeadTicks() || !printed.Any(static events => events.Exists(IsBreve)))
        {
            return false;
        }

        Write(events => events.Select(static item => IsBreve(item)
            ? new VectorEvent { X = item.X, Staff = item.Staff, Rest = true, Glyph = MusicGlyph.RestHalf, Anchor = item.X, Right = item.Right, RestY = item.Heads[0].Y, Heads = item.Heads, Fermatas = item.Fermatas }
            : item));
        if (Agree(BarTiming.Place(bar, space), out int length) && length == wanted)
        {
            for (int mark = 0; mark < bar.Tempos.Count; mark++)
            {
                (VectorEvent at, PrintedTempo tempo) = bar.Tempos[mark];
                bar.Tempos[mark] = (bar.Staves[at.Staff][printed[at.Staff].IndexOf(at)], tempo);
            }

            return true;
        }

        Write(static events => events);
        BarTiming.Place(bar, space);
        return false;

        static bool IsBreve(VectorEvent item) => item.Glyph == MusicGlyph.NoteheadDoubleWhole;

        void Write(Func<List<VectorEvent>, IEnumerable<VectorEvent>> read)
        {
            for (int staff = 0; staff < printed.Length; staff++)
            {
                bar.Staves[staff].Clear();
                bar.Staves[staff].AddRange(read(printed[staff]));
            }
        }
    }

    /// <summary>
    /// Reads a bar again with its beamed groups of three or six like notes as triplets, as a piece goes on writing triplets
    /// without their number once the first are marked. Kept only when the staves then agree with each other and with the meter
    /// or each other.
    /// </summary>
    private static bool UnmarkedTriplets(VectorBar bar, double space, int wanted)
    {
        List<VectorEvent> changed = Tuplets.Unmarked(bar.Staves.SelectMany(events => events));
        if (changed.Count == 0)
        {
            return false;
        }

        changed.ForEach(item => item.Tuplet = (3, 2));
        int[] ends = BarTiming.Place(bar, space);
        if (Agree(ends, out int length) && (length == wanted || ends.Count(end => end > 0) > 1))
        {
            return true;
        }

        changed.ForEach(item => item.Tuplet = (1, 1));
        BarTiming.Place(bar, space);
        return false;
    }
}