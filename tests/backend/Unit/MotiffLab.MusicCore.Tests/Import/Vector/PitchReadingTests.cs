using MotiffLab.MusicCore.Import.Vector;

using UglyToad.PdfPig.Content;
using UglyToad.PdfPig.Core;
using UglyToad.PdfPig.Writer;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>
/// The pitches of a drawn page: its key and meter changes, and octave lines, each case the first PDFs
/// players bought were misread at (#1133) drawn on its own.
/// </summary>
public class PitchReadingTests
{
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
        DrawnPage page = DrawnPage.TwoBars();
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
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        page.Whole(200, 1);
        DrawnPage own = DrawnPage.TwoBars();
        own.Whole(80, 3);
        own.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        own.Whole(183, 4);

        Assert.Equal([0, -1], page.Piece().Keys.Select(key => key.Fifths));
        Assert.Equal([0], own.Piece().Keys.Select(key => key.Fifths));
    }

    [Fact]
    public void One_sign_well_clear_of_the_first_note_is_a_key_though_the_note_is_at_its_height()
    {
        // C to F, the bar starting on B flat: LilyPond leaves two and a half spaces after a key.
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 176, 4);
        page.Whole(193, 4);

        Assert.Equal([0, -1], page.Piece().Keys.Select(key => key.Fifths));
    }

    [Fact]
    public void A_natural_printed_over_the_staff_is_no_key()
    {
        DrawnPage page = DrawnPage.TwoBars();
        Key(page, 45, MusicGlyph.AccidentalFlat, 4, 7, 3);
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalNatural, 180, 12, size: 0.7);
        page.Whole(190, 4);

        Assert.Equal([-3], page.Piece().Keys.Select(key => key.Fifths));
    }

    [Fact]
    public void A_last_bar_with_a_sign_not_read_is_still_a_bar()
    {
        // A repeated bar's sign, say, which the reader does not know: the bar stands empty.
        var page = new DrawnPage(right: 440);
        page.BarLine(140, 240, 340, 440);
        foreach (double x in new[] { 60.0, 160, 260 })
        {
            page.Whole(x, 4);
        }

        Assert.Equal(4, page.Read().Bars);
    }

    [Fact]
    public void The_sign_of_a_trill_belongs_to_no_note_and_raises_no_doubt()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 3);
        page.Glyph(MusicGlyph.AccidentalFlat, 81, 14, size: 0.7);
        page.Whole(200, 4);

        Assert.Empty(page.Read().Doubtful);
        Assert.Equal("0:A4/1920 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void A_key_of_one_sign_close_before_the_first_chords_accidental_is_a_key()
    {
        // E minor, its first chord B D sharp F sharp: a key to doubt at first, sure where the system before had it.
        DrawnPage page = DrawnPage.TwoBars();
        for (int system = 0; system < 2; system++)
        {
            if (system > 0)
            {
                page.System();
                page.BarLine(170, 300);
            }

            page.Glyph(MusicGlyph.ClefG, 42, 2);
            page.Glyph(MusicGlyph.AccidentalSharp, 60, 8);
            page.Glyph(MusicGlyph.AccidentalSharp, 68.5, 6);
            page.Note(74, up: true, [4, 6, 8], MusicGlyph.NoteheadHalf);
            page.Glyph(MusicGlyph.RestHalf, 120, 4);
            page.Whole(200, 8);
        }

        Assert.Equal(4, page.Piece().Notes.Count(note => note.Pitch.ToString() == "F♯5"));
        Assert.Equal([1], page.Read().Doubtful);
    }

    [Fact]
    public void An_accidental_of_the_first_chord_is_no_key()
    {
        // B flat and D flat: the first flat is set apart before the other, close after the clef.
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.ClefG, 42, 2);
        page.Glyph(MusicGlyph.AccidentalFlat, 60, 4);
        page.Glyph(MusicGlyph.AccidentalFlat, 65.5, 6);
        page.Note(71, up: true, [4, 6], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.RestHalf, 120, 4);
        page.Whole(200, 4);

        Assert.Equal("0:A♯4/960 0:C♯5/960 1920:B4/1920", page.Notes());
    }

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