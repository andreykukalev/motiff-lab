using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The labels of приёмы through the facade (brief 4.11.10, 4.11.11, 6.8.2 item 10; decision record 0044): on an open
/// piece a label put on a place and taken off, each edit one step that answers the state before it for Undo; the
/// summary that carries a piece's labels to the library; the library's catalogue, search, places and next place; and a
/// label renamed or deleted in every piece's file at once, all files or none, with its Undo.
/// </summary>
public class LabelsFacadeTests
{
    private static readonly byte[] s_file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));

    private readonly MusicCoreFacade _facade = new();

    /// <summary>The example the app carries, opened in Russian as piece 1 for each test.</summary>
    public LabelsFacadeTests() =>
        Assert.Equal(1, Json(_facade.Open("FurElise.musicxml", s_file, """{"id": "p_elise", "language": "ru"}""")).GetProperty("piece").GetInt32());

    private JsonElement Edit(string request) => Call(_facade, "labels.edit", request);

    private JsonElement Add(long onset, long end, string name, int day = 14) =>
        Edit($$"""{"add": {"place": {"onset": {{onset}}, "end": {{end}}}, "name": {{JsonSerializer.Serialize(name)}}}, "now": "2026-12-{{day}}T09:00:00Z"}""");

    internal static (long Onset, long End, string[] Labels)[] Places(JsonElement answer) =>
        [.. answer.GetProperty("places").EnumerateArray().Select(static place => (
            place.GetProperty("onset").GetInt64(), place.GetProperty("end").GetInt64(),
            place.GetProperty("labels").EnumerateArray().Select(static label => label.GetProperty("name").GetString()!).ToArray()))];

    private static string[] Names(JsonElement answer, string list) => [.. answer.GetProperty(list).EnumerateArray().Select(static name => name.GetString()!)];

    private static JsonElement Library(string name, string request) => Json(new MusicCoreFacade().Call(0, name, request));

    /// <summary>A copy of the example under another id with the labels given, as its file's text.</summary>
    private static string FileWith(string id, params (long Onset, long End, string Name, int Day)[] labels)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", s_file, $$"""{"id": "{{id}}", "now": "2026-12-01T09:00:00Z"}"""));
        foreach ((long onset, long end, string name, int day) in labels)
        {
            Call(facade, "labels.edit", $$"""{"add": {"place": {"onset": {{onset}}, "end": {{end}}}, "name": {{JsonSerializer.Serialize(name)}}}, "now": "2026-12-{{day}}T09:00:00Z"}""");
        }

        return Encoding.UTF8.GetString(SavedFile(facade));
    }

    /// <summary>"pieces" of a library request, from each file's summary as the app reads it.</summary>
    private static string Pieces(params string[] files) => "[" + string.Join(",", files.Select(static file =>
    {
        JsonElement project = Library("project.summary", JsonSerializer.Serialize(new { file })).GetProperty("project");
        string labels = project.TryGetProperty("labels", out JsonElement kept) ? kept.GetRawText() : "[]";
        return $$"""{"project": "{{project.GetProperty("id").GetString()}}", "labels": {{labels}} }""";
    })) + "]";

    [Fact]
    public void A_piece_opens_with_no_labels_and_a_label_is_put_on_a_place_in_one_step()
    {
        JsonElement none = Call(_facade, "labels");
        Assert.Empty(none.GetProperty("places").EnumerateArray());
        Assert.Empty(none.GetProperty("state").EnumerateArray());

        JsonElement first = Add(2880, 5760, "  перелёт   левой ");
        JsonElement second = Add(2880, 5760, "сексты", 15);
        JsonElement other = Add(7200, 8640, "ПЕРЕЛЕТ ЛЕВОЙ", 16);

        Assert.Equal([(2880L, 5760L, ["перелёт левой"])], Places(first));
        Assert.Empty(first.GetProperty("previous").EnumerateArray());
        Assert.Equal(1, second.GetProperty("previous").GetArrayLength());
        // A place carries several labels in the order they were put; a label the piece has keeps its spelling.
        Assert.Equal([(2880L, 5760L, ["перелёт левой", "сексты"]), (7200L, 8640L, ["перелёт левой"])], Places(other));
        JsonElement place = other.GetProperty("places")[0];
        Assert.Equal((4, 8), (place.GetProperty("firstBar").GetInt32(), place.GetProperty("lastBar").GetInt32()));
        Assert.Equal("2026-12-14T09:00:00.0000000+00:00", place.GetProperty("labels")[0].GetProperty("at").GetString());
        Assert.False(place.GetProperty("draft").GetBoolean());
        Assert.Equal(JsonValueKind.Null, place.GetProperty("name").ValueKind);
        // The same label on the same place again changes nothing.
        Assert.Equal(other.GetProperty("state").GetRawText(), Add(2880, 5760, "Перелёт левой", 20).GetProperty("state").GetRawText());
    }

    [Fact]
    public void A_place_that_is_the_musicians_phrase_is_named_by_it()
    {
        Call(_facade, "phrases.edit", """{"start": 2880}""");
        Call(_facade, "phrases.edit", """{"name": {"at": 0, "name": "тема"}}""");

        JsonElement place = Add(0, 2880, "тихие повторы").GetProperty("places")[0];
        Assert.Equal("тема", place.GetProperty("name").GetString());
        // Its address has the beats it starts and ends at (Andrei, 23.12, item 4).
        Assert.Equal(("0.3–4.2", "с затакта по такт 4, долю 2"), (place.GetProperty("address").GetString(), place.GetProperty("addressSpoken").GetString()));
    }

    [Fact]
    public void A_label_is_not_put_outside_the_piece_or_with_no_name()
    {
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"add": {"place": {"onset": 0, "end": 99999999}, "name": "сексты"}}"""));
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"add": {"place": {"onset": 960, "end": 960}, "name": "сексты"}}"""));
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"add": {"name": "сексты"}}"""));
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"add": {"place": {"onset": 0, "end": 960}, "name": "  "}}"""));
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"add": {"place": {"onset": 0, "end": 960}} }"""));
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"clear": true}"""));
        Assert.Empty(Call(_facade, "labels").GetProperty("places").EnumerateArray());
    }

    [Fact]
    public void A_label_taken_off_a_place_comes_back_with_undo_and_goes_again_with_redo()
    {
        Add(2880, 5760, "перелёт левой");
        JsonElement both = Add(2880, 5760, "сексты", 15);

        JsonElement removed = Edit("""{"remove": {"place": {"onset": 2880, "end": 5760}, "name": "Перелет левой"}}""");
        Assert.Equal([(2880L, 5760L, ["сексты"])], Places(removed));
        Assert.Equal(both.GetProperty("state").GetRawText(), removed.GetProperty("previous").GetRawText());

        JsonElement undone = Edit($$"""{"restore": {{removed.GetProperty("previous").GetRawText()}}, "expected": {{removed.GetProperty("state").GetRawText()}} }""");
        Assert.Equal(both.GetProperty("state").GetRawText(), undone.GetProperty("state").GetRawText());
        JsonElement redone = Edit($$"""{"restore": {{undone.GetProperty("previous").GetRawText()}}, "expected": {{undone.GetProperty("state").GetRawText()}} }""");
        Assert.Equal([(2880L, 5760L, ["сексты"])], Places(redone));

        // Once the labels have changed since, the step is refused in the musician's language and nothing changes.
        Add(0, 960, "трель", 17);
        JsonElement refused = Json(_facade.Call(1, "labels.edit", $$"""{"restore": {{removed.GetProperty("previous").GetRawText()}}, "expected": {{removed.GetProperty("state").GetRawText()}} }"""));
        Assert.Equal("unavailable", refused.GetProperty("error").GetString());
        Assert.Equal("Метки с тех пор изменились, этот шаг уже не отменить.", refused.GetProperty("message").GetString());
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"restore": []}"""));
        Assert.Equal(2, Call(_facade, "labels").GetProperty("state").GetArrayLength());
    }

    [Fact]
    public void A_label_is_renamed_and_deleted_on_every_place_of_the_open_piece_with_undo()
    {
        Add(2880, 5760, "перелёт левой");
        Add(7200, 8640, "перелёт левой", 15);
        JsonElement before = Add(7200, 8640, "сексты", 16);

        JsonElement renamed = Edit("""{"rename": {"from": "ПЕРЕЛЕТ ЛЕВОЙ", "to": "скачки в басу"}}""");
        Assert.Equal([(2880L, 5760L, ["скачки в басу"]), (7200L, 8640L, ["скачки в басу", "сексты"])], Places(renamed));

        JsonElement deleted = Edit("""{"delete": "Скачки в басу"}""");
        Assert.Equal([(7200L, 8640L, ["сексты"])], Places(deleted));

        Edit($$"""{"restore": {{deleted.GetProperty("previous").GetRawText()}}, "expected": {{deleted.GetProperty("state").GetRawText()}} }""");
        JsonElement back = Edit($$"""{"restore": {{renamed.GetProperty("previous").GetRawText()}}, "expected": {{renamed.GetProperty("state").GetRawText()}} }""");
        Assert.Equal(before.GetProperty("state").GetRawText(), back.GetProperty("state").GetRawText());
        Assert.Equal("badRequest", Error(_facade, "labels.edit", """{"rename": {"from": "сексты", "to": " "} }"""));
    }

    [Fact]
    public void An_edit_of_the_labels_changes_neither_the_selection_nor_the_phrase_to_go_on_from_nor_the_place_stopped_at()
    {
        Call(_facade, "phrases.edit", """{"start": 2880}""");
        Call(_facade, "phrases.edit", """{"remember": 0}""");
        Call(_facade, "resume.save", """{"at": 1440, "tempoPercent": 70, "now": "2026-12-14T08:00:00Z"}""");
        string phrases = Call(_facade, "phrases").GetProperty("state").GetRawText();
        string resume = Call(_facade, "resume").GetRawText();

        Add(7200, 8640, "сексты");
        Edit("""{"rename": {"from": "сексты", "to": "трель"}}""");

        Assert.Equal(phrases, Call(_facade, "phrases").GetProperty("state").GetRawText());
        Assert.Equal(resume, Call(_facade, "resume").GetRawText());
    }

    [Fact]
    public void The_file_saved_keeps_the_labels_and_its_summary_carries_them_to_the_library()
    {
        Add(2880, 5760, "перелёт левой");
        Add(7200, 8640, "сексты", 15);
        string file = Encoding.UTF8.GetString(SavedFile(_facade));

        Assert.Equal(["перелёт левой", "сексты"], Saved(_facade).Labels.Select(static label => label.Name));
        JsonElement summary = Library("project.summary", JsonSerializer.Serialize(new { file })).GetProperty("project");
        Assert.Equal(
            """[{"onset":2880,"end":5760,"name":"перелёт левой","at":"2026-12-14T09:00:00.0000000+00:00"},{"onset":7200,"end":8640,"name":"сексты","at":"2026-12-15T09:00:00.0000000+00:00"}]""",
            JsonNode.Parse(summary.GetProperty("labels").GetRawText())!.ToJsonString(new() { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        // A piece with no labels says nothing of them.
        Assert.False(Library("project.summary", JsonSerializer.Serialize(new { file = FileWith("p_plain") })).GetProperty("project").TryGetProperty("labels", out _));
        // The file's places with their bars, without opening the piece: what a label's list of places shows.
        JsonElement places = Library("project.labels", JsonSerializer.Serialize(new { file, language = "ru" }));
        Assert.Equal(Call(_facade, "labels").GetProperty("places").GetRawText(), places.GetProperty("places").GetRawText());
        Assert.Equal("badRequest", Library("project.labels", """{"file": "{}"}""").GetProperty("error").GetString());
    }

    [Fact]
    public void The_librarys_labels_are_gathered_from_the_pieces_with_only_their_places_counted()
    {
        string pieces = Pieces(
            FileWith("p_elise", (2880, 5760, "перелёт левой", 14), (7200, 8640, "Перелет левой", 17), (2880, 5760, "сексты", 15)),
            FileWith("p_plain"),
            FileWith("p_minuet", (0, 2880, "ПЕРЕЛЁТ ЛЕВОЙ", 19), (0, 2880, "трель", 12)));

        JsonElement catalogue = Library("library.labels", $$"""{"pieces": {{pieces}} }""");

        Assert.Equal(
            """[{"name":"перелёт левой","places":3},{"name":"сексты","places":1},{"name":"трель","places":1}]""",
            JsonNode.Parse(catalogue.GetProperty("labels").GetRawText())!.ToJsonString(new() { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Assert.Equal(["перелёт левой", "сексты", "трель"], Names(catalogue, "recent"));
        Assert.Empty(Library("library.labels", """{"pieces": []}""").GetProperty("labels").EnumerateArray());

        JsonElement found = Library("library.labels.search", $$"""{"pieces": {{pieces}}, "typed": "ЛЕТ"}""");
        Assert.Equal(["перелёт левой"], Names(found, "found"));
        Assert.Equal("ЛЕТ", found.GetProperty("create").GetString());
        JsonElement exact = Library("library.labels.search", $$"""{"pieces": {{pieces}}, "typed": "Сексты"}""");
        Assert.Equal(["сексты"], Names(exact, "found"));
        Assert.Equal(JsonValueKind.Null, exact.GetProperty("create").ValueKind);
    }

    [Fact]
    public void The_places_of_a_label_are_listed_in_the_librarys_order_or_by_date_and_the_next_place_names_another_piece()
    {
        string pieces = Pieces(
            FileWith("p_elise", (7200, 8640, "перелёт левой", 17), (2880, 5760, "перелёт левой", 14)),
            FileWith("p_minuet", (0, 2880, "ПЕРЕЛЁТ ЛЕВОЙ", 19)));
        static (string, long, long)[] Listed(JsonElement answer) => [.. answer.GetProperty("places").EnumerateArray()
            .Select(static place => (place.GetProperty("project").GetString()!, place.GetProperty("onset").GetInt64(), place.GetProperty("end").GetInt64()))];

        JsonElement byPieces = Library("library.labels.places", $$"""{"pieces": {{pieces}}, "label": "Перелет левой"}""");
        JsonElement byDate = Library("library.labels.places", $$"""{"pieces": {{pieces}}, "label": "перелёт левой", "order": "date"}""");

        Assert.Equal("перелёт левой", byPieces.GetProperty("name").GetString());
        Assert.Equal([("p_elise", 2880L, 5760L), ("p_elise", 7200L, 8640L), ("p_minuet", 0L, 2880L)], Listed(byPieces));
        Assert.Equal([("p_minuet", 0L, 2880L), ("p_elise", 7200L, 8640L), ("p_elise", 2880L, 5760L)], Listed(byDate));
        Assert.Equal("2026-12-14T09:00:00.0000000+00:00", byPieces.GetProperty("places")[0].GetProperty("at").GetString());
        Assert.Equal(JsonValueKind.Null, Library("library.labels.places", $$"""{"pieces": {{pieces}}, "label": "скачки"}""").GetProperty("name").ValueKind);
        Assert.Equal("badRequest", Library("library.labels.places", $$"""{"pieces": {{pieces}}, "label": "сексты", "order": "often"}""").GetProperty("error").GetString());

        JsonElement Next(string project, long onset, long end) => Library(
            "library.labels.next", $$"""{"pieces": {{pieces}}, "label": "перелёт левой", "from": {"project": "{{project}}", "onset": {{onset}}, "end": {{end}}} }""").GetProperty("next");
        JsonElement same = Next("p_elise", 2880, 5760);
        JsonElement other = Next("p_elise", 7200, 8640);
        Assert.Equal(("p_elise", 7200L, false), (same.GetProperty("project").GetString(), same.GetProperty("onset").GetInt64(), same.GetProperty("otherPiece").GetBoolean()));
        Assert.Equal(("p_minuet", 0L, true), (other.GetProperty("project").GetString(), other.GetProperty("onset").GetInt64(), other.GetProperty("otherPiece").GetBoolean()));
        // After the last place there is none: the walk does not go round, and nothing says «N из M».
        Assert.Equal(JsonValueKind.Null, Next("p_minuet", 0, 2880).ValueKind);
    }

    /// <summary>Issue #1331: a label's word is kept as its labels are put, stays in the catalogue with no place, and goes when it is deleted.</summary>
    [Fact]
    public void A_labels_word_is_kept_until_it_is_deleted()
    {
        static string? Words(string? file, string edit)
        {
            JsonNode request = JsonNode.Parse(edit)!;
            if (file is not null)
            {
                request["file"] = file;
            }

            return Library("library.labels.words", request.ToJsonString()).GetProperty("file").GetString();
        }

        static string[] Listed(string? words) =>
            [.. Library("library.labels", $$"""{"pieces": [], "words": {{JsonSerializer.Serialize(words)}} }""").GetProperty("labels").EnumerateArray()
                .Select(static label => $"{label.GetProperty("name").GetString()} {label.GetProperty("places").GetInt32()}")];

        Assert.Null(Words(null, """{"delete": "трель"}"""));
        string? kept = Words(null, """{"used": [{"name": "трель", "at": "2026-12-14T09:00:00Z"}]}""");
        Assert.Equal(["трель 0"], Listed(kept));
        Assert.Equal(kept, Words(kept, """{"used": [{"name": "Трель", "at": "2026-12-14T09:00:00Z"}]}"""));
        Assert.Equal(["скачки 0"], Listed(Words(kept, """{"rename": {"from": "трель", "to": "скачки"}}""")));
        Assert.Empty(Listed(Words(kept, """{"delete": "ТРЕЛЬ"}""")));
        // Words that cannot be read stop no list.
        Assert.Empty(Listed("{}"));
    }

    [Fact]
    public void A_words_file_is_refused_with_why()
    {
        static string Refused(string request) => Library("library.labels.words", request).GetProperty("error").GetString()!;
        string later = JsonSerializer.Serialize("""{"format":"motiff-lab-labels","version":2,"minReader":1,"labels":[{"name":"трель","at":"2026-12-14T09:00:00Z"}]}""");

        Assert.Equal("readOnly", Refused($$"""{"file": {{later}}, "delete": "трель"}"""));
        Assert.Equal("badRequest", Refused("""{"file": "{}", "delete": "трель"}"""));
        Assert.Equal("badRequest", Refused("""{"used": [{"name": "трель"}]}"""));
        Assert.Equal("badRequest", Refused("""{"used": [{"name": " ", "at": "2026-12-14T09:00:00Z"}]}"""));
        // Nothing to change in a later build's file: nothing is refused.
        Assert.Contains("motiff-lab-labels", Library("library.labels.words", $$"""{"file": {{later}}, "delete": "сексты"}""").GetProperty("file").GetString(), StringComparison.Ordinal);
    }

    /// <summary>"files" of library.labels.edit: each file under its key.</summary>
    private static string Files(params (string Key, string File)[] files) =>
        "[" + string.Join(",", files.Select(static file => $$"""{"key": "{{file.Key}}", "file": {{JsonSerializer.Serialize(file.File)}} }""")) + "]";

    private static Dictionary<string, JsonElement> Changed(JsonElement answer) =>
        answer.GetProperty("files").EnumerateArray().ToDictionary(static file => file.GetProperty("key").GetString()!);

    private static string[] LabelsIn(string file) => [.. ProjectFile.Read(Encoding.UTF8.GetBytes(file)).Labels.Select(static label => label.Name)];

    [Fact]
    public void A_label_is_renamed_in_every_piece_at_once_and_only_the_files_it_changes_are_answered()
    {
        string elise = FileWith("p_elise", (2880, 5760, "перелёт левой", 14), (2880, 5760, "скачки", 15));
        string minuet = FileWith("p_minuet", (0, 2880, "ПЕРЕЛЕТ ЛЕВОЙ", 19));
        string plain = FileWith("p_plain", (0, 2880, "трель", 12));

        JsonElement renamed = Library("library.labels.edit", $$"""{"files": {{Files(("a", elise), ("b", minuet), ("c", plain))}}, "rename": {"from": "перелёт левой", "to": "Скачки"} }""");

        Dictionary<string, JsonElement> changed = Changed(renamed);
        Assert.Equal(["a", "b"], changed.Keys.Order());
        // Onto a name the piece has, the two are one on the place that carried both.
        Assert.Equal(["Скачки"], LabelsIn(changed["a"].GetProperty("file").GetString()!));
        Assert.Equal(["Скачки"], LabelsIn(changed["b"].GetProperty("file").GetString()!));
        Assert.Equal(2, changed["a"].GetProperty("previous").GetArrayLength());
        // Nothing else of the file changes.
        JsonObject before = JsonNode.Parse(elise)!.AsObject(), after = JsonNode.Parse(changed["a"].GetProperty("file").GetString()!)!.AsObject();
        before["workspace"]!.AsObject().Remove("labels");
        after["workspace"]!.AsObject().Remove("labels");
        Assert.True(JsonNode.DeepEquals(before, after));
    }

    [Fact]
    public void A_label_deleted_in_every_piece_comes_back_with_undo_unless_a_piece_changed_since()
    {
        string elise = FileWith("p_elise", (2880, 5760, "перелёт левой", 14), (2880, 5760, "сексты", 15));
        string minuet = FileWith("p_minuet", (0, 2880, "Перелёт левой", 19));

        Dictionary<string, JsonElement> deleted = Changed(Library("library.labels.edit", $$"""{"files": {{Files(("a", elise), ("b", minuet))}}, "delete": "ПЕРЕЛЕТ левой"}"""));
        Assert.Equal(["сексты"], LabelsIn(deleted["a"].GetProperty("file").GetString()!));
        Assert.Empty(LabelsIn(deleted["b"].GetProperty("file").GetString()!));

        string Undo(params (string Key, string File)[] files) => "[" + string.Join(",", files.Select(file =>
            $$"""{"key": "{{file.Key}}", "file": {{JsonSerializer.Serialize(file.File)}}, "restore": {{deleted[file.Key].GetProperty("previous").GetRawText()}}, "expected": {{deleted[file.Key].GetProperty("state").GetRawText()}} }""")) + "]";
        string elise2 = deleted["a"].GetProperty("file").GetString()!, minuet2 = deleted["b"].GetProperty("file").GetString()!;
        Dictionary<string, JsonElement> undone = Changed(Library("library.labels.edit", $$"""{"files": {{Undo(("a", elise2), ("b", minuet2))}} }"""));

        Assert.Equal(["перелёт левой", "сексты"], LabelsIn(undone["a"].GetProperty("file").GetString()!));
        Assert.Equal(["Перелёт левой"], LabelsIn(undone["b"].GetProperty("file").GetString()!));
        Assert.Equal(JsonNode.Parse(elise)!["workspace"]!["labels"]!.ToJsonString(), JsonNode.Parse(undone["a"].GetProperty("file").GetString()!)!["workspace"]!["labels"]!.ToJsonString());

        // One piece's labels changed since (another device, or the musician): the whole Undo is refused, no file answered.
        string touched = FileWith("p_minuet", (0, 2880, "трель", 20));
        JsonElement refused = Library("library.labels.edit", $$"""{"files": {{Undo(("a", elise2), ("b", touched))}}, "language": "ru"}""");
        Assert.Equal("unavailable", refused.GetProperty("error").GetString());
        Assert.False(refused.TryGetProperty("files", out _));
    }

    [Fact]
    public void A_file_that_cannot_be_read_or_saved_refuses_the_whole_edit_so_no_file_is_written()
    {
        string elise = FileWith("p_elise", (2880, 5760, "перелёт левой", 14));
        string later = Encoding.UTF8.GetString(ProjectFile.Write(ProjectFile.Read(Encoding.UTF8.GetBytes(FileWith("p_minuet", (0, 2880, "перелёт левой", 19)))) with
        {
            Newer = new NewerFile(ProjectFile.Version + 1, ProjectFile.MinReader),
        }));

        JsonElement damaged = Library("library.labels.edit", $$"""{"files": {{Files(("a", elise), ("b", "{\"format\": \"motiff\""))}}, "delete": "перелёт левой"}""");
        JsonElement readOnly = Library("library.labels.edit", $$"""{"files": {{Files(("a", elise), ("b", later))}}, "rename": {"from": "перелёт левой", "to": "скачки"} }""");
        JsonElement blank = Library("library.labels.edit", $$"""{"files": {{Files(("a", elise))}}, "rename": {"from": "перелёт левой", "to": " "} }""");
        JsonElement nothing = Library("library.labels.edit", $$"""{"files": {{Files(("a", elise))}} }""");

        Assert.Equal(("badRequest", false), (damaged.GetProperty("error").GetString(), damaged.TryGetProperty("files", out _)));
        Assert.Equal(("readOnly", false), (readOnly.GetProperty("error").GetString(), readOnly.TryGetProperty("files", out _)));
        Assert.Equal("badRequest", blank.GetProperty("error").GetString());
        Assert.Equal("badRequest", nothing.GetProperty("error").GetString());
        // A later build's file the edit does not touch refuses nothing.
        Assert.Empty(Library("library.labels.edit", $$"""{"files": {{Files(("b", later))}}, "delete": "трель"}""").GetProperty("files").EnumerateArray());
    }
}