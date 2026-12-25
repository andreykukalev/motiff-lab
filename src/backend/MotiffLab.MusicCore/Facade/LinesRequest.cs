using System.Text.Json;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// «Тактов в строке» on the facade (decision record 0047; brief 4.2.7): the lines and pages the notes stand on, and the
/// musician's choice of them. Bars go by number here; the piece keeps them by tick (<see cref="ScoreLines"/>).
/// </summary>
internal static class LinesRequest
{
    /// <summary>
    /// lines: {"choice": "usual", "source" («Как в PDF»), "now" («Как сейчас») or "bars", "barsInLine" (with "bars", else
    /// null), "spacing": "even", "dense" or null while not chosen for the piece, "starts": the first bar of each line, "pages":
    /// the first bar of each page, both empty until they are known, "settled": whether the piece itself holds both, "source":
    /// "ready", "toRead" (an earlier version read the notes without their lines), "unread" (they were read and not told) or
    /// null for notes with no lines of their own, "now": whether «Как сейчас» is offered, "size": the printed notes' {"staff",
    /// "line"} in millimetres or null}. Not settled, the app engraves the choice as it shows the piece and sends what came out
    /// with lines.set, once: notation has a break where each line begins from then on.
    /// </summary>
    public static void Write(Utf8JsonWriter json, Project project, ImportedPiece piece)
    {
        PieceLayout layout = PieceLayout.Of(project, piece);
        IReadOnlyList<(int Bar, bool Page)> starts = layout.Shown?.Lines.In(piece.Meter, piece.End) ?? [];
        KeptLines? source = layout.KeptFor(LineChoice.Source);
        json.WriteString("choice", JsonWrite.Name(layout.Choice));
        Answer.OptionalNumber(json, "barsInLine", layout.BarsInLine);
        json.WriteString("spacing", layout.Spacing is { } spacing ? JsonWrite.Name(spacing) : null);
        JsonWrite.Numbers(json, "starts", starts.Select(static start => (long)start.Bar));
        JsonWrite.Numbers(json, "pages", layout.Shown is { Lines.Pages.Count: > 0 } ? starts.Where(static start => start.Page).Select(static start => (long)start.Bar) : []);
        json.WriteBoolean("settled", project.Layout?.Shown is { Lines.Pages.Count: > 0 });
        json.WriteString("source", source is not null ? "ready" : layout.Unread ? "unread" : project.Scan is not null ? "toRead" : null);
        json.WriteBoolean("now", layout.HasNow);
        if (source?.Size is { } size)
        {
            json.WriteStartObject("size");
            json.WriteNumber("staff", size.Staff);
            json.WriteNumber("line", size.Line);
            json.WriteEndObject();
        }
        else
        {
            json.WriteNull("size");
        }
    }

    /// <summary>
    /// lines.set: "choice" with "barsInLine" for "bars", "spacing", and "starts" and "pages", the bars the lines and pages of the
    /// choice begin with as the app shows them; each may be left out, and what is left out stays. The lines are written into the
    /// piece once: sent again they change nothing, and only pages not told yet are taken. The lines of "bars" are music-core's
    /// and those of "source" the paper's, so "starts" is not needed there. While "now" is not written down, another choice is
    /// refused (`unavailable`): the app sends the lines the notes stand on first.
    /// </summary>
    public static Project Set(Project project, ImportedPiece piece, Request request)
    {
        PieceLayout layout = PieceLayout.Of(project, piece);
        if (request.Enum<LineChoice>("choice") is { } choice)
        {
            layout = Chosen(layout, choice, request.Int("barsInLine"));
        }

        layout = (layout with { Spacing = request.Enum<BarSpacing>("spacing") ?? layout.Spacing }).Counted(piece);
        IReadOnlyList<int> pages = request.Ints("pages");
        IReadOnlyList<int> starts = request.Has("starts") ? request.Ints("starts") : [.. (layout.Shown?.Lines.In(piece.Meter, piece.End) ?? []).Select(static start => start.Bar)];
        if (request.Has("starts") || request.Has("pages"))
        {
            layout = layout.Keeping(Lines(piece, starts, pages));
        }

        return project with { Layout = layout };
    }

    /// <summary>
    /// lines.read («Как в PDF» for notes an earlier version read): "musicXml" (base64), the pages of the piece's own PDF read
    /// again on the device (document.vector on a copy of it, scan.join), or nothing when none could be read. Only its lines are
    /// taken, matched to the bars of the piece: "source" is then "ready", or "unread" when they were not told or do not fit.
    /// The notes, the choice and everything else stay; the app chooses with lines.set. Refused (`unavailable`) for notes that
    /// were not read from paper; nothing changes when the lines are there already.
    /// </summary>
    public static Project Read(Project project, ImportedPiece piece, Request request)
    {
        PieceLayout layout = PieceLayout.Of(project, piece);
        if (project.Scan is null)
        {
            throw FacadeException.Unavailable("These notes were not read from a PDF.");
        }

        if (layout.KeptFor(LineChoice.Source) is not null)
        {
            return project;
        }

        ImportedPiece? paper = request.Text("musicXml") is { } xml
            ? PieceImporter.Import("lines.musicxml", ScanRepair.Repair(SourceRequest.Base64(xml, "musicXml"))).Piece
            : null;
        return project with { Layout = layout.ReadAgain(piece, paper) };
    }

    private static PieceLayout Chosen(PieceLayout layout, LineChoice choice, int? bars)
    {
        if (choice == LineChoice.Bars ? bars is not (>= 1 and <= PieceLayout.MaxBarsInLine) : bars is not null)
        {
            throw FacadeException.BadRequest($"\"barsInLine\" is 1 to {PieceLayout.MaxBarsInLine}, with \"choice\": \"bars\" alone.");
        }

        // Another choice before «Как сейчас» is written down would lose the lines the musician knows for good.
        return (choice == LineChoice.Source && layout.KeptFor(choice) is null) || (choice == LineChoice.Now && !layout.HasNow)
            ? throw FacadeException.Unavailable("These notes have no such lines.")
            : layout is { Choice: LineChoice.Now, Shown: null } && choice != LineChoice.Now ? throw FacadeException.Unavailable("Send the lines the notes stand on first.")
            : layout.Choosing(choice, bars);
    }

    private static ScoreLines Lines(ImportedPiece piece, IReadOnlyList<int> starts, IReadOnlyList<int> pages)
    {
        try
        {
            return ScoreLines.From(piece.Meter, piece.End, starts, pages);
        }
        catch (ArgumentException exception)
        {
            throw FacadeException.BadRequest(exception.Message);
        }
    }
}