using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The labels of приёмы (brief 4.11.10, 4.11.11, 6.8.2 item 10; decision record 0044): on an open piece, whose project keeps
/// them and only the musician changes them (<see cref="OnPiece"/>); and on piece 0, the labels of one project file (project.labels) and the library's catalogue, gathered from what the app read of every piece
/// (library.labels and the calls under it): the app sends "pieces", [{"project",
/// "labels": [{onset, end, name, at}] as each project's summary answers them}], in the library's order, and "words", the
/// text of the file of the labels' words (<see cref="LabelWords"/>, docs/labels-file.md; left out while there is none), and
/// the answers name a piece by its "project". The app reads and writes the files.
/// </summary>
internal static class LabelsRequest
{
    public static readonly FacadeCall<MusicCoreFacade>[] Calls =
    [
        new("project.labels", static (_, fields) => OfFile(fields)),
        new("library.labels", static (_, fields) => Catalogue(fields)),
        new("library.labels.search", static (_, fields) => Search(fields)),
        new("library.labels.places", static (_, fields) => Places(fields)),
        new("library.labels.next", static (_, fields) => Next(fields)),
        new("library.labels.edit", static (_, fields) => Everywhere(fields)),
    ];

    /// <summary>The labels of the open piece (brief 4.11.10): an edit never changes the selection, the place the musician stopped at or the phrase to go on from.</summary>
    public static readonly FacadeCall<OpenPiece>[] OnPiece =
    [
        new("labels", static (piece, _) => Answer.Write(json => Labels(json, piece)), CallFlags.OpenFirst),
        new("labels.edit", static (piece, request) => Edit(piece, request)),
    ];

    /// <summary>The labels answer (<see cref="Answer.Labels"/>).</summary>
    private static void Labels(Utf8JsonWriter json, OpenPiece piece) => Answer.Labels(json, piece.Project.Labels, piece.Structure.Own, piece.Piece, piece.Words);

    /// <summary>
    /// labels.edit: one change of the piece's labels, one step for Undo. "add" {"place": {onset, end}, "name"} with "now"
    /// (the label put on the place; one the piece has in another spelling takes that spelling), "remove" {"place", "name"}
    /// (taken off the place), "move" {"place", "to" (another place) or "sign" (where their sign was led within this one)}
    /// (all the place's labels), "exchange" {"taken", "put"} (labels as "state" has them: a move taken back or done again
    /// whatever else changed since; refused <c>unavailable</c> once one of "taken" is not as it was), or what <see cref="Edited"/> takes for the whole piece ("rename", "delete", "restore" with
    /// "expected"). The answer is the labels with "previous", the state before the edit.
    /// </summary>
    private static string Edit(OpenPiece piece, Request request)
    {
        IReadOnlyList<PlaceLabel> before = piece.Project.Labels;
        piece.Keep(piece.Project with { Labels = Edited(before, request, piece.Piece.End, piece.Words) });
        return Answer.Write(json =>
        {
            Labels(json, piece);
            Answer.LabelState(json, "previous", before);
        });
    }

    /// <summary>
    /// {"file": a project file's text, "language"} → the piece's labelled places with their bars and addresses
    /// (<see cref="Answer.Labels"/>), for a label's list of places: the notes are imported for the bars, nothing made
    /// from them is rebuilt. A piece whose notes no longer import answers the places with neither.
    /// </summary>
    private static string OfFile(Request fields)
    {
        Project project = MusicCoreFacade.ProjectIn(fields);
        ImportedPiece? piece = null;
        if (project.HasNotes && project.Labels.Count > 0)
        {
            try
            {
                piece = OpenedProject.Read(project);
            }
            catch (ProjectFileException)
            {
                // The places stay listed, without bars.
            }
        }

        return Answer.Write(json => Answer.Labels(json, project.Labels, piece is null ? project.Phrases : project.Phrases.In(piece.End), piece, Words.For(fields.Text("language"))));
    }

    /// <summary>
    /// {"pieces"} → {"labels": [{"name", "places": how many}], the one on most places first, those on none last, and "recent": the names by
    /// when each was put on a place last, the latest first}. Only the places are counted (rule 17).
    /// </summary>
    private static string Catalogue(Request fields)
    {
        LabelCatalogue catalogue = CatalogueOf(fields);
        return Answer.Write(json =>
        {
            json.WriteStartArray("labels");
            foreach (CatalogueLabel label in catalogue.Labels)
            {
                json.WriteStartObject();
                json.WriteString("name", label.Name);
                json.WriteNumber("places", label.Places.Count);
                json.WriteEndObject();
            }

            json.WriteEndArray();
            JsonWrite.Texts(json, "recent", catalogue.Recent.Select(static label => label.Name));
        });
    }

    /// <summary>
    /// {"pieces", "typed"} → {"found": the names that hold what is typed (in any letter case, ё as е; those starting with
    /// it first; with nothing typed, the labels put last), "create": the name «Создать «…»» offers, or null when nothing
    /// is typed or a label of that name is there}.
    /// </summary>
    private static string Search(Request fields)
    {
        LabelCatalogue catalogue = CatalogueOf(fields);
        string? typed = fields.Text("typed");
        return Answer.Write(json =>
        {
            JsonWrite.Texts(json, "found", catalogue.Search(typed).Select(static label => label.Name));
            json.WriteString("create", catalogue.NewName(typed));
        });
    }

    /// <summary>
    /// {"pieces", "label", "order": "pieces" (the default: the pieces in the order sent, then by bars) or "date" (when the
    /// label was put, the latest first)} → {"name": the label as it is spelled, or null when there is none,
    /// "places": [{"project", "onset", "end", "at"}]}.
    /// </summary>
    private static string Places(Request fields)
    {
        LabelCatalogue catalogue = CatalogueOf(fields);
        string label = fields.Required("label");
        IReadOnlyList<LabelledPlace> places = catalogue.Places(label, OrderOf(fields));
        return Answer.Write(json =>
        {
            json.WriteString("name", catalogue.Find(label)?.Name);
            json.WriteStartArray("places");
            foreach (LabelledPlace place in places)
            {
                json.WriteStartObject();
                Place(json, place);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        });
    }

    /// <summary>
    /// {"pieces", "label", "order", "from": {"project", "onset", "end"}} → {"next": {"project", "onset", "end", "at",
    /// "otherPiece" (true when it is in another piece than "from")} or null after the last place}: «Следующее место с
    /// меткой» (brief 4.11.11), with no «N из M».
    /// </summary>
    private static string Next(Request fields)
    {
        LabelCatalogue catalogue = CatalogueOf(fields);
        Request from = fields.Object("from");
        string project = from.Required("project");
        TickSpan span = fields.Span("from") ?? throw FacadeException.BadRequest("\"from\" needs \"onset\" and \"end\".");
        LabelledPlace? next = catalogue.Next(fields.Required("label"), OrderOf(fields), project, span);
        return Answer.Write(json =>
        {
            if (next is null)
            {
                json.WriteNull("next");
                return;
            }

            json.WriteStartObject("next");
            Place(json, next);
            json.WriteBoolean("otherPiece", next.Project != project);
            json.WriteEndObject();
        });
    }

    /// <summary>
    /// {"files": [{"key" (the app's own name of the file), "file" (the project file's text), and for an Undo "restore"
    /// and "expected"}], and "rename" {"from", "to"} or "delete" (a name)} → {"files": [{"key", "file" (the file to save
    /// in its place), "state", "previous"}]}, only the files the edit changed: a label renamed or deleted in every piece at
    /// once (brief 4.11.10), each file edited as <see cref="Edited"/> edits a piece. All or nothing: a file that does not
    /// read (<c>badRequest</c>), one a later build saved (<c>readOnly</c>) or a "restore" whose labels changed since
    /// (<c>unavailable</c>) refuses the whole call, so the app writes either every file or none.
    /// </summary>
    private static string Everywhere(Request fields)
    {
        Words words = Words.For(fields.Text("language"));
        List<(string Key, string File, IReadOnlyList<PlaceLabel> State, IReadOnlyList<PlaceLabel> Previous)> changed = [];
        foreach (JsonElement element in fields.Elements("files"))
        {
            using Request file = Request.Of(element);
            Project project = MusicCoreFacade.ProjectIn(file);
            IReadOnlyList<PlaceLabel> labels = Edited(project.Labels, file.Has("restore") ? file : fields, null, words);
            if (!labels.SequenceEqual(project.Labels))
            {
                changed.Add((file.Required("key"), Encoding.UTF8.GetString(ProjectFile.Save(project with { Labels = labels })), labels, project.Labels));
            }
        }

        return Answer.Write(json =>
        {
            json.WriteStartArray("files");
            foreach ((string key, string file, IReadOnlyList<PlaceLabel> state, IReadOnlyList<PlaceLabel> previous) in changed)
            {
                json.WriteStartObject();
                json.WriteString("key", key);
                json.WriteString("file", file);
                Answer.LabelState(json, "state", state);
                Answer.LabelState(json, "previous", previous);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        });
    }

    /// <summary>A time a request names, ISO 8601; null when it is none.</summary>
    internal static DateTimeOffset? TimeOf(string at) =>
        DateTimeOffset.TryParse(at, System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.RoundtripKind, out DateTimeOffset time) ? time : null;

    /// <summary>
    /// <paramref name="labels"/> after the one edit <paramref name="request"/> names: "rename" {"from", "to"} (the label
    /// under another name on every place; onto a name the piece has, the two are one), "delete" (a name: off every place),
    /// "restore" (a "state" or "previous" an answer gave) with "expected" (the "state" the step being undone or redone
    /// left; refused <c>unavailable</c> when the labels have changed since); and, on an open piece (<paramref name="end"/>,
    /// its end), "add" and "remove" of one place, "move" and "exchange".
    /// </summary>
    public static IReadOnlyList<PlaceLabel> Edited(IReadOnlyList<PlaceLabel> labels, Request request, Tick? end, Words words)
    {
        try
        {
            if (end is { } pieceEnd && request.Has("add"))
            {
                Request add = request.Object("add");
                return PlaceLabels.Added(labels, PlaceOf(add, pieceEnd), add.Required("name"), request.Now());
            }

            if (end is { } within && request.Has("remove"))
            {
                Request remove = request.Object("remove");
                return PlaceLabels.Removed(labels, PlaceOf(remove, within), remove.Required("name"));
            }

            if (end is { } last && request.Has("move"))
            {
                Request move = request.Object("move");
                TickSpan from = PlaceOf(move, last);
                return PlaceLabels.Moved(labels, from, move.Has("to") ? PlaceOf(move, last, "to") : from, move.Has("sign") ? SignOf(move.Object("sign")) : null);
            }

            if (end is not null && request.Has("exchange"))
            {
                Request exchange = request.Object("exchange");
                return PlaceLabels.Exchanged(labels, StateOf(exchange.Elements("taken")), StateOf(exchange.Elements("put"))) ?? throw Changed(words);
            }

            if (request.Has("rename"))
            {
                Request rename = request.Object("rename");
                return PlaceLabels.Renamed(labels, rename.Required("from"), rename.Required("to"));
            }

            return request.Text("delete") is { } name ? PlaceLabels.Deleted(labels, name)
                : request.Has("restore") ? Restored(labels, request, words)
                : throw FacadeException.BadRequest("Send \"rename\" {from, to}, \"delete\" (a name) or \"restore\" (a state) with \"expected\"; on an open piece also \"add\" or \"remove\" {place, name}, \"move\" {place, to or sign} or \"exchange\" {taken, put}.");
        }
        catch (ArgumentException exception)
        {
            throw FacadeException.BadRequest(exception.Message);
        }
    }

    /// <summary>The labels "restore" puts back, once the labels now are those "expected"; otherwise, the labels having changed since, refused.</summary>
    private static IReadOnlyList<PlaceLabel> Restored(IReadOnlyList<PlaceLabel> labels, Request request, Words words)
    {
        if (!request.Sends("expected"))
        {
            throw FacadeException.BadRequest("\"restore\" needs \"expected\", the labels the step being undone or redone left (its answer's \"state\").");
        }

        return StateOf(request.Elements("expected")).SequenceEqual(labels)
            ? StateOf(request.Elements("restore"))
            : throw Changed(words);
    }

    /// <summary>The refusal of a step over labels that have changed since.</summary>
    private static FacadeException Changed(Words words) => FacadeException.Unavailable(words.T(
        "The labels have changed since, so this step can no longer be undone.",
        "Метки с тех пор изменились, этот шаг уже не отменить."));

    /// <summary>A "sign" {tick, above} of a request.</summary>
    private static LabelSign SignOf(Request sign) =>
        sign.Long("tick") is >= 0 and { } tick && sign.Int("above") is { } above
            ? new LabelSign(new Tick(tick), above)
            : throw FacadeException.BadRequest("A label's \"sign\" is {tick, above}.");

    /// <summary>The labels a state holds, [{onset, end, name, at, sign}] as the answers write it.</summary>
    internal static IReadOnlyList<PlaceLabel> StateOf(IReadOnlyList<JsonElement> state) => PlaceLabels.Ordered(state.Select(static element =>
    {
        if (element.ValueKind != JsonValueKind.Object)
        {
            throw FacadeException.BadRequest("A label is {onset, end, name, at}.");
        }

        using Request label = Request.Of(element);
        long onset = label.Long("onset") ?? -1;
        long labelEnd = label.Long("end") ?? -1;
        return onset >= 0 && labelEnd > onset && PlaceLabels.Clean(label.Text("name")) is { } name && label.Text("at") is { } at
                && TimeOf(at) is { } time
            ? new PlaceLabel(TickSpan.FromBounds(new Tick(onset), new Tick(labelEnd)), name, time, label.Has("sign") ? SignOf(label.Object("sign")) : null)
            : throw FacadeException.BadRequest("A label is {onset, end, name, at}.");
    }));

    /// <summary>The "place" {onset, end} of an edit, or the one it calls <paramref name="name"/>, within the piece.</summary>
    private static TickSpan PlaceOf(Request edit, Tick end, string name = "place") =>
        edit.Span(name) is { } place && place.End <= end ? place : throw FacadeException.BadRequest("A label is put on a \"place\" {onset, end} within the piece.");

    private static LabelOrder OrderOf(Request fields) => fields.Text("order") switch
    {
        null or "pieces" => LabelOrder.Pieces,
        "date" => LabelOrder.Date,
        _ => throw FacadeException.BadRequest("\"order\" is \"pieces\" or \"date\"."),
    };

    private static LabelCatalogue CatalogueOf(Request fields)
    {
        List<LabelledPiece> pieces = [];
        foreach (JsonElement element in fields.Elements("pieces"))
        {
            using Request piece = Request.Of(element);
            pieces.Add(new LabelledPiece(piece.Required("project"), StateOf(piece.Elements("labels"))));
        }

        return LabelCatalogue.Of(pieces, LabelWordsRequest.Told(fields));
    }

    private static void Place(Utf8JsonWriter json, LabelledPlace place)
    {
        json.WriteString("project", place.Project);
        json.WriteNumber("onset", place.Span.Onset.Value);
        json.WriteNumber("end", place.Span.End.Value);
        json.WriteString("at", place.At.ToString("O", System.Globalization.CultureInfo.InvariantCulture));
    }
}