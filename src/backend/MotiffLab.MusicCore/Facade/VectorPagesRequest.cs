using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// document.vector on an open PDF piece (within contract 18, a call added; milestone 01, #1133): {"page": from 1} → {"engine",
/// "pages": how many the PDF has, and that page's fields as scan.vector answers them}, so the app shows which page is being
/// read and may stop between them. The pages are asked for in their order, page 1 beginning anew; any other is "badRequest".
/// The last page's answer, every page before it read, also brings "check", what the pages say together (<see cref="PdfCheck"/>,
/// #1428): {"kind": "whole", "part", "scan", "unreadable" or "text", "read": [pages], "unread": [{"page", "reason"}]}. With
/// {"music": false} a page comes without "musicxml" and "report", for one who only checks the PDF.
/// Nothing is saved: the app joins the pages read (scan.join) and puts them into the piece (document.read).
/// </summary>
internal sealed class VectorPagesRequest
{
    private readonly VectorReading reading = new();

    public string Read(byte[] pdf, Request request)
    {
        VectorPageReading page;
        int pages;
        PdfCheck? check;
        try
        {
            (page, pages, check) = reading.Read(pdf, request.Int("page") ?? throw FacadeException.BadRequest("Send \"page\", from 1."));
        }
        catch (ArgumentException exception)
        {
            throw FacadeException.BadRequest(exception.Message);
        }

        return Answer.Write(json =>
        {
            json.WriteString("engine", VectorReader.EngineAndVersion);
            json.WriteNumber("pages", pages);
            VectorRequest.Page(json, page, withMusic: request.Bool("music") ?? true);
            if (check is not null)
            {
                VectorRequest.Check(json, check);
            }
        });
    }
}