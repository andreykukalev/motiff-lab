using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>«Только ритм» (canvas B-46, B-47): each hand's rhythm on one pitch, the outer note it starts with, one note a stroke, held no further than the next.</summary>
internal static class TryRhythmOnly
{
    /// <exception cref="InvalidOperationException">Each hand is on one pitch already, its message the musician's.</exception>
    public static IReadOnlyList<Note> Of(IReadOnlyList<Note> notes, Words words)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(notes);
        Note[] only = [.. notes.GroupBy(note => hands[note.Id]).SelectMany(static hand => OnOnePitch(hand, hand.Key))];
        return TryLane.SameNotes(notes, only)
            ? throw TryMusic.Refused(TryLabels.RhythmOnly(words), words.T("each hand is on one pitch already", "у каждой руки здесь и так одна высота"), words)
            : only;
    }

    private static IEnumerable<Note> OnOnePitch(IEnumerable<Note> notes, Hand hand)
    {
        Note[][] struck = TryPairs.Struck(notes);
        Pitch pitch = Outer(struck[0], hand).Pitch;
        for (int index = 0; index < struck.Length; index++)
        {
            Tick end = struck[index].Max(static note => note.Span.End);
            end = index + 1 < struck.Length && struck[index + 1][0].Span.Onset < end ? struck[index + 1][0].Span.Onset : end;
            yield return Outer(struck[index], hand) with { Pitch = pitch, Span = TickSpan.FromBounds(struck[index][0].Span.Onset, end), Attribution = Attribution.UserEdited };
        }
    }

    private static Note Outer(Note[] struck, Hand hand) =>
        hand == Hand.Right ? struck.MaxBy(static note => note.Pitch.MidiNumber)! : struck.MinBy(static note => note.Pitch.MidiNumber)!;
}
