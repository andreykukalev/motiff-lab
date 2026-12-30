using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>How a row's time stands under the written one's (instruction of 29 December, part 3, «Как выравнивать»).</summary>
internal enum LaneTime
{
    /// <summary>The same bars: bar under bar.</summary>
    Same,

    /// <summary>The same time in other bars: notes under notes, only the bar lines are its own.</summary>
    Beats,

    /// <summary>An accompaniment: its bar under the written bar of the same number, however long each is.</summary>
    Bars,

    /// <summary>Nothing corresponds: the row goes at its own pace and ends sooner or later.</summary>
    Own,
}

/// <summary>A bar of a row, in its own ticks, and where its ends stand in the written row's; null where nothing corresponds.</summary>
internal sealed record LaneBar(int Number, AssemblyBar Bar, Tick? At, Tick? AtEnd);

/// <summary>A run of a row's bars, in its ticks, where one hand's notes are not those written: the blue frame.</summary>
internal sealed record LaneDifference(Hand Hand, TickSpan Span);

/// <summary>
/// A row of the draft's sheet lined up with the written one: the app states only what it knows corresponds (the bars are the
/// same, the meter was changed over the same notes, an accompaniment was built bar for bar) and never guesses. Widths are
/// the page's: here is only what stands under what.
/// </summary>
internal sealed record TryLane(LaneTime Time, IReadOnlyList<LaneBar> Bars, IReadOnlyList<LaneDifference> Differences)
{
    /// <summary>The param in the provenance of an accompaniment built over the place's chords, one bar of its pattern a bar of the place: the pattern's name.</summary>
    public const string AccompanimentParam = "accompaniment";

    /// <summary>The written row itself, its bars numbered as in the piece.</summary>
    public static TryLane OfWritten(DraftVariant written) => new(LaneTime.Same, Lined(LaneTime.Same, written, written.Music), []);

    /// <summary>The row <paramref name="music"/> of the place of <paramref name="written"/>.</summary>
    /// <param name="accompaniment">Whether it was built bar for bar over the place's chords (<see cref="AccompanimentParam"/>).</param>
    /// <param name="remeasured">Whether it is a try in another meter of a row with the written bars.</param>
    public static TryLane Of(DraftVariant written, SourceMusic music, bool accompaniment, bool remeasured)
    {
        LaneTime time = accompaniment ? LaneTime.Bars
            : TryFit.SameBars(written.Music, music) ? LaneTime.Same
            : remeasured || SameNotes(written.Music, music) ? LaneTime.Beats
            : LaneTime.Own;
        return new TryLane(time, Lined(time, written, music), time is LaneTime.Same or LaneTime.Beats ? Differing(written.Music, music) : []);
    }

    private static LaneBar[] Lined(LaneTime time, DraftVariant written, SourceMusic music) => [.. music.Bars.Select((bar, index) =>
    {
        (Tick? at, Tick? atEnd) = time switch
        {
            LaneTime.Same or LaneTime.Beats => (bar.Span.Onset, bar.Span.End),
            LaneTime.Bars when index < written.Music.Bars.Count => (written.Music.Bars[index].Span.Onset, written.Music.Bars[index].Span.End),
            _ => ((Tick?)null, (Tick?)null),
        };
        int number = time is LaneTime.Same or LaneTime.Bars && written.From.Bars is var (first, _) ? first + index : music.NumberOf(index);
        return new LaneBar(number, bar, at, atEnd);
    })];

    /// <summary>The runs of the row's bars where a hand's notes differ in pitch, onset or length, each hand's in order.</summary>
    private static LaneDifference[] Differing(SourceMusic written, SourceMusic music)
    {
        HashSet<(Hand, TickSpan, int)> was = Played(written);
        HashSet<(Hand, TickSpan, int)> now = Played(music);
        ILookup<Hand, long> changed = was.Except(now).Concat(now.Except(was)).ToLookup(static note => note.Item1, static note => note.Item2.Onset.Value);
        List<LaneDifference> runs = [];
        foreach (Hand hand in new[] { Hand.Right, Hand.Left })
        {
            int first = -1;
            for (int index = 0; index <= music.Bars.Count; index++)
            {
                bool differs = index < music.Bars.Count && changed[hand].Any(onset => music.Bars[index].Span.Contains(new Tick(onset)));
                if (differs && first < 0)
                {
                    first = index;
                }
                else if (!differs && first >= 0)
                {
                    runs.Add(new LaneDifference(hand, TickSpan.FromBounds(music.Bars[first].Span.Onset, music.Bars[index - 1].Span.End)));
                    first = -1;
                }
            }
        }

        return [.. runs];
    }

    /// <summary>Whether two rows have the same notes at the same time: pitch, onset and length.</summary>
    private static bool SameNotes(SourceMusic one, SourceMusic other) =>
        one.Notes.Select(static note => (note.Span, note.Pitch.MidiNumber)).ToHashSet().SetEquals(other.Notes.Select(static note => (note.Span, note.Pitch.MidiNumber)));

    private static HashSet<(Hand, TickSpan, int)> Played(SourceMusic music)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(music.Notes);
        return [.. music.Notes.Select(note => (hands[note.Id], note.Span, note.Pitch.MidiNumber))];
    }
}