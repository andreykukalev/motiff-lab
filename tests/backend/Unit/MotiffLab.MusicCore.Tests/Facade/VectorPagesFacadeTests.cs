using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Tests.Import.Vector;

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
    private JsonNode Read()
    {
        int pdf = Open("promenade.pdf", s_pdf);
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
            Assert.Equal(("vector 2", whole.Count), ((string)answer["engine"]!, (int)answer["pages"]!));
            foreach ((string name, JsonNode? value) in whole[number - 1]!.AsObject())
            {
                Assert.True(JsonNode.DeepEquals(value, answer[name]), $"page {number}, {name}");
            }
        }
    }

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
    public void A_page_the_notes_lack_leaves_the_others_at_their_bars()
    {
        JsonNode answer = Read();

        Assert.Equal([0, 1, (4 * 1920) - 1, 4 * 1920], Numbers(answer["project"]!["documentPages"]));
    }
}