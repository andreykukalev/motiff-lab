using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.PaperLayout;
using MotiffLab.MusicCore.Tests.Projects;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Тактов в строке» through the facade (decision record 0047): lines, lines.set and the breaks they put into the notation.</summary>
public partial class LinesFacadeTests
{
    private static MusicCoreFacade Opened(byte[] data, string fileName = "printed.musicxml")
    {
        var facade = new MusicCoreFacade();
        Assert.False(Json(facade.Open(fileName, data, """{"id": "p_lines", "now": "2026-12-25T10:00:00Z"}""")).TryGetProperty("error", out _));
        return facade;
    }

    /// <summary>The piece saved and opened again.</summary>
    private static MusicCoreFacade Again(MusicCoreFacade facade) => Opened(SavedFile(facade), "p_lines" + ProjectFile.Extension);

    private static int[] Bars(JsonElement lines, string name) => [.. lines.GetProperty(name).EnumerateArray().Select(static bar => bar.GetInt32())];

    private static (string? Choice, int[] Starts, int[] Pages, bool Settled) Shown(JsonElement lines) =>
        (lines.GetProperty("choice").GetString(), Bars(lines, "starts"), Bars(lines, "pages"), lines.GetProperty("settled").GetBoolean());

    /// <summary>The breaks of the piece's notation: "s" and "p" for a line and a page, each with the number of the bar after it.</summary>
    private static string Breaks(MusicCoreFacade facade, string request = "{}") =>
        string.Join(" ", Break().Matches(Call(facade, "notation", request).GetProperty("mei").GetString()!).Select(static found => found.Groups[1].Value + found.Groups[2].Value));

    [GeneratedRegex("<(s|p)b */>(?:(?!<measure).)*<measure[^>]* n=\"(\\d+)\"", RegexOptions.Singleline)]
    private static partial Regex Break();

    [Fact]
    public void A_piece_with_no_lines_of_its_own_takes_what_the_app_chose_once()
    {
        MusicCoreFacade facade = Opened(PrintedScore.Xml(8, []));
        JsonElement before = Call(facade, "lines");
        Assert.Equivalent(("usual", Array.Empty<int>(), Array.Empty<int>(), false), Shown(before));
        Assert.Equal((JsonValueKind.Null, JsonValueKind.Null, JsonValueKind.Null, false), (before.GetProperty("source").ValueKind, before.GetProperty("spacing").ValueKind, before.GetProperty("size").ValueKind, before.GetProperty("now").GetBoolean()));
        Assert.Equal((JsonValueKind.Null, JsonValueKind.Null, JsonValueKind.Null), (before.GetProperty("from").ValueKind, before.GetProperty("usual").ValueKind, before.GetProperty("former").ValueKind));
        Assert.Equal("", Breaks(facade));

        Call(facade, "lines.set", """{"starts": [1, 4, 7], "pages": [1, 7]}""");
        JsonElement again = Call(facade, "lines.set", """{"starts": [1, 3, 5, 7], "pages": [1]}""");

        Assert.Equivalent(("usual", new[] { 1, 4, 7 }, new[] { 1, 7 }, true), Shown(again));
        Assert.Equal("s4 p7", Breaks(facade));
        MusicCoreFacade reopened = Again(facade);
        Assert.Equivalent(("usual", new[] { 1, 4, 7 }, new[] { 1, 7 }, true), Shown(Call(reopened, "lines")));
        Assert.Equal("s4 p7", Breaks(reopened));
    }

    /// <summary>«Обычно» in the list says how many bars its lines have, whichever choice is shown; the last line says nothing of it.</summary>
    [Fact]
    public void The_usual_lines_tell_how_many_bars_they_have()
    {
        MusicCoreFacade facade = Opened(PrintedScore.Xml(8, []));
        Call(facade, "lines.set", """{"starts": [1, 4, 8], "pages": [1]}""");

        JsonElement usual = Call(facade, "lines.set", """{"choice": "bars", "barsInLine": 2}""").GetProperty("usual");

        Assert.Equal((3, 4), (usual.GetProperty("least").GetInt32(), usual.GetProperty("most").GetInt32()));
    }

    [Fact]
    public void A_musicxml_file_with_lines_of_its_own_stands_on_them()
    {
        MusicCoreFacade facade = Opened(PrintedScore.Xml(8, [4], [6], defaults: PrintedScore.A4));

        JsonElement lines = Call(facade, "lines");

        Assert.Equal("musicXml", lines.GetProperty("from").GetString());
        Assert.Equivalent(("source", new[] { 1, 4, 6 }, new[] { 1, 6 }), (Shown(lines).Choice, Shown(lines).Starts, Shown(lines).Pages));
        Assert.Equal(("ready", 7m, 182m), (lines.GetProperty("source").GetString(), lines.GetProperty("size").GetProperty("staff").GetDecimal(), lines.GetProperty("size").GetProperty("line").GetDecimal()));
        Assert.Equal("s4 p6", Breaks(facade));
    }

    [Fact]
    public void A_number_of_bars_in_a_line_is_counted_here_and_its_pages_are_told_by_the_app()
    {
        MusicCoreFacade facade = Opened(PrintedScore.Xml(8, [4], [6], pickup: true));

        JsonElement set = Call(facade, "lines.set", """{"choice": "bars", "barsInLine": 3, "spacing": "even"}""");

        // The pickup is bar 0 and stands with the first line's three.
        Assert.Equivalent(("bars", new[] { 0, 4, 7 }, Array.Empty<int>(), false), Shown(set));
        Assert.Equal((3, "even"), (set.GetProperty("barsInLine").GetInt32(), set.GetProperty("spacing").GetString()));
        Assert.Equal("s4 s7", Breaks(facade));
        Assert.Equivalent(("bars", new[] { 0, 4, 7 }, new[] { 0, 7 }, true), Shown(Call(facade, "lines.set", """{"pages": [0, 7]}""")));
        Assert.Equal("s4 p7", Breaks(facade));
        Assert.Equivalent(new[] { 0, 3, 5 }, Bars(Call(facade, "lines.set", """{"choice": "source"}"""), "starts"));
        Assert.Equal("even", Call(facade, "lines").GetProperty("spacing").GetString());
    }

    /// <summary>The numbers offered, each with the lines `lines.set` would count for it.</summary>
    [Fact]
    public void The_numbers_offered_come_with_the_lines_they_give()
    {
        MusicCoreFacade facade = Opened(PrintedScore.Xml(8, [], pickup: true));

        JsonElement[] numbers = [.. Call(facade, "lines.numbers").GetProperty("numbers").EnumerateArray()];

        Assert.Equal([2, 3, 4, 5, 6, 8], numbers.Select(static number => number.GetProperty("barsInLine").GetInt32()));
        foreach (JsonElement number in numbers)
        {
            JsonElement set = Call(facade, "lines.set", $$"""{"choice": "bars", "barsInLine": {{number.GetProperty("barsInLine").GetInt32()}}}""");
            Assert.Equal(Bars(number, "starts"), Bars(set, "starts"));
        }
    }

    [Fact]
    public void An_excerpt_and_the_top_staff_alone_have_no_breaks()
    {
        MusicCoreFacade facade = Opened(PrintedScore.Xml(8, [4], [6]));

        Assert.Equal("", Breaks(facade, """{"bars": {"first": 3, "last": 7}}"""));
        Assert.Equal("", Breaks(facade, """{"staff": "top"}"""));
    }

    [Theory]
    [InlineData("""{"choice": "bars"}""", "badRequest")]
    [InlineData("""{"choice": "bars", "barsInLine": 17}""", "badRequest")]
    [InlineData("""{"choice": "usual", "barsInLine": 4}""", "badRequest")]
    [InlineData("""{"choice": "wide"}""", "badRequest")]
    [InlineData("""{"starts": [2, 5]}""", "badRequest")]
    [InlineData("""{"starts": [1, 9]}""", "badRequest")]
    [InlineData("""{"pages": [1]}""", "badRequest")]
    [InlineData("""{"choice": "source"}""", "unavailable")]
    [InlineData("""{"choice": "now"}""", "unavailable")]
    public void What_the_piece_cannot_stand_on_is_refused_and_changes_nothing(string request, string error)
    {
        MusicCoreFacade facade = Opened(PrintedScore.Xml(8, []));

        Assert.Equal(error, Error(facade, "lines.set", request));
        Assert.Null(Saved(facade).Layout);
    }

    private static byte[] Pdf(string name) => File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "Vector", "Fixtures", name));

    /// <summary>What the app sends of a PDF it read on the device: its pages joined, or those of the given numbers, for document.read and lines.read.</summary>
    private static string ReadHere(string name, params int[] only)
    {
        JsonArray pages = JsonNode.Parse(new MusicCoreFacade().Call(0, "scan.vector", JsonSerializer.Serialize(new { pdf = Convert.ToBase64String(Pdf(name)) })))!["pages"]!.AsArray();
        string joined = Json(new MusicCoreFacade().Call(0, "scan.join", JsonSerializer.Serialize(new { pages = pages.Where((_, index) => only.Length == 0 || only.Contains(index + 1)).Select(static page => (string)page!["musicxml"]!) }))).GetProperty("score").GetString()!;
        return JsonSerializer.Serialize(new { musicXml = Convert.ToBase64String(Encoding.UTF8.GetBytes(joined)), engine = VectorReader.EngineAndVersion, pages = pages.Count, now = "2026-12-25T10:00:00Z" });
    }

    /// <summary>A PDF read here stands on the paper's lines and pages, dense, from its first moment, and its lines are whole bars.</summary>
    [Fact]
    public void Notes_read_from_a_pdf_stand_on_its_lines()
    {
        MusicCoreFacade facade = Opened(Pdf("fur-elise-a4.pdf"), "fur-elise.pdf");

        Call(facade, "document.read", ReadHere("fur-elise-a4.pdf"));
        JsonElement lines = Call(Again(facade), "lines");

        Assert.Equal(("source", "dense", "ready", true), (lines.GetProperty("choice").GetString(), lines.GetProperty("spacing").GetString(), lines.GetProperty("source").GetString(), lines.GetProperty("settled").GetBoolean()));
        // The page printed: a pickup and five bars, then six, five, five, five and five; the second page begins with the seventh line.
        Assert.Equal("0 6 12 17 22 27 32 36 42 48 54 60 66 72 78 83 88 94 100", string.Join(" ", Bars(lines, "starts")));
        Assert.Equal("0 32 72", string.Join(" ", Bars(lines, "pages")));
        Assert.Equal((7.03m, 189.82m), (lines.GetProperty("size").GetProperty("staff").GetDecimal(), lines.GetProperty("size").GetProperty("line").GetDecimal()));
    }

    /// <summary>Where the PDF's own lines begin is told whichever lines the notes stand on, for the switch «PDF | Ноты» to go to the same one.</summary>
    [Fact]
    public void Where_the_lines_of_the_pdf_begin_is_told_whatever_the_choice()
    {
        MusicCoreFacade facade = Opened(Pdf("fur-elise-a4.pdf"), "fur-elise.pdf");
        Call(facade, "document.read", ReadHere("fur-elise-a4.pdf"));
        facade = Again(facade);
        long[] paper = [.. Call(facade, "lines").GetProperty("paper").EnumerateArray().Select(static start => start.GetInt64())];

        JsonElement four = Call(facade, "lines.set", """{"choice": "bars", "barsInLine": 4}""");

        // The seventh line begins with bar 32: after a pickup of an eighth, 30 bars of three eighths and one that gives an eighth to the repeat.
        Assert.Equal((19, 0L, 240 + (30 * 720L) + 480), (paper.Length, paper[0], paper[6]));
        Assert.Equal(paper, four.GetProperty("paper").EnumerateArray().Select(static start => start.GetInt64()));
        Assert.Equal(0, Call(Opened(PrintedScore.Xml(8, [4], [6], defaults: PrintedScore.A4)), "lines").GetProperty("paper").GetArrayLength());
    }

    /// <summary>The file version 1.27 (project file 26) saved of a piece whose eight bars it had read from a PDF, with none of the paper's lines.</summary>
    private static byte[] ReadBefore()
    {
        MusicCoreFacade facade = Opened("%PDF-1.4\n%%EOF\n"u8.ToArray(), "printed.pdf");
        Call(facade, "document.read", JsonSerializer.Serialize(new { musicXml = Convert.ToBase64String(PrintedScore.Xml(8, [])), engine = VectorReader.EngineAndVersion, pages = 1, now = "2026-12-25T10:00:00Z" }));
        return SavedBefore(facade);
    }

    /// <summary>The piece as version 1.27 saved it: with nothing of its lines.</summary>
    private static byte[] SavedBefore(MusicCoreFacade facade)
    {
        JsonObject file = JsonNode.Parse(SavedFile(facade))!.AsObject();
        file = GoldenFiles.AsSavedBefore28(file, 26);
        file["workspace"]!["largerNotes"] = 3;
        Assert.True(file["notes"]![0]!.AsObject().Remove("layout"));
        return Encoding.UTF8.GetBytes(file.ToJsonString());
    }

    /// <summary>«Как сейчас» stood at the size: it stays with those lines, told anew where the page was wider, and other lines take it only from a piece without them.</summary>
    [Theory]
    [InlineData(null, 130)]
    [InlineData(117, 120)]
    [InlineData(114, 110)]
    [InlineData(101, null)]
    [InlineData(78, null)]
    public void The_size_stays_with_the_lines_of_before(int? former, int? kept)
    {
        MusicCoreFacade facade = Opened(ReadBefore(), "p_lines" + ProjectFile.Extension);
        Assert.Equal("now", Call(facade, "lines").GetProperty("choice").GetString());

        Call(facade, "lines.set", former is null ? """{"starts": [1, 4, 7], "pages": [1]}""" : $$"""{"starts": [1, 4, 7], "pages": [1], "former": {{former}}}""");
        JsonElement other = Call(facade, "lines.set", """{"choice": "bars", "barsInLine": 4}""");

        foreach (JsonElement lines in new[] { other, Call(Again(facade), "lines") })
        {
            Assert.Equal(kept, lines.GetProperty("former").ValueKind == JsonValueKind.Null ? null : lines.GetProperty("former").GetInt32());
        }
    }

    /// <summary>
    /// A piece an earlier version read from a PDF opens as it stood («Как сейчас»): the app sends the lines it shows, and they
    /// stay a choice after another is made.
    /// </summary>
    [Fact]
    public void Notes_an_earlier_version_read_keep_the_lines_they_stood_on()
    {
        MusicCoreFacade facade = Opened(ReadBefore(), "p_lines" + ProjectFile.Extension);
        JsonElement opened = Call(facade, "lines");
        Assert.Equal("unavailable", Error(facade, "lines.set", """{"choice": "usual"}"""));
        Assert.Equal(("pdf", "now", "toRead", true, false), (opened.GetProperty("from").GetString(), opened.GetProperty("choice").GetString(), opened.GetProperty("source").GetString(), opened.GetProperty("now").GetBoolean(), opened.GetProperty("settled").GetBoolean()));

        // The tempo's answer says it too, as the piece opens, also after the player sets another (#1382).
        Assert.Equal(["pdf", "pdf"], new[] { Call(facade, "playback"), Call(facade, "tempo.set", """{"perMinute": 90}""") }.Select(static answer => answer.GetProperty("tempo").GetProperty("piece").GetProperty("from").GetString()));

        Call(facade, "lines.set", """{"starts": [1, 2], "pages": [1]}""");
        Call(facade, "lines.set", """{"choice": "bars", "barsInLine": 1}""");
        MusicCoreFacade again = Again(facade);
        // The size they stood at stays with them («Размер нот» of the earlier version).
        Assert.Equal(130, Call(again, "lines").GetProperty("former").GetInt32());

        Assert.True(Call(again, "lines").GetProperty("now").GetBoolean());
        Assert.Equivalent(("now", new[] { 1, 2 }, new[] { 1 }, true), Shown(Call(again, "lines.set", """{"choice": "now"}""")));
    }

    /// <summary>
    /// «Как в PDF» for a piece an earlier version read: only the lines are read again, on the bars the piece has. Its notes,
    /// phrases, bookmarks and marks stay to the letter, and so does the choice, until the musician makes another; «Как сейчас» comes back.
    /// </summary>
    [Fact]
    public void The_lines_of_a_piece_read_earlier_are_read_again_and_nothing_else_of_it_changes()
    {
        MusicCoreFacade facade = Opened(Pdf("fur-elise-a4.pdf"), "fur-elise.pdf");
        string read = ReadHere("fur-elise-a4.pdf");
        Call(facade, "document.read", read);
        MusicCoreFacade old = FurEliseBefore();
        Call(old, "phrases.edit", """{"start": 5760}""");
        Call(old, "bookmark.add", """{"bars": {"first": 24, "last": 26}, "title": "B"}""");
        Call(old, "highlight.add", """{"bars": {"first": 8, "last": 9}}""");
        Call(old, "lines.set", """{"starts": [0, 7, 40], "pages": [0]}""");
        Project before = Saved(old);
        Assert.Equal("toRead", Call(old, "lines").GetProperty("source").GetString());

        JsonElement lines = Call(old, "lines.read", read);

        Assert.Equal(("now", "ready"), (lines.GetProperty("choice").GetString(), lines.GetProperty("source").GetString()));
        Assert.Equal(before.Layout, Saved(old).Layout! with { Kept = before.Layout!.Kept });
        Assert.Equal(WithoutLayout(before), WithoutLayout(Saved(old)));
        JsonElement chosen = Call(old, "lines.set", """{"choice": "source"}""");
        Assert.Equal(string.Join(" ", Bars(Call(Again(facade), "lines"), "starts")), string.Join(" ", Bars(chosen, "starts")));
        Assert.Equal("0 32 72", string.Join(" ", Bars(chosen, "pages")));
        Assert.Equal(7.03m, chosen.GetProperty("size").GetProperty("staff").GetDecimal());
        Assert.Equivalent(new[] { 0, 7, 40 }, Bars(Call(Again(old), "lines.set", """{"choice": "now"}"""), "starts"));
    }

    /// <summary>A piece with some of its PDF's pages stands on the lines of those, though its music comes back on the others.</summary>
    [Theory]
    [InlineData("1 7 12 17 23 29", 3)]
    [InlineData("0 6 12 17 22 27 32 38 43 48 54 60", 1, 3)]
    public void Some_pages_of_the_pdf_take_their_own_lines(string starts, params int[] pages)
    {
        MusicCoreFacade old = FurEliseBefore(pages);

        int first = pages[0] == 1 ? 0 : 1;

        Call(old, "lines.read", ReadHere("fur-elise-a4.pdf"));
        Call(old, "lines.set", $$"""{"starts": [{{first}}], "pages": [{{first}}]}""");

        Assert.Equal(starts, string.Join(" ", Bars(Call(old, "lines.set", """{"choice": "source"}"""), "starts")));
    }

    /// <summary>Für Elise as version 1.27 kept it: the notes of its PDF's pages (all, or those given), with none of the paper's marks.</summary>
    private static MusicCoreFacade FurEliseBefore(params int[] pages)
    {
        string score = Encoding.UTF8.GetString(Json(ReadHere("fur-elise-a4.pdf", pages)).GetProperty("musicXml").GetBytesFromBase64());
        MusicCoreFacade old = Opened(Pdf("fur-elise-a4.pdf"), "fur-elise.pdf");
        Call(old, "document.read", JsonSerializer.Serialize(new { musicXml = Convert.ToBase64String(Encoding.UTF8.GetBytes(Print().Replace(score, ""))), engine = "vector 1", pages = 3, now = "2026-12-25T10:00:00Z" }));
        return Opened(SavedBefore(old), "p_lines" + ProjectFile.Extension);
    }

    private static string WithoutLayout(Project project) => Encoding.UTF8.GetString(ProjectFile.Write(project with { Layout = null }));

    [GeneratedRegex("<print\\b[^>]*(/>|>.*?</print>)", RegexOptions.Singleline)]
    private static partial Regex Print();

    /// <summary>«Строки PDF не прочитались»: nothing of the paper could be read, or it is other music; the piece stays as it was, «Как в PDF» cannot be chosen.</summary>
    [Theory]
    [InlineData(null)]
    [InlineData("promenade-a4.pdf")]
    public void Lines_that_cannot_be_read_or_do_not_fit_are_told(string? paper)
    {
        MusicCoreFacade facade = Opened(ReadBefore(), "p_lines" + ProjectFile.Extension);

        JsonElement lines = Call(facade, "lines.read", paper is null ? "{}" : ReadHere(paper));

        Assert.Equal(("now", "unread"), (lines.GetProperty("choice").GetString(), lines.GetProperty("source").GetString()));
        Assert.Equal("unread", Call(Again(facade), "lines").GetProperty("source").GetString());
        Call(facade, "lines.set", """{"starts": [1, 2], "pages": [1]}""");
        Assert.Equal("unavailable", Error(facade, "lines.set", """{"choice": "source"}"""));
    }

    [Fact]
    public void Notes_with_no_paper_have_no_lines_to_read_again()
    {
        Assert.Equal("unavailable", Error(Opened(PrintedScore.Xml(8, [])), "lines.read", "{}"));
        Assert.Equal("badRequest", Error(Opened(ReadBefore(), "p_lines" + ProjectFile.Extension), "lines.read", """{"musicXml": "%"}"""));
    }

    /// <summary>The size stays while «Как сейчас» is a choice of other Notes of the piece: made the working ones again, they stand at it.</summary>
    [Fact]
    public void The_size_stays_while_other_notes_of_the_piece_stood_at_it()
    {
        MusicCoreFacade facade = Opened(ReadBefore(), "p_lines" + ProjectFile.Extension);
        Call(facade, "lines.set", """{"starts": [1, 4], "pages": [1]}""");
        JsonElement kept = Json(Encoding.UTF8.GetString(SavedFile(facade)));
        (string? before, string? pdf) = (kept.GetProperty("notes")[0].GetProperty("id").GetString(), kept.GetProperty("originals")[0].GetProperty("id").GetString());
        Call(facade, "sources.notes.recognise", JsonSerializer.Serialize(new { original = pdf, musicXml = Convert.ToBase64String(PrintedScore.Xml(8, [])), engine = VectorReader.EngineAndVersion, pages = 1, now = "2026-12-25T11:00:00Z" }));
        string? read = Json(Encoding.UTF8.GetString(SavedFile(facade))).GetProperty("notes").EnumerateArray().Select(static notes => notes.GetProperty("id").GetString()).Single(id => id != before);
        Call(facade, "sources.makeWorking", JsonSerializer.Serialize(new { id = read }));
        Assert.False(Call(facade, "lines").GetProperty("now").GetBoolean());

        Call(facade, "lines.set", """{"starts": [1, 5], "pages": [1]}""");
        Call(facade, "sources.makeWorking", JsonSerializer.Serialize(new { id = before }));

        Assert.Equal(130, Call(facade, "lines").GetProperty("former").GetInt32());
    }
}