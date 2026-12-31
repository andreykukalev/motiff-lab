using System.Globalization;
using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Поставить в пьесу» and «Вернуть написанное» (brief 4.10.24, #1148): a try of a draft put in the piece where the draft was
/// taken from, taken out again, and the tries that stand. The written notes never change; what a try changes of what is
/// read and heard is <see cref="TriesView"/>.
/// </summary>
internal static class StandingTriesRequest
{
    /// <summary>
    /// "tries", in time order: [{"draft", "place", "variant" (as drafts.lanes names the row), "number" (among the place's tries,
    /// from 1), "name" (the musician's, null when none), "onset", "end" (the piece's ticks), "music" (another text once the
    /// try sounds or reads otherwise)}]. One the file names that cannot stand (its draft gone, other bars) is not among them.
    /// </summary>
    public static string Standing(OpenPiece owner) => Answer.Write(json => OwnReadingAnswer.List(json, "tries", TriesView.Standing(owner), standing =>
    {
        json.WriteString("draft", standing.Draft.Id);
        json.WriteString("place", standing.Place.Id);
        json.WriteString("variant", standing.Row.Id);
        json.WriteNumber("number", standing.Number);
        json.WriteString("name", standing.Row.Recipe?.Name);
        Answer.Ends(json, standing.Span);
        json.WriteString("music", Fingerprint(standing.Row.Music));
    }));

    /// <summary>
    /// The row "variant" of the place "place" (its first when none) of the draft "draft" stands in the piece from now on, "now" its
    /// time, in the place of any other over its bars, which stays in its draft. A «Проба 1» still as written comes into the draft
    /// first, so its next change is heard in the piece. One that does not fit the piece is unavailable, in words. Answers the
    /// sources with "draft", "place" and "variant" (the id it stands by).
    /// </summary>
    public static string PutIn(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.PlaceOf(owner, request);
        string row = request.Required("variant");
        (Draft kept, string id) = DraftCarryRequest.Refused(() => DraftTries.Kept(draft, place.Id, row, request.Now(), owner.Ids, owner.Words));
        SourceMusic written = place.BaseVariant.Music;
        (TickSpan? there, string? away) = TryFit.InPiece(place.BaseVariant, SourceMusic.OfPiece(owner.Piece, owner.Notes), owner.Project.NotesId, owner.Words);
        if ((away ?? TryFit.Reason(written, DraftMusic.OfRow(kept, id, place.Id), owner.Words)) is { } reason)
        {
            throw FacadeException.Unavailable(reason);
        }

        string answer = owner.Changed(
            request,
            piece => piece.ChangeDraft(draft.Id, _ => kept).WithTries([PlaceTrial.Of(there!.Value, draft.Id, place.Id, id, request.Now())]),
            json => DraftRequest.Added(json, draft.Id, place.Id, id));
        owner.Sources.KeepDraftBefore(draft, kept, []);
        return answer;
    }

    /// <summary>
    /// The try of the place "place" of the draft "draft" that stands in the piece, or with no "place" every one of the draft,
    /// leaves it and stays in the draft: what is written is back. Answers the sources with "draft" and "taken" [{"place",
    /// "variant"}], what drafts.putIn puts back; none where none stood.
    /// </summary>
    public static string TakeOut(OpenPiece owner, Request request)
    {
        string draft = request.Required("draft");
        string? place = request.Text("place");
        (string Draft, string Place, string Variant)[] taken = [.. TriesView.Standing(owner).Select(static standing => (standing.Draft.Id, standing.Place.Id, standing.Row.Id)).Where(each => Goes(each))];
        return owner.Changed(request, piece => piece.WithoutTries(trial => Goes(trial.Named())), json =>
        {
            json.WriteString("draft", draft);
            OwnReadingAnswer.List(json, "taken", taken, each =>
            {
                json.WriteString("place", each.Place);
                json.WriteString("variant", each.Variant);
            });
        });

        bool Goes((string Draft, string Place, string Variant)? named) => named is { } trial && trial.Draft == draft && (place is null || trial.Place == place);
    }

    private static string Fingerprint(SourceMusic music) => PieceOriginal.Fingerprint(Encoding.UTF8.GetBytes(string.Join(';', music.Notes.Select(static note =>
        string.Create(CultureInfo.InvariantCulture, $"{note.Pitch.MidiNumber},{note.Span.Onset.Value},{note.Span.Duration},{note.Hand?.Value}")))));
}