using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The musician's own chords laid over those the app finds (decision record 0046): on their places theirs alone, elsewhere
/// the found ones as they were, so a chain, a return or a step read from the chords stands on theirs. Pure.
/// </summary>
internal static class OwnChords
{
    /// <summary>How sure a chord the musician set is: a fact.</summary>
    private const int Certain = 100;

    /// <summary>The chords found in <paramref name="within"/> with the musician's of it over them, in time order; <paramref name="notes"/> give a place its bass.</summary>
    public static IReadOnlyList<ChordSpan> Over(this OwnReading own, IReadOnlyList<ChordSpan> found, IReadOnlyList<Note> notes, TickSpan within)
    {
        OwnChord[] here = [.. own.Chords.Where(chord => chord.Span.Overlaps(within)).Select(chord => chord.On(TickSpan.FromBounds(
            new Tick(Math.Max(chord.Span.Onset.Value, within.Onset.Value)), new Tick(Math.Min(chord.Span.End.Value, within.End.Value)))))];
        if (here.Length == 0)
        {
            return found;
        }

        IEnumerable<ChordSpan> left = found.SelectMany(chord => here.Aggregate((IEnumerable<TickSpan>)[chord.Span], static (spans, own) => spans.SelectMany(span => OwnPlaces.Outside(span, own.Span)))
            .Select(span => span == chord.Span ? chord : chord with { Span = span, NoteIds = Starting(notes, span) }));
        return [.. left.Concat(here.Select(chord => new ChordSpan(chord.Span, chord.Chord, Bass(chord, notes), Certain, [], Starting(notes, chord.Span)) { Own = chord }))
            .OrderBy(static chord => chord.Span.Onset)];
    }

    /// <summary>The lowest note sounding where the chord starts, or its root where none does.</summary>
    private static Pitch Bass(OwnChord chord, IReadOnlyList<Note> notes) =>
        notes.Where(note => note.Span.Onset <= chord.Span.Onset && note.Span.End > chord.Span.Onset).MinBy(static note => note.Pitch.MidiNumber)?.Pitch
            ?? new Pitch(48 + chord.Chord.Root);

    private static string[] Starting(IReadOnlyList<Note> notes, TickSpan span) =>
        [.. notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)
            .OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal).Select(static note => note.Id)];
}