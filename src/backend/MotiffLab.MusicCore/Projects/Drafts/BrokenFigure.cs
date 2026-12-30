using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// A broken chord a hand plays through a bar or through each half of it (an Alberti bass, an arpeggio), read only where it is
/// clear: single even notes faster than a quarter, one after another by leaps, that make one chord. Anything else is not a
/// figure: a try leaves it as written rather than guess.
/// </summary>
internal static class BrokenFigure
{
    /// <summary>The fewest notes that make a chord one after another.</summary>
    private const int FewestNotes = 3;

    /// <summary>The smallest leap between a chord's neighbouring notes; a step is a line's, not a chord's.</summary>
    private const int SmallestLeap = 3;

    /// <summary>The chords a figure may be; the others have no root sure enough to stand alone for them.</summary>
    private static readonly ChordQuality[] s_qualities = [ChordQuality.Major, ChordQuality.Minor, ChordQuality.Dominant7, ChordQuality.Major7, ChordQuality.Minor7];

    /// <summary>The roots of the chords the hand's notes struck in <paramref name="bar"/> break, each to hold from its first note to the end of the bar or of its half; none where the bar is no clear figure.</summary>
    /// <param name="notes">Every note the hand strikes in the bar, in order.</param>
    /// <param name="others">What the other hand strikes there: it settles the chord where this one breaks only two of its tones.</param>
    public static IReadOnlyList<Note> Roots(Note[] notes, IReadOnlyList<Note> others, TickSpan bar)
    {
        if (notes.Length < FewestNotes || notes[^1].Span.End > bar.End)
        {
            return [];
        }

        var middle = new Tick(bar.Onset.Value + (bar.Duration / 2));
        Note[] first = [.. notes.Where(note => note.Span.Onset < middle)], second = [.. notes.Skip(first.Length)];
        int? whole = RootOf(notes, others);
        (int?, int?) halves = second.Length > 0 && second[0].Span.Onset == middle && first.All(note => note.Span.End <= middle)
            ? (RootOf(first, [.. others.Where(note => note.Span.Onset < middle)]), RootOf(second, [.. others.Where(note => note.Span.Onset >= middle)]))
            : (null, null);
        return (whole, halves) switch
        {
            (_, ({ } one, { } other)) when one == other => [Held(notes, one, bar.End)],
            (null, ({ } one, { } other)) => [Held(first, one, middle), Held(second, other, bar.End)],

            // Two chords by halves and a seventh as a whole (C then E minor, or C major 7): not sure, so no figure.
            (_, ({ }, { })) => [],
            ({ } one, _) => [Held(notes, one, bar.End)],
            _ => [],
        };
    }

    private static Note Held(Note[] notes, int root, Tick end) => notes[0] with
    {
        Id = $"{notes[0].Id}~b",
        Pitch = new Pitch(BassPattern.Place(root, notes.Min(static note => note.Pitch.MidiNumber))),
        Span = TickSpan.FromBounds(notes[0].Span.Onset, end),
        Source = null,
        Attribution = Attribution.UserEdited,
    };

    private static int? RootOf(Note[] notes, IReadOnlyList<Note> others)
    {
        if (notes.Length < FewestNotes)
        {
            return null;
        }

        long step = notes[1].Span.Onset.Value - notes[0].Span.Onset.Value;
        bool even = step is > 0 and < CanonicalTime.TicksPerQuarter && notes.Zip(notes.Skip(1)).All(pair =>
            pair.Second.Span.Onset.Value - pair.First.Span.Onset.Value == step
            && pair.First.Span.End <= pair.Second.Span.Onset
            && Math.Abs(pair.Second.Pitch.MidiNumber - pair.First.Pitch.MidiNumber) >= SmallestLeap);
        if (!even)
        {
            return null;
        }

        HashSet<int> sounding = [.. notes.Select(static note => note.Pitch.PitchClass)];
        int lowest = notes.Min(static note => note.Pitch.MidiNumber) % 12;
        int[] roots = [.. sounding.Where(root => sounding.SetEquals([root, (root + 7) % 12]) || s_qualities.Any(quality =>
            new ChordLabel(root, quality) is var chord && sounding.SetEquals(chord.PitchClasses) && (!chord.IsSeventh || root == lowest)))];
        return roots is [var only] ? only : ThirdOf(sounding, lowest, others) ? lowest : null;
    }

    /// <summary>
    /// Whether two tones a third apart are a chord on the lower one: only where the other hand has its fifth, and not the
    /// note that would make them the upper tones of another chord (C and E with G, not with A).
    /// </summary>
    private static bool ThirdOf(HashSet<int> sounding, int lowest, IReadOnlyList<Note> others)
    {
        int third = sounding.FirstOrDefault(tone => tone != lowest, lowest);
        int size = (third - lowest + 12) % 12;
        HashSet<int> above = [.. others.Select(static note => note.Pitch.PitchClass)];
        return sounding.Count == 2 && size is (3 or 4) && above.Contains((lowest + 7) % 12) && !above.Contains((third + 5) % 12);
    }
}