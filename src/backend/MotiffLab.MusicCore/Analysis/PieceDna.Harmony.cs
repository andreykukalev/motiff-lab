using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>Piece DNA's harmony lane alone, for a rule over the piece's chords read at each selection (v1.17, <see cref="HarmonyReturns"/>).</summary>
public sealed partial record PieceDna
{
    /// <summary>
    /// The map with its key and harmony lanes alone, as <see cref="Build"/> reads them (a chord a bar, spelt in the bar's key),
    /// the form given and the bar starts; the other lanes not yet. The musician's own chords and keys stand in the place of
    /// what the app reads there (<paramref name="own"/>, moved with the notes where another key is shown). Pure.
    /// </summary>
    internal static PieceDna HarmonyOf(IReadOnlyList<Note> notes, MeterMap meter, IReadOnlyList<KeySignature> keys, Tick end, IReadOnlyList<DnaSection> form, OwnReading? own = null)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(keys);
        ArgumentNullException.ThrowIfNull(form);
        if (notes.Count == 0)
        {
            return new PieceDna(1, 1, DnaStatus.NotYet, [], DnaStatus.NotYet, [], DnaStatus.NotYet, [], DnaStatus.NotYet, []);
        }

        (Tick first, Tick last, int firstBar, int lastBar) = Bounds(notes, meter, end);
        IReadOnlyList<DnaKey> keyLane = KeyLane.Of(notes, meter, keys, first, last, own);
        IReadOnlyList<DnaChord> harmony = [.. HarmonyLane(notes, meter, keyLane, firstBar, lastBar, first, last, own).Select(static pair => pair.Chord)];
        return new PieceDna(
            firstBar,
            lastBar,
            form.Count > 0 ? DnaStatus.Partial : DnaStatus.NotYet,
            form,
            DnaStatus.NotYet,
            [],
            keyLane.Count > 0 ? DnaStatus.Partial : DnaStatus.NotYet,
            keyLane,
            DnaStatus.NotYet,
            [])
        {
            BarStarts = BarStartsOf(meter, firstBar, lastBar),
            HarmonyStatus = harmony.Count > 0 ? DnaStatus.Partial : DnaStatus.NotYet,
            Harmony = harmony,
        };
    }

    /// <summary>From the first note to the later of the piece's end and the last note's, with their bars.</summary>
    private static (Tick First, Tick Last, int FirstBar, int LastBar) Bounds(IReadOnlyList<Note> notes, MeterMap meter, Tick end)
    {
        Tick first = notes.Min(note => note.Span.Onset);
        Tick last = Later(end, notes.Max(note => note.Span.End));
        return (first, last, meter.BarAt(first).Number, meter.BarAt(new Tick(Math.Max(first.Value, last.Value - 1))).Number);
    }

    /// <summary>Where each bar from <paramref name="firstBar"/> to <paramref name="lastBar"/> starts, then where the last ends.</summary>
    private static long[] BarStartsOf(MeterMap meter, int firstBar, int lastBar) =>
        [.. Enumerable.Range(firstBar, lastBar - firstBar + 1).Select(number => meter.GetBar(number).Span.Onset.Value), meter.GetBar(lastBar).Span.End.Value];
}