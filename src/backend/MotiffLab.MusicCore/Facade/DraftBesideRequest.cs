using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Facade;

/// <summary>«Запись рядом» of a draft (build 1.37, #1152; <see cref="DraftBeside"/>): the place's stretch of a recording of the piece, under what is written.</summary>
internal static class DraftBesideRequest
{
    /// <summary>
    /// The recording beside the draft "draft" changed, only by what is sent: "original", the recording's original (null takes
    /// the row away; another one starts anew, its sound shown), "ms" {"from", "to"} (the stretch as the musician set it, null for the one the app
    /// finds), "show" (sound; notes: those recognised in it, unavailable while there are none of this place). Answers the
    /// sources with "draft", "place", "variant" (null) and "dropped" (none). Undone by drafts.undo.
    /// </summary>
    public static string Change(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.PlaceOf(owner, request);
        DraftBeside? beside = Sent(owner, draft, place, request);
        return DraftRequest.Restructured(owner, request, draft, place.Id, null, each => each with { Beside = beside });
    }

    private static DraftBeside? Sent(OpenPiece owner, Draft draft, DraftPlace place, Request request)
    {
        string? original = request.Sends("original") ? request.Text("original") : draft.Beside?.Original;
        if (original is null)
        {
            return null;
        }

        if (OriginalOf(owner, original) is null)
        {
            throw FacadeException.BadRequest($"The piece has no recording {original}.");
        }

        DraftBeside beside = draft.Beside is { } there && there.Original == original ? there : new DraftBeside(original);
        bool notes = request.Text("show") switch
        {
            null => beside.Notes,
            "sound" => false,
            "notes" => true,
            _ => throw FacadeException.BadRequest("\"show\" is sound or notes."),
        };
        if (notes && HeardOf(owner, draft, place, original) is null)
        {
            throw FacadeException.Unavailable(owner.Words.T("No notes of this place are recognised in the recording yet.", "Ноты этого места в записи ещё не распознаны."));
        }

        beside = beside with { Notes = notes };
        return request.Sends("ms") ? DraftCarryRequest.Refused(() => beside with { Milliseconds = Stretch(request) }) : beside;
    }

    private static (long, long)? Stretch(Request request)
    {
        if (!request.Has("ms"))
        {
            return null;
        }

        using Request ms = request.Object("ms");
        return (ms.Long("from") ?? throw FacadeException.BadRequest("A stretch needs \"from\"."), ms.Long("to") ?? throw FacadeException.BadRequest("A stretch needs \"to\"."));
    }

    private static PieceOriginal? OriginalOf(OpenPiece owner, string id) => owner.Project.Originals.FirstOrDefault(each => each.Id == id && each.Kind is OriginalKind.Audio);

    /// <summary>The place's music in the notes recognised in the recording, by the search of «Найти на записи»; null where there is none.</summary>
    private static DraftVariant? HeardOf(OpenPiece owner, Draft draft, DraftPlace place, string original) =>
        DraftRecordingRequest.StretchOf(owner, draft, place, original) is { } found ? new DraftVariant(DraftBeside.Row, found.AddedAt, found.From, found.Provenance, found.Music) : null;

    /// <summary>The recording's row with its recognised notes, bar under bar where it has as many bars as are written; null while the sound is shown.</summary>
    public static (TryRow Row, TryLane Lane)? RowOf(OpenPiece owner, Draft draft, DraftPlace place) =>
        draft.Beside is { Notes: true } beside && OriginalOf(owner, beside.Original) is not null && HeardOf(owner, draft, place, beside.Original) is { } heard ? Laid(place, heard) : null;

    private static (TryRow Row, TryLane Lane) Laid(DraftPlace place, DraftVariant heard) => (
        new TryRow(heard.Id, heard, heard.Music, null),
        TryLane.Of(place.BaseVariant, heard.Music, accompaniment: heard.Music.Bars.Count == place.BaseVariant.Music.Bars.Count, remeasured: false));

    /// <summary>The draft with the recording's row as a variant of its place, to be opened to be heard; never kept.</summary>
    public static Draft Opened(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.PlaceOf(owner, request);
        return RowOf(owner, draft, place) is var (row, _) ? draft.With(row.Variant!, DraftDrop.Variant, place.Id) : throw FacadeException.BadRequest("The draft shows no recognised notes.");
    }

    /// <summary>
    /// "recording" of drafts.lanes: null without one, else {"original", "show" (sound, notes), "ms" {"from", "to"} (the
    /// stretch: the musician's, else where the recognised notes are; null while neither is known), "own" (the musician set
    /// it), "heard" (the place's notes are recognised, so they can be shown), and, while the notes are shown, "row", as an entry of "tries" is laid: "variant" (recording),
    /// "size", "end", "bars", "time"}. The recognised notes are the app's guess, marked as such.
    /// </summary>
    public static void Write(Utf8JsonWriter json, OpenPiece owner, Draft draft, DraftPlace place, Action<TryRow, TryLane> laid)
    {
        if (draft.Beside is not { } beside || OriginalOf(owner, beside.Original) is null)
        {
            json.WriteNull("recording");
            return;
        }

        DraftVariant? heard = HeardOf(owner, draft, place, beside.Original);
        json.WriteStartObject("recording");
        json.WriteString("original", beside.Original);
        json.WriteString("show", beside.Notes && heard is not null ? "notes" : "sound");
        if ((beside.Milliseconds ?? heard?.From.Milliseconds) is var (from, to))
        {
            json.WriteStartObject("ms");
            json.WriteNumber("from", from);
            json.WriteNumber("to", to);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("ms");
        }

        json.WriteBoolean("own", beside.Milliseconds is not null);
        json.WriteBoolean("heard", heard is not null);
        if (beside.Notes && heard is not null)
        {
            (TryRow row, TryLane lane) = Laid(place, heard);
            json.WriteStartObject("row");
            json.WriteString("variant", row.Id);
            laid(row, lane);
            json.WriteString("time", JsonWrite.Name(lane.Time));
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("row");
        }

        json.WriteEndObject();
    }
}
