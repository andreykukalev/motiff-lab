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
            : remeasured || SameNotes(written.Music.Notes, music.Notes) ? LaneTime.Beats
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

    /// <summary>The runs of the row's bars where a hand's notes differ in pitch, onset or length, each hand's in order; a note held over a bar line counts in each bar by what sounds of it there.</summary>
    internal static LaneDifference[] Differing(SourceMusic written, SourceMusic music)
    {
        HashSet<Part> bars = InBars(written, music, music.Bars);
        bars.SymmetricExceptWith(InBars(music, written, music.Bars));
        ILookup<Hand, int> changed = bars.ToLookup(static part => part.Hand, static part => part.Bar);
        List<LaneDifference> runs = [];
        foreach (Hand hand in new[] { Hand.Right, Hand.Left })
        {
            foreach (int bar in changed[hand].Distinct().Order())
            {
                TickSpan span = music.Bars[bar].Span;
                if (runs is [.., var last] && last.Hand == hand && last.Span.End == span.Onset)
                {
                    runs[^1] = last with { Span = TickSpan.FromBounds(last.Span.Onset, span.End) };
                }
                else
                {
                    runs.Add(new LaneDifference(hand, span));
                }
            }
        }

        return [.. runs];
    }

    /// <summary>What sounds of a note in the bar of index <paramref name="Bar"/>, held into it from the bar before or struck there.</summary>
    private readonly record struct Part(Hand Hand, int Bar, int Pitch, bool Held, Tick From, Tick To);

    /// <summary>What sounds in each of <paramref name="bars"/> of the notes of <paramref name="one"/> that <paramref name="other"/> has not.</summary>
    private static HashSet<Part> InBars(SourceMusic one, SourceMusic other, IReadOnlyList<AssemblyBar> bars)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(one.Notes);
        HashSet<(TickSpan, int)> same = Played(other.Notes);
        List<long> onsets = [.. bars.Select(static bar => bar.Span.Onset.Value)];
        HashSet<Part> parts = [];
        foreach (Note note in one.Notes.Where(note => !same.Contains((note.Span, note.Pitch.MidiNumber))))
        {
            int at = onsets.BinarySearch(note.Span.Onset.Value);
            for (int bar = Math.Max(0, at < 0 ? ~at - 1 : at); bar < bars.Count && (bars[bar].Span.Onset < note.Span.End || bars[bar].Span.Contains(note.Span.Onset)); bar++)
            {
                TickSpan span = bars[bar].Span;
                bool held = note.Span.Onset < span.Onset;
                parts.Add(new Part(hands[note.Id], bar, note.Pitch.MidiNumber, held, held ? span.Onset : note.Span.Onset, note.Span.End < span.End ? note.Span.End : span.End));
            }
        }

        return parts;
    }

    /// <summary>Whether the same notes are played at the same time: pitch, onset and length.</summary>
    internal static bool SameNotes(IEnumerable<Note> one, IEnumerable<Note> other) => Played(one).SetEquals(Played(other));

    private static HashSet<(TickSpan, int)> Played(IEnumerable<Note> notes) => [.. notes.Select(static note => (note.Span, note.Pitch.MidiNumber))];
}