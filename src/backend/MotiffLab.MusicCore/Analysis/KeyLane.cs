using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The keys of a piece as stretches, the one reading of them (the map's key lane, <see cref="PieceDna.OpeningKey"/>): the
/// file's signatures or, without one, the notes, and over them the keys the musician named (decision record 0046). Pure.
/// </summary>
internal static class KeyLane
{
    /// <summary>
    /// The key stretches from <paramref name="first"/> to <paramref name="last"/>, in time order: from the first key the
    /// musician named on, theirs, each until the next; before it the app's reading, word for word as without theirs.
    /// </summary>
    public static List<DnaKey> Of(IReadOnlyList<Note> notes, MeterMap meter, IReadOnlyList<KeySignature> keys, Tick first, Tick last, OwnReading? own)
    {
        List<DnaKey> read = Read(notes, meter, keys, first, last);
        if (own is not { Keys.Count: > 0 } || last <= first)
        {
            return read;
        }

        Tick named = Later(first, own.Keys[0].From);
        List<DnaKey> lane = [.. read.Where(key => key.Span.Onset < named).Select(key => Cut(key, Earlier(key.Span.End, named), meter))];
        for (int i = 0; i < own.Keys.Count; i++)
        {
            Tick start = Later(first, own.Keys[i].From);
            Tick stop = i + 1 < own.Keys.Count ? Earlier(last, own.Keys[i + 1].From) : last;
            if (stop > start)
            {
                lane.Add(new DnaKey(own.Keys[i].Key, TickSpan.FromBounds(start, stop), meter.BarAt(start).Number, BarBefore(stop, meter), ModeInferred: false) { Own = true });
            }
        }

        return lane;
    }

    private static DnaKey Cut(DnaKey key, Tick stop, MeterMap meter) =>
        stop == key.Span.End ? key : key with { Span = TickSpan.FromBounds(key.Span.Onset, stop), LastBar = BarBefore(stop, meter) };

    private static int BarBefore(Tick stop, MeterMap meter) => meter.BarAt(new Tick(stop.Value - 1)).Number;

    /// <summary>
    /// The key signatures of the file as stretches of the piece. A signature without a mode is read as the major or
    /// minor key that fits its notes better (<see cref="KeyFinder"/>), and says so. A file with no key at all gets the key
    /// that fits all its notes best, marked inferred, as Insights does for a selection (testing, 2026-11-06: the lane said
    /// the file gave no key while Insights named one).
    /// </summary>
    private static List<DnaKey> Read(IReadOnlyList<Note> notes, MeterMap meter, IReadOnlyList<KeySignature> keys, Tick first, Tick last)
    {
        KeySignature[] signatures = [.. keys.OrderBy(key => key.At).GroupBy(key => key.At).Select(group => group.Last())];
        if (signatures.Length == 0)
        {
            return FromNotes(notes, meter, first, last);
        }

        var lane = new List<DnaKey>();
        for (int i = 0; i < signatures.Length; i++)
        {
            Tick start = i == 0 ? first : Later(first, signatures[i].At);
            Tick stop = i + 1 < signatures.Length ? Earlier(last, signatures[i + 1].At) : last;
            if (stop <= start)
            {
                continue;
            }

            var span = TickSpan.FromBounds(start, stop);
            KeySignature signature = signatures[i];
            bool inferred = signature.Mode is null;
            KeyMode mode = signature.Mode ?? ModeOf(notes, span, signature.Fifths);
            var key = new MusicalKey(signature.Fifths, mode);
            if (lane.Count > 0 && lane[^1].Key == key && lane[^1].ModeInferred == inferred)
            {
                DnaKey previous = lane[^1];
                lane[^1] = previous with { Span = TickSpan.FromBounds(previous.Span.Onset, stop), LastBar = meter.BarAt(new Tick(stop.Value - 1)).Number };
                continue;
            }

            lane.Add(new DnaKey(key, span, meter.BarAt(start).Number, meter.BarAt(new Tick(stop.Value - 1)).Number, inferred));
        }

        return lane;
    }

    private static List<DnaKey> FromNotes(IReadOnlyList<Note> notes, MeterMap meter, Tick first, Tick last)
    {
        if (last <= first)
        {
            return [];
        }

        // The reading a transcription's key signature is worked out with (0016): the bass weighs more, long notes count up
        // to a whole note, so a piece's tonic and its harmony outweigh passing chromatic notes.
        var span = TickSpan.FromBounds(first, last);
        if (MusicalKey.OfHeard(notes) is not { } key)
        {
            return [];
        }

        return [new DnaKey(key, span, meter.BarAt(first).Number, meter.BarAt(new Tick(last.Value - 1)).Number, ModeInferred: false, KeyInferred: true)];
    }

    private static double[] Weights(IReadOnlyList<Note> notes, TickSpan span)
    {
        double[] weights = new double[12];
        foreach (Note note in notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End))
        {
            weights[note.Pitch.MidiNumber % 12] += note.Span.Duration;
        }

        return weights;
    }

    private static KeyMode ModeOf(IReadOnlyList<Note> notes, TickSpan span, int fifths)
    {
        double[] weights = Weights(notes, span);

        double major = KeyFinder.Score(weights, new MusicalKey(fifths, KeyMode.Major));
        double minor = KeyFinder.Score(weights, new MusicalKey(fifths, KeyMode.Minor));
        return minor > major ? KeyMode.Minor : KeyMode.Major;
    }

    private static Tick Later(Tick a, Tick b) => a >= b ? a : b;

    private static Tick Earlier(Tick a, Tick b) => a <= b ? a : b;
}