using MotiffLab.MusicCore.Assistant.Drafts;
using MotiffLab.MusicCore.Assistant.Observations;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// What one question is asked about, read from the open piece as it is at that moment (decision record 0045, section 2):
/// a place or several, a draft's place or the whole piece, and the places its words name. The parts of the context read it, and it
/// sets how far the model's tools read (<see cref="AssistantPiece.Reach"/>) and what a mark is checked against. Nothing of it is kept.
/// </summary>
public sealed class ContextQuestion
{
    private ContextQuestion(AssistantPiece piece, DraftScope? draft, IReadOnlyList<AskedPlace> places, QuestionPlaces named)
    {
        Piece = piece;
        Draft = draft;
        Places = places;
        Named = named;
    }

    /// <summary>The open piece, whose bars everything but a draft's place counts in.</summary>
    public AssistantPiece Piece { get; }

    /// <summary>The draft's place the question is asked in; null outside a draft.</summary>
    public DraftScope? Draft { get; }

    /// <summary>The places asked about, each as much as the others, in the order they were attached; none for the whole piece and for a draft's place, which counts its own bars.</summary>
    public IReadOnlyList<AskedPlace> Places { get; }

    /// <summary>
    /// The bars of the one place asked about, whose notes and facts are told in full detail; null for several, for one longer than
    /// music-core reads at once (<see cref="AttachedNotesPart"/> tells their notes), for the whole piece and for a draft's place.
    /// </summary>
    public (int From, int To)? Place => Places is [{ Bars: var bars }] && bars.To - bars.From < MotifSelection.MaxBars ? bars : null;

    /// <summary>The places the question's words name, beyond the places asked about.</summary>
    public QuestionPlaces Named { get; }

    /// <summary>The musician's own observations, common to all their pieces, given beside the question, as they are no part of the piece.</summary>
    internal OwnObservations Observations { get; set; } = OwnObservations.None;

    public Words Words => Piece.Words;

    /// <summary>How far the model's tools read for the question.</summary>
    internal ToolReach Reach => new([.. Places.Select(static place => place.Bars)], Named);

    /// <summary>
    /// A question about <paramref name="places"/>, or about the whole piece with none; null when the piece has no notes (the
    /// assistant is asked only where there are).
    /// </summary>
    /// <param name="words">The question's own words, which may name other places; null for none.</param>
    /// <param name="before">The words of the question before it in the conversation, which a mark's place may be named in; they never leave the device.</param>
    public static ContextQuestion? About(AssistantPiece piece, IReadOnlyList<TickSpan> places, string? words = null, string? before = null)
    {
        ArgumentNullException.ThrowIfNull(piece);
        ArgumentNullException.ThrowIfNull(places);
        if (piece.Notes.Count == 0)
        {
            return null;
        }

        AskedPlace[] asked = [.. places.Distinct().Select(place => AskedPlace.Of(piece, place))];
        var question = new ContextQuestion(piece, null, asked, QuestionPlaces.Of(words, piece, [.. asked.Select(static place => place.Bars)]));
        piece.Reach = question.Reach;
        piece.Said = Actions.MusicianSaid.Of(words, before, [.. asked.Select(static place => place.Span)]);
        return question;
    }

    /// <summary>A question in a draft's place: its base and its take go whole, so its words name no other notes.</summary>
    public static ContextQuestion InDraft(AssistantPiece piece, DraftScope draft)
    {
        ArgumentNullException.ThrowIfNull(piece);
        ArgumentNullException.ThrowIfNull(draft);
        return new ContextQuestion(piece, draft, [], QuestionPlaces.None);
    }

    /// <summary>Whether the notes of the bars go with the question: the places', and those of the places it names; every bar's for the whole piece.</summary>
    internal bool GivesNotesOf(int from, int to) => Draft is null && Reach.HoldsNotes(from, to);

    /// <summary>How many bars lie between <paramref name="bars"/> and the nearest place asked about; 0 within one and for the whole piece.</summary>
    internal int BarsAway((int From, int To) bars) =>
        Places.Select(place => Math.Max(0, Math.Max(place.Bars.From - bars.To, bars.From - place.Bars.To))).DefaultIfEmpty().Min();
}