using System.Text;

using MotiffLab.MusicCore.Import.Vector;

using UglyToad.PdfPig.Content;
using UglyToad.PdfPig.Core;
using UglyToad.PdfPig.Writer;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>
/// The pitches of a drawn page: its key and meter changes, ties told from slurs, and octave lines, each case the first PDFs
/// players bought were misread at (#1133) drawn on its own.
/// </summary>
public class PitchReadingTests
{
    private static DrawnPage TwoBars()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(170, 300);
        return page;
    }

    private static void Key(DrawnPage page, double x, MusicGlyph sign, params int[] steps)
    {
        for (int index = 0; index < steps.Length; index++)
        {
            page.Glyph(sign, x + (index * 5), steps[index]);
        }
    }

    [Fact]
    public void A_key_sign_a_step_off_its_place_still_counts()
    {
        DrawnPage page = TwoBars();
        // Three flats, the third on the B line, as Musicnotes prints it.
        Key(page, 45, MusicGlyph.AccidentalFlat, 4, 7, 4);
        page.Whole(80, 3);
        page.Whole(200, 4);

        Assert.Equal(-3, page.Piece().Keys[0].Fifths);
    }

    [Fact]
    public void A_key_and_a_meter_after_the_last_bar_line_are_the_next_systems_and_no_bar()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(150, 250);
        page.Whole(80, 3);
        page.Whole(180, 4);
        Key(page, 255, MusicGlyph.AccidentalSharp, 8, 5);
        page.Glyph(MusicGlyph.TimeSig2, 275, 6);
        page.Glyph(MusicGlyph.TimeSig4, 275, 2);
        page.BarLine(300);
        page.System();
        Key(page, 45, MusicGlyph.AccidentalSharp, 8, 5);
        page.Glyph(MusicGlyph.TimeSig2, 60, 6);
        page.Glyph(MusicGlyph.TimeSig4, 60, 2);
        page.BarLine(300);
        page.Note(100, up: true, [1], MusicGlyph.NoteheadHalf);

        VectorPageReading read = page.Read();
        Assert.Equal(3, read.Bars);
        Assert.Empty(read.Doubtful);
        Assert.Equal("0:A4/1920 1920:B4/1920 3840:F♯4/960", page.Notes());
    }

    [Fact]
    public void A_key_between_a_double_bar_line_and_a_repeat_is_no_bar()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(150, 190, 300);
        page.Whole(80, 3);
        Key(page, 160, MusicGlyph.AccidentalFlat, 4, 7);
        page.Whole(220, 4);

        Assert.Equal(2, page.Read().Bars);
        Assert.Equal("0:A4/1920 1920:A♯4/1920", page.Notes());
    }

    [Fact]
    public void One_sign_after_a_bar_line_is_a_key_when_no_note_stands_at_its_height()
    {
        DrawnPage page = TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        page.Whole(200, 1);
        DrawnPage own = TwoBars();
        own.Whole(80, 3);
        own.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        own.Whole(200, 4);

        Assert.Equal([0, -1], page.Piece().Keys.Select(key => key.Fifths));
        Assert.Equal([0], own.Piece().Keys.Select(key => key.Fifths));
    }

    [Fact]
    public void The_sign_of_a_trill_belongs_to_no_note_and_raises_no_doubt()
    {
        DrawnPage page = TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 81, 14, size: 0.7);
        page.Whole(200, 4);

        Assert.Empty(page.Read().Doubtful);
        Assert.Equal("0:A4/1920 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void A_curve_to_the_same_step_with_another_sign_is_a_slur()
    {
        DrawnPage page = TwoBars();
        page.Whole(80, 5);
        page.Glyph(MusicGlyph.AccidentalFlat, 190, 5);
        page.Whole(200, 5);
        page.Curve(88, 198, 4);

        Assert.Equal("0:C5/1920 1920:B4/1920", page.Notes());
        Assert.DoesNotContain("<tie", Encoding.UTF8.GetString(page.Read().MusicXml!), StringComparison.Ordinal);
    }

    [Fact]
    public void A_curve_over_the_same_note_struck_again_or_along_a_beam_is_a_slur()
    {
        DrawnPage page = TwoBars();
        page.Quarters(60, 28, [3, 3, 3, 4]);
        page.Curve(67, 115, 2);
        page.Beamed(180, 20, [2, 4, 2]);
        page.Figure("3", 202, 14, "Italic");
        page.Curve(187, 219, 1);
        page.Glyph(MusicGlyph.RestQuarter, 240, 4);
        page.Glyph(MusicGlyph.RestHalf, 270, 4);

        Assert.Equal("0:A4/480 480:A4/480 960:A4/480 1440:B4/480 1920:G4/160 2080:B4/160 2240:G4/160", page.Notes());
    }

    [Fact]
    public void A_chords_ties_join_each_note_to_its_own_however_often_each_is_drawn()
    {
        DrawnPage page = TwoBars();
        page.Whole(80, 1);
        page.Whole(80, 3);
        page.Whole(200, 1);
        page.Whole(200, 3);
        foreach (double again in new[] { 0, 0.1, 0.2 })
        {
            // Both ties curve down, from the upper note's nearly to the lower one's height.
            page.Curve(87, 199, 2 + (again / 5));
            page.Curve(87, 199, 0 + (again / 5));
        }

        Assert.Equal("0:F4/3840 0:A4/3840", page.Notes());
    }

    [Fact]
    public void One_curve_that_starts_over_two_chords_is_a_slur()
    {
        DrawnPage page = TwoBars();
        page.Note(60, up: false, [2, 4], MusicGlyph.NoteheadHalf);
        page.Note(120, up: false, [2, 4], MusicGlyph.NoteheadHalf);
        page.Curve(63, 123, 5);
        page.Whole(200, 4);

        Assert.Equal("0:G4/960 0:B4/960 960:G4/960 960:B4/960 1920:B4/1920", page.Notes());
    }

    [Theory]
    [InlineData("va", "0:A3/1920 0:G4/1920")]
    [InlineData("vb", "0:A2/1920 0:G3/1920")]
    public void An_octave_line_between_the_staves_is_of_the_staff_its_letters_name(string letters, string first)
    {
        // Nearer the staff it is not of.
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(170, 300);
        page.Whole(80, 2);
        page.Whole(80, 1, staff: 1);
        page.Whole(200, 2);
        page.Whole(200, 1, staff: 1);
        page.OctaveLine(letters, 70, 165, letters == "va" ? -8 : -16);

        Assert.Equal($"{first} 1920:A2/1920 1920:G4/1920", page.Notes());
    }

    [Fact]
    public void A_dash_drawn_as_a_filled_bar_is_a_line_and_a_beam_is_not()
    {
        var builder = new PdfDocumentBuilder();
        PdfPageBuilder page = builder.AddPage(PageSize.A4);
        page.DrawRectangle(new PdfPoint(100, 700), 3.8, 0.6, 0, fill: true);
        page.DrawRectangle(new PdfPoint(100, 600), 20, 2.5, 0, fill: true);
        using var document = UglyToad.PdfPig.PdfDocument.Open(builder.Build());

        VectorPage read = VectorPage.Read(document, document.GetPage(1));

        Assert.Equal(3.8, Assert.Single(read.Horizontal).Length, 3);
        Assert.Equal(20, Assert.Single(read.Quads).Right - read.Quads[0].Left, 3);
    }
}