using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Assistant.Drafts;
using MotiffLab.MusicCore.Assistant.Observations;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// What one question is asked about, read from the open piece as it is at that moment (decision record 0045, section 2):
/// the place, a draft's place or the whole piece, and the places its words name. The parts of the context read it, and it
/// sets how far the model's tools read (<see cref="AssistantPiece.Reach"/>) and what a mark is checked against. Nothing of it is kept.
/// </summary>
public sealed class ContextQuestion
{
    private ContextQuestion(AssistantPiece piece, DraftScope? draft, (int From, int To)? place, TickSpan? span, QuestionPlaces named)
    {
        Piece = piece;
        Draft = draft;
        Place = place;
        Span = span;
        Named = named;
        Own = span is { } chosen ? piece.OwnPhrases.Matching(chosen) : null;
    }

    /// <summary>The open piece, whose bars everything but a draft's place counts in.</summary>
    public AssistantPiece Piece { get; }

    /// <summary>The draft's place the question is asked in; null outside a draft.</summary>
    public DraftScope? Draft { get; }

    /// <summary>The bars asked about; null for the whole piece and for a draft's place, which counts its own bars.</summary>
    public (int From, int To)? Place { get; }

    /// <summary>The place asked about itself, which may start and end inside its bars; null where <see cref="Place"/> is.</summary>
    internal TickSpan? Span { get; }

    /// <summary>The musician's phrase or part the place is exactly, or null.</summary>
    public OwnPlace? Own { get; }

    /// <summary>The places the question's words name, beyond the place asked about.</summary>
    public QuestionPlaces Named { get; }

    /// <summary>The musician's own observations, common to all their pieces, given beside the question, as they are no part of the piece.</summary>
    internal OwnObservations Observations { get; set; } = OwnObservations.None;

    public Words Words => Piece.Words;

    /// <summary>How far the model's tools read for the question.</summary>
    internal ToolReach Reach => new(Place, Named);

    /// <summary>
    /// A question about the bars <paramref name="selection"/> touches in <paramref name="scope"/>, or about the whole piece;
    /// null when they are more than a place may hold, or the piece has no notes (the assistant is asked only where there are).
    /// </summary>
    /// <param name="words">The question's own words, which may name other places; null for none.</param>
    /// <param name="before">The words of the question before it in the conversation, which a mark's place may be named in; they never leave the device.</param>
    public static ContextQuestion? About(AssistantPiece piece, TickSpan? selection, AskScope scope, string? words = null, string? before = null)
    {
        ArgumentNullException.ThrowIfNull(piece);
        ArgumentNullException.ThrowIfNull(scope);
        if (piece.Notes.Count == 0)
        {
            return null;
        }

        (int From, int To)? place = null;
        if (!scope.IsWholePiece(selection))
        {
            place = piece.BarsOf(selection!.Value);
            if (piece.RangeRefusal(place.Value.From, place.Value.To) is not null)
            {
                return null;
            }
        }

        var question = new ContextQuestion(piece, null, place, place is null ? null : selection, QuestionPlaces.Of(words, piece, place));
        piece.Reach = question.Reach;
        piece.Said = Actions.MusicianSaid.Of(words, before, place is null ? null : selection);
        return question;
    }

    /// <summary>A question in a draft's place: its base and its take go whole, so its words name no other notes.</summary>
    public static ContextQuestion InDraft(AssistantPiece piece, DraftScope draft)
    {
        ArgumentNullException.ThrowIfNull(piece);
        ArgumentNullException.ThrowIfNull(draft);
        return new ContextQuestion(piece, draft, null, null, QuestionPlaces.None);
    }

    /// <summary>Whether the notes of the bars go with the question: the place's, and those of the places it names.</summary>
    internal bool GivesNotesOf(int from, int to) => Draft is null && Reach.HoldsNotes(from, to);

    /// <summary>How many bars lie between <paramref name="bars"/> and the place asked about; 0 within it and for the whole piece.</summary>
    internal int BarsAway((int From, int To) bars) => Place is { } place ? Math.Max(0, Math.Max(place.From - bars.To, bars.From - place.To)) : 0;
}