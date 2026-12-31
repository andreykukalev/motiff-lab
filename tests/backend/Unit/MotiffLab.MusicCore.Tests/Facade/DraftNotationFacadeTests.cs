using System.Text.Json;
using System.Xml.Linq;

using MotiffLab.MusicCore.Facade;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The rows of the draft's sheet as one engraving (build 1.37, #1146; instruction of 29 December, part 3, «Как
/// выравнивать») on places of Für Elise: what stands in one measure of the document stands bar under bar on the page.
/// </summary>
public class DraftNotationFacadeTests
{
    private const string Now = """ "now": "2026-12-30T10:00:00Z" """;
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";

    private static MusicCoreFacade Elise(int first, int last, params string[] tries)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language": "en"}"""));
        Call(facade, "drafts.add", $$"""{"bars": {"first": {{first}}, "last": {{last}}}, {{Now}}}""");
        foreach (string change in tries)
        {
            Call(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, "copy": true, {{change}}}""");
        }

        return facade;
    }

    private static (JsonElement[] Rows, XElement[] Documents) Notation(MusicCoreFacade facade)
    {
        JsonElement answer = Call(facade, "drafts.notation", """{"draft": "d_0001"}""");
        return ([.. answer.GetProperty("rows").EnumerateArray()], [.. answer.GetProperty("documents").EnumerateArray().Select(static mei => XDocument.Parse(mei.GetString()!).Root!)]);
    }

    private static string[] Lines(JsonElement row) => [.. row.GetProperty("lines").EnumerateArray().Select(static id => id.GetString()!)];

    private static string?[] Ids(XElement document) => [.. document.Descendants().Attributes(XNamespace.Xml + "id").Select(static id => id.Value)];

    [Fact]
    public void A_place_still_as_written_is_one_row_with_the_clefs_the_score_prints_there()
    {
        (JsonElement[] rows, XElement[] documents) = Notation(Elise(9, 23));

        JsonElement only = Assert.Single(rows);
        XElement document = Assert.Single(documents);
        Assert.Equal(("v_0001", 2), (only.GetProperty("variant").GetString(), only.GetProperty("staves").GetInt32()));
        Assert.Equal(15, document.Descendants(s_mei + "measure").Count());
        Assert.Contains(document.Descendants(s_mei + "clef"), static clef => (string?)clef.Attribute("shape") == "G");
        Assert.Empty(document.Descendants(s_mei + "tempo"));
    }

    [Fact]
    public void Rows_of_the_same_bars_share_each_measure_and_keep_their_own_key()
    {
        (JsonElement[] rows, XElement[] documents) = Notation(Elise(1, 8, "\"pattern\": \"leftChords\"", "\"semitones\": 3"));

        XElement document = Assert.Single(documents);
        XElement[] measures = [.. document.Descendants(s_mei + "measure")];
        Assert.Equal(8, measures.Length);
        Assert.All(measures, measure => Assert.Equal(["1", "2", "3", "4", "5", "6", "7", "8"], measure.Elements(s_mei + "staff").Select(static staff => staff.Attribute("n")!.Value)));
        Assert.Equal(["0", "0", "0", "0", "0", "0", "3f", "3f"], document.Descendants(s_mei + "staffDef").Select(static staff => staff.Attribute("keysig")!.Value));
        Assert.All(rows, row => Assert.Equal(["m0", "m1", "m2", "m3", "m4", "m5", "m6", "m7"], Lines(row)));
        Assert.Equal(Ids(document).Length, Ids(document).Distinct().Count());
    }

    [Fact]
    public void Another_meter_over_the_same_notes_has_its_own_bar_lines_inside_the_measures_all_rows_share()
    {
        (JsonElement[] rows, XElement[] documents) = Notation(Elise(1, 8, "\"meter\": [2, 4]"));

        XElement document = Assert.Single(documents);
        Assert.Equal(2, document.Descendants(s_mei + "measure").Count());
        Assert.Equal(["r0_line-0", "r0_line-1", "r0_line-2", "m0", "r0_line-4", "r0_line-5", "r0_line-6", "m1"], Lines(rows[0]));
        Assert.Equal(["r2_line-0", "r2_line-1", "m0", "r2_line-3", "r2_line-4", "m1"], Lines(rows[2]));
        Assert.Empty(document.Descendants(s_mei + "mRest"));
        Assert.All(rows.SelectMany(Lines), id => Assert.Contains(id, Ids(document)));

        // Every layer of a measure lasts as long as every other.
        Assert.All(document.Descendants(s_mei + "measure"), measure => Assert.Single(measure.Descendants(s_mei + "layer").Select(Length).Distinct()));
    }

    [Fact]
    public void A_row_at_its_own_pace_is_a_document_of_its_own()
    {
        (JsonElement[] rows, XElement[] documents) = Notation(Elise(1, 8, "\"rhythm\": \"longer\""));

        Assert.Equal([0, 0, 1], rows.Select(static row => row.GetProperty("document").GetInt32()));
        Assert.Equal(16, documents[1].Descendants(s_mei + "measure").Count());
    }

    [Fact]
    public void Every_onset_names_a_note_of_the_row()
    {
        (JsonElement[] rows, XElement[] documents) = Notation(Elise(1, 15, "\"rhythm\": \"longer\"", "\"octave\": 1"));

        Assert.All(rows, row =>
        {
            string?[] ids = Ids(documents[row.GetProperty("document").GetInt32()]);
            JsonElement[] onsets = [.. row.GetProperty("onsets").EnumerateArray()];
            Assert.NotEmpty(onsets);
            Assert.All(onsets, onset => Assert.Contains(onset[1].GetString(), ids));
            Assert.Equal(onsets.Select(static onset => onset[0].GetInt64()).Order().Distinct(), onsets.Select(static onset => onset[0].GetInt64()));
        });
    }

    /// <summary>How long a layer lasts, in quarters.</summary>
    private static decimal Length(XElement layer) => layer.Descendants().Where(static each => each.Name.LocalName is "rest" or "space" or "chord" || (each.Name.LocalName == "note" && each.Parent!.Name.LocalName != "chord"))
        .Sum(static each => 4m / (int)each.Attribute("dur")! * (each.Attribute("dots") is null ? 1m : 1.5m));

    [Fact]
    public void What_the_steps_of_an_older_draft_made_of_a_place_sounds_alone_from_its_start()
    {
        MusicCoreFacade facade = Elise(1, 4);
        Call(facade, "drafts.add", $$"""{"draft": "d_0001", "drop": "place", "bars": {"first": 9, "last": 10}, {{Now}}}""");
        Call(facade, "drafts.transpose", $$"""{"draft": "d_0001", "place": "pl_0002", "semitones": 3, {{Now}}}""");
        JsonElement row = Call(facade, "drafts.lanes", """{"draft": "d_0001", "place": "pl_0002"}""").GetProperty("tries")[0];
        Assert.Equal("result", row.GetProperty("variant").GetString());

        int piece = Call(facade, "drafts.open", """{"draft": "d_0001", "variant": "result", "place": "pl_0002"}""").GetProperty("piece").GetInt32();

        JsonElement[] heard = [.. Json(facade.Call(piece, "playback", "{}")).GetProperty("notes").EnumerateArray()];
        Assert.Equal(0, heard.Min(static note => note.GetProperty("onset").GetInt64()));
        Assert.True(heard.Max(static note => note.GetProperty("onset").GetInt64()) < row.GetProperty("end").GetInt64());
        Assert.Equal("badRequest", Json(facade.Call(1, "drafts.open", """{"draft": "d_0001", "variant": "result", "place": "pl_0009"}""")).GetProperty("error").GetString());
    }
}