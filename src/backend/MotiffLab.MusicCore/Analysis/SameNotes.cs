using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// «Те же ноты» (kit «Полка» O-05; brief 4.7.17): where else in the piece exactly the notes of a place sound, whatever
/// their octave and order, at the same spot of the bar. It counts the notes and names nothing: a place found is only
/// offered, and no chord of it is read from the place asked about. Pure.
/// </summary>
internal static class SameNotes
{
    /// <summary>The notes' names by their pitch class that sound in <paramref name="place"/>, from the lowest up, each once.</summary>
    public static IReadOnlyList<int> Sounding(IReadOnlyList<Note> notes, TickSpan place) =>
        [.. notes.Where(note => note.Span.Overlaps(place)).OrderBy(static note => note.Pitch.MidiNumber).Select(static note => note.Pitch.PitchClass).Distinct()];

    /// <summary>
    /// The other places, in time order, each <paramref name="place"/> moved by whole bars onto bars as long as its own; none
    /// that overlaps the place or one found before it, and none for a place where nothing sounds.
    /// </summary>
    public static IReadOnlyList<TickSpan> Elsewhere(IReadOnlyList<Note> notes, MeterMap meter, TickSpan place, Tick end)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        HashSet<int> sought = [.. Sounding(notes, place)];
        List<TickSpan> found = [];
        if (sought.Count == 0)
        {
            return found;
        }

        int first = meter.BarAt(place.Onset).Number;
        long[] lengths = [.. Enumerable.Range(first, meter.BarAt(new Tick(place.End.Value - 1)).Number - first + 1).Select(number => meter.GetBar(number).Span.Duration)];
        long into = place.Onset.Value - meter.GetBar(first).Span.Onset.Value;
        foreach (Bar bar in meter.BarsBefore(end))
        {
            var other = new TickSpan(new Tick(bar.Span.Onset.Value + into), place.Duration);
            if (other.End <= end && !other.Overlaps(place) && (found.Count == 0 || !other.Overlaps(found[^1]))
                && lengths.Index().All(each => meter.GetBar(bar.Number + each.Index).Span.Duration == each.Item)
                && sought.SetEquals(Sounding(notes, other)))
            {
                found.Add(other);
            }
        }

        return found;
    }
}
