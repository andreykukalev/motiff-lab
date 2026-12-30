using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The calls about the marks on a PDF's pages (0023): the strokes and the bookmarks, the same on a piece that is only its PDF
/// and on one that keeps the PDF beside its notes, each on the project the <see cref="SourceOwner"/> holds. "original" names
/// another PDF or photos of the piece (version 0.6); without it the call is about the piece's first PDF. Each answers all the
/// marks on those pages; the notes' own marks are never among them.
/// </summary>
internal static class PageMarksRequest
{
    public static readonly FacadeCall<SourceOwner>[] Calls =
    [
        new("document.marks", static (on, request) => Answer.Write(json => Write(json, on.Get().PageMarksOf(OriginalOf(on.Get(), request)))), CallFlags.NeedsPdf),
        new("document.ink.add", static (on, request) => Change(on, request, marks => marks.WithInk([.. marks.Ink.Where(stroke => !PageStrokes.Ids(request.Elements("strokes")).Contains(stroke.Id)), .. request.Elements("strokes").Select(PageStrokes.Read)])), CallFlags.NeedsPdf),
        new("document.ink.remove", static (on, request) => Change(on, request, marks => marks.WithInk([.. marks.Ink.Where(stroke => !request.Texts("ids").Contains(stroke.Id))])), CallFlags.NeedsPdf),
        new("document.ink.clear", static (on, request) => Change(on, request, marks => marks.WithInk(request.Int("page") is { } page ? [.. marks.Ink.Where(stroke => stroke.Bar.Value != page)] : [])), CallFlags.NeedsPdf),
        new("document.bookmark.add", static (on, request) => Change(on, request, marks => marks.AddBookmark(request.Int("page") ?? throw FacadeException.BadRequest("Send \"page\", from 1."), request.Text("name"), request.Now(), on.Ids)), CallFlags.NeedsPdf),
        new("document.bookmark.rename", static (on, request) => Change(on, request, marks => marks.RenameBookmark(request.Required("id"), request.Text("name"))), CallFlags.NeedsPdf),
        new("document.bookmark.remove", static (on, request) => Change(on, request, marks => marks.RemoveBookmark(request.Required("id"))), CallFlags.NeedsPdf),
    ];

    /// <summary>The original whose pages a call is about: "original", the piece's first PDF by default; one with pages of a live PDF or photos.</summary>
    public static string OriginalOf(Project project, Request request)
    {
        string id = request.Text("original") ?? PieceOriginal.DocumentId;
        return project.FindOriginal(id) is { Kind: OriginalKind.Pdf or OriginalKind.Images }
            ? id
            : throw FacadeException.BadRequest($"There is no PDF or photos {id} in this piece.");
    }

    /// <summary>"marks": the strokes and the bookmarks.</summary>
    public static void Write(Utf8JsonWriter json, DocumentMarks marks)
    {
        json.WriteStartObject("marks");
        json.WriteStartArray("ink");
        foreach (InkStroke stroke in marks.Ink)
        {
            ProjectFile.WriteStroke(json, stroke, static (writer, ink) => writer.WriteNumber("page", ink.Bar.Value));
        }

        json.WriteEndArray();
        json.WriteStartArray("bookmarks");
        foreach (PageBookmark bookmark in marks.Bookmarks)
        {
            json.WriteStartObject();
            json.WriteString("id", bookmark.Id);
            json.WriteNumber("page", bookmark.Page);
            if (bookmark.Name is { } named)
            {
                json.WriteString("name", named);
            }
            else
            {
                json.WriteNull("name");
            }

            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static string Change(SourceOwner on, Request request, Func<DocumentMarks, DocumentMarks> change)
    {
        string id = OriginalOf(on.Get(), request);
        try
        {
            on.Set(on.Get().WithPageMarks(id, change(on.Get().PageMarksOf(id))));
        }
        catch (Exception exception) when (exception is ArgumentException or ProjectFileException)
        {
            throw FacadeException.BadRequest(exception.Message);
        }

        return Answer.Write(json => Write(json, on.Get().PageMarksOf(id)));
    }
}