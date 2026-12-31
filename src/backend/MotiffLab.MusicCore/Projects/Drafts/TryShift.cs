using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// «Вступить раньше» and «Вступить позже»: the right hand an eighth sooner or later against the left, or all the notes where
/// one hand plays. The place keeps its length and bars, so the try still fits: a note across an edge is cut there, and one
/// wholly past it sounds at the other end, where a place played round and round has it.
/// </summary>
internal static class TryShift
{
    public const long Eighth = CanonicalTime.TicksPerQuarter / 2;

    public static IReadOnlyList<Note> Of(SourceMusic music, bool earlier)
    {
        HashSet<string> moving = Moving(music.Notes);
        long end = music.End.Value, by = earlier ? -Eighth : Eighth;
        return [.. music.Notes.Select(note => moving.Contains(note.Id) ? note with { Span = Shifted(note.Span, by, end), Attribution = Attribution.UserEdited } : note)];
    }

    /// <summary>The ids of the notes that move: the right hand's, or every one where a hand plays alone.</summary>
    public static HashSet<string> Moving(IReadOnlyList<Note> notes)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(notes);
        bool both = hands.ContainsValue(Hand.Right) && hands.ContainsValue(Hand.Left);
        return [.. notes.Select(static note => note.Id).Where(id => !both || hands[id] == Hand.Right)];
    }

    private static TickSpan Shifted(TickSpan span, long by, long end)
    {
        (long onset, long until) = (span.Onset.Value + by, Math.Min(span.End.Value, end) + by);
        (onset, until) = until <= 0 ? (onset + end, until + end) : onset >= end ? (onset - end, until - end) : (onset, until);
        return TickSpan.FromBounds(new Tick(Math.Max(0, onset)), new Tick(Math.Min(end, until)));
    }
}
