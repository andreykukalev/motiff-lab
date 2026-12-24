using System.Text;

using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>Ties told from slurs on a drawn page, each case the PDFs read were misread at (#1133) drawn on its own.</summary>
public class TieReadingTests
{
    [Fact]
    public void A_curve_to_the_same_step_with_another_sign_is_a_slur()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 5);
        page.Glyph(MusicGlyph.AccidentalFlat, 190, 5);
        page.Whole(200, 5);
        page.Curve(88, 198, 4);

        Assert.Equal("0:C5/1920 1920:B4/1920", page.Notes());
        Assert.DoesNotContain("<tie", Encoding.UTF8.GetString(page.Read().MusicXml!), StringComparison.Ordinal);
    }

    [Fact]
    public void A_chords_ties_join_each_note_to_its_own_however_often_each_is_drawn()
    {
        DrawnPage page = DrawnPage.TwoBars();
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
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: false, [2, 4], MusicGlyph.NoteheadHalf);
        page.Note(120, up: false, [2, 4], MusicGlyph.NoteheadHalf);
        page.Curve(63, 123, 5, rise: 1.2);
        page.Whole(200, 4);

        Assert.Equal("0:G4/960 0:B4/960 960:G4/960 960:B4/960 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void A_chords_outer_ties_that_start_over_its_heads_are_ties()
    {
        // An octave, as LilyPond ties it: each tie starts over its head, a little past the middle, and bows little.
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [0, 7], MusicGlyph.NoteheadHalf);
        page.Note(120, up: true, [0, 7], MusicGlyph.NoteheadHalf);
        page.Curve(64, 123, -2);
        page.Curve(64, 123, 9);
        page.Whole(200, 4);

        Assert.Equal("0:E4/1920 0:E5/1920 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void A_low_curve_from_the_middle_of_a_chords_head_is_a_slur()
    {
        // C E G to C F A: LilyPond's short slur bows no higher than a tie, but starts at the middle of the head.
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [-2, 0, 2], MusicGlyph.NoteheadHalf);
        page.Note(120, up: true, [-2, 1, 3], MusicGlyph.NoteheadHalf);
        page.Curve(63, 123, -4);
        page.Whole(200, 4);

        Assert.Equal("0:C4/960 0:E4/960 0:G4/960 960:C4/960 960:F4/960 960:A4/960 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void Every_note_of_a_chord_with_a_second_is_tied_along_its_beam()
    {
        // F and G side by side: the G stands on the stem's other side, right of the chord's edge.
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 60.0, 90 })
        {
            page.Note(x, up: true, [1], tip: 9);
            page.Glyph(MusicGlyph.NoteheadBlack, x + 6, 2);
        }

        page.Page.Quads.Add(new Quad(66, 96, page.Y(9) - 1.25, page.Y(9) + 1.25, page.Y(9) - 1.25, page.Y(9) + 1.25));
        page.Curve(67, 89, 0);
        page.Curve(73, 95, 3);
        page.Glyph(MusicGlyph.RestQuarter, 115, 4);
        page.Glyph(MusicGlyph.RestHalf, 140, 4);
        page.Whole(200, 4);

        Assert.Equal("0:F4/480 0:G4/480 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void A_tie_between_notes_close_together_is_short_and_still_a_tie()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [1, 3], MusicGlyph.NoteheadHalf);
        page.Note(71, up: true, [1, 3], MusicGlyph.NoteheadHalf);
        page.Curve(67, 70, 0);
        page.Curve(67, 70, 4);
        page.Whole(200, 4);

        Assert.Equal("0:F4/1920 0:A4/1920 1920:B4/1920", page.Notes());
    }

    [Theory]
    [InlineData(5.7)]
    [InlineData(7)]
    public void Whole_notes_a_second_apart_are_both_tied(double aside)
    {
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 80.0, 200 })
        {
            page.Whole(x, 1);
            page.Whole(x + aside, 2);
        }

        page.Curve(87, 199, 0);
        page.Curve(87 + aside, 199 + aside, 3);

        Assert.Equal("0:F4/3840 0:G4/3840", page.Notes());
    }

    [Theory]
    [InlineData(63, 0.6)]
    [InlineData(64, 1.0)]
    public void Both_ties_of_a_third_are_ties_though_each_bows_or_starts_as_a_slur_does(double from, double rise)
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.AccidentalSharp, 110, 1);
        page.Note(120, up: true, [1, 3], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.RestHalf, 60, 4);
        page.Note(190, up: true, [1, 3], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.RestHalf, 250, 4);
        page.Curve(from + 60, 253 - from, -0.6, rise: rise);
        page.Curve(from + 60, 253 - from, 4.6, rise: rise);

        Assert.Equal("960:F♯4/1920 960:A4/1920", page.Notes());
    }

    [Fact]
    public void One_curve_past_the_middle_that_bows_high_over_two_chords_is_a_slur_to_doubt()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: false, [2, 4], MusicGlyph.NoteheadHalf);
        page.Note(120, up: false, [2, 4], MusicGlyph.NoteheadHalf);
        page.Curve(64, 122, 5, rise: 1);
        page.Whole(200, 4);

        Assert.Equal("0:G4/960 0:B4/960 960:G4/960 960:B4/960 1920:B4/1920", page.Notes());
        Assert.Equal([1], page.Read().Doubtful);
    }

    [Fact]
    public void A_curve_told_a_slur_by_the_next_notes_sign_leaves_no_doubt()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [1], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.AccidentalSharp, 112, 1);
        page.Note(120, up: true, [1], MusicGlyph.NoteheadHalf);
        page.Curve(63, 123, -0.5);
        page.Whole(200, 4);

        Assert.Equal("0:F4/960 960:F♯4/960 1920:B4/1920", page.Notes());
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_slur_over_two_chords_with_a_tie_between_them_leaves_a_doubt()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [0, 5], MusicGlyph.NoteheadHalf);
        page.Note(120, up: true, [0, 5], MusicGlyph.NoteheadHalf);
        page.Curve(67, 119, -1.5);
        page.Curve(64, 122, 6.5, rise: 1);
        page.Whole(200, 4);

        Assert.Equal([1], page.Read().Doubtful);
    }

    [Theory]
    [InlineData(63.7, 122.3, new[] { 1 })]
    [InlineData(63.5, 122.4, new int[0])]
    public void A_tie_that_stands_as_the_pages_slurs_do_leaves_a_doubt(double left, double right, int[] doubtful)
    {
        // The slur from B to D starts and ends a little inside the middles of its heads; so may the curve from F to F.
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [1], MusicGlyph.NoteheadHalf);
        page.Note(120, up: true, [1], MusicGlyph.NoteheadHalf);
        page.Curve(left, right, -0.5);
        page.Note(190, up: false, [4], MusicGlyph.NoteheadHalf);
        page.Note(250, up: false, [6], MusicGlyph.NoteheadHalf);
        page.Curve(193.7, 252.3, 7);

        Assert.Equal("0:F4/1920 1920:B4/960 2880:D5/960", page.Notes());
        Assert.Equal(doubtful, page.Read().Doubtful);
    }

    [Fact]
    public void A_tie_that_stands_as_the_pages_other_ties_do_leaves_no_doubt()
    {
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 60.0, 190 })
        {
            page.Note(x, up: true, [1], MusicGlyph.NoteheadHalf);
            page.Note(x + 50, up: true, [1], MusicGlyph.NoteheadHalf);
            page.Curve(x + 3.7, x + 52.3, -0.5);
        }

        Assert.Equal("0:F4/1920 1920:F4/1920", page.Notes());
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_tie_that_stands_as_the_ties_of_a_chord_with_a_second_do_leaves_no_doubt()
    {
        // F and G side by side, both ties starting in line past the G: the F's own head is far from its tie, and its tie is no slur from G to F.
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [1], MusicGlyph.NoteheadHalf);
        page.Note(120, up: true, [1], MusicGlyph.NoteheadHalf);
        page.Curve(67, 119, -0.5);
        foreach (double x in new[] { 190.0, 250 })
        {
            page.Note(x, up: true, [1], MusicGlyph.NoteheadHalf);
            page.Glyph(MusicGlyph.NoteheadHalf, x + 6, 2);
        }

        page.Curve(203, 249, 0);
        page.Curve(203, 255, 3);

        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_tie_between_half_notes_that_stands_as_a_slur_between_crotchets_does_leaves_a_doubt()
    {
        // Both start 0.7 past the head's right edge and end 4 past its left one; a half note's head is wider than a crotchet's.
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 60.0, 120 })
        {
            page.Note(x, up: true, [1], MusicGlyph.NoteheadHalf);
            Widen(page, 6.4);
            page.Page.Vertical[^1] = page.Page.Vertical[^1] with { X0 = x + 6.4, X1 = x + 6.4 };
        }

        page.Curve(67.1, 124, -0.5);
        page.Quarters(190, 27, [1, 2, 4, 4]);
        page.Curve(196.7, 221, -0.5);

        Assert.StartsWith("0:F4/1920 1920:F4/480", page.Notes());
        Assert.Equal([1], page.Read().Doubtful);
    }
    [Fact]
    public void A_tie_between_whole_notes_beside_a_slur_from_middle_to_middle_leaves_no_doubt()
    {
        // As MuseScore draws them in Bravura: the tie from 0.65 to 0.35 of the whole notes' heads, as far from their edges
        // as the slur from the middle to the middle of the crotchets' is from theirs.
        var page = new DrawnPage(right: 430);
        page.BarLine(170, 300, 430);
        page.Whole(60, 1);
        Widen(page, 8.6);
        page.Whole(190, 1);
        Widen(page, 8.6);
        page.Curve(60 + (0.65 * 8.6), 190 + (0.35 * 8.6), -0.5);
        page.Quarters(320, 25, [1, 2, 3, 3]);
        page.Curve(323, 348, -0.5);

        Assert.StartsWith("0:F4/3840", page.Notes());
        Assert.Empty(page.Read().Doubtful);
    }

    /// <summary>Gives the head drawn last another width.</summary>
    private static void Widen(DrawnPage page, double width) =>
        page.Page.Glyphs[^1] = page.Page.Glyphs[^1] with { Right = page.Page.Glyphs[^1].X + width };
}