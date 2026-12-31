using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// Two places of a piece side by side (<see cref="PlaceComparison"/>; brief 4.3.18, 4.6.8): <c>places.compare</c>. Reads the
/// request and writes the answer; the comparison itself is the analysis's.
/// </summary>
internal static class PlacesRequest
{
    /// <summary>
    /// places.compare: "first" and "second" each {onset, end}, places that end by the piece's end; "phrases" when both are
    /// the musician's, "written" to compare them as written whatever their keys, "semitones" the key shown. Answers
    /// "are" (<see cref="PlacesAre"/>), "semitones" (how much higher the second place is than it is shown, 0 as written),
    /// "line" and "spoken" (what is said over the notes); "bars", the pairs in order, each {first, second (the bar's number
    /// in that place, or null opposite nothing), same}; "folds", the runs of same bars that may be shown folded, each {from, to (its
    /// pairs, by index), first, second ({onset, end} in that place)}; "differences" in order, each {from, to (its pairs, by index), lines
    /// (what stands between the rows), spoken, first, second (each {notes: the ids of its elements that differ, hear: what is
    /// played of that place, or null})}; "document" (MEI, both places one under the other, a measure for each pair of bars,
    /// <see cref="RowsNotation"/>).
    /// </summary>
    public static string Compare(OpenPiece piece, Request request)
    {
        TickSpan first = request.Span("first") ?? throw FacadeException.BadRequest("\"first\" is a place {onset, end}.");
        TickSpan second = request.Span("second") ?? throw FacadeException.BadRequest("\"second\" is a place {onset, end}.");
        if (first.End > piece.Piece.End || second.End > piece.Piece.End)
        {
            throw FacadeException.BadRequest("A place lies within the piece.");
        }

        PlaceComparison compared = PlaceComparison.Of(piece.Notes, piece.Piece.Meter, first, second, asWritten: request.Bool("written") == true || piece.ShownFrom is { Draft: true });
        ComparedRow[] rows = ComparedRow.Of(piece, compared, OpenPiece.SemitonesOf(request));
        (string mei, IReadOnlyList<WrittenRow> written) = RowsNotation.Write([.. rows.Select(static row => row.Notation)]);
        var words = new ComparisonWords(compared, piece.Words, (note, one) => rows[one ? 0 : 1].Spelled(note)) { Together = piece.Notes.ToLookup(static note => note.Span.Onset) };
        BarText shown = BarText.OnScreen(piece.Words, piece.Piece.Meter), said = BarText.Spoken(piece.Words);
        bool phrases = request.Bool("phrases") == true;
        return Answer.Write(json =>
        {
            json.WriteString("are", JsonWrite.Name(compared.Are));
            json.WriteNumber("semitones", compared.Semitones);
            json.WriteString("line", words.Line(shown, phrases));
            json.WriteString("spoken", words.Line(said, phrases));
            OwnReadingAnswer.List(json, "bars", compared.Bars, bar =>
            {
                Answer.OptionalNumber(json, "first", bar.First?.Number);
                Answer.OptionalNumber(json, "second", bar.Second?.Number);
                json.WriteBoolean("same", bar.Same);
            });
            OwnReadingAnswer.List(json, "folds", compared.Folds, fold =>
            {
                json.WriteNumber("from", fold.From);
                json.WriteNumber("to", fold.To);
                Answer.Span(json, "first", Between(compared.Bars[fold.From].First, compared.Bars[fold.To].First));
                Answer.Span(json, "second", Between(compared.Bars[fold.From].Second, compared.Bars[fold.To].Second));
            });
            OwnReadingAnswer.List(json, "differences", compared.Differences, difference =>
            {
                json.WriteNumber("from", difference.From);
                json.WriteNumber("to", difference.To);
                JsonWrite.Texts(json, "lines", words.Between(difference, shown));
                json.WriteString("spoken", string.Join(", ", words.Between(difference, said)));
                Side(json, "first", difference.First, written[0], compared.Heard(difference, first: true));
                Side(json, "second", difference.Second, written[1], compared.Heard(difference, first: false));
            });
            json.WriteString("document", mei);
        });
    }

    /// <summary>From one bar to another; every bar of a fold is in both places.</summary>
    private static TickSpan Between(PlaceBar? from, PlaceBar? to) => TickSpan.FromBounds(from!.Value.Span.Onset, to!.Value.Span.End);

    private static void Side(Utf8JsonWriter json, string name, IReadOnlyList<Note> notes, WrittenRow row, TickSpan? hear)
    {
        json.WriteStartObject(name);
        JsonWrite.Texts(json, "notes", [.. notes.Select(note => WrittenRows.ElementOf(note, row))]);
        if (hear is { } span)
        {
            Answer.Span(json, "hear", span);
        }
        else
        {
            json.WriteNull("hear");
        }

        json.WriteEndObject();
    }
}