using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>What is stated anew at a place of the piece; each null where it goes on as before, or is not stated.</summary>
/// <param name="At">The bar line, or the place inside the bar where the first of them stands.</param>
/// <param name="Tempo">The words as written, «Andante grazioso», or a metronome's «♩ = 92» where the notes have no words for a tempo.</param>
internal sealed record PrintedPlace(Tick At, DnaKey? Key, TimeSignature? Meter, string? Tempo);

/// <summary>
/// The key, the time signature and the tempo as the notes state them, at the start and where they change (brief 4.7.1;
/// canvas VP-01, VP-03). A key the notes do not state is the app's guess, marked so on its <see cref="DnaKey"/>; a key the
/// musician named takes the place of both (<see cref="KeyLane"/>). Pure.
/// </summary>
/// <param name="Start">At the piece's start, a pickup and the first bar together.</param>
/// <param name="Changes">In time order; what stands in one bar is one place.</param>
internal sealed record PiecePrints(PrintedPlace Start, IReadOnlyList<PrintedPlace> Changes)
{
    /// <param name="meterNamed">The musician named the meter of a recording; else its bars are the app's reading, and no meter is stated.</param>
    public static PiecePrints Of(ImportedPiece piece, IReadOnlyList<Note> notes, OwnReading own, bool meterNamed)
    {
        MeterMap meter = piece.Meter;
        IEnumerable<PrintedPlace> keys = KeyLane.Of(notes, meter, piece.Keys, Tick.Zero, piece.End, own).Select(static key => new PrintedPlace(key.Span.Onset, key, null, null));
        PrintedPlace[] places = [.. keys.Concat(piece.Bars is null || meterNamed ? Meters(piece) : []).Concat(Tempos(piece))
            .GroupBy(place => Math.Max(meter.BarAt(place.At).Number, 1))
            .OrderBy(static bar => bar.Key)
            .Select(static bar => new PrintedPlace(
                bar.Min(static place => place.At),
                bar.Select(static place => place.Key).LastOrDefault(static key => key is not null),
                bar.Select(static place => place.Meter).LastOrDefault(static signature => signature is not null),
                bar.Select(static place => place.Tempo).FirstOrDefault(static tempo => tempo is not null)))];
        PrintedPlace start = places.FirstOrDefault(place => meter.BarAt(place.At).Number <= 1) ?? new PrintedPlace(Tick.Zero, null, null, null);
        return new PiecePrints(start with { At = Tick.Zero }, [.. places.Where(place => meter.BarAt(place.At).Number > 1)]);
    }

    /// <summary>Each time signature stated, the one in force before it aside.</summary>
    private static IEnumerable<PrintedPlace> Meters(ImportedPiece piece)
    {
        TimeSignature? inForce = null;
        foreach (MeterChange change in piece.Meter.Changes.Where(change => change.Position < piece.End && !piece.FreeTime.Any(free => free.Contains(change.Position))))
        {
            if (change.Signature != inForce)
            {
                inForce = change.Signature;
                yield return new PrintedPlace(change.Position, null, change.Signature, null);
            }
        }
    }

    /// <summary>The words for a tempo, one said again aside; without any, the metronome's numbers that hold.</summary>
    private static IEnumerable<PrintedPlace> Tempos(ImportedPiece piece)
    {
        PrintedPlace[] said = [.. (piece.MusicXml?.Texts ?? [])
            .Where(static text => !text.IsRehearsal && TempoWords.Are(text.Text))
            .Select(static text => new PrintedPlace(text.At, null, null, text.Text.Trim()))];
        if (said.Length > 0)
        {
            return said.Where((place, index) => index == 0 || place.Tempo != said[index - 1].Tempo);
        }

        PlaybackTempo[] tempos = [.. (piece.MusicXml?.Tempos.Select(static tempo => new PlaybackTempo(tempo.At, tempo.MicrosecondsPerQuarter, tempo.Source))
            ?? piece.Midi?.Tempos.Select(static tempo => new PlaybackTempo(tempo.At, tempo.MicrosecondsPerQuarter, tempo.Source)) ?? [])
            .Where(static tempo => tempo.Source == TempoSource.Notated)];
        // A recording's tempo is worked out from the playing, beat by beat: no number is printed.
        return piece.Bars is not null || tempos.Length == 0 ? [] : SectionCues.NewTempos(tempos, piece.Meter).Prepend(tempos[0]).Select(tempo =>
        {
            var beat = TempoBeats.At(piece.Meter, tempo.At);
            return new PrintedPlace(tempo.At, null, null, $"{(beat == TempoBeat.DottedQuarter ? "♩." : "♩")} {TempoMarks.AtStart(tempo, beat)!.Text}");
        });
    }
}