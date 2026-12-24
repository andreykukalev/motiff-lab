using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>Whose a dot is on a drawn page, or that it is a staccato or a repeat's: each case misread before (#1133) drawn on its own.</summary>
public class DotReadingTests
{
    [Fact]
    public void The_dots_of_two_voices_lengthen_each_its_own_note()
    {
        var page = new DrawnPage(right: 240);
        page.BarLine(240);
        // A step apart, the lower voice a head's width aside; the dot of its head on the line stands low in the space under it.
        page.Note(60, up: true, [5], MusicGlyph.NoteheadHalf);
        page.Note(68, up: false, [4], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.AugmentationDot, 77, 5);
        page.Glyph(MusicGlyph.AugmentationDot, 77, 2.7);
        page.Note(160, up: true, [5]);
        page.Note(160, up: false, [1]);

        Assert.Equal("0:B4/1440 0:C5/1440 1440:F4/480 1440:C5/480", page.Notes());
    }

    [Fact]
    public void One_dot_on_a_head_two_voices_share_is_of_both_alike_and_of_the_longer_otherwise()
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(200, 440);
        page.Note(60, up: true, [4], MusicGlyph.NoteheadHalf);
        page.Page.Vertical.Add(new Stroke(60, page.Y(4), 60, page.Y(-3)));
        page.Glyph(MusicGlyph.AugmentationDot, 68.5, 5);
        page.Note(160, up: true, [5]);
        page.Note(160, up: false, [1]);
        // Three quavers up, the first head a dotted crotchet's too, its stem down.
        page.Beamed(220, 25, [2, 4, 6]);
        page.Page.Vertical.Add(new Stroke(220, page.Y(2), 220, page.Y(-5)));
        page.Glyph(MusicGlyph.AugmentationDot, 228.5, 3);
        page.Glyph(MusicGlyph.Rest8th, 300, 4);
        page.Glyph(MusicGlyph.RestHalf, 340, 4);

        Assert.Equal("0:B4/1440 0:B4/1440 1440:F4/480 1440:C5/480 1920:G4/240 1920:G4/720 2160:B4/240 2400:D5/240", page.Notes());
    }

    [Fact]
    public void A_dot_beside_the_stem_of_the_other_voice_is_no_staccato()
    {
        var page = new DrawnPage(right: 340);
        page.BarLine(340);
        page.Note(60, up: true, [7], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.AugmentationDot, 68.5, 7);
        page.Beamed(60, 9.5, [2, 1, 2, 3], up: false, beams: 2);
        page.Note(120, up: false, [2], MusicGlyph.NoteheadHalf);
        page.Note(220, up: true, [7]);
        page.Note(220, up: false, [1]);

        Assert.Contains("0:E5/1440", page.Notes(), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData(67, 4, new[] { 5, 8, 7, 8 }, "0:B4/720")]
    [InlineData(66.3, 2, new[] { 2, 5, 7, 8 }, "0:G4/720")]
    public void A_dot_close_after_its_head_is_no_staccato_of_the_other_voices_next_note(double x, int step, int[] others, string dotted)
    {
        // The dot of a crotchet set aside stands under the second of four semiquavers.
        DrawnPage page = DrawnPage.WithRests();
        page.Beamed(60, 12.5, others, beams: 2);
        page.Note(x, up: false, [step]);
        page.Glyph(MusicGlyph.AugmentationDot, 74.5, 3);

        Assert.Contains(dotted, page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_dot_after_the_flag_of_its_note_is_no_staccato_of_the_other_voices_next_note()
    {
        DrawnPage page = DrawnPage.WithRests();
        page.Beamed(60, 10.5, [1, 2, 3, 2], up: false, beams: 2);
        Stroke stem = page.Note(60, up: true, [6]);
        page.Page.Glyphs.Add(new PlacedGlyph(MusicGlyph.Flag8thUp, stem.X0, stem.Y0, 20, stem.X0 + 5));
        page.Glyph(MusicGlyph.AugmentationDot, 72, 6);

        Assert.Contains("0:D5/360", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void The_dot_of_a_new_beam_with_its_stems_the_other_way_is_not_of_the_note_before()
    {
        // Semiquavers up to C, then a dotted B, a step under it, on a beam of its own: its dot stands in the C's space.
        var page = new DrawnPage(right: 340);
        page.BarLine(340);
        page.Beamed(60, 10.5, [1, 2, 3, 5], beams: 2);
        page.Beamed(102, 20, [4, 5], up: false);
        page.Glyph(MusicGlyph.AugmentationDot, 109.5, 5);
        page.Page.Quads.Add(new Quad(119, 122, page.Y(-1.5) - 1.25, page.Y(-1.5) + 1.25, page.Y(-1.5) - 1.25, page.Y(-1.5) + 1.25));
        page.Glyph(MusicGlyph.RestHalf, 220, 4);

        Assert.Equal("0:F4/120 120:G4/120 240:A4/120 360:C5/120 480:B4/360 840:C5/120", page.Notes());
    }

    [Fact]
    public void A_dot_is_of_the_note_just_before_it_though_an_earlier_one_stands_at_its_height()
    {
        // B dotted, A, G dotted, A: the dot of the G on its line stands in the space above, the A's.
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        foreach ((double x, int step, bool dotted) in new[] { (60.0, 4, true), (76, 3, false), (87, 2, true), (103, 3, false) })
        {
            page.Note(x, up: true, [step], tip: 11);
            if (dotted)
            {
                page.Glyph(MusicGlyph.AugmentationDot, x + 7.5, step + 1);
            }
        }

        foreach ((double left, double y) in new[] { (66.0, page.Y(11)), (79, page.Y(9.5)), (106, page.Y(9.5)) })
        {
            double right = left == 66 ? 109 : left + 3;
            page.Page.Quads.Add(new Quad(left, right, y - 1.25, y + 1.25, y - 1.25, y + 1.25));
        }

        page.Quarters(150, 50, [2, 3]);

        Assert.Equal("0:B4/360 360:A4/120 480:G4/360 840:A4/120 960:G4/480 1440:A4/480", page.Notes());
    }

    [Fact]
    public void A_staccato_dot_and_the_dots_of_a_repeat_lengthen_nothing()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(200, 300);
        page.Quarters(60, 15, [5, 1]);
        // Over the second note, at the height of the first.
        page.Glyph(MusicGlyph.AugmentationDot, 77, 5);
        page.Quarters(120, 64, [4, 3]);
        // The repeat's two dots, close after the last note and before the bar line.
        page.Glyph(MusicGlyph.AugmentationDot, 195, 3);
        page.Glyph(MusicGlyph.AugmentationDot, 195, 5);
        page.Whole(220, 4);

        Assert.Equal("0:C5/480 480:F4/480 960:B4/480 1440:A4/480 1920:B4/1920", page.Notes());
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void The_dot_of_a_head_a_dotted_quaver_shares_with_a_crotchet_is_the_quavers(bool dotted)
    {
        // A dotted quaver and a semiquaver up, a crotchet down on the first head; or a quaver and two semiquavers with a dotted crotchet.
        var page = new DrawnPage(right: 340, staves: 2);
        page.BarLine(340);
        page.Beamed(60, 25, dotted ? [4, 5] : [4, 5, 6]);
        page.Page.Vertical.Add(new Stroke(60, page.Y(4), 60, page.Y(-3)));
        page.Glyph(MusicGlyph.AugmentationDot, 68.5, 5);
        page.Page.Quads.Add(new Quad(dotted ? 88 : 91, dotted ? 91 : 116, page.Y(dotted ? 10.5 : 11.5) - 1.25, page.Y(dotted ? 10.5 : 11.5) + 1.25,
            page.Y(dotted ? 10.5 : 11.5) - 1.25, page.Y(dotted ? 10.5 : 11.5) + 1.25));
        page.Quarters(140, 60, [4, 3, 2]);
        page.Quarters(60, 80, [4], staff: 1);
        page.Quarters(140, 60, [4, 3, 2], staff: 1);

        Assert.Contains(dotted ? "0:B4/360 0:B4/480 360:C5/120" : "0:B4/240 0:B4/720 240:C5/120 360:D5/120", page.Notes(), StringComparison.Ordinal);
    }
}