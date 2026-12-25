using System.Text;
using System.Text.Json.Nodes;
using System.Xml.Linq;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>The repeat signs and the endings' brackets of a MusicXML file, read, drawn and explained (<see cref="RepeatSigns"/>, #1204).</summary>
public class RepeatSignsTests
{
    private const string Forward = """<barline location="left"><repeat direction="forward"/></barline>""";

    private const string Backward = """<barline location="right"><repeat direction="backward"/></barline>""";

    /// <summary>Bars 1–5 of 4/4: a repeated part from bar 2 with a first ending over bars 3–4 and an open second one over bar 5.</summary>
    private static readonly string[] s_endings =
    [
        "",
        Forward,
        Ending("left", "1", "start"),
        """<barline location="right"><ending number="1" type="stop"/><repeat direction="backward"/></barline>""",
        Ending("left", "2", "start") + Ending("right", "2", "discontinue"),
    ];

    private static string Ending(string location, string number, string type, string text = "", string more = "") =>
        $"""<barline location="{location}"><ending number="{number}" type="{type}"{more}>{text}</ending></barline>""";

    /// <summary>A score of whole-note bars, each with the bar lines given.</summary>
    private static byte[] Score(params string[] barlines)
    {
        var xml = new StringBuilder("""<score-partwise><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list><part id="P1">""");
        for (int bar = 0; bar < barlines.Length; bar++)
        {
            string attributes = bar == 0 ? "<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>" : "";
            xml.Append($"""<measure number="{bar + 1}">{attributes}<note><pitch><step>C</step><octave>5</octave></pitch><duration>4</duration></note>{barlines[bar]}</measure>""");
        }

        return Encoding.UTF8.GetBytes(xml.Append("</part></score-partwise>").ToString());
    }

    private static MusicXmlImport Import(params string[] barlines) => MusicXmlImporter.Import(Score(barlines));

    /// <summary>Each measure's bar: its number, "‖:" and ":‖" where the signs stand, its ending's label and hooks ("[" or "]" where drawn).</summary>
    private static string[] Drawn(string mei) => [.. XDocument.Parse(mei).Descendants().Where(static element => element.Name.LocalName == "measure").Select(static measure =>
    {
        string bar = ((string?)measure.Attribute("left") == "rptstart" ? "‖:" : "") + (string?)measure.Attribute("n") + ((string?)measure.Attribute("right") == "rptend" ? ":‖" : "");
        return measure.Parent is { Name.LocalName: "ending" } ending
            ? $"{bar} {(ending.Attribute("lstartsym") is null ? "[" : "")}{(string?)ending.Attribute("label")}{(ending.Attribute("lendsym") is null ? "]" : "")}"
            : bar;
    })];

    private static string Mei(MusicXmlImport import, BarRange? bars = null) => NotationGenerator.Generate(
        import.Notes, import.Meter, [], import.End, "", bars: bars, repeats: RepeatSigns.Of(import)).Mei;

    [Fact]
    public void Repeat_signs_and_endings_stand_at_the_bars_the_file_gives()
    {
        MusicXmlImport import = Import(s_endings);

        Assert.Equal(["1", "‖:2", "3 [1.]", "4:‖ [1.]", "5 [2."], Drawn(Mei(import)));
        Assert.Equal("top", (string?)XDocument.Parse(Mei(import)).Descendants().First(static element => element.Name.LocalName == "scoreDef").Attribute("ending.rend"));
        Assert.Equal(2, XDocument.Parse(Mei(import)).Descendants().Count(static element => element.Name.LocalName == "ending"));
        Assert.Equal(0, import.Report.CountOf(MusicXmlIssueCodes.EndingUnmatched));
    }

    [Fact]
    public void A_score_with_no_repeats_is_written_as_before()
    {
        string mei = Mei(Import("", ""));

        Assert.Equal(["1", "2"], Drawn(mei));
        Assert.DoesNotContain("ending", mei, StringComparison.Ordinal);
    }

    [Fact]
    public void A_bar_opened_large_cuts_a_bracket_at_its_edges()
    {
        MusicXmlImport import = Import(s_endings);

        Assert.Equal(["‖:2", "3 [1."], Drawn(Mei(import, new BarRange(2, 3))));
        Assert.Equal(["4:‖ (1.)]", "5 [2."], Drawn(Mei(import, new BarRange(4, 5))));
    }

    [Fact]
    public void A_repeat_ends_at_a_short_last_bar_and_a_one_bar_repeat_has_both_signs()
    {
        // The last bar holds two beats of four: the sign is at its end, before a whole bar's.
        Assert.Equal(["1", "‖:2:‖"], Drawn(Mei(ImportWithShortLastBar("", Forward + Backward))));
    }

    private static MusicXmlImport ImportWithShortLastBar(params string[] barlines)
    {
        string xml = Encoding.UTF8.GetString(Score(barlines));
        int last = xml.LastIndexOf("<duration>4", StringComparison.Ordinal);
        return MusicXmlImporter.Import(Encoding.UTF8.GetBytes(xml.Remove(last, 11).Insert(last, "<duration>2")));
    }

    [Fact]
    public void Double_and_final_bar_lines_stand_where_the_file_has_them()
    {
        const string Double = "<barline location=\"right\"><bar-style>light-light</bar-style></barline>";
        const string Final = "<barline location=\"right\"><bar-style>light-heavy</bar-style></barline>";
        static string[] Ends(string mei) => [.. XDocument.Parse(mei).Descendants().Where(static element => element.Name.LocalName == "measure").Select(static measure => (string?)measure.Attribute("right") ?? "")];

        Assert.Equal(["dbl", "", "end", "", "end"], Ends(Mei(Import(Double, "", Final, "", Final))));
        Assert.Equal(["dbl", ""], Ends(Mei(Import("", Double.Replace("right", "left", StringComparison.Ordinal)))));
        Assert.Equal(["", "end"], Ends(Mei(ImportWithShortLastBar("", Final))));
        Assert.Equal(["end", ""], Ends(Mei(Import(Final, Forward))));
        Assert.Equal(["dbl", "rptend"], Ends(Mei(Import(Double, Forward + Backward.Replace("<repeat", "<bar-style>light-heavy</bar-style><repeat", StringComparison.Ordinal)))));

        var facade = new MusicCoreFacade();
        int piece = JsonNode.Parse(facade.Open("lines.musicxml", Score(Double, Final), "{\"language\":\"ru\"}"))!["piece"]!.GetValue<int>();
        facade.Call(piece, "select", "{\"bars\":{\"first\":1,\"last\":2}}");
        string[] signs = [.. JsonNode.Parse(facade.Call(piece, "understand"))!["signs"]!.AsArray().Select(static sign => $"{sign!["kind"]} {sign["bar"]}")];
        Assert.Contains("doubleLine 1", signs);
        Assert.Contains("finalLine 2", signs);
    }

    [Fact]
    public void A_sign_inside_one_of_the_apps_bars_is_left_out_rather_than_drawn_at_a_wrong_one()
    {
        // The meter changes to 2/2 after two beats of the second measure, so from there the app's bars part from the file's.
        const string Half = "<note><pitch><step>C</step><octave>5</octave></pitch><duration>2</duration></note>";
        const string Change = "<attributes><time><beats>2</beats><beat-type>2</beat-type></time></attributes>";
        string xml = Encoding.UTF8.GetString(Score("", Forward + Backward, "", ""));
        int note = xml.IndexOf("<note>", xml.IndexOf("""<measure number="2">""", StringComparison.Ordinal), StringComparison.Ordinal);
        int end = xml.IndexOf("</note>", note, StringComparison.Ordinal) + "</note>".Length;
        MusicXmlImport import = MusicXmlImporter.Import(Encoding.UTF8.GetBytes(xml[..note] + Half + Change + Half + xml[end..]));

        Assert.Equal(2, import.Repeats.Count);
        Assert.Equal(["‖:2"], Drawn(Mei(import)).Where(static bar => bar.Contains('‖', StringComparison.Ordinal)));
    }

    [Theory]
    [InlineData("1", "", "1.")]
    [InlineData("1, 2", "", "1, 2.")]
    [InlineData("1,2,3", "1.–3.", "1.–3.")]
    [InlineData("", "", null)]
    public void An_ending_is_labelled_as_the_file_writes_it_else_by_its_numbers(string number, string text, string? label)
    {
        MusicXmlEnding ending = Assert.Single(Import(Ending("left", number, "start", text) + Ending("right", number, "stop")).Endings);

        Assert.Equal((label, true, 0), (ending.Label, ending.IsClosed, ending.MeasureIndex));
    }

    [Fact]
    public void An_ending_with_no_pair_is_kept_over_one_bar_or_left_out_and_reported()
    {
        // A stop with no start, a start before the last one stopped, and a start never stopped.
        MusicXmlImport import = Import(Ending("right", "1", "stop"), Ending("left", "1", "start"), "", Ending("left", "2", "start"), "");

        Assert.Equal(["1", "2 [1.", "3", "4 [2.", "5"], Drawn(Mei(import)));
        Assert.Equal(3, import.Report.CountOf(MusicXmlIssueCodes.EndingUnmatched));
    }

    [Fact]
    public void An_ending_the_score_hides_is_not_drawn()
    {
        Assert.Empty(Import(Ending("left", "1", "start", more: " print-object=\"no\"") + Ending("right", "1", "stop")).Endings);
    }

    [Fact]
    public void Every_part_repeating_the_signs_draws_them_once()
    {
        string xml = Encoding.UTF8.GetString(Score(s_endings));
        string part = xml[xml.IndexOf("<part id", StringComparison.Ordinal)..xml.IndexOf("</score-partwise>", StringComparison.Ordinal)];
        string two = xml.Replace("</part-list>", """<score-part id="P2"><part-name>Flute</part-name></score-part></part-list>""", StringComparison.Ordinal)
            .Replace(part, part + part.Replace("P1", "P2", StringComparison.Ordinal), StringComparison.Ordinal);
        MusicXmlImport import = MusicXmlImporter.Import(Encoding.UTF8.GetBytes(two));

        Assert.Equal(2, import.Parts.Count);
        Assert.Equal(["1", "‖:2", "3 [1.]", "4:‖ [1.]", "5 [2."], Drawn(Mei(import)));
    }

    [Fact]
    public void A_piece_whose_notes_were_assembled_shows_none_as_its_bars_are_no_longer_the_files()
    {
        ImportedPiece piece = PieceImporter.Import("repeats.musicxml", Score(s_endings)).Piece!;

        Assert.NotNull(RepeatSigns.Of(piece));
        Assert.Null(RepeatSigns.Of(piece with { ScoreXml = null }));
    }

    [Fact]
    public void The_app_shows_the_signs_in_the_score_in_another_key_and_in_a_card_and_explains_those_of_the_place()
    {
        var facade = new MusicCoreFacade();
        int piece = JsonNode.Parse(facade.Open("repeats.musicxml", Score(s_endings), """{"language":"ru"}"""))!["piece"]!.GetValue<int>();
        string[] Shown(string options) => Drawn(JsonNode.Parse(facade.Call(piece, "notation", options))!["mei"]!.GetValue<string>());

        string[] whole = ["1", "‖:2", "3 [1.]", "4:‖ [1.]", "5 [2."];
        Assert.Equal(whole, Shown("{}"));
        Assert.Equal(whole, Shown("""{"semitones":2}"""));
        Assert.Equal(["3 [1.]", "4:‖ [1.]"], Shown("""{"bars":{"first":3,"last":4}}"""));

        facade.Call(piece, "select", """{"bars":{"first":2,"last":4}}""");
        (string, int)[] signs = [.. JsonNode.Parse(facade.Call(piece, "understand"))!["signs"]!.AsArray()
            .Where(static sign => sign!["kind"]!.GetValue<string>() is "repeatStart" or "repeatEnd" or "ending")
            .Select(static sign => (sign!["kind"]!.GetValue<string>(), sign["bar"]!.GetValue<int>()))];
        Assert.Equal([("repeatStart", 2), ("ending", 3), ("repeatEnd", 4)], signs);
    }
}