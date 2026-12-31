using System.Text.Json;

using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The tries of a draft's place (build 1.35, #1146; brief 4.10.6): the rows of the draft's sheet lined up bar under bar, a
/// try changed or made from a row, and a row taken away. A try is the draft's structure, not a step: drafts.undo takes a
/// change back while the piece stays open. Nothing here changes the piece's notes.
/// </summary>
internal static class DraftTryRequest
{
    /// <summary>
    /// The rows of the place "place" (its first when none) of the draft "draft", nothing changed: "draft", "place"; "written",
    /// the row of what is written, {"variant", "part" (all, right, left, melody), "size" («8 × 3/8»), "end", "bars", "inPiece"
    /// {"onset", "end"} where it is in the piece's notes now, null with "reason" when nothing of the draft can stand there};
    /// "recording", the recording beside it, null when none (<see cref="DraftBesideRequest.Write"/>);
    /// "tries", the rows under it, never none: [{"variant" (its id; "result" for what an older draft's steps made; the
    /// written one's own id for «Проба 1» not changed yet), "number" (from 1), "name" (the musician's, null when none),
    /// "title" (an accompaniment's pattern by name, «Буги-вуги», null for another), "assistant" (put on its offer), "accompaniment" (its
    /// chords, <see cref="DraftAccompanimentRequest.Write"/>, else null),
    /// "changes" («левая рука аккордами, пунктир», or what an older draft copied it from), "changeable" (false for a row a change
    /// makes a new try from), "change" (what drafts.try takes, only what is changed, its accompaniment apart; null when not changeable), "removable"
    /// (whether drafts.removeTry takes it), "size", "end", "time" (same, beats, bars, own: <see cref="LaneTime"/>), "bars", "fits" (it can stand in the piece), "reason"
    /// (why not, in words; null when it can), "sameBars" (it can be heard bar by bar with what is written, drafts.open's "inTurn"), "stands" (it stands in the piece now, <see cref="StandingTriesRequest"/>),
    /// "differences" [{"hand", "onset", "end"}] (the row's bars to frame)}]; and
    /// "plain": one try and still as written, shown as ordinary notes with nothing to compare. "bars" [{"number", "onset",
    /// "end" (the row's ticks), "meter" [3, 8], "at", "atEnd"}]: the written row's ticks its ends stand under, left out where
    /// nothing corresponds. With "offer", the fields of drafts.try, what that would put is a last row of the id "offer", and
    /// so in drafts.notation and drafts.open: nothing is kept.
    /// </summary>
    public static string Lanes(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = ShownOf(owner, request);
        Words words = owner.Words;
        SourceMusic written = place.BaseVariant.Music;
        (TickSpan? inPiece, string? away) = TryFit.InPiece(place.BaseVariant, SourceMusic.OfPiece(owner.Piece, owner.Notes), owner.Project.NotesId, words);
        IReadOnlyList<TryRow> rows = DraftTries.Rows(draft, place);
        string? standing = TriesView.Standing(owner).FirstOrDefault(each => each.Draft.Id == draft.Id && each.Place.Id == place.Id)?.Row.Id;
        TryLane[] lanes = [.. rows.Select(row => DraftTries.Lane(draft, place, row))];
        return Answer.Write(json =>
        {
            json.WriteString("draft", draft.Id);
            json.WriteString("place", place.Id);
            json.WriteStartObject("written");
            json.WriteString("variant", place.Base);
            json.WriteString("part", JsonWrite.Name(place.BaseVariant.From.Part));
            Laid(json, TryFit.Size(written, written, words), written, TryLane.OfWritten(place.BaseVariant));
            if (inPiece is { } span)
            {
                Answer.Span(json, "inPiece", span);
            }
            else
            {
                json.WriteNull("inPiece");
            }

            json.WriteString("reason", away);
            json.WriteEndObject();
            DraftBesideRequest.Write(json, owner, draft, place, (row, lane) => Laid(json, TryFit.Size(written, row.Music, words), row.Music, lane));
            OwnReadingAnswer.List(json, "tries", rows.Zip(lanes).Index(), each =>
            {
                (TryRow row, TryLane lane) = each.Item;
                Named(json, row, each.Index + 1, words);
                json.WriteBoolean("removable", DraftTries.IsRemovable(place, row.Id));
                Laid(json, TryFit.Size(written, row.Music, words), row.Music, lane);
                json.WriteString("time", JsonWrite.Name(lane.Time));
                string? reason = away ?? TryFit.Reason(written, row.Music, words);
                json.WriteBoolean("fits", reason is null);
                json.WriteString("reason", reason);
                json.WriteBoolean("sameBars", TryFit.SameBars(written, row.Music));
                json.WriteBoolean("stands", standing == row.Id);
                OwnReadingAnswer.List(json, "differences", lane.Differences, difference =>
                {
                    json.WriteString("hand", JsonWrite.Name(difference.Hand));
                    Answer.Ends(json, difference.Span);
                });
            });
            json.WriteBoolean("plain", rows is [var only] && DraftTries.Same(written, only.Music));
        });
    }

    /// <summary>
    /// «Изменить пробу» and «Новая проба»: the row "variant" (as drafts.lanes names it, what is written when none) of the
    /// place "place" (the first when none) of the draft "draft" changed, or with "copy": true a new try from it; a row that is
    /// not "changeable" always gives a new one, a try of a later build none. The change is only what is sent, the rest stays: "name" (null takes it away), "pattern"
    /// (asWritten, simpler, leftChords, bassOctaves, bassSingle), "rhythm" (asWritten, earlier, later, dotted, swing, straight,
    /// longer, shorter, otherMeter with "meter" [6, 8]; "meter" alone says otherMeter), "rhythmOnly" (each hand on one
    /// pitch), "ornaments" (false leaves them out), "octave" (−3 to 3), "semitones" (−12 to 12), "accompaniment" (boogie,
    /// stride, alberti, backbeat: built on the place's chords in place of the row's notes, the chords it has kept), "chords" [{"bar" (from 0), "step", "alter", "quality"; only "bar" for
    /// silence}] of an accompaniment, as they sound in the try, "assistant" (true when it is put on the assistant's offer); "written": true first takes every change back, to
    /// what is written. They add to one another whatever their order (<see cref="TryMusic"/>). "now" is its time. What the
    /// notes cannot take is unavailable, in words, and nothing changes. Answers the sources with "draft", "place", "variant"
    /// (the try), "dropped" (none) and "returned" (<see cref="DraftRequest.Restructured(OpenPiece, Request, Draft, string?, string?, Func{Draft, Draft}, Action{Utf8JsonWriter, Draft}?)"/>).
    /// </summary>
    public static string Change(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = PlaceOf(owner, request);
        string row = request.Text("variant") ?? place.Base;
        Func<TryRecipe, TryRecipe> change = Sent(owner, place, request);
        (Draft changed, string id) = DraftCarryRequest.Refused(() => request.Bool("copy") == true
            ? DraftTries.Copied(draft, place.Id, row, change, request.Now(), owner.Ids, owner.Words)
            : DraftTries.Changed(draft, place.Id, row, change, request.Now(), owner.Ids, owner.Words));
        return DraftRequest.Restructured(owner, request, draft, place.Id, id, _ => changed);
    }

    /// <summary>
    /// «Удалить» in a try's menu: the row "variant" of the place "place" (the first when none) of the draft "draft" goes, one
    /// an older draft copied to its shelf (<see cref="DraftTries.Without"/>); one that is not "removable" is unavailable. Answers the sources with "draft", "place",
    /// "variant" (gone) and "dropped" (the steps of an older draft that named it).
    /// </summary>
    public static string Remove(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = PlaceOf(owner, request);
        string row = request.Required("variant");
        return DraftRequest.Restructured(owner, request, draft, place.Id, row, each => DraftCarryRequest.Refused(() => DraftTries.Without(each, place.Id, row, owner.Words)));
    }

    /// <summary>The draft "draft" and its place "place", its first when none.</summary>
    internal static (Draft Draft, DraftPlace Place) PlaceOf(OpenPiece owner, Request request)
    {
        string id = request.Required("draft");
        Draft draft = owner.Project.FindDraft(id) ?? throw FacadeException.BadRequest($"There is no draft {id}.");
        string? place = request.Text("place");
        return (draft, (place is null ? draft.Places.FirstOrDefault() : draft.FindPlace(place)) ?? throw FacadeException.BadRequest($"The draft has no place {place}."));
    }

    /// <summary>
    /// The draft "draft" and its place as <see cref="PlaceOf"/> finds them, with what is only offered: "offer", the fields of
    /// drafts.try, shown as a last row of the id <see cref="TryRecipe.Offer"/>. Nothing of it is kept.
    /// </summary>
    internal static (Draft Draft, DraftPlace Place) ShownOf(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = PlaceOf(owner, request);
        if (!request.Has("offer"))
        {
            return (draft, place);
        }

        Request offer = request.Object("offer");
        Draft offered = DraftCarryRequest.Refused(() => DraftTries.Offered(draft, place.Id, offer.Text("variant") ?? place.Base, Sent(owner, place, offer), draft.CreatedAt, owner.Ids, owner.Words));
        return (offered, offered.FindPlace(place.Id)!);
    }

    private static Func<TryRecipe, TryRecipe> Sent(OpenPiece owner, DraftPlace place, Request request)
    {
        TryRhythm? rhythm = request.Enum<TryRhythm>("rhythm") ?? (request.Sends("meter") ? TryRhythm.OtherMeter : null);
        var change = new TryChange
        {
            Written = request.Bool("written") == true,
            Style = request.Enum<AccompanimentStyle>("accompaniment"),
            Chords = [.. request.Elements("chords").Select(DraftAccompanimentRequest.ChordSent)],
            Pattern = request.Enum<TryPattern>("pattern"),
            Rhythm = rhythm,
            Meter = rhythm != TryRhythm.OtherMeter ? null
                : request.Ints("meter") is [var beats, var unit] ? new TimeSignature(beats, unit)
                : throw FacadeException.BadRequest("Another meter is sent as \"meter\": [6, 8]."),
            RhythmOnly = request.Bool("rhythmOnly"),
            Ornaments = request.Bool("ornaments"),
            Octave = request.Int("octave"),
            Semitones = request.Int("semitones"),
        };
        return recipe =>
        {
            TryRecipe changed = change.On(recipe, place.Base, DraftAccompanimentRequest.KeyOf(place), () => DraftAccompanimentRequest.ChordsOf(owner, place));
            return changed with
            {
                Name = request.Sends("name") ? request.Text("name") : changed.Name,
                Assistant = request.Bool("assistant") ?? changed.Assistant,
            };
        };
    }

    private static void Named(Utf8JsonWriter json, TryRow row, int number, Words words)
    {
        json.WriteString("variant", row.Id);
        json.WriteNumber("number", number);
        json.WriteString("name", row.Recipe?.Name);
        json.WriteString("title", row.Recipe?.Accompaniment is { } built ? TryLabels.Style(built.Style, words) : null);
        json.WriteBoolean("assistant", row.Recipe?.Assistant == true);
        DraftAccompanimentRequest.Write(json, row);
        json.WriteString("changes", row switch
        {
            { Recipe: { } recipe } => TryLabels.Changes(recipe, row.Music, words),
            { Variant: { } variant } => DraftLabels.Variant(variant, words),
            _ => words.T("put together before", "собрано раньше"),
        });
        json.WriteBoolean("changeable", row.Recipe is not null);
        if (row.Recipe is { } made)
        {
            json.WriteStartObject("change");
            (made with { Accompaniment = null, Assistant = false }).Write(json);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("change");
        }
    }

    private static void Laid(Utf8JsonWriter json, string size, SourceMusic music, TryLane lane)
    {
        json.WriteString("size", size);
        json.WriteNumber("end", music.End.Value);
        OwnReadingAnswer.List(json, "bars", lane.Bars, bar =>
        {
            json.WriteNumber("number", bar.Number);
            Answer.Ends(json, bar.Bar.Span);
            JsonWrite.Numbers(json, "meter", [bar.Bar.Signature.Numerator, bar.Bar.Signature.Denominator]);
            if (bar is { At: { } at, AtEnd: { } atEnd })
            {
                json.WriteNumber("at", at.Value);
                json.WriteNumber("atEnd", atEnd.Value);
            }
        });
    }
}