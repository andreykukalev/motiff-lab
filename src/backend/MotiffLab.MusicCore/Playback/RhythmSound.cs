using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Playback;

/// <summary>
/// The rhythm without pitch (brief 4.4.12; canvas B-41): each hand's rhythm on one sound of its own, so a place is
/// heard and tapped before its notes are played. The sound is the piano's at two fixed pitches, the right hand high and
/// the left low, never a click, which stays the metronome's alone (the stage 3 plan's question 8, its recommendation).
/// Notes of a hand that start together are one stroke; a note with no hand sounds with the right. A stroke lasts as its
/// longest note does, never past the hand's next stroke. Pure: the same notes give the same strokes.
/// </summary>
internal static class RhythmSound
{
    /// <summary>The right hand's pitch, C6.</summary>
    public const int RightPitch = 84;

    /// <summary>The left hand's pitch, C3.</summary>
    public const int LeftPitch = 48;

    /// <summary>The strokes of <paramref name="notes"/> in time order, each a note at its hand's pitch with the hand it had.</summary>
    public static IReadOnlyList<Note> Of(IEnumerable<Note> notes)
    {
        ArgumentNullException.ThrowIfNull(notes);
        var strokes = new List<Note>();
        foreach (IGrouping<bool, Note> hand in notes.GroupBy(static note => note.Hand?.Value == Hand.Left))
        {
            Note[][] onsets = [.. hand
                .GroupBy(static note => note.Span.Onset)
                .OrderBy(static group => group.Key)
                .Select(static group => group.OrderBy(static note => note.Id, StringComparer.Ordinal).ToArray())];
            for (int i = 0; i < onsets.Length; i++)
            {
                Note first = onsets[i][0];
                Tick end = onsets[i].Max(static note => note.Span.End);
                if (i + 1 < onsets.Length && onsets[i + 1][0].Span.Onset < end)
                {
                    end = onsets[i + 1][0].Span.Onset;
                }

                strokes.Add(first with
                {
                    Pitch = new Pitch(hand.Key ? LeftPitch : RightPitch),
                    Span = TickSpan.FromBounds(first.Span.Onset, end),
                    Velocity = onsets[i].Max(static note => note.Velocity),
                });
            }
        }

        return [.. strokes.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber)];
    }
}