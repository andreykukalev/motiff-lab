using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The calls on a draft's tries: its rows, their notes, what is offered, put or taken out, those that stand in the piece, and the recording beside them.</summary>
internal static class DraftTryCalls
{
    public static readonly FacadeCall<DraftCall>[] All =
    [
        new("drafts.lanes", static (call, fields) => DraftTryRequest.Lanes(call.Owner, fields)),
        new("drafts.notation", static (call, fields) => DraftNotationRequest.Rows(call.Owner, fields)),
        new("drafts.try", static (call, fields) => DraftTryRequest.Change(call.Owner, fields)),
        new("drafts.accompaniments", static (call, fields) => DraftAccompanimentRequest.Offers(call.Owner, fields)),
        new("drafts.beside", static (call, fields) => DraftBesideRequest.Change(call.Owner, fields)),
        new("drafts.tryOffers", static (call, fields) => DraftTryOffersRequest.Offers(call.Owner, fields)),
        new("drafts.tryNotes", static (call, fields) => DraftTryNotesRequest.Notes(call.Owner, fields)),
        new("drafts.tryNote", static (call, fields) => DraftTryNotesRequest.Change(call.Owner, fields)),
        new("drafts.removeTry", static (call, fields) => DraftTryRequest.Remove(call.Owner, fields)),
        new("drafts.standing", static (call, _) => StandingTriesRequest.Standing(call.Owner)),
        new("drafts.putIn", static (call, fields) => StandingTriesRequest.PutIn(call.Owner, fields)),
        new("drafts.takeOut", static (call, fields) => StandingTriesRequest.TakeOut(call.Owner, fields)),
    ];

    /// <summary>The draft with the row that drafts.open is asked for and the draft does not keep: what is only offered, or a recording's recognised notes; null for any other row.</summary>
    public static Draft? Shown(OpenPiece owner, string? variant, Request fields) =>
        fields.Has("offer") ? DraftTryRequest.ShownOf(owner, fields).Draft
        : variant == DraftBeside.Row ? DraftBesideRequest.Opened(owner, fields)
        : null;
}