using System.Text.Json;

using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The notes of the draft's sheet (build 1.37, #1146): the rows <c>drafts.lanes</c> lists, written to stand bar under bar.</summary>
internal static class DraftNotationRequest
{
    /// <summary>
    /// The rows of the place "place" (its first when none) of the draft "draft" as notation, "offer" shown as in drafts.lanes, nothing changed: "draft",
    /// "place"; "documents", MEI (<see cref="RowsNotation"/>): the first holds the written row and every row that stands
    /// under it, one below another, and each row at its own pace has one of its own; "rows", the written one and the tries
    /// in the order of drafts.lanes, or the written one alone while there is nothing to compare, the recognised notes of the recording beside it (id "recording") after the written one: [{"variant", "document"
    /// (its index), "ids" (what its elements' ids begin with), "staves" (how many), "lines" (for each bar, the id of the
    /// bar line at its right end, or of the measure that ends there), "onsets" [[tick, id]] (where notes begin in the row's
    /// ticks, and a note there)}].
    /// </summary>
    public static string Rows(OpenPiece owner, Request request)
    {
        (Draft draft, DraftPlace place) = DraftTryRequest.ShownOf(owner, request);
        SourceMusic written = place.BaseVariant.Music;
        TickSpan? inPiece = TryFit.InPiece(place.BaseVariant, SourceMusic.OfPiece(owner.Piece, owner.Notes), owner.Project.NotesId, owner.Words).Span;
        IReadOnlyList<TryRow> tries = DraftTries.Rows(draft, place);
        if (tries is [var only] && DraftTries.Same(written, only.Music))
        {
            tries = [];
        }

        List<Laid> rows = [new(place.Base, written, TryLane.OfWritten(place.BaseVariant)), .. Beside(owner, draft, place), .. tries.Select(row => new Laid(row.Id, row.Music, DraftTries.Lane(draft, place, row)))];
        Laid[][] documents = [[.. rows.Where(static row => row.Lane.Time != LaneTime.Own)], .. rows.Where(static row => row.Lane.Time == LaneTime.Own).Select(static row => new[] { row })];
        (string Mei, IReadOnlyList<WrittenRow> Rows)[] sheets = [.. documents.Select(document => RowsNotation.Write([.. document.Select(row => Notated(draft, row, Clefs(owner, inPiece, row.Lane)))]))];
        return Answer.Write(json =>
        {
            json.WriteString("draft", draft.Id);
            json.WriteString("place", place.Id);
            JsonWrite.Texts(json, "documents", [.. sheets.Select(static sheet => sheet.Mei)]);
            OwnReadingAnswer.List(json, "rows", rows, row =>
            {
                int document = Array.FindIndex(documents, each => each.Contains(row));
                json.WriteString("variant", row.Id);
                json.WriteNumber("document", document);
                WriteRow(json, row.Music, sheets[document].Rows[Array.IndexOf(documents[document], row)]);
            });
        });
    }

    /// <summary>The recording's recognised notes under what is written, where the draft shows them.</summary>
    private static IEnumerable<Laid> Beside(OpenPiece owner, Draft draft, DraftPlace place) =>
        DraftBesideRequest.RowOf(owner, draft, place) is var (row, lane) ? [new Laid(row.Id, row.Music, lane)] : [];

    private static void WriteRow(Utf8JsonWriter json, SourceMusic music, WrittenRow laid)
    {
        json.WriteString("ids", laid.IdPrefix);
        json.WriteNumber("staves", laid.Staves);
        JsonWrite.Texts(json, "lines", laid.Lines);
        json.WriteStartArray("onsets");
        foreach (var chord in music.Notes.GroupBy(static note => note.Span.Onset).OrderBy(static chord => chord.Key))
        {
            json.WriteStartArray();
            json.WriteNumberValue(chord.Key.Value);
            json.WriteStringValue(laid.IdPrefix + MeiWriter.ElementId(chord.First().Id, 0));
            json.WriteEndArray();
        }

        json.WriteEndArray();
    }

    /// <summary>The clefs the score prints at the place (<paramref name="inPiece"/>), for the hands the row plays as written; null where it stands in no time of the score.</summary>
    private static PrintedNotation? Clefs(OpenPiece owner, TickSpan? inPiece, TryLane lane) => inPiece is { } span && lane.Time is LaneTime.Same or LaneTime.Beats
        ? PrintedNotation.ClefsOf(owner.Piece, span, [.. lane.Differences.Select(static each => each.Hand)])
        : null;

    /// <summary>A row of the sheet: its id in the draft, its music and what it stands under.</summary>
    private sealed record Laid(string Id, SourceMusic Music, TryLane Lane);

    /// <summary>
    /// The row as its own view writes it (drafts.open), with the <paramref name="clefs"/> the score prints at the
    /// place. A bar with nothing to stand under goes on after the last one that has.
    /// </summary>
    private static NotationRow Notated(Draft draft, Laid row, PrintedNotation? clefs)
    {
        (_, SourceMusic music, TryLane lane) = row;
        bool heard = Transcribed.AreHeard(music.Notes);
        MeterMap meter = music.Meter;
        var bars = new List<RowBar>(lane.Bars.Count);
        foreach (LaneBar bar in lane.Bars)
        {
            TickSpan at = lane.Time == LaneTime.Own ? bar.Bar.Span
                : bar is { At: { } from, AtEnd: { } to } ? TickSpan.FromBounds(from, to)
                : new TickSpan(bars[^1].At.End, bar.Bar.Span.Duration);
            bars.Add(new RowBar(bar.Bar.Signature, bar.Bar.Span.Duration, at));
        }

        string mei = NotationGenerator.Generate(
            music.Notes, meter, OpenPiece.NotationKeys(heard, music.Keys, music.Notes), music.End, asHeard: heard,
            bars: new BarRange(meter.FirstBarNumber, meter.FirstBarNumber + bars.Count - 1), spelling: DraftTries.SpellingOf(draft, row.Id),
            printed: clefs, recording: heard).Mei;
        return new NotationRow(mei, bars);
    }
}