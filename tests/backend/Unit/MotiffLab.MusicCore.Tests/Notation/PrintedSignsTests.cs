using System.Text;
using System.Xml.Linq;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>The clefs and fermatas of a MusicXML file, read and drawn where the print has them (<see cref="PrintedNotation"/>, #1382).</summary>
public class PrintedSignsTests
{
    private const string Treble = "<attributes><clef><sign>G</sign><line>2</line></clef></attributes>";

    private const string Bass = "<attributes><clef><sign>F</sign><line>4</line></clef></attributes>";

    private const string Tenor = "<attributes><clef><sign>C</sign><line>4</line></clef></attributes>";

    private const string Low = "<attributes><clef><sign>G</sign><line>2</line><clef-octave-change>-1</clef-octave-change></clef></attributes>";

    private const string Over = """<notations><fermata type="upright"/></notations>""", Under = """<notations><fermata type="inverted"/></notations>""";

    private const string Back = "<backup><duration>4</duration></backup>";

    /// <summary>A quarter; its octave tells the notes apart.</summary>
    private static string Note(int octave, string notations = "", int voice = 1, int length = 1) =>
        $"<note><pitch><step>C</step><octave>{octave}</octave></pitch><duration>{length}</duration><voice>{voice}</voice><type>{(length == 1 ? "quarter" : length == 2 ? "half" : "whole")}</type>{notations}</note>";

    /// <summary>A score of one staff in 4/4, each bar as given; its notes from middle C up, as one staff going lower is shown on two.</summary>
    private static ImportedPiece Piece(params string[] bars)
    {
        var xml = new StringBuilder("""<score-partwise><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list><part id="P1">""");
        for (int bar = 0; bar < bars.Length; bar++)
        {
            xml.Append($"""<measure number="{bar + 1}">{(bar == 0 ? "<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>" : "")}{bars[bar]}</measure>""");
        }

        return PieceImporter.Import("signs.musicxml", Encoding.UTF8.GetBytes(xml.Append("</part></score-partwise>").ToString())).Piece!;
    }

    private static string Clefs(ImportedPiece piece) => string.Join(" ", piece.MusicXml!.Clefs.Select(static clef => $"{clef.At.Value}:{Name(clef.Sign.ToString(), clef.Line, clef.Octave)}"));

    private static string Name(string sign, int line, int octave) => $"{sign}{line}{(octave == 0 ? "" : octave.ToString("+0;-0", System.Globalization.CultureInfo.InvariantCulture))}";

    private static XElement Mei(ImportedPiece piece, BarRange? bars = null) => XDocument.Parse(NotationGenerator.Generate(
        piece.Notes, piece.Meter, [], piece.MusicXml!.End, "", bars: bars, printed: PrintedNotation.Of(piece)).Mei).Root!;

    /// <summary>Each bar's layers: a note by its octave, a clef by its shape and line, "=" for one that names another; bars apart by "|", layers by "/".</summary>
    private static string Drawn(XElement mei) => string.Join(" | ", Named(mei, "measure").Select(static measure => string.Join(" / ", Named(measure, "layer").Select(static layer =>
        string.Join(" ", layer.Descendants().Where(static item => item.Name.LocalName is "note" or "clef" or "rest").Select(static item => item.Name.LocalName switch
        {
            "note" => (string)item.Attribute("oct")!,
            "rest" => "r",
            _ => item.Attribute("sameas") is null ? (string)item.Attribute("shape")! + (string)item.Attribute("line")! : "=",
        }))))));

    private static IEnumerable<XElement> Named(XElement within, string name) => within.Descendants().Where(element => element.Name.LocalName == name);

    /// <summary>The clef each line starts with.</summary>
    private static string First(XElement mei)
    {
        XElement staff = Named(mei, "staffDef").First();
        return $"{(string?)staff.Attribute("clef.shape")}{(string?)staff.Attribute("clef.line")}{(string?)staff.Attribute("clef.dis")}{(string?)staff.Attribute("clef.dis.place")}";
    }

    private static readonly string s_four = Note(4) + Note(4) + Note(4) + Note(4);

    [Fact]
    public void The_clefs_are_read_in_order_and_one_that_repeats_the_one_in_force_is_none()
    {
        ImportedPiece piece = Piece(Treble + Note(4) + Note(4) + Bass + Note(3) + Note(3), Bass + Note(3) + Note(3) + Note(3) + Note(3), Tenor + s_four, Low + s_four);

        Assert.Equal("0:G2 960:F4 3840:C4 5760:G2-1", Clefs(piece));
    }

    [Fact]
    public void Of_two_clefs_at_one_place_the_last_holds()
    {
        Assert.Equal("0:G2 1920:C4", Clefs(Piece(Treble + s_four + Bass, Tenor + s_four)));
    }

    [Fact]
    public void A_clef_inside_a_bar_stands_before_the_note_it_changes()
    {
        XElement mei = Mei(Piece(Treble + Note(4) + Note(5) + Bass + Note(6) + Note(4), s_four));

        Assert.Equal("G2", First(mei));
        Assert.Equal("4 5 F4 6 4 | 4 4 4 4", Drawn(mei));
    }

    [Fact]
    public void A_clef_at_a_bars_start_stands_at_the_end_of_the_bar_before_as_print_has_it()
    {
        Assert.Equal("4 4 4 4 C4 | 5 5 5 5", Drawn(Mei(Piece(Treble + s_four, Tenor + Note(5) + Note(5) + Note(5) + Note(5)))));
    }

    [Fact]
    public void Two_voices_share_one_clef_drawn_once()
    {
        // The upper voice holds its half over the clef's place, the lower strikes there.
        XElement mei = Mei(Piece(Treble + Note(6, length: 4) + Back + Note(4, voice: 2, length: 2) + Bass + Note(5, voice: 2, length: 2)));

        Assert.Equal("6 = / 4 F4 5", Drawn(mei));
        XElement shown = Named(mei, "clef").Single(static clef => clef.Attribute("sameas") is null);
        Assert.Equal("#" + (string?)shown.Attribute(XNamespace.Xml + "id"), (string?)Named(mei, "clef").Single(static clef => clef.Attribute("sameas") is not null).Attribute("sameas"));
    }

    [Fact]
    public void A_clef_before_a_rest_of_the_lower_voice_is_drawn_there()
    {
        XElement mei = Mei(Piece(Treble + Note(6, length: 4) + Back + Note(4, voice: 2, length: 2) + Bass
            + "<note><rest/><duration>1</duration><voice>2</voice><type>quarter</type></note>" + Note(5, voice: 2)));

        Assert.Equal("6 = / 4 F4 r 5", Drawn(mei));
    }

    [Fact]
    public void An_excerpt_starts_with_the_clef_in_force_there()
    {
        ImportedPiece piece = Piece(Low + s_four, Note(4) + Tenor + Note(4) + Note(4) + Note(4), s_four);

        Assert.Equal("G28below", First(Mei(piece)));
        XElement last = Mei(piece, new BarRange(3, 3));
        Assert.Equal("C4", First(last));
        Assert.Equal("4 4 4 4", Drawn(last));
    }

    [Fact]
    public void Fermatas_stand_over_and_under_the_notes_they_are_printed_at()
    {
        XElement mei = Mei(Piece(Treble + Note(4) + Note(5, Over) + Note(4) + Note(6, Over + Under)));
        XElement[] notes = [.. Named(mei, "note")];

        Assert.Equal([(1, "above"), (3, "above"), (3, "below")], Named(mei, "fermata").Select(fermata =>
            (Array.FindIndex(notes, note => "#" + (string?)note.Attribute(XNamespace.Xml + "id") == (string?)fermata.Attribute("startid")), (string)fermata.Attribute("place")!)));
    }

    [Fact]
    public void A_fermata_over_a_rest_stands_at_its_beat()
    {
        XElement mei = Mei(Piece(Treble + Note(4) + Note(4) + $"<note><rest/><duration>2</duration><voice>1</voice><type>half</type>{Over}</note>"));

        XElement fermata = Assert.Single(Named(mei, "fermata"));
        Assert.Equal(("3", "above"), ((string?)fermata.Attribute("tstamp"), (string?)fermata.Attribute("place")));
    }

    [Fact]
    public void A_fermata_over_a_whole_bars_rest_stands_over_the_rest()
    {
        XElement mei = Mei(Piece(Treble + s_four, $"""<note><rest measure="yes"/><duration>4</duration><voice>1</voice>{Over}</note>""", """<note><rest measure="yes"/><duration>4</duration><voice>1</voice></note>"""));

        XElement[] rests = [.. Named(mei, "mRest")];
        Assert.Equal("#" + (string?)rests[0].Attribute(XNamespace.Xml + "id"), (string?)Assert.Single(Named(mei, "fermata")).Attribute("startid"));
        Assert.Null(rests[1].Attribute(XNamespace.Xml + "id"));
    }

    [Fact]
    public void A_piece_whose_notes_were_assembled_has_none_as_its_bars_are_no_longer_the_files()
    {
        ImportedPiece piece = Piece(Treble + Note(4) + Note(5, Over) + Tenor + Note(4) + Note(5));
        XElement mei = Mei(piece with { ScoreXml = null });

        Assert.NotEmpty(Named(Mei(piece), "fermata"));
        Assert.Empty(Named(mei, "fermata"));
        Assert.Empty(Named(mei, "clef"));
    }
}