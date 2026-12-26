using System.Xml.Linq;

using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>The signs beside the notes read from a drawn page: fermatas, clefs that change on the way and metronome marks (#1382, #1407).</summary>
public class SignReadingTests
{
    private const string Quarter = "\uECA5", Eighth = "\uECA7";

    /// <summary>Two bars of quarters, their lines at 170 and 300.</summary>
    private static DrawnPage Quarters()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Quarters(60, 28, [2, 3, 4, 5]);
        page.Quarters(180, 28, [2, 3, 4, 5]);
        return page;
    }

    private static XDocument Score(DrawnPage page) => XDocument.Load(new MemoryStream(page.Read().MusicXml!));

    /// <summary>The fermatas of the score read: "measure:note or rest above or below", in order.</summary>
    private static string Fermatas(DrawnPage page) => string.Join(" ", Score(page).Descendants("fermata").Select(static fermata =>
    {
        XElement note = fermata.Parent!.Parent!;
        XElement[] notes = [.. note.Parent!.Elements("note")];
        return $"{(string?)note.Parent.Attribute("number")}:{Array.IndexOf(notes, note) + 1}{(note.Element("rest") is null ? "" : "rest")}-{(string?)fermata.Attribute("type")}";
    }));

    private static string Tempos(DrawnPage page) => string.Join(" ", Score(page).Descendants("metronome").Select(static mark =>
        $"{(string?)mark.Element("beat-unit")}{string.Concat(mark.Elements("beat-unit-dot").Select(static _ => "."))}={(string?)mark.Element("per-minute")}@{(string?)mark.Parent!.Parent!.Element("sound")?.Attribute("tempo")}"));

    private static string Clefs(ImportedPiece piece) => string.Join(" ", piece.MusicXml!.Clefs.Select(static clef => $"{clef.At.Value}:{clef.Staff}{clef.Sign}{clef.Line}"));

    [Fact]
    public void A_fermata_is_the_notes_it_stands_over_or_under()
    {
        DrawnPage page = Quarters();
        page.Glyph(MusicGlyph.FermataAbove, 116, 13);
        page.Glyph(MusicGlyph.FermataBelow, 264, -3);

        Assert.Equal("1:3-upright 2:4-inverted", Fermatas(page));
    }

    [Fact]
    public void A_fermata_over_a_note_and_one_under_it_are_both_read()
    {
        DrawnPage page = Quarters();
        page.Glyph(MusicGlyph.FermataAbove, 264, 13);
        page.Glyph(MusicGlyph.FermataBelow, 264, -3);

        Assert.Equal("2:4-upright 2:4-inverted", Fermatas(page));
    }

    [Fact]
    public void A_fermata_may_stand_over_a_rest_and_changes_no_time()
    {
        DrawnPage page = DrawnPage.WithRests();
        page.Quarters(60, 0, [2]);
        string notes = page.Notes();
        page.Glyph(MusicGlyph.FermataAbove, 240, 12);

        Assert.Equal("1:3rest-upright", Fermatas(page));
        Assert.Equal(notes, page.Notes());
    }

    [Fact]
    public void A_fermata_over_no_note_is_left_out()
    {
        DrawnPage page = Quarters();
        page.Glyph(MusicGlyph.FermataAbove, 158, 13);

        Assert.Equal("", Fermatas(page));
    }

    [Fact]
    public void A_clef_inside_a_bar_is_written_where_it_changes_and_its_notes_are_read_by_it()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.ClefG, 44, 2);
        page.Quarters(62, 26, [2, 3]);
        page.Glyph(MusicGlyph.ClefF, 104, 6, size: 0.7);
        page.Quarters(116, 26, [4, 5]);
        page.Quarters(180, 28, [4, 4, 4, 4]);

        Assert.Equal("0:1G2 960:1F4", Clefs(page.Piece()));
        Assert.Equal("0:G4/480 480:A4/480 960:D3/480 1440:E3/480 1920:D3/480 2400:D3/480 2880:D3/480 3360:D3/480", page.Notes());
    }

    [Fact]
    public void A_clef_after_a_bars_last_note_holds_from_the_next_bar()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.ClefG, 44, 2);
        page.Quarters(62, 24, [2, 3, 4, 5]);
        page.Glyph(MusicGlyph.ClefF, 156, 6, size: 0.7);
        page.Quarters(180, 28, [4, 4, 4, 4]);

        Assert.Equal("0:1G2 1920:1F4", Clefs(page.Piece()));
    }

    [Theory]
    [InlineData("", Quarter, "=72", "quarter=72@72")]
    [InlineData("", Quarter, "=c.60–66", "quarter=c. 60–66@60")]
    [InlineData("", Quarter, ".=60", "quarter.=60@90")]
    [InlineData("Andante ", Eighth, "=100", "eighth=100@50")]
    [InlineData("(", Quarter, "=100)", "quarter=100@100")]
    [InlineData("Quarter not", Eighth, " = 72", "")]
    [InlineData("", Quarter, "=7", "")]
    [InlineData("", "q", "=72", "")]
    [InlineData("", Quarter, "72", "")]
    public void A_metronome_mark_is_a_note_an_equals_sign_and_a_number(string words, string note, string mark, string read)
    {
        DrawnPage page = Quarters();
        page.Words(words + note + mark, 60, 14);

        Assert.Equal(read, Tempos(page));
    }

    [Fact]
    public void A_note_much_larger_than_the_words_before_it_is_still_a_marks()
    {
        DrawnPage page = Quarters();
        page.Words("Allegro", 60, 14);
        page.Page.Text.Add(new PlacedLetter(Quarter[0], 90, page.Y(14), 20, 96));
        page.Words("=120", 98, 14);

        Assert.Equal("quarter=120@120", Tempos(page));
    }

    [Fact]
    public void A_dot_printed_in_a_music_font_dots_the_marks_note()
    {
        DrawnPage page = Quarters();
        page.Words(Quarter + "  =60", 60, 14);
        page.Glyph(MusicGlyph.AugmentationDot, 65, 14);

        Assert.Equal("quarter.=60@90", Tempos(page));
    }

    [Fact]
    public void A_mark_over_a_rest_printed_as_a_double_whole_note_is_kept()
    {
        // The bar of PageAnswerTests' half rest, the mark over it.
        var page = new DrawnPage(right: 300);
        page.Glyph(MusicGlyph.TimeSig3, 50, 6);
        page.Glyph(MusicGlyph.TimeSig4, 50, 2);
        page.Glyph(MusicGlyph.NoteheadDoubleWhole, 80, 8);
        page.Beamed(150, 30, [1, 2]);
        page.BarLine(300);
        page.Words(Quarter + "=60", 80, 14);

        Assert.Equal("960:F4/240 1200:G4/240", page.Notes());
        Assert.Equal("quarter=60@60", Tempos(page));
    }

    [Theory]
    [InlineData("Allegro (", nameof(MusicGlyph.NoteheadBlack), 0, "=108)", "quarter=108@108")]
    [InlineData("", nameof(MusicGlyph.NoteheadBlack), 0, "=c.60–66", "quarter=c. 60–66@60")]
    [InlineData("", nameof(MusicGlyph.NoteheadBlack), 1, "=96", "quarter.=96@144")]
    [InlineData("(", nameof(MusicGlyph.NoteheadHalf), 1, "=96)", "half.=96@288")]
    [InlineData("", nameof(MusicGlyph.NoteheadWhole), 0, "=40", "whole=40@160")]
    public void A_marks_note_drawn_as_music_is_the_marks_and_no_music(string words, string head, int dots, string mark, string read)
    {
        DrawnPage page = Quarters();
        string notes = page.Notes();
        double x = 60 + (4 * words.Length) + 2;
        page.Words(words, 60, 14);
        if (head == nameof(MusicGlyph.NoteheadWhole))
        {
            page.Whole(x, 15);
        }
        else
        {
            page.Note(x, up: true, [15], Enum.Parse<MusicGlyph>(head), size: 0.9);
        }

        for (int dot = 0; dot < dots; dot++)
        {
            page.Glyph(MusicGlyph.AugmentationDot, x + 7, 15);
        }

        page.Words(mark, x + 11, 14);

        Assert.Equal(read, Tempos(page));
        Assert.Equal(notes, page.Notes());
    }

    [Fact]
    public void A_dot_drawn_on_the_line_of_the_words_counts_once_and_nothing_of_the_marks_note_is_left()
    {
        DrawnPage page = Quarters();
        (int glyphs, int stems) = (page.Page.Glyphs.Count, page.Page.Vertical.Count);
        page.Note(60, up: true, [14]);
        page.Glyph(MusicGlyph.AugmentationDot, 67, 14);
        page.Words("=96", 71, 14);

        Assert.Equal("quarter.=96@144", Tempos(page));
        Assert.Equal((glyphs, stems), (page.Page.Glyphs.Count, page.Page.Vertical.Count));
    }

    [Fact]
    public void A_flag_makes_a_marks_drawn_note_an_eighth()
    {
        DrawnPage page = Quarters();
        string notes = page.Notes();
        int glyphs = page.Page.Glyphs.Count;
        Stroke stem = page.Note(60, up: true, [15], size: 0.9);
        page.Page.Glyphs.Add(new PlacedGlyph(MusicGlyph.Flag8thUp, stem.X0, stem.Y0, 18, stem.X0 + 4));
        page.Words("=69", 72, 14);

        Assert.Equal("eighth=69@34.5", Tempos(page));
        Assert.Equal(glyphs, page.Page.Glyphs.Count);
        Assert.Equal(notes, page.Notes());
    }

    [Theory]
    [InlineData(10, 68.0)]
    [InlineData(10, 65.8)]
    [InlineData(9, null)]
    public void A_note_over_the_staff_with_a_number_beside_it_stays_music(int step, double? ledgerTo)
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Quarters(60, 28, [step, 3, 4, 5]);
        page.Quarters(180, 28, [2, 3, 4, 5]);
        if (ledgerTo is { } end)
        {
            page.Page.Horizontal.Add(new Stroke(58, page.Y(step), end, page.Y(step)));
        }

        string notes = page.Notes();
        page.Words("=108", 70, step - 1);

        Assert.Equal("", Tempos(page));
        Assert.Equal(notes, page.Notes());
    }

    [Fact]
    public void The_pieces_tempo_is_the_one_printed()
    {
        DrawnPage page = Quarters();
        page.Words(Quarter + "=60", 60, 14);
        page.Words(Quarter + "=90", 180, 14);

        Assert.Equal([(0L, 1_000_000), (1920L, 666_667)], PlaybackScore.FromPiece(page.Piece()).Tempos.Select(static tempo => (tempo.At.Value, tempo.MicrosecondsPerQuarter)));
    }
}