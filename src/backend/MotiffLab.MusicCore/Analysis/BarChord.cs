using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The one rule of a bar's chord: the one that sounds longest in it, for the map's harmony lane and the hands' figures. An
/// open fifth (the chord's root and fifth alone, so nothing in it tells major from minor) is named by the third its own
/// bar brings: Für Elise's bar 9 is A and E, then a C, so Am. The bar must bring the third the finder read and not the
/// other one; with neither (bar 8) or both the chord stays unsure. It changes how sure a chord is, never which it is. Pure.
/// </summary>
internal static class BarChord
{
    private const int Minor = 3;
    private const int Major = 4;
    private const int Fifth = 7;

    /// <summary>The chord of <paramref name="bar"/> among <paramref name="chords"/> (in time order), the first on a tie; null where none sounds there.</summary>
    /// <param name="notes">The notes the chords were read from.</param>
    public static ChordSpan? Of(IReadOnlyList<ChordSpan> chords, IReadOnlyList<Note> notes, TickSpan bar)
    {
        ChordSpan? best = null;
        long longest = 0;
        foreach (ChordSpan chord in chords.TakeWhile(chord => chord.Span.Onset < bar.End))
        {
            long overlap = Math.Min(chord.Span.End.Value, bar.End.Value) - Math.Max(chord.Span.Onset.Value, bar.Onset.Value);
            if (overlap > longest)
            {
                (best, longest) = (chord, overlap);
            }
        }

        return best is { Confidence: < HarmonyAnalyzer.ClearConfidence } unsure && IsNamedBy(unsure, notes, bar)
            ? unsure with { Confidence = HarmonyAnalyzer.ClearConfidence, Alternatives = [.. unsure.Alternatives.Where(other => other.Root != unsure.Chord.Root)] }
            : best;
    }

    private static bool IsNamedBy(ChordSpan chord, IReadOnlyList<Note> notes, TickSpan bar)
    {
        if (chord.Chord.Quality is not (ChordQuality.Major or ChordQuality.Minor))
        {
            return false;
        }

        (int read, int other) = chord.Chord.Quality == ChordQuality.Minor ? (Minor, Major) : (Major, Minor);
        Note[] inBar = [.. notes.Where(note => note.Span.Onset < bar.End && note.Span.End > bar.Onset)];
        HashSet<int> own = Above(chord.Chord.Root, inBar.Where(note => note.Span.Onset < chord.Span.End && note.Span.End > chord.Span.Onset));
        HashSet<int> all = Above(chord.Chord.Root, inBar);
        return own.SetEquals([0, Fifth]) && all.Contains(read) && !all.Contains(other);
    }

    /// <summary>The semitones above <paramref name="root"/> the notes sound at, each once.</summary>
    private static HashSet<int> Above(int root, IEnumerable<Note> notes) => [.. notes.Select(note => (note.Pitch.PitchClass - root + 12) % 12)];
}