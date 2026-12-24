using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// Whether the piece's beginning comes back later, for the one quiet observation as a piece is opened for the first time
/// (brief 4.7.11; canvas B-02): only a return of material, never a judgement or a task.
/// </summary>
/// <remarks>
/// The beginning is the line (<see cref="StructureAnalyzer.Line"/>) of the first <see cref="LongBars"/> bars, a pickup with
/// them, or of the first <see cref="ShortBars"/> where the longer one does not come back. It comes back where every note of
/// it is heard again at its pitch and in its rhythm, after other music at least as long as itself: a figure that goes on
/// repeating from the first bar is no return. Pure: the same notes, meter and doubt give the same fact.
/// </remarks>
internal static class BeginningReturn
{
    /// <summary>The fact's id.</summary>
    public const string FactId = "structure.beginning";

    /// <summary>The bars of the beginning looked for first.</summary>
    private const int LongBars = 4;

    /// <summary>The bars of the beginning looked for next; fewer are a figure, not a beginning.</summary>
    private const int ShortBars = 2;

    /// <summary>
    /// "The beginning seems to come back later.": inferred, its places the beginning first and then each return, by time, every one over
    /// all the notes of its stretch; null where the beginning does not come back, or it or its every return rests on
    /// recognised notes still to check (<paramref name="doubt"/>).
    /// </summary>
    public static MotifFact? Of(IReadOnlyList<Note> notes, MeterMap meter, NoteDoubt doubt, Words w)
    {
        Note[] line = StructureAnalyzer.Line(notes);
        return line.Length == 0 ? null : Of(line, LongBars, meter, doubt, w) ?? Of(line, ShortBars, meter, doubt, w);
    }

    private static MotifFact? Of(Note[] line, int bars, MeterMap meter, NoteDoubt doubt, Words w)
    {
        Bar first = meter.BarAt(line[0].Span.Onset);
        // A pickup, bar 0, is not one of the bars counted.
        TickSpan opening = TickSpan.FromBounds(line[0].Span.Onset, meter.GetBar(Math.Max(first.Number, 1) + bars - 1).Span.End);
        Note[] motif = [.. line.TakeWhile(note => note.Span.Onset < opening.End)];
        if (motif.Length < StructureAnalyzer.MinNotesForChanged || doubt.BarsIn(opening).Count > 0)
        {
            return null;
        }

        long length = opening.End.Value - opening.Onset.Value;
        TickSpan[] heard = [.. StructureAnalyzer.FindRecurrences(line, motif, meter)
            .Where(static found => found.IsExact)
            .Select(found => TickSpan.FromBounds(found.Span.Onset, new Tick(found.Span.Onset.Value + length)))];
        TickSpan[] returns = [.. heard.Skip(Repeated(heard, opening)).Where(span => doubt.BarsIn(span).Count == 0)];
        return returns.Length == 0 ? null : new MotifFact(
            FactId,
            FactLens.Structure,
            FactCertainty.Inferred,
            w.T("The beginning seems to come back later.", "Начало, похоже, ещё вернётся."),
            w.T(
                "The highest notes of the first bars are heard again later, the same and in the same rhythm.",
                "Верхние ноты первых тактов звучат позже ещё раз, те же и в том же ритме."))
        {
            Places = [.. returns.Prepend(opening).Select(span => new FactPlace(w.Bars(meter.BarAt(span.Onset).Number, meter.BarAt(new Tick(span.End.Value - 1)).Number), span, []))],
        };
    }

    /// <summary>How many of the places the opening is <paramref name="heard"/> again belong to it still: each begins before other music as long as the opening has passed since the one before, as in a figure played over and over.</summary>
    private static int Repeated(TickSpan[] heard, TickSpan opening)
    {
        long length = opening.End.Value - opening.Onset.Value;
        long end = opening.End.Value;
        int count = 0;
        while (count < heard.Length && heard[count].Onset.Value < end + length)
        {
            end = heard[count].End.Value;
            count++;
        }

        return count;
    }
}