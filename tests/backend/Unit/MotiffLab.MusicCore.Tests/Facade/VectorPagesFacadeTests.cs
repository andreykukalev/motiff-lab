using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.Import.Vector;
using MotiffLab.MusicCore.Tests.Projects;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>«Получить ноты» from a drawn PDF on the device (milestone 01, #1133): page by page, then into the piece with its doubts.</summary>
public class VectorPagesFacadeTests
{
    private static readonly byte[] s_pdf = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "Vector", "Fixtures", "promenade-a4.pdf"));

    private readonly MusicCoreFacade facade = new();

    private int Open(string name, byte[] file) => (int)JsonNode.Parse(facade.Open(name, file, "{}"))!["piece"]!;

    private JsonNode Call(int piece, string name, JsonObject? request = null) => JsonNode.Parse(facade.Call(piece, name, (request ?? []).ToJsonString()))!;

    private static JsonObject Page(int number) => new() { ["page"] = number };

    private static int[] Numbers(JsonNode? array) => [.. array!.AsArray().Select(static number => (int)number!)];

    /// <summary>Four bars of whole notes, the second with a sharp that fits no note when <paramref name="doubtful"/>.</summary>
    private static byte[] FourBars(bool doubtful)
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(140, 240, 340, 440);
        foreach (double x in new[] { 60.0, 160, 260, 360 })
        {
            page.Whole(x, 4);
        }

        if (doubtful)
        {
            page.Glyph(MusicGlyph.AccidentalSharp, 210, 7);
        }

        return page.Read().MusicXml!;
    }

    /// <summary>The piece with the notes of two drawn pages, the second's second bar in doubt, read from a PDF whose page 1 is a title and page 3 was not read.</summary>
    private JsonNode Read() => Read(Open("promenade.pdf", s_pdf));

    private JsonNode Read(int pdf)
    {
        return Call(pdf, "document.read", new JsonObject
        {
            ["musicXml"] = Convert.ToBase64String(ScanJoin.Join([FourBars(doubtful: false), FourBars(doubtful: true)])),
            ["engine"] = VectorReader.EngineAndVersion,
            ["pages"] = 4,
            ["blank"] = new JsonArray(1),
            ["unread"] = new JsonArray(3),
            ["read"] = new JsonArray(2, 4),
        });
    }

    [Fact]
    public void A_pdf_is_read_page_by_page_as_it_is_read_whole()
    {
        JsonArray whole = Call(0, "scan.vector", new JsonObject { ["pdf"] = Convert.ToBase64String(s_pdf) })["pages"]!.AsArray();
        int pdf = Open("promenade.pdf", s_pdf);

        for (int number = 1; number <= whole.Count; number++)
        {
            JsonNode answer = Call(pdf, "document.vector", Page(number));
            Assert.Equal((VectorReader.EngineAndVersion, whole.Count), ((string)answer["engine"]!, (int)answer["pages"]!));
            foreach ((string name, JsonNode? value) in whole[number - 1]!.AsObject())
            {
                Assert.True(JsonNode.DeepEquals(value, answer[name]), $"page {number}, {name}");
            }
        }
    }

    /// <summary>#1428: the check in the background asks for the pages without their music, and the last one brings what they say together.</summary>
    [Fact]
    public void The_last_page_brings_what_the_pages_say_together()
    {
        int pdf = Open("promenade.pdf", s_pdf);

        JsonNode first = Call(pdf, "document.vector", new JsonObject { ["page"] = 1, ["music"] = false });
        Assert.Equal((null, null, null), (first["check"], first["musicxml"], first["report"]));

        JsonNode check = Call(pdf, "document.vector", new JsonObject { ["page"] = 2, ["music"] = false })["check"]!;
        Assert.Equal("whole", (string?)check["kind"]);
        Assert.Equal([1, 2], Numbers(check["read"]));
        Assert.Empty(check["unread"]!.AsArray());
    }

    /// <summary>The app checks a PDF again when the reader has learned something, which its version says.</summary>
    [Fact]
    public void The_version_names_the_reader() => Assert.Equal(VectorReader.EngineAndVersion, (string?)JsonNode.Parse(MusicCoreFacade.Version())!["reader"]);

    [Fact]
    public void The_pages_are_read_in_their_order()
    {
        int pdf = Open("promenade.pdf", s_pdf);

        Assert.Equal("badRequest", (string?)Call(pdf, "document.vector", Page(2))["error"]);
        Assert.Null(Call(pdf, "document.vector", Page(1))["error"]);
        Assert.Null(Call(pdf, "document.vector", Page(1))["error"]);
        Assert.Null(Call(pdf, "document.vector", Page(2))["error"]);
        Assert.Equal("badRequest", (string?)Call(pdf, "document.vector", Page(3))["error"]);
        Assert.Equal("badRequest", (string?)Call(pdf, "document.vector")["error"]);
    }

    [Fact]
    public void A_bar_the_reader_doubts_is_told_with_the_notes_though_no_flag_tells_of_it()
    {
        int notes = Open("promenade.motiff.json", Encoding.UTF8.GetBytes((string)Read()["file"]!));

        JsonNode check = Call(notes, "check");
        Assert.Empty(check["flags"]!.AsArray());
        JsonNode bar = Assert.Single(check["doubtful"]!.AsArray())!;
        Assert.Equal((6, 5L * 1920), ((int)bar["bar"]!, (long)bar["span"]!["onset"]!));
    }

    [Fact]
    public void The_notes_of_a_bar_in_doubt_are_less_sure_and_a_bar_the_player_confirmed_is_in_doubt_no_more()
    {
        Project project = ProjectFile.Read(Encoding.UTF8.GetBytes((string)Read()["file"]!));
        ScanBar[] bars = [.. project.Scan!.CheckOf(OpenedProject.Open(project).Piece).Bars];
        Assert.Equal([6], bars.Where(static bar => bar.Confidence == 0.4).Select(static bar => bar.Bar));

        int notes = Open("promenade.motiff.json", ProjectFile.Save(project with { Scan = project.Scan.Confirm([6]) }));
        Assert.Empty(Call(notes, "check")["doubtful"]!.AsArray());
    }

    [Fact]
    public void Page_1_asked_for_again_begins_anew()
    {
        // Für Elise begins with a pickup, which only the first bar of a reading may be.
        int pdf = Open("elise.pdf", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "Vector", "Fixtures", "fur-elise-a4.pdf")));
        string first = Call(pdf, "document.vector", Page(1)).ToJsonString();

        Assert.Equal(first, Call(pdf, "document.vector", Page(1)).ToJsonString());
    }

    /// <summary>A part by pages keeps every note, whether the pages the notes lack are before, between or after those they have.</summary>
    [Theory]
    [InlineData(1, 2, 4, "[0,1]")]
    [InlineData(2, 2, 4, "[0]")]
    [InlineData(1, 4, 8, "[0,1,7679,7680]")]
    [InlineData(2, 3, 4, "[0,7679]")]
    [InlineData(3, 4, 4, "[0,1]")]
    public void A_part_by_pages_keeps_its_notes_beside_pages_with_none(int from, int to, int notes, string pages)
    {
        Project project = ProjectFile.Read(Encoding.UTF8.GetBytes((string)Read()["file"]!));
        PiecePart part = Assert.Single(PieceParts.Split(project, [new("Part", PartUnit.Pages, from, to) { Pdf = PiecePartsTests.Pdf(to - from + 1) }], PiecePartsTests.Options()).Parts);

        Assert.Equal(notes, OpenedProject.Open(part.Project).Piece.Notes.Count);
        Assert.Equal(pages, $"[{string.Join(",", part.Project.DocumentPages!.Starts.Select(static start => start.Value))}]");
    }

    /// <summary>Bars 3 to 6 begin inside page 2 and end inside page 4; bars 1 to 4 end with page 2, before the page not read.</summary>
    [Theory]
    [InlineData(3, 6, 2, 4, "[0,3839,3840]")]
    [InlineData(1, 4, 2, 2, "[0]")]
    public void A_part_by_bars_names_the_pages_its_notes_are_on(int from, int to, int first, int last, string pages)
    {
        Project project = ProjectFile.Read(Encoding.UTF8.GetBytes((string)Read()["file"]!));
        PiecePart part = Assert.Single(PieceParts.Split(project, [new("Part", PartUnit.Bars, from, to) { Pdf = PiecePartsTests.Pdf(last - first + 1) }], PiecePartsTests.Options()).Parts);

        Assert.Equal((first, last), part.Pages);
        Assert.Equal(pages, $"[{string.Join(",", part.Project.DocumentPages!.Starts.Select(static start => start.Value))}]");
    }

    [Fact]
    public void Pages_put_in_the_place_of_the_pdf_are_read_from_the_first()
    {
        int pdf = Open("promenade.pdf", s_pdf);
        Call(pdf, "document.vector", Page(1));
        Call(pdf, "document.replace", new JsonObject { ["pdf"] = Convert.ToBase64String(s_pdf) });

        Assert.Equal("badRequest", (string?)Call(pdf, "document.vector", Page(2))["error"]);
    }

    [Fact]
    public void A_part_of_pages_with_no_notes_is_refused()
    {
        Project project = ProjectFile.Read(Encoding.UTF8.GetBytes((string)Read()["file"]!));

        Assert.Contains("have nothing of the pages 3–3", Assert.Throws<ArgumentException>(() => PieceParts.Split(project, [new("Part", PartUnit.Pages, 3, 3)], PiecePartsTests.Options())).Message, StringComparison.Ordinal);
    }

    /// <summary>#1438: a recording added to a piece that is only a PDF stays its source once the notes are read from the PDF, which they belong to.</summary>
    [Fact]
    public void The_notes_read_from_a_pdf_leave_the_recording_added_before_them()
    {
        int pdf = Open("promenade.pdf", s_pdf);
        Call(pdf, "sources.original.add", new JsonObject { ["kind"] = "audio", ["fileName"] = "Lesson.m4a", ["kept"] = "device", ["durationMs"] = 9000, ["now"] = "2026-12-30T09:00:00Z" });

        int notes = Open("promenade.motiff.json", Encoding.UTF8.GetBytes((string)Read(pdf)["file"]!));

        JsonNode layers = Call(notes, "sources.layers", new JsonObject { ["device"] = "ipad", ["here"] = new JsonArray("src_rec") });
        Assert.Equal(["src_pdf", "src_rec"], layers["originals"]!.AsArray().Select(static original => (string)original!["id"]!).Order(StringComparer.Ordinal));
        JsonNode working = Assert.Single(layers["notes"]!.AsArray())!;
        Assert.Equal(("working", "src_pdf"), ((string)working["role"]!, (string)working["original"]!));
    }

    [Fact]
    public void A_page_the_notes_lack_leaves_the_others_at_their_bars()
    {
        JsonNode answer = Read();

        Assert.Equal([0, 1, (4 * 1920) - 1, 4 * 1920], Numbers(answer["project"]!["documentPages"]));
    }
}