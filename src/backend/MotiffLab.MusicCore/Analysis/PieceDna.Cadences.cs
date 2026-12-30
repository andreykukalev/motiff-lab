using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A place where the piece stops (<see cref="PieceStops"/>), a dot on the harmony lane: full at home, half on tension, inferred.</summary>
/// <param name="At">Where the note the melody stops on starts, to the tick.</param>
public sealed record DnaCadence(int Bar, Tick At, CloseKind Kind)
{
    /// <summary>
    /// What the stop is, in words, said when it is tapped (testing item 30): "Bar 4 · Am. A half close: the melody stops on
    /// E4, not on the tonic, and the music waits to go on."
    /// </summary>
    public string Explanation { get; init; } = "";

    /// <summary>The stop's kind, after the name the musician gave the phrase or part it is in: "Theme: full close"; «Полный каданс».</summary>
    public string Title { get; init; } = "";

    /// <summary>What of the musician's it stands on: the key it is read in, the chord named with it (<see cref="OwnSupports"/>).</summary>
    public IReadOnlyList<FactSupport> Supports { get; init; } = [];

    /// <summary>The notes it is read from, for the doubt of the ones still to check (<see cref="NoteDoubt"/>); not in the answer.</summary>
    internal IReadOnlyList<string> NoteIds { get; init; } = [];
}

/// <summary>Piece DNA's stops (the dots of the harmony lane), each with what it is in words.</summary>
public sealed partial record PieceDna
{
    /// <summary>The piece's stops, the same whatever phrases the musician set; those, and the sections, only name where a stop is.</summary>
    private static DnaCadence[] CadenceLane(IReadOnlyList<PieceStop> stops, MeterMap meter, IReadOnlyList<DnaChord> harmony, OwnPhrases? own, OwnReading reading, Words w) =>
        [.. stops.Select(stop =>
        {
            Tick at = stop.Arrival.Span.Onset;
            int bar = meter.BarAt(at).Number;
            string kind = stop.Kind == CloseKind.Full ? w.T("full close", "полный каданс") : w.T("half close", "половинный каданс");
            return new DnaCadence(bar, at, stop.Kind)
            {
                Explanation = Explain(stop, bar, harmony, w),
                Title = (own?.NameOf(new TickSpan(at, 1)) ?? reading.NameOf(new TickSpan(at, 1))) is { } name ? $"{name}: {kind}" : Words.Capitalize(kind),
                NoteIds = stop.NoteIds,
                Supports = new OwnSupports(reading, null, meter, w).At(at, harmony.FirstOrDefault(chord => chord.Bar == bar)?.Own),
            };
        })];

    /// <summary>
    /// "Bar 4 · Am. A half close: the melody stops on the note E, not on the tonic, and the music waits to go on." Only what the stop
    /// and the lane state: the note is the melody's, the chord the lane's, and no name where the lane is unsure of it.
    /// </summary>
    private static string Explain(PieceStop stop, int bar, IReadOnlyList<DnaChord> harmony, Words w)
    {
        string chord = harmony.FirstOrDefault(chord => chord.Bar == bar) is { Clear: true } named ? $" · {named.Symbol}" : "";
        string top = stop.Key.Spell(stop.Arrival.Pitch.MidiNumber, w);
        string what = stop.Kind == CloseKind.Full
            ? w.T(
                $"A full close: the melody comes to the tonic ({top}), and the music comes to rest.",
                $"Полный каданс: мелодия приходит к тонике ({top}), музыка приходит к устою.")
            : w.T(
                $"A half close: the melody stops on the note {top}, not on the tonic, and the music waits to go on.",
                $"Половинный каданс: мелодия останавливается на ноте {top}, не на тонике, музыка ждёт продолжения.");
        return w.T($"Bar {bar}", $"Такт {bar}") + $"{chord}. {what}";
    }
}