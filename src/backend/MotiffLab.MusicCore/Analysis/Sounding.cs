using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What sounds in a stretch of a piece, asked many times over: all the notes, and those that are not the melody's.</summary>
internal sealed class Sounding
{
    private readonly Note[] _notes;
    private readonly Note[] _accompaniment;
    private readonly long _longest;

    /// <param name="notes">The notes of the piece.</param>
    /// <param name="melody">The melody's notes among them.</param>
    public Sounding(IReadOnlyList<Note> notes, IReadOnlyList<Note> melody)
    {
        var line = melody.Select(static note => note.Id).ToHashSet(StringComparer.Ordinal);
        _notes = [.. notes.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)];
        _accompaniment = [.. _notes.Where(note => !line.Contains(note.Id))];
        _longest = _notes.Length == 0 ? 0 : _notes.Max(static note => note.Span.Duration);
        End = _notes.Length == 0 ? 0 : _notes.Max(static note => note.Span.End.Value);
    }

    /// <summary>The tick the last note ends at.</summary>
    public long End { get; }

    /// <summary>Whether anything but the melody ever sounds.</summary>
    public bool HasAccompaniment => _accompaniment.Length > 0;

    /// <summary>
    /// The notes sounding anywhere from <paramref name="from"/> to <paramref name="to"/>, by where they start, then by pitch.
    /// Only a note that starts within the longest note's length before the stretch can still sound in it.
    /// </summary>
    public Note[] In(long from, long to) => [.. Starting(_notes, from - _longest, to).Where(note => note.Span.End.Value > from)];

    /// <summary>Whether a note that is not the melody's starts from <paramref name="from"/> to <paramref name="to"/>.</summary>
    public bool Enters(long from, long to) => Starting(_accompaniment, from, to).Any();

    private static IEnumerable<Note> Starting(Note[] notes, long from, long to) =>
        notes.Skip(FirstFrom(notes, from)).TakeWhile(note => note.Span.Onset.Value < to);

    /// <summary>The index of the first note starting at or after <paramref name="at"/>.</summary>
    private static int FirstFrom(Note[] notes, long at)
    {
        int low = 0;
        int high = notes.Length;
        while (low < high)
        {
            int middle = (low + high) / 2;
            (low, high) = notes[middle].Span.Onset.Value < at ? (middle + 1, high) : (low, middle);
        }

        return low;
    }
}