using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// Two places of a piece side by side (<see cref="PlaceComparison"/>; brief 4.3.18, 4.6.8): <c>places.compare</c>, which
/// <see cref="OpenPiece"/> answers with its notes. Reads the request and writes the answer; the comparison itself is
/// the analysis's.
/// </summary>
internal static class PlacesRequest
{
    /// <summary>
    /// places.compare: "first" and "second" each {onset, end}, places of <paramref name="notes"/> that end by
    /// <paramref name="end"/>. Answers "bars", the pairs in order, each {first, second (the bar's number in that place, or
    /// null where the place is the shorter), same}, and "same", how many pairs hold the same notes. A fact of the notes
    /// shown, with no reading of why they differ.
    /// </summary>
    public static string Compare(Request request, IReadOnlyList<Note> notes, MeterMap meter, Tick end)
    {
        TickSpan first = request.Span("first") ?? throw FacadeException.BadRequest("\"first\" is a place {onset, end}.");
        TickSpan second = request.Span("second") ?? throw FacadeException.BadRequest("\"second\" is a place {onset, end}.");
        if (first.End > end || second.End > end)
        {
            throw FacadeException.BadRequest("A place lies within the piece.");
        }

        IReadOnlyList<ComparedBar> bars = PlaceComparison.Of(notes, meter, first, second);
        return Answer.Write(json =>
        {
            json.WriteStartArray("bars");
            foreach (ComparedBar bar in bars)
            {
                json.WriteStartObject();
                Answer.OptionalNumber(json, "first", bar.First);
                Answer.OptionalNumber(json, "second", bar.Second);
                json.WriteBoolean("same", bar.Same);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            json.WriteNumber("same", bars.Count(static bar => bar.Same));
        });
    }
}