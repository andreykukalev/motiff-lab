using MotiffLab.MusicCore.Import.Vector;

using UglyToad.PdfPig.Content;
using UglyToad.PdfPig.Core;
using UglyToad.PdfPig.Writer;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>Octave lines on a drawn page: which staff and notes each is of, each case misread before (#1133) drawn on its own.</summary>
public class OttavaReadingTests
{
    [Fact]
    public void An_octave_line_under_the_last_staff_is_an_octave_lower_whatever_its_letters()
    {
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(170, 300);
        page.Whole(80, 2);
        page.Whole(80, 1, staff: 1);
        page.Whole(200, 2);
        page.Whole(200, 1, staff: 1);
        page.OctaveLine("va", 70, 165, -6, staff: 1);

        Assert.Equal("0:A1/1920 0:G4/1920 1920:A2/1920 1920:G4/1920", page.Notes());
    }

    [Theory]
    [InlineData(-1, "0:A1/1920 0:G4/1920 1920:A2/1920 1920:G4/1920 3840:A2/1920 3840:G4/1920 5760:A2/1920 5760:G4/1920")]
    [InlineData(1, "0:A2/1920 0:G4/1920 1920:A2/1920 1920:G4/1920 3840:A2/1920 3840:G5/1920 5760:A2/1920 5760:G4/1920")]
    public void The_hook_of_an_octave_line_between_two_systems_points_to_its_staff(int hook, string notes)
    {
        // Each time a little nearer the staff it is not of.
        var page = new DrawnPage(right: 300, staves: 2);
        for (int system = 0; system < 2; system++)
        {
            if (system > 0)
            {
                page.System();
            }

            page.BarLine(170, 300);
            page.Whole(80, 2);
            page.Whole(80, 1, staff: 1);
            page.Whole(200, 2);
            page.Whole(200, 1, staff: 1);
        }

        page.OctaveLine("va", 70, 165, hook < 0 ? 26 : 30, hook: hook);

        Assert.Equal(notes, page.Notes());
    }

    [Theory]
    [InlineData("")]
    [InlineData("vb")]
    [InlineData("ba")]
    public void The_8_of_an_octave_line_beside_a_beam_is_no_tuplets(string letters)
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 25, [4, 5, 6, 5], up: false);
        page.Beamed(180, 25, [4, 5, 6, 5], up: false);
        // An octave lower, its 8 close under the first group's beam.
        page.OctaveLine(letters, 85, 280, -6.7, hook: -1);

        Assert.Equal("0:B4/240 240:C4/240 480:D4/240 720:C4/240 960:B3/240 1200:C4/240 1440:D4/240 1680:C4/240", page.Notes());
    }

    [Fact]
    public void An_octave_line_ends_at_its_hook()
    {
        // Close before the last bar line; the next system opens with C6 on ledger lines, the first at the height of a line carried on.
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Whole(80, 5);
        page.OctaveLine("va", 70, 297, 14, hook: 1);
        page.System();
        page.BarLine(300);
        Ledgers(page, 60);
        page.Whole(60, 12);

        Assert.EndsWith(":C6/1920", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_ledger_line_after_the_hook_is_no_dash_of_the_line()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Quarters(60, 30, [5, 5]);
        page.OctaveLine("va", 58, 100, 12, hook: 1);
        Ledgers(page, 110, 160);
        page.Quarters(110, 50, [12, 12]);

        Assert.Equal("0:C6/480 480:C6/480 960:C6/480 1440:C6/480", page.Notes());
    }

    [Theory]
    [InlineData(10, new[] { 10 }, "A6")]
    [InlineData(12, new[] { 10, 12 }, "C7")]
    [InlineData(-2, new[] { -2 }, "C3")]
    public void Ledger_lines_close_to_an_octave_line_drawn_as_one_stroke_are_no_dashes(int step, int[] ledgers, string note)
    {
        // Three notes on ledger lines, then one on the staff, all under the line.
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        double line = step + (step > 0 ? 1.4 : -1.4);
        foreach (double x in new[] { 80.0, 96, 112 })
        {
            page.Page.Horizontal.AddRange(ledgers.Select(ledger => new Stroke(x - 2, page.Y(ledger), x + 8, page.Y(ledger))));
        }

        page.Quarters(80, 16, [step, step, step, 5]);
        page.Figure("8", 60, line, octaveSign: true);
        page.Page.Horizontal.Add(new Stroke(66, page.Y(line), 180, page.Y(line)));

        Assert.Equal($"0:{note}/480 480:{note}/480 960:{note}/480 1440:{(step > 0 ? "C6" : "C4")}/480", page.Notes());
    }

    [Fact]
    public void Ledger_lines_under_an_octave_line_do_not_lead_past_its_hook()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 16, [4, 10, 10, 10], up: false);
        page.Beamed(124, 16, [10, 10, 10, 10], up: false);
        page.OctaveLine("va", 58, 110, 11.4, hook: 1);
        page.Page.Horizontal.AddRange(Enumerable.Range(1, 7).Select(index => 60 + (index * 16.0)).Select(x => new Stroke(x - 2, page.Y(10), x + 8, page.Y(10))));

        Assert.Equal("0:B5/240 240:A6/240 480:A6/240 720:A6/240 960:A5/240 1200:A5/240 1440:A5/240 1680:A5/240", page.Notes());
    }

    private static void Ledgers(DrawnPage page, params double[] heads)
    {
        foreach (double x in heads)
        {
            page.Page.Horizontal.AddRange(new[] { 10, 12 }.Select(step => new Stroke(x - 2, page.Y(step), x + 8, page.Y(step))));
        }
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

    [Fact]
    public void A_tuplets_number_beside_words_is_still_a_tuplets()
    {
        // Five semiquavers, "sub." right after their number.
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 14, [2, 3, 4, 5, 4], beams: 2);
        page.Figure("5", 90, 15);
        page.Page.Text.AddRange("sub.".Select((letter, index) => new PlacedLetter(letter, 97 + (index * 3), page.Y(15) + (0.35 * 8))));
        page.Quarters(180, 40, [2, 3, 4]);

        Assert.StartsWith("0:G4/96 96:A4/96", page.Notes(), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData(60)]
    [InlineData(74)]
    public void A_tuplets_bracket_under_an_octave_line_is_no_part_of_it(double from)
    {
        // The line stands at the top of its 8; close under it three crotchets' bracket, its number between its halves, then a minim still under the line.
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Quarters(80, 30, [5, 5, 5]);
        page.Note(200, up: true, [5], MusicGlyph.NoteheadHalf);
        page.Figure("8", from, 15, octaveSign: true);
        double line = page.Y(16), y = line + 6;
        for (double x = from + 8; x < 240; x += 6)
        {
            page.Page.Horizontal.Add(new Stroke(x, line, x + 3, line));
        }

        page.Page.Horizontal.AddRange([new Stroke(80, y, 108, y), new Stroke(116, y, 146, y)]);
        page.Page.Vertical.AddRange([new Stroke(80, y, 80, y + 4), new Stroke(146, y, 146, y + 4)]);
        page.Page.Numbers.Add(new PlacedNumber(3, 110, 114, y + (0.35 * 8), 8, "Italic"));

        Assert.Equal("0:C6/320 320:C6/320 640:C6/320 960:C6/960", page.Notes());
    }
}