using MotiffLab.MusicCore.Motifs;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>What both parts say of an item that is not the app's alone (decision record 0046, section 5).</summary>
internal static class FactsAbout
{
    public const string Own = " An item with \"own\" is the musician's own chord or key, not the app's finding; \"supports\" names what of theirs a fact stands on: tell both as theirs.";
}

/// <summary>What music-core found in the place asked about, or in a draft's place.</summary>
internal sealed class PlaceFactsPart() : ContextPart("place.facts", ContextLayer.App, ConsentItem.Facts,
    "What the app found in the place the question is about, each fact with an id to link and how sure it is (detected, inferred, uncertain). In a draft: where the base and the take came from, the techniques of the take against the base and the seams, in the place's own bars from 1. For several places, or one longer than 32 bars, each id starts with the bars its fact was read in." + FactsAbout.Own)
{
    protected override PartItems Of(ContextQuestion question) =>
        question.Draft is { } draft ? PartItems.Of(FactsDigest.OfDraftPlace(draft).Items)
        : question.Place is { } place ? PartItems.Of(FactsDigest.OfRange(question.Piece, place.From, place.To).Items)
        : PartItems.Of(question.Places.SelectMany(static place => Stretches(place.Bars)).Distinct()
            .SelectMany(bars => FactsDigest.OfRange(question.Piece, bars.From, bars.To).NamedByRange().Items));

    /// <summary>The bars in stretches as long as music-core reads at once.</summary>
    private static IEnumerable<(int From, int To)> Stretches((int From, int To) bars)
    {
        for (int from = bars.From; from <= bars.To; from += MotifSelection.MaxBars)
        {
            yield return (from, Math.Min(bars.To, from + MotifSelection.MaxBars - 1));
        }
    }
}

/// <summary>What music-core found in the whole piece.</summary>
internal sealed class PieceFactsPart() : ContextPart("piece.facts", ContextLayer.App, ConsentItem.Facts,
    "What the app found in the whole piece, each fact with an id to link, how sure it is and the piece's bars it is about." + FactsAbout.Own)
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