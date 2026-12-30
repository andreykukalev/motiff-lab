using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The musician's phrases for tests (decision record 0043): nothing finds phrases, so a test that needs a piece in
/// phrases sets them as a musician would, by the ticks they end at.
/// </summary>
internal static class Phrased
{
    /// <summary>Für Elise (<c>Import/MusicXml/Fixtures/FurElise.musicxml</c>) in the 21 phrases a pianist marks in it; the last ends with the piece.</summary>
    public static OwnPhrases FurElise { get; } = Own(
        2880, 5760, 10560, 13440, 16560, 22320, 25200, 27840, 30720, 33120, 37920, 40800, 43200, 48960, 55440, 59760, 62400, 64800, 69600, 72480, 75600);

    /// <summary>The opening of Für Elise (<c>Experiments/Fixtures/fur-elise-original.musicxml</c>) in its two phrases.</summary>
    public static OwnPhrases FurEliseOpening { get; } = Own(2880, 6000);

    /// <summary>Ode to Joy (<c>Experiments/Fixtures/ode-to-joy.musicxml</c>) in its two four-bar phrases.</summary>
    public static OwnPhrases OdeToJoy { get; } = Own(7680, 15360);

    /// <summary>The first page of Promenade (<c>Import/Scan/Fixtures/copisteria-promenade-page-1.musicxml</c>) in its two-bar phrases, a bar of five and a bar of six.</summary>
    public static OwnPhrases Promenade { get; } = Own(5280, 10560, 15840, 21120, 26880, 32160, 37920, 43680, 49440);

    /// <summary>
    /// The phrases a test's piece is marked in: Für Elise's, Ode to Joy's and Promenade's own; any other in four bars
    /// each, the last to the piece's end, as a musician marks a piece roughly.
    /// </summary>
    public static OwnPhrases In(ImportedPiece piece)
    {
        if (piece.End.Value is 75600 or 15360 or 49440)
        {
            return piece.End.Value == 75600 ? FurElise : piece.End.Value == 15360 ? OdeToJoy : Promenade;
        }

        int first = piece.Meter.BarAt(Tick.Zero).Number;
        int last = piece.Meter.BarAt(new Tick(piece.End.Value - 1)).Number;
        return Own([.. Enumerable.Range(0, ((last - first) / 4) + 1).Select(group => Math.Min(piece.End.Value, piece.Meter.GetBar(Math.Min(last, first + (group * 4) + 3)).Span.End.Value)).Distinct()]);
    }

    /// <summary>The structure of a test's piece over the phrases it is marked in (<see cref="In"/>).</summary>
    public static PieceStructure Structure(ImportedPiece piece, Words words = default) =>
        PieceStructure.Of(piece.Notes, piece.Meter, In(piece), piece.End, KeySignature.InForce(piece.Keys, Tick.Zero), words);

    /// <summary>Phrases one after another from the piece's start, each ending at the next of <paramref name="ends"/>.</summary>
    public static OwnPhrases Own(params long[] ends) => OwnPhrases.Of(OwnPhrases.InRow(ends.Select(static end => new Tick(end))), [], [], [], null);

    /// <summary>Those phrases as the analyses read them.</summary>
    public static IReadOnlyList<PhraseSpan> Spans(MeterMap meter, params long[] ends) => PhraseSpan.Of(Own(ends), meter, new Tick(ends.Max()));
}