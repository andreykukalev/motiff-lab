namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>What music-core found in the place asked about, or in a draft's place.</summary>
internal sealed class PlaceFactsPart() : ContextPart("place.facts", ContextLayer.App, ConsentItem.Facts,
    "What the app found in the place the question is about, each fact with an id to link and how sure it is (detected, inferred, uncertain). In a draft: where the base and the take came from, the techniques of the take against the base and the seams, in the place's own bars from 1.")
{
    protected override PartItems Of(ContextQuestion question) =>
        question.Draft is { } draft ? PartItems.Of(FactsDigest.OfDraftPlace(draft).Items)
        : question.Place is { } place ? PartItems.Of(FactsDigest.OfRange(question.Piece, place.From, place.To).Items)
        : PartItems.None;
}

/// <summary>What music-core found in the whole piece.</summary>
internal sealed class PieceFactsPart() : ContextPart("piece.facts", ContextLayer.App, ConsentItem.Facts,
    "What the app found in the whole piece, each fact with an id to link, how sure it is and the piece's bars it is about. It gives no notes.")
{
    protected override PartItems Of(ContextQuestion question)
    {
        // A flag of the place is told with the place's facts, under the same id.
        HashSet<string> told = question.Place is { } place
            ? [.. FactsDigest.OfRange(question.Piece, place.From, place.To).Items.Select(static fact => fact.Id)]
            : [];
        return PartItems.Of(FactsDigest.OfPiece(question.Piece).Items.Where(fact => !told.Contains(fact.Id)));
    }
}