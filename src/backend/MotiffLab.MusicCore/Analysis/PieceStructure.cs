using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The structure of the piece, computed once and read by every view (decision record 0027, section 5; #347; 0043): the
/// musician's own phrases, and what is read over them: how each ends, the sections of the form the Contents and Piece DNA
/// show, and the motifs heard again across the piece. The phrases are only the musician's (<see cref="OwnPhrases"/>):
/// with none, there are no closes, no sections and no motifs, for nothing is found in their place.
/// </summary>
/// <remarks>
/// <para>
/// What is read over the phrases is inferred and says so where it is shown: the sections are lettered by the material
/// they share (<see cref="FormAnalyzer"/>), the closes are readings of the last notes (<see cref="PhraseCloses"/>) and
/// the motifs are openings heard again (<see cref="IdeaFinder"/>).
/// </para>
/// <para>
/// Pure: the same notes, meter, phrases, key signature and language give the same structure. The closes, the sections
/// and the motifs are read the first time they are asked for and then kept, so a view that needs only the phrases pays
/// for nothing else.
/// </para>
/// </remarks>
public sealed class PieceStructure
{
    private readonly IReadOnlyList<Note> _notes;
    private readonly MeterMap _meter;
    private readonly Tick _end;
    private readonly KeySignature? _signature;
    private readonly Words _words;
    private PhraseCloses? _closes;
    private IReadOnlyList<DnaSection>? _sections;
    private IReadOnlyList<DnaIdea>? _motifs;

    private PieceStructure(IReadOnlyList<Note> notes, MeterMap meter, OwnPhrases own, Tick end, KeySignature? signature, Words words)
    {
        _notes = notes;
        _meter = meter;
        _end = end;
        _signature = signature;
        _words = words;
        Own = own;
        Phrases = PhraseSpan.Of(own, meter, end);
    }

    /// <summary>The musician's phrases and parts as they are kept.</summary>
    public OwnPhrases Own { get; }

    /// <summary>The musician's phrases that lie within the piece, with their bars; empty while there are none.</summary>
    public IReadOnlyList<PhraseSpan> Phrases { get; }

    /// <summary>How each phrase ends, full, half or no close.</summary>
    public PhraseCloses Closes => _closes ??= PhraseCloses.Read(Phrases, _notes, _signature, _words);

    /// <summary>The sections of the form, in time order, lettered by the material they share; empty without notes or phrases.</summary>
    public IReadOnlyList<DnaSection> Sections => _sections ??= FormAnalyzer.Sections(_notes, _meter, Closes);

    /// <summary>The motifs heard again across the piece, the one heard most often first: the openings of the phrases that come back.</summary>
    public IReadOnlyList<DnaIdea> Motifs => _motifs ??= IdeaFinder.Find(_notes, _meter, Phrases, Sections, _words);

    /// <summary>
    /// The motifs written in <paramref name="words"/>: the ones kept when it is the language the structure was read in,
    /// otherwise read again, so a view in a language chosen later never shows them in the old one.
    /// </summary>
    public IReadOnlyList<DnaIdea> MotifsIn(Words words) =>
        words == _words ? Motifs : IdeaFinder.Find(_notes, _meter, Phrases, Sections, words);

    /// <summary>
    /// The structure of <paramref name="notes"/>, ending at <paramref name="end"/>, over the musician's
    /// <paramref name="phrases"/>, with the key signature at the start, if any, in <paramref name="words"/>.
    /// </summary>
    public static PieceStructure Of(IReadOnlyList<Note> notes, MeterMap meter, OwnPhrases phrases, Tick end, KeySignature? signature = null, Words words = default)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(phrases);
        return new PieceStructure(notes, meter, phrases, end, signature, words);
    }

    /// <summary>The same notes over other phrases, after the musician changed a boundary.</summary>
    public PieceStructure With(OwnPhrases phrases)
    {
        ArgumentNullException.ThrowIfNull(phrases);
        return phrases.Equals(Own) ? this : new PieceStructure(_notes, _meter, phrases, _end, _signature, _words);
    }
}