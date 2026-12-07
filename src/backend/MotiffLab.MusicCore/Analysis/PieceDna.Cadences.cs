using MotiffLab.MusicCore.Analysis.Phrasing;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A close of a phrase, a dot on the harmony lane: full on the tonic, half on the dominant, inferred.</summary>
public sealed record DnaCadence(int Bar, Tick At, CloseKind Kind)
{
    /// <summary>
    /// What the close is, in words, said when it is tapped (testing item 30): "Bar 16 · G. A half close: the phrase's melody
    /// stops on B, not on the tonic, and the music waits to go on. Then section A″."
    /// </summary>
    public string Explanation { get; init; } = "";

    /// <summary>
    /// The close by its place in the form and its kind (v1.15), the bar said after it: "End of the first phrase of A: full
    /// close"; «Конец первой фразы A: полный каданс»; the kind alone without a form.
    /// </summary>
    public string Title { get; init; } = "";
}

/// <summary>Piece DNA's closes (the dots of the harmony lane), each with what it is in words and where it stands in the form.</summary>
public sealed partial record PieceDna
{
    /// <summary>The phrases' full and half closes, at the last notes that close them, each with what it is in words.</summary>
    private static List<DnaCadence> CadenceLane(IReadOnlyList<PhraseClose> closes, MeterMap meter, IReadOnlyList<DnaChord> harmony, IReadOnlyList<DnaSection> form, Words w)
    {
        TickSpan[] phrases = [.. closes.Select(static close => close.Phrase.Span)];
        return [.. closes
            .Where(close => close.Kind != CloseKind.None)
            .Select(close => (Close: close, At: close.Place?.Span.Onset ?? new Tick(Math.Max(close.Phrase.Span.Onset.Value, close.Phrase.Span.End.Value - 1))))
            .Select(close =>
            {
                int bar = meter.BarAt(close.At).Number;
                return new DnaCadence(bar, close.At, close.Close.Kind)
                {
                    Explanation = Explain(close.Close, bar, harmony, form, w),
                    Title = TitleOf(close.Close, phrases, form, w),
                };
            })
            .OrderBy(cadence => cadence.At)];
    }

    /// <summary>"End of the first phrase of A: full close"; «Конец раздела C, перед возвращением A: половинный каданс» (<see cref="FormPlaces.PhraseEnd"/>).</summary>
    private static string TitleOf(PhraseClose close, TickSpan[] phrases, IReadOnlyList<DnaSection> form, Words w)
    {
        string kind = close.Kind == CloseKind.Full ? w.T("full close", "полный каданс") : w.T("half close", "половинный каданс");
        string place = FormPlaces.PhraseEnd(form, phrases, close.Phrase.Span, w);
        return place.Length == 0 ? Words.Capitalize(kind) : $"{place}: {kind}";
    }

    /// <summary>
    /// "Bar 16 · G. A half close: the phrase's melody stops on B, not on the tonic, and the music waits to go on. Then
    /// section A″." Only what the close and the lanes state: the close is read from the melody, the chord from the lane.
    /// </summary>
    private static string Explain(PhraseClose close, int bar, IReadOnlyList<DnaChord> harmony, IReadOnlyList<DnaSection> form, Words w)
    {
        string? chord = harmony.FirstOrDefault(chord => chord.Bar == bar)?.Symbol;
        string place = w.T($"Bar {bar}", $"Такт {bar}") + (chord is null ? "." : $" · {chord}.");
        string top = close.TopName is { } name ? w.T($" on {name}", $" на {name}") : "";
        string tonic = close.TopName is { } note ? $" ({note})" : "";
        string what = close.Kind == CloseKind.Full
            ? w.T(
                $"A full close: the phrase's melody comes to the tonic{tonic}, and the music comes to rest.",
                $"Полный каданс: мелодия фразы приходит к тонике{tonic}, музыка приходит к устою.")
            : w.T(
                $"A half close: the phrase's melody stops{top}, not on the tonic, and the music waits to go on.",
                $"Половинный каданс: мелодия фразы останавливается{top}, не на тонике, музыка ждёт продолжения.");
        string then = form.FirstOrDefault(section => section.FirstBar == bar + 1) is { } next
            ? " " + w.T($"Then section {next.Label}.", $"Дальше раздел {next.Label}.")
            : "";
        return $"{place} {what}{then}";
    }
}
