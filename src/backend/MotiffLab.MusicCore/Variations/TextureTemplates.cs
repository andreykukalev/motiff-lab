using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Variations.OperationTemplates;

namespace MotiffLab.MusicCore.Variations;

/// <summary>The opening sentences of the steps that change the accompaniment, the bass, the voicing, the number of notes and the harmony (<see cref="OperationTemplates"/>).</summary>
internal static class TextureTemplates
{
    /// <summary>
    /// "In bars 2–3 the accompaniment keeps its pitches and plays them in a new rhythm or order; the
    /// melody is unchanged.", when the melody is note for note the same and every bar's accompaniment
    /// sounds the same pitches as before, at other times.
    /// </summary>
    internal static string? Repatterned(MotifTexture before, MotifTexture after, MeterMap meter, Words w)
    {
        if (!MelodyHeld(before, after))
        {
            return null;
        }

        HashSet<string> melody = after.Melody.Select(static note => note.Id).ToHashSet(StringComparer.Ordinal);
        Dictionary<int, int[]> Pitches(MotifTexture texture) => texture.Notes
            .Where(note => !melody.Contains(note.Id))
            .GroupBy(note => meter.BarAt(note.Span.Onset).Number)
            .ToDictionary(static bar => bar.Key, static bar => bar.Select(static note => note.Pitch.MidiNumber).Distinct().Order().ToArray());
        Dictionary<int, int[]> was = Pitches(before);
        Dictionary<int, int[]> now = Pitches(after);
        bool samePitches = was.Count > 0 && was.Keys.Order().SequenceEqual(now.Keys.Order()) && was.All(bar => bar.Value.SequenceEqual(now[bar.Key]));
        bool moved = !before.Notes.Where(note => !melody.Contains(note.Id)).Select(Shape).Order()
            .SequenceEqual(after.Notes.Where(note => !melody.Contains(note.Id)).Select(Shape).Order());
        if (!samePitches || !moved)
        {
            return null;
        }

        int first = was.Keys.Min();
        int last = was.Keys.Max();
        return w.Say("variations.texture.theAccompanimentKeepsItsPitches", ("inBars", Words.Capitalize(w.InBars(first, last))));
    }

    /// <summary>
    /// V12: "The bass line changes from A E A to A A E E; the melody and the notes over the bass are unchanged.",
    /// or "The bass now holds A as a pedal, struck once in each of bars 1–4; …", when only the bass changed.
    /// </summary>
    internal static string? Rebassed(MotifTexture before, MotifTexture after, MeterMap meter, MusicalKey? key, Words w)
    {
        if (!MelodyHeld(before, after))
        {
            return null;
        }

        static Note[] Line(MotifTexture texture) => [.. texture.Bass.Where(note => !texture.Melody.Contains(note))];
        static Note[] Upper(MotifTexture texture) => [.. texture.Notes.Where(note => !texture.Bass.Contains(note) || texture.Melody.Contains(note))];
        Note[] was = Line(before);
        Note[] now = Line(after);
        if (now.Length == 0 || !Upper(before).Select(Shape).Order().SequenceEqual(Upper(after).Select(Shape).Order()) || was.Select(Shape).SequenceEqual(now.Select(Shape)))
        {
            return null;
        }

        MusicalKey spelling = key ?? MusicalKey.CMajor;
        string Names(Note[] line) => string.Join(" ", line.Take(HarmonyAnalyzer.MaxNamedBassNotes).Select(note => spelling.Spell(note.Pitch.MidiNumber, w))) + (line.Length > HarmonyAnalyzer.MaxNamedBassNotes ? " …" : "");
        string unchanged = w.Say("variations.texture.theMelodyAndTheNotes");
        if (now.All(note => note.Pitch == now[0].Pitch))
        {
            int[] bars = [.. now.Select(note => meter.BarAt(note.Span.Onset).Number)];
            string pitch = spelling.Spell(now[0].Pitch.MidiNumber, w);
            if (bars.Distinct().Count() == bars.Length && bars.Length > 1 && bars[^1] - bars[0] == bars.Length - 1)
            {
                return w.Say("variations.texture.theBassNowHoldsAs", ("pitch", pitch), ("first", bars[0]), ("last", bars[^1]), ("unchanged", unchanged));
            }

            return w.Say("variations.texture.theBassNowStaysOn", ("pitch", pitch), ("nowCount", now.Length), ("unchanged", unchanged));
        }

        return w.Say("variations.texture.theBassLineChangesFrom", ("names", Names(was)), ("names2", Names(now)), ("unchanged", unchanged));
    }

    /// <summary>
    /// V3: "4 notes move an octave higher; their note names and the rhythm are unchanged.", "The chords keep their notes
    /// and change position: C F G7 C become C/E F/A G7/D C/E; 6 notes move by an octave, and the melody and the rhythm
    /// are unchanged.", "5 chord notes move by an octave (3 up, 2 down); …", or "3 notes move to the right hand; every
    /// pitch, onset and length is unchanged.", when only octaves or hands changed.
    /// </summary>
    internal static string? Revoiced(IReadOnlyList<NoteChange> changes, MotifTexture before, MotifTexture after, MusicalKey? key, MeterMap meter, Words w)
    {
        if (before.Notes.Count != after.Notes.Count || changes.Any(static change => change.OnsetChanged || change.DurationChanged || change.Before.Velocity != change.After.Velocity))
        {
            return null;
        }

        NoteChange[] moved = [.. changes.Where(static change => change.PitchChanged)];
        NoteChange[] handed = [.. changes.Where(static change => change.Before.Hand?.Value != change.After.Hand?.Value)];
        if (moved.Length == 0)
        {
            return Handed(handed, w);
        }

        if (handed.Length > 0 || moved.Any(static change => (change.After.Pitch.MidiNumber - change.Before.Pitch.MidiNumber) % 12 != 0))
        {
            return null;
        }

        int up = moved.Count(static change => change.After.Pitch.MidiNumber > change.Before.Pitch.MidiNumber);
        return Transposed(moved, up, before.Notes.Count, w)
            ?? (MelodyHeld(before, after) ? Rechorded(moved.Length, up, before, after, key, meter, w) : null);
    }

    /// <summary>V3, the whole passage an octave higher or lower: all <paramref name="count"/> notes moved by the same octave.</summary>
    private static string? Transposed(NoteChange[] moved, int up, int count, Words w)
    {
        if (moved.Length != count || !moved.All(change => change.After.Pitch.MidiNumber - change.Before.Pitch.MidiNumber == (up > 0 ? 12 : -12)))
        {
            return null;
        }

        return w.Say("variations.texture.notesMoveAnOctaveHigher", ("movedCount", moved.Length), ("upUp", up > 0), ("notesIn", NotesIn(moved.Length, w)));
    }

    /// <summary>V3, notes to the other hand: every note that changed hand went to the same one.</summary>
    private static string? Handed(NoteChange[] handed, Words w)
    {
        if (handed.Length == 0 || handed.Select(static change => change.After.Hand?.Value).Distinct().Count() != 1)
        {
            return null;
        }

        bool right = handed[0].After.Hand?.Value == Hand.Right;
        return w.Say("variations.texture.notesMoveToTheRight", ("handedCount", handed.Length), ("right", right));
    }

    /// <summary>V3, chord notes moved by octaves under an unchanged melody: <paramref name="moved"/> of them, <paramref name="up"/> up and the rest down.</summary>
    private static string Rechorded(int moved, int up, MotifTexture before, MotifTexture after, MusicalKey? key, MeterMap meter, Words w)
    {
        int down = moved - up;
        MusicalKey spelling = key ?? MusicalKey.CMajor;
        TickSpan span = SpanOf(before);
        string[] was = [.. HarmonyAnalyzer.FindChords(before.Notes, meter, span, key).Select(chord => chord.Symbol(spelling))];
        string[] now = [.. HarmonyAnalyzer.FindChords(after.Notes, meter, span, key).Select(chord => chord.Symbol(spelling))];
        string how = up > 0 && down > 0
            ? w.Say("variations.texture.upDown", ("up", up), ("down", down))
            : w.Say("variations.texture.up", ("upUp", up > 0));
        string octaves = w.Say("variations.texture.chordNotesMoveByAn", ("moved", moved), ("how", how), ("notesIn", NotesIn(moved, w)));
        if (was.Length > 0 && was.Length == now.Length && !was.SequenceEqual(now))
        {
            return w.Say("variations.texture.theChordsKeepTheirNotes", ("was", string.Join(" ", was)), ("now", string.Join(" ", now)), ("octaves", octaves));
        }

        return w.Say("variations.texture.theChordsKeepTheirNotesAnd", ("toUpperInvariant", $"{char.ToUpperInvariant(octaves[0])}"), ("octaves", octaves[1..]), ("octaves2", octaves));
    }

    /// <summary>
    /// V6: "6 inner notes are left out; the bass plays one root per chord; 12 notes move to the nearest eighth; the
    /// melody's line stays.", from what the diff removed, added and moved.
    /// </summary>
    internal static string? Simplified(IReadOnlyList<NoteChange> changes, MotifTexture before, MotifTexture after, Words w)
    {
        Note[] removed = Added(after, before);
        Note[] added = Added(before, after);
        if (removed.Length == 0 && changes.All(static change => !change.PitchChanged && !change.OnsetChanged && !change.DurationChanged))
        {
            return null;
        }

        int roots = added.Count(static note => note.Id.EndsWith("~b1", StringComparison.Ordinal));
        int rounded = changes.Count(static change => change.OnsetChanged || change.DurationChanged);
        int folded = changes.Count(static change => change.PitchChanged);
        string list = string.Join("; ", SimplifiedParts(removed.Length, roots, rounded, folded, w));
        return $"{char.ToUpperInvariant(list[0])}{list[1..]}.";
    }

    /// <summary>V6's clauses: the notes left out, the roots the bass plays, the notes moved to the nearest eighth and the melody notes folded by an octave.</summary>
    private static List<string> SimplifiedParts(int removed, int roots, int rounded, int folded, Words w)
    {
        var parts = new List<string>();
        if (removed > 0)
        {
            parts.Add(w.Say("variations.texture.notesAreLeftOut", ("removed", removed), ("notesIn", NotesIn(removed, w))));
        }

        if (roots > 0)
        {
            parts.Add(w.Say("variations.texture.theBassPlaysRootsOne", ("roots", roots)));
        }

        if (rounded > 0)
        {
            parts.Add(w.Say("variations.texture.notesMoveToTheNearest", ("rounded", rounded), ("notesIn", NotesIn(rounded, w))));
        }

        if (folded > 0)
        {
            parts.Add(w.Say("variations.texture.melodyNotesMoveByAn", ("folded", folded), ("notesIn", NotesIn(folded, w))));
        }

        return parts;
    }

    /// <summary>
    /// V15: "Read from the notes, the chords change from C F C to Am Dm Am; the melody and the rhythm are unchanged, and
    /// 4 accompaniment notes move to tones of the new chords.", when only accompaniment pitches changed.
    /// </summary>
    internal static string? Reharmonised(IReadOnlyList<NoteChange> changes, MotifTexture before, MotifTexture after, MusicalKey? key, MeterMap meter, Words w)
    {
        NoteChange[] moved = [.. changes.Where(static change => change.PitchChanged)];
        if (moved.Length == 0 || changes.Count != before.Notes.Count || changes.Any(static change => change.OnsetChanged || change.DurationChanged)
            || !MelodyHeld(before, after))
        {
            return null;
        }

        TickSpan span = SpanOf(before);
        IReadOnlyList<ChordSpan> was = HarmonyAnalyzer.FindChords(before.Notes, meter, span, key);
        IReadOnlyList<ChordSpan> now = HarmonyAnalyzer.FindChords(after.Notes, meter, span, key);
        if (was.Count == 0 || now.Count == 0)
        {
            return null;
        }

        MusicalKey spelling = key ?? MusicalKey.CMajor;
        string Symbols(IReadOnlyList<ChordSpan> chords) => string.Join(" ", chords.Select(chord => chord.Symbol(spelling)));
        return w.Say("variations.texture.readFromTheNotesThe", ("symbols", Symbols(was)), ("symbols2", Symbols(now)), ("movedCount", moved.Length));
    }
}