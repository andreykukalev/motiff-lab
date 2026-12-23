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