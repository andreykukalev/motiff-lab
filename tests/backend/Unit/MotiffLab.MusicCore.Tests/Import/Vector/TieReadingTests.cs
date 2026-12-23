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
    public void A_curve_over_the_same_note_struck_again_or_along_a_beam_is_a_slur()
    {
        DrawnPage page = DrawnPage.TwoBars();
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

    [Theory]
    [InlineData(63)]
    [InlineData(66)]
    public void A_curve_over_a_neighbour_note_and_back_is_a_slur(double from)
    {
        // C D C under one slur; from past the middle of the head, only the one voice tells it is no tie.
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: false, [5]);
        page.Note(85, up: false, [6]);
        page.Note(110, up: false, [5]);
        page.Glyph(MusicGlyph.RestQuarter, 140, 4);
        page.Curve(from, 113, 6.5);
        page.Whole(200, 4);

        Assert.Equal("0:C5/480 480:D5/480 960:C5/480 1920:B4/1920", page.Notes());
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

    [Fact]
    public void Whole_notes_a_second_apart_are_both_tied()
    {
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 80.0, 200 })
        {
            page.Whole(x, 1);
            page.Whole(x + 5.7, 2);
        }

        page.Curve(87, 199, 0);
        page.Curve(92.7, 204.7, 3);

        Assert.Equal("0:F4/3840 0:G4/3840", page.Notes());
    }

    [Theory]
    [InlineData(6)]
    [InlineData(7.5)]
    public void A_note_is_held_over_a_voice_set_aside_from_it(double aside)
    {
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 60.0, 190 })
        {
            page.Note(x, up: true, [5], MusicGlyph.NoteheadHalf);
            page.Beamed(x + aside, 20, [4, 3, 2, 3], up: false);
        }

        page.Curve(67, 189, 7);

        Assert.Contains("0:C5/1920", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_curve_from_the_middle_of_a_head_over_the_other_voice_only_is_a_tie_to_doubt()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [7], MusicGlyph.NoteheadHalf);
        page.Note(110, up: true, [7], MusicGlyph.NoteheadHalf);
        foreach (double x in new[] { 60.0, 85, 110, 135 })
        {
            page.Note(x, up: false, [0]);
        }

        page.Curve(63, 113, 9);
        page.Whole(200, 4);

        Assert.Contains("0:E5/1920", page.Notes(), StringComparison.Ordinal);
        Assert.Equal([1], page.Read().Doubtful);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void The_notes_of_an_arpeggio_are_held_into_its_chord(bool beamed)
    {
        DrawnPage page = DrawnPage.TwoBars();
        if (beamed)
        {
            page.Beamed(60, 25, [0, 2, 4]);
            page.Figure("3", 85, 14);
        }
        else
        {
            page.Quarters(60, 25, [0, 2, 4]);
        }

        page.Note(135, up: true, [0, 2, 4]);
        page.Curve(67, 134, -2);
        page.Curve(92, 134, 1);
        page.Curve(117, 134, 5);
        page.Whole(200, 4);

        Assert.DoesNotContain(beamed ? "480:E4" : "1440:E4", page.Notes(), StringComparison.Ordinal);
        Assert.DoesNotContain(beamed ? "480:G4" : "1440:G4", page.Notes(), StringComparison.Ordinal);
        Assert.StartsWith(beamed ? "0:E4/960" : "0:E4/1920 480:G4/1440 960:B4/960", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_tie_may_run_over_the_same_note_of_the_other_voice()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [6], MusicGlyph.NoteheadHalf);
        page.Note(110, up: true, [4], MusicGlyph.NoteheadHalf);
        page.Note(60, up: false, [1], MusicGlyph.NoteheadHalf);
        page.Note(110, up: false, [1]);
        page.Note(140, up: false, [4]);
        page.Whole(200, 4);
        page.Curve(117, 199, 5.5);

        Assert.Contains("960:B4/2880", page.Notes(), StringComparison.Ordinal);
    }
}