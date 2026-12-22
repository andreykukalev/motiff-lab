using System.Text.Json;

using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What a <c>notation</c> request asks, read from it: the score for reading, the top staff alone, the bars, the ossias.</summary>
internal sealed partial class OpenPiece
{
    /// <summary>«Для чтения» (version 0.5): the score for reading with the marks of the playing that matter, "reading": "marks".</summary>
    private static bool ForReading(Request request) => request.Text("reading") switch
    {
        null => false,
        "marks" => true,
        _ => throw FacadeException.BadRequest("\"reading\" is \"marks\": the score for reading with the marks of the playing that matter."),
    };

    /// <summary>"staff": "top" writes the top staff of the piece alone (the start of a phrase in the phrase map, brief 4.3.18).</summary>
    private static bool TopStaff(Request request) => request.Text("staff") switch
    {
        null => false,
        "top" => true,
        _ => throw FacadeException.BadRequest("\"staff\" is \"top\": the top staff alone."),
    };

    /// <summary>The piece's own notes heard written grey on a frame from the Notes, in the comparison's colour of a likely artefact (0037, section 7); none without one.</summary>
    private IReadOnlyList<string> GreyNotes => Piece.Bars?.Reference?.Overtones ?? [];

    /// <summary>The bars a request names in "bars" {first, last}, or "bars": "selection" for the selection's; null for the whole piece.</summary>
    private BarRange? ExcerptOf(Request request) => ExcerptOf(request, Piece.Meter, Piece.End, () => Selection.Required().Span);

    /// <summary>
    /// The bars a request names in "bars" {first, last} of music with <paramref name="meter"/> ending at
    /// <paramref name="end"/>, or "bars": "selection" for <paramref name="selection"/>'s (a bad request without one); null
    /// for the whole (also <c>drafts.guitar</c>).
    /// </summary>
    internal static BarRange? ExcerptOf(Request request, MeterMap meter, Tick end, Func<TickSpan>? selection)
    {
        if (!request.Has("bars"))
        {
            return null;
        }

        if (request.Element("bars") is { ValueKind: JsonValueKind.String } named)
        {
            if (named.GetString() != "selection" || selection is null)
            {
                throw FacadeException.BadRequest(selection is null ? "Send \"bars\" {first, last}." : "Send \"bars\" {first, last} or \"selection\".");
            }

            return BarRange.Of(meter, selection());
        }

        Request range = request.Object("bars");
        int first = range.Int("first") ?? throw FacadeException.BadRequest("Send \"bars\" {first, last} or \"selection\".");
        int last = range.Int("last") ?? first;
        int lowest = meter.FirstBarNumber;
        int highest = meter.BarAt(new Tick(Math.Max(0, end.Value - 1))).Number;
        if (first < lowest || last < first || last > highest)
        {
            throw FacadeException.BadRequest($"\"bars\" runs from {lowest} to {highest}, first before last.");
        }

        return new BarRange(first, last);
    }

    /// <summary>What a request asks to engrave above the original: "ossia" as one source or a list of up to two.</summary>
    private static IReadOnlyList<string> OssiaSources(Request request)
    {
        if (!request.Has("ossia"))
        {
            return [];
        }

        IReadOnlyList<string> sources = request.Element("ossia") is { ValueKind: JsonValueKind.String } one ? [one.GetString()!] : request.Texts("ossia");
        if (sources.Count is 0 or > MaxOssias)
        {
            throw FacadeException.BadRequest($"\"ossia\" names one or {MaxOssias} sources: \"variation\", \"asPlayed\", an idea's id or another version's id.");
        }

        return sources;
    }
}