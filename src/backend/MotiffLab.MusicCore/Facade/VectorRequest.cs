using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// scan.vector on piece 0 (within contract 12, a call added; decision record 0029, «Авто»): {"pdf": base64} → {"engine":
/// "vector 6", "pages": [{"page" (from 1), "kind": "read", "scan" or "blank", "notes", "bars", "issues": [English],
/// "musicxml" (a page read here, the scan server's shape, for scan.join), "report" (its page report as the server writes
/// one)}]}. A page of kind "scan" goes to the scan server; a blank one has no music. Pure: nothing is kept or sent.
/// Within contract 18 (milestone 01, #1133; fields added): "reason", why a page was not read: "image" (a scan or a
/// picture), "font" (a music font not known), "layout" (staves not told apart) or "unsure" (too much of it did not add
/// up), null for the other kinds; and "doubtful", the bars of a page read here that may be wrong, numbered from 1 on
/// the page.
/// </summary>
internal static class VectorRequest
{
    /// <summary>The PDF reader's name with its version, as version and "engine" give it.</summary>
    public const string Reader = VectorReader.EngineAndVersion;

    public static string Read(Request fields)
    {
        byte[] pdf;
        IReadOnlyList<VectorPageReading> pages;
        try
        {
            pdf = Convert.FromBase64String(fields.Required("pdf"));
            pages = VectorReader.Read(pdf);
        }
        catch (Exception exception) when (exception is FormatException or ArgumentException)
        {
            throw FacadeException.BadRequest(exception is FormatException ? "\"pdf\" is not base64." : exception.Message);
        }

        return Answer.Write(json =>
        {
            json.WriteString("engine", VectorReader.EngineAndVersion);
            json.WriteStartArray("pages");
            foreach (VectorPageReading page in pages)
            {
                json.WriteStartObject();
                Page(json, page);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        });
    }

    /// <summary>One page's fields, for scan.vector and document.vector; its music and report only <paramref name="withMusic"/>.</summary>
    internal static void Page(Utf8JsonWriter json, VectorPageReading page, bool withMusic = true)
    {
        json.WriteNumber("page", page.Number);
        json.WriteString("kind", Name(page.Kind));
        json.WriteNumber("notes", page.Notes);
        json.WriteNumber("bars", page.Bars);
        json.WriteString("reason", page.Reason is { } reason ? Name(reason) : null);
        JsonWrite.Numbers(json, "doubtful", page.Doubtful);
        JsonWrite.Texts(json, "issues", page.Issues);
        if (withMusic && page.MusicXml is { } musicXml)
        {
            json.WriteString("musicxml", Encoding.UTF8.GetString(musicXml));
            Report(json, page.Report);
        }
    }

    /// <summary>What the pages of a PDF say together, for document.vector.</summary>
    internal static void Check(Utf8JsonWriter json, PdfCheck check)
    {
        json.WriteStartObject("check");
        json.WriteString("kind", Name(check.Kind));
        JsonWrite.Numbers(json, "read", check.Read);
        json.WriteStartArray("unread");
        foreach ((int page, VectorPageReason reason) in check.Unread)
        {
            json.WriteStartObject();
            json.WriteNumber("page", page);
            json.WriteString("reason", Name(reason));
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static string Name<T>(T value)
        where T : struct, Enum => JsonNamingPolicy.CamelCase.ConvertName(value.ToString());

    /// <summary>A page report with the keys of the scan server's X-Page-Report header.</summary>
    private static void Report(Utf8JsonWriter json, PageReport report)
    {
        json.WriteStartObject("report");
        json.WriteNumber("page", report.Page);
        json.WriteNumber("rotation", report.Rotation);
        json.WriteNumber("sharpness", report.Sharpness);
        json.WriteNumber("contrast", report.Contrast);
        json.WriteNumber("staves", report.Staves);
        json.WriteNumber("noteheads", report.Noteheads);
        json.WriteNumber("barLines", report.BarLines);
        json.WriteNumber("spacePx", report.SpacePx);
        json.WriteNumber("measures", report.Measures);
        json.WriteEndObject();
    }
}