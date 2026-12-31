using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// What <c>drafts.open</c> opens only to be shown and heard: the draft's score, a row of it alone, or that row in turn with
/// what is written. <paramref name="Piece"/> makes it (a call that names nothing there throws only then),
/// <paramref name="Spelling"/> writes what was moved to another key, <paramref name="Write"/> says what it is in the answer.
/// </summary>
internal sealed record DraftShown(string Id, Func<Project> Piece, TransposedSpelling? Spelling, Action<Utf8JsonWriter> Write)
{
    public static DraftShown Of(OpenPiece owner, Request fields)
    {
        string id = fields.Required("draft");
        string? variant = fields.Text("variant");
        if (fields.Enum<TurnsBy>("inTurn") is { } by)
        {
            return InTurn(owner, fields, by);
        }

        // What is only offered, and a recording's recognised notes, are opened from the draft with them, which is not kept.
        Draft? shown = DraftTryCalls.Shown(owner, variant, fields);
        Draft? draft = shown ?? owner.Project.FindDraft(id);
        Project project = shown is null ? owner.Project : owner.Project.ChangeDraft(id, _ => shown);
        return new DraftShown(
            id,
            () => project.ViewOfDraft(id, variant, fields.Text("place")),
            draft is null ? null : variant is null ? DraftMusic.SpellingOf(draft) : DraftTries.SpellingOf(draft, variant),
            json =>
            {
                if (variant is null)
                {
                    DraftRequest.View(json, draft!, owner.Words);
                }
                else
                {
                    json.WriteString("variant", variant);
                }
            });
    }

    /// <summary>
    /// «Сравнить» on the draft's sheet (build 1.37, #1145): what is written in the place "place" (the first when none) and its
    /// row "variant", what is only offered too, one after another as one piece, "inTurn": "whole", or "bars", a bar of each (unavailable, in words, over
    /// other bars); answered as a row alone is, with "turns" [{"variant", "onset", "end" (the row's own ticks), "at" (where the
    /// turn starts in this piece)}] in order, the turns end to end. It is heard, not engraved: it has no spelling.
    /// </summary>
    private static DraftShown InTurn(OpenPiece owner, Request fields, TurnsBy by)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.ShownOf(owner, fields);
        string variant = fields.Required("variant");
        if (variant == place.Base)
        {
            throw FacadeException.BadRequest("What is written is compared with a try, not with itself.");
        }

        IReadOnlyList<DraftTurn> turns = [];
        return new DraftShown(
            draft.Id,
            () =>
            {
                DraftInTurn inTurn = DraftInTurn.Of((place.Base, place.BaseVariant.Music), (variant, DraftMusic.OfRow(draft, variant, place.Id)), by, owner.Words);
                turns = inTurn.Turns;
                return owner.Project.ViewOf(draft, inTurn.Music);
            },
            null,
            json =>
            {
                json.WriteString("variant", variant);
                OwnReadingAnswer.List(json, "turns", turns, turn =>
                {
                    json.WriteString("variant", turn.Row);
                    Answer.Ends(json, turn.Span);
                    json.WriteNumber("at", turn.At.Value);
                });
            });
    }
}