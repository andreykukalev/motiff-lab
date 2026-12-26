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
    /// null for notes with no lines of their own, "from": "pdf", "scan" or "musicXml", where those are written, or null, "now":
    /// whether «Как сейчас» is offered, "size": the printed notes' {"staff", "line"} in millimetres or null, "usual": the
    /// {"least", "most"} bars in the lines of «Обычно», its last aside, or null while they are not known, "former": the size in
    /// per cent an earlier version showed these notes at («Размер нот»), the size of the lines of "now" too, or null}. Not settled, the app engraves the choice as it
    /// shows the piece and sends what came out with lines.set, once: notation has a break where each line begins from then on.
    /// "paper": the tick each line of the PDF or the scan begins at, whichever choice is shown; empty while they are not known.
    /// </summary>
    public static void Write(Utf8JsonWriter json, Project project, ImportedPiece piece)
    {
        PieceLayout layout = PieceLayout.Of(project, piece);
        IReadOnlyList<(int Bar, bool Page)> starts = layout.Shown?.Lines.In(piece.Meter, piece.End) ?? [];
        KeptLines? source = layout.KeptFor(LineChoice.Source);
        LineSource? from = source?.From ?? (project.Scan is { } scan ? PieceLayout.ReadFrom(scan.Engine) : null);
        json.WriteString("choice", JsonWrite.Name(layout.Choice));
        Answer.OptionalNumber(json, "barsInLine", layout.BarsInLine);
        json.WriteString("spacing", layout.Spacing is { } spacing ? JsonWrite.Name(spacing) : null);
        JsonWrite.Numbers(json, "starts", starts.Select(static start => (long)start.Bar));
        JsonWrite.Numbers(json, "pages", layout.Shown is { Lines.Pages.Count: > 0 } ? starts.Where(static start => start.Page).Select(static start => (long)start.Bar) : []);
        json.WriteBoolean("settled", project.Layout?.Shown is { Lines.Pages.Count: > 0 });
        json.WriteString("source", SourceState(project, layout));
        json.WriteString("from", from is { } paper ? JsonWrite.Name(paper) : null);
        json.WriteBoolean("now", layout.HasNow);
        WriteSize(json, source?.Size);
        WriteUsual(json, layout.KeptFor(LineChoice.Usual)?.Lines.In(piece.Meter, piece.End));
        Answer.OptionalNumber(json, "former", project.LargerNotes > 0 ? LargerNotes.Percent(project.LargerNotes) : null);
        JsonWrite.Numbers(json, "paper", source is { From: LineSource.Pdf or LineSource.Scan } ? source.Lines.Lines.Select(static start => start.Value) : []);
    }

    /// <summary>"source": whether the notes' own lines are known; null for notes that have none.</summary>
    private static string? SourceState(Project project, PieceLayout layout) =>
        layout.KeptFor(LineChoice.Source) is not null ? "ready" : layout.Unread ? "unread" : project.Scan is not null ? "toRead" : null;

    /// <summary>"size": how large the printed notes are, or null.</summary>
    private static void WriteSize(Utf8JsonWriter json, NoteSize? size)
    {
        if (size is null)
        {
            json.WriteNull("size");
            return;
        }

        json.WriteStartObject("size");
        json.WriteNumber("staff", size.Staff);
        json.WriteNumber("line", size.Line);
        json.WriteEndObject();
    }

    /// <summary>"usual": how many bars the lines of «Обычно» have; the last line, often a short one, says nothing of the others.</summary>
    private static void WriteUsual(Utf8JsonWriter json, IReadOnlyList<(int Bar, bool Page)>? starts)
    {
        if (starts is not { Count: > 1 })
        {
            json.WriteNull("usual");
            return;
        }

        int[] bars = [.. starts.Zip(starts.Skip(1), static (line, next) => next.Bar - line.Bar)];
        json.WriteStartObject("usual");
        json.WriteNumber("least", bars.Min());
        json.WriteNumber("most", bars.Max());
        json.WriteEndObject();
    }

    /// <summary>
    /// lines.set: "choice" with "barsInLine" for "bars", "spacing", and "starts" and "pages", the bars the lines and pages of the
    /// choice begin with as the app shows them; each may be left out, and what is left out stays. The lines are written into the
    /// piece once: sent again they change nothing, and only pages not told yet are taken. The lines of "bars" are music-core's
    /// and those of "source" the paper's, so "starts" is not needed there. While "now" is not written down, another choice is
    /// refused (`unavailable`): the app sends the lines the notes stand on first. The size an earlier version kept stays only
    /// with the lines of "now", which stood at it; "former" says it anew with them, for a view whose page 1.27 made wider than
    /// the screen's width told.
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

        return Sized(project, layout, request.Int("former")) with { Layout = layout };
    }

    /// <summary>The size of before 1.28: kept, or told anew, while lines of "now" stand at it, those of the piece's other Notes too.</summary>
    private static Project Sized(Project project, PieceLayout layout, int? former)
    {
        if (!layout.HasNow)
        {
            return project.Sources.Notes.Any(static notes => notes.Layout?.HasNow ?? notes.Scan is not null) ? project : project.WithoutLargerNotes();
        }

        return former is { } percent ? project with { LargerNotes = LargerNotes.Nearest(percent) } : project;
    }

    /// <summary>lines.numbers: "numbers": the numbers of bars in a line that are offered, each {"barsInLine", "starts"}, the lines it gives.</summary>
    public static void WriteNumbers(Utf8JsonWriter json, ImportedPiece piece)
    {
        json.WriteStartArray("numbers");
        foreach (int bars in PieceLayout.OfferedBarsInLine)
        {
            json.WriteStartObject();
            json.WriteNumber("barsInLine", bars);
            JsonWrite.Numbers(json, "starts", ScoreLines.Of(piece.Meter, piece.End, bars).In(piece.Meter, piece.End).Select(static start => (long)start.Bar));
            json.WriteEndObject();
        }

        json.WriteEndArray();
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