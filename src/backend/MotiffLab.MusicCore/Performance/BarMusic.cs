using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Performance;

/// <summary>The notes that start in a bar, to tell how like another's they are, wherever the two bars stand.</summary>
internal sealed class BarMusic
{
    private const int Pitches = 128;

    /// <summary>Each note once as its place in the bar and its pitch, in order.</summary>
    private readonly long[] _notes;

    /// <summary>The pitches of the notes, in order.</summary>
    private readonly long[] _pitches;

    private BarMusic(long length, IEnumerable<long> notes)
    {
        Length = length;
        _notes = [.. notes.Distinct().Order()];
        _pitches = [.. _notes.Select(static note => note % Pitches).Order()];
    }

    /// <summary>How long the bar is, in ticks.</summary>
    public long Length { get; }

    public static BarMusic[] Of(ImportedPiece piece, IReadOnlyList<Bar> bars)
    {
        Note[] notes = [.. piece.Notes.OrderBy(static note => note.Span.Onset)];
        var music = new BarMusic[bars.Count];
        for (int bar = 0, next = 0; bar < bars.Count; bar++)
        {
            int first = next;
            while (next < notes.Length && notes[next].Span.Onset < bars[bar].Span.End)
            {
                next++;
            }

            long start = bars[bar].Span.Onset.Value;
            music[bar] = new BarMusic(bars[bar].Span.Duration, notes[first..next].Select(note => ((note.Span.Onset.Value - start) * Pitches) + note.Pitch.MidiNumber));
        }

        return music;
    }

    /// <summary>This bar and the next as one.</summary>
    public BarMusic Then(BarMusic next) => new(Length + next.Length, [.. _notes, .. next._notes.Select(note => note + (Length * Pitches))]);

    /// <summary>
    /// How much of the two bars' music is the same, 0 to 1: the notes at the same places, or, a little less sure, the pitches
    /// wherever they stand, as in a bar whose rhythm was read otherwise. Two silent bars are the same.
    /// </summary>
    public double Likeness(BarMusic other)
    {
        double most = Math.Max(_notes.Length, other._notes.Length);
        return most == 0 ? 1 : Math.Max(Shared(_notes, other._notes) / most, (Shared(_pitches, other._pitches) / most) - 0.25);
    }

    private static int Shared(long[] one, long[] other)
    {
        int shared = 0;
        for (int i = 0, j = 0; i < one.Length && j < other.Length;)
        {
            if (one[i] == other[j])
            {
                (shared, i, j) = (shared + 1, i + 1, j + 1);
            }
            else if (one[i] < other[j])
            {
                i++;
            }
            else
            {
                j++;
            }
        }

        return shared;
    }
}