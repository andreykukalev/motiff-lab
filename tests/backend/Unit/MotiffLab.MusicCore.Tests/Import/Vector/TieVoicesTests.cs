using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>Ties and slurs told by the notes and voices they run over, each case drawn on its own (#1133).</summary>
public class TieVoicesTests
{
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

    [Theory]
    [InlineData(8, 1)]
    [InlineData(4, 0)]
    public void A_whole_note_is_held_over_the_other_voice_though_it_has_no_stem(int step, int lowest)
    {
        // The second page's lower voice comes up to the note held.
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 60.0, 190 })
        {
            page.Whole(x, step);
            for (int beat = 0; beat < 4; beat++)
            {
                page.Note(x + (beat * 25), up: false, [lowest + (beat == 2 ? 4 : 2 * (beat % 2))]);
            }
        }

        page.Curve(64, 192, step + 1.5);

        Assert.Contains(step == 8 ? "0:F5/3840" : "0:B4/3840", page.Notes(), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData(63)]
    [InlineData(67)]
    public void A_head_two_voices_share_is_held_by_the_one_that_holds_it(double from)
    {
        // Quavers F C F C, the F of each pair a crotchet's too, its stem down.
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 60.0, 88 })
        {
            page.Beamed(x, 14, [1, 5]);
            page.Page.Vertical.Add(new Stroke(x, page.Y(1), x, page.Y(-6)));
        }

        page.Curve(from, 151 - from, -0.5);
        page.Glyph(MusicGlyph.RestHalf, 130, 4);
        page.Whole(200, 4);

        Assert.Contains("0:F4/960", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_curve_from_a_beam_over_its_next_note_and_a_bar_line_is_a_slur()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Quarters(60, 22, [1, 1, 1]);
        page.Beamed(126, 20, [1, 2]);
        page.Whole(200, 1);
        page.Curve(133, 199, -0.5);

        Assert.Equal("0:F4/480 480:F4/480 960:F4/480 1440:F4/240 1680:G4/240 1920:F4/1920", page.Notes());
    }

    [Fact]
    public void The_notes_of_an_arpeggio_that_are_tied_over_a_bar_line_sound_under_those_that_are_not()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.RestHalf, 60, 4);
        page.Glyph(MusicGlyph.RestQuarter, 90, 4);
        page.Beamed(110, 14, [5, 6, 4, 3], up: false, beams: 2);
        page.Whole(200, 3);
        page.Whole(200, 6);
        page.Curve(131, 199, 8);
        page.Curve(159, 199, 1.5);

        Assert.Equal("1440:C5/120 1560:D5/2280 1680:B4/120 1800:A4/2040", page.Notes());
    }

    [Fact]
    public void A_curve_over_the_only_voices_notes_and_a_system_break_is_a_slur()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Whole(80, 4);
        page.Glyph(MusicGlyph.AccidentalSharp, 176, 1);
        page.Quarters(185, 28, [1, 2, 3, 2]);
        page.Curve(192, 299, -0.5);
        page.System();
        page.BarLine(170, 300);
        page.Curve(45, 79, -0.5);
        page.Whole(80, 1);
        page.Whole(200, 4);

        Assert.Equal("0:B4/1920 1920:F♯4/480 2400:G4/480 2880:A4/480 3360:G4/480 3840:F4/1920 5760:B4/1920", page.Notes());
    }

    [Theory]
    [InlineData(78)]
    [InlineData(80)]
    public void A_tie_of_the_other_voice_into_the_same_chord_makes_no_tie_of_a_slur(double from)
    {
        // C D C slurred above, two quavers and a minim; the lower voice's quaver tied to its minim, both on F.
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.RestQuarter, 55, 8);
        page.Beamed(75, 18, [5, 6]);
        page.Note(120, up: true, [5], MusicGlyph.NoteheadHalf);
        page.Note(55, up: false, [1]);
        page.Glyph(MusicGlyph.AugmentationDot, 62.5, 1);
        Stroke stem = page.Note(93, up: false, [1]);
        page.Page.Glyphs.Add(new PlacedGlyph(MusicGlyph.Flag8thDown, stem.X0, stem.Y1, 20, stem.X0 + 5));
        page.Note(120, up: false, [1], MusicGlyph.NoteheadHalf);
        page.Curve(from, 123, 7.5);
        page.Curve(100, 119, -0.5);
        page.Whole(200, 4);

        Assert.Equal("0:F4/720 480:C5/240 720:F4/1200 720:D5/240 960:C5/960 1920:B4/1920", page.Notes());
    }

    [Fact]
    public void A_tie_in_the_chord_before_makes_no_tie_of_a_slur_over_two_crotchets()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [5]);
        page.Note(85, up: true, [6]);
        page.Note(110, up: true, [1, 7]);
        page.Note(135, up: true, [1, 5]);
        page.Curve(67, 138, 7);
        page.Curve(117, 134, -0.5);
        page.Whole(200, 4);

        Assert.Equal("0:C5/480 480:D5/480 960:F4/960 960:E5/480 1440:C5/480 1920:B4/1920", page.Notes());
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_bass_note_is_held_under_chords_that_enter_after_it(bool rest)
    {
        // The left hand: dotted minims in 3/4 with nothing over the first beat, or whole notes in 4/4 with its rest printed.
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(170, 300);
        int beats = rest ? 4 : 3;
        foreach (int staff in new[] { 0, 1 })
        {
            page.Glyph(rest ? MusicGlyph.TimeSig4 : MusicGlyph.TimeSig3, 48, 6, staff);
            page.Glyph(MusicGlyph.TimeSig4, 48, 2, staff);
        }

        foreach (double x in new[] { 65.0, 185 })
        {
            page.Quarters(x, 25, [.. Enumerable.Repeat(3, beats)]);
            for (int beat = 1; beat < beats; beat++)
            {
                page.Note(x + (beat * 25), up: true, [3, 5], staff: 1);
            }

            if (rest)
            {
                page.Whole(x, -1, staff: 1);
                page.Glyph(MusicGlyph.RestQuarter, x, 6, staff: 1);
            }
            else
            {
                page.Note(x, up: false, [-1], MusicGlyph.NoteheadHalf, staff: 1);
                page.Glyph(MusicGlyph.AugmentationDot, x + 8, -1, staff: 1);
            }
        }

        page.Curve(rest ? 72 : 76, 184, -2.5, staff: 1);

        Assert.Contains(rest ? "0:F2/3840" : "0:F2/2880", page.Notes(), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData(68, 88, "0:E5/480 480:A4/480 480:E5/480", true)]
    [InlineData(67, 84, "0:E5/960 480:A4/480", false)]
    public void A_curve_from_beside_a_stem_to_the_middle_of_a_head_is_a_slur_to_doubt(double from, double to, string notes, bool doubtful)
    {
        // Two chords with E on top of both, the first with its stem up.
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [0, 7]);
        page.Note(85, up: false, [3, 7]);
        page.Note(120, up: true, [4], MusicGlyph.NoteheadHalf);
        page.Whole(200, 4);
        page.Curve(from, to, 8.5);

        Assert.Equal($"0:E4/480 {notes} 960:B4/960 1920:B4/1920", page.Notes());
        Assert.Equal(doubtful ? [1] : [], page.Read().Doubtful);
    }

    [Fact]
    public void A_bass_note_is_held_under_quavers_that_enter_after_it_though_quavers_come_before_it()
    {
        // The left hand: four quavers, a minim tied over the bar line, two quavers over its second beat with no rest before them.
        var page = new DrawnPage(right: 340, staves: 2);
        page.BarLine(200, 340);
        page.Quarters(60, 34, [3, 3, 3, 3]);
        page.Whole(215, 3);
        page.Beamed(60, 17, [0, 1, 2, 1], staff: 1);
        page.Note(128, up: false, [-1], MusicGlyph.NoteheadHalf, staff: 1);
        page.Beamed(162, 17, [4, 5], staff: 1);
        page.Whole(215, -1, staff: 1);
        page.Curve(135, 214, -2.5, staff: 1);

        Assert.Contains("960:F2/2880", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_curve_over_a_neighbour_note_in_a_triplet_of_crotchets_is_a_slur()
    {
        DrawnPage page = DrawnPage.TwoBars();
        foreach (double x in new[] { 60.0, 115 })
        {
            page.Quarters(x, 16, [5, 6, 5]);
            page.Page.Horizontal.AddRange([new Stroke(x, page.Y(16), x + 14, page.Y(16)), new Stroke(x + 24, page.Y(16), x + 38, page.Y(16))]);
            page.Page.Vertical.AddRange([new Stroke(x, page.Y(16), x, page.Y(16) + 4), new Stroke(x + 38, page.Y(16), x + 38, page.Y(16) + 4)]);
            page.Page.Numbers.Add(new PlacedNumber(3, x + 17, x + 21, page.Y(16) + (0.35 * 8), 8, "Italic"));
        }

        page.Curve(64, 95, 3.5);
        page.Whole(200, 4);

        Assert.StartsWith("0:C5/320 320:D5/320 640:C5/320 960:C5/320", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void Three_quavers_in_12_8_are_no_triplet_when_a_staffs_voices_are_told()
    {
        // The left hand: three beats of quavers, a dotted crotchet tied over the bar line, two quavers entering after it.
        var page = new DrawnPage(right: 480, staves: 2);
        page.BarLine(330, 480);
        foreach (int staff in new[] { 0, 1 })
        {
            page.Glyph(MusicGlyph.TimeSig1, 46, 6, staff);
            page.Glyph(MusicGlyph.TimeSig2, 51, 6, staff);
            page.Glyph(MusicGlyph.TimeSig8, 48, 2, staff);
        }

        for (int beat = 0; beat < 4; beat++)
        {
            page.Beamed(70 + (beat * 60), 20, [3, 4, 5]);
        }

        for (int beat = 0; beat < 3; beat++)
        {
            page.Beamed(70 + (beat * 60), 20, [0, 1, 2], staff: 1);
        }

        page.Note(250, up: false, [-1], staff: 1);
        page.Glyph(MusicGlyph.AugmentationDot, 258, -1, staff: 1);
        page.Beamed(270, 20, [4, 5], staff: 1);
        foreach (int staff in new[] { 0, 1 })
        {
            page.Whole(350, staff == 0 ? 3 : -1, staff);
            page.Glyph(MusicGlyph.AugmentationDot, 358, staff == 0 ? 3 : -1, staff);
        }

        page.Curve(261, 349, -2.5, staff: 1);

        Assert.Contains("2160:F2/3600", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_curve_that_starts_after_a_chords_dot_and_ends_over_the_middle_of_a_head_is_a_tie()
    {
        DrawnPage page = DrawnPage.TwoBars();
        page.Note(60, up: true, [0, 7], MusicGlyph.NoteheadHalf);
        page.Glyph(MusicGlyph.AugmentationDot, 68, 1);
        page.Glyph(MusicGlyph.AugmentationDot, 68, 7);
        page.Note(130, up: false, [3, 7]);
        page.Whole(200, 4);
        page.Curve(71, 133, 8.5);

        Assert.Equal("0:E4/1440 0:E5/1920 1440:A4/480 1920:B4/1920", page.Notes());
        Assert.Empty(page.Read().Doubtful);
    }

    [Fact]
    public void A_run_in_half_its_usual_time_does_not_make_a_staff_two_voices()
    {
        var page = new DrawnPage(right: 460, staves: 2);
        page.BarLine(460);
        page.Note(60, up: true, [5]);
        page.Beamed(105, 40, [6, 5]);
        page.Beamed(195, 14, [2, 3, 4, 5, 6, 5, 4, 5, 6, 5, 4, 3, 2]);
        page.Figure("13", 280, 17, "Italic");
        page.Quarters(60, 45, [2, 3], staff: 1);
        page.Quarters(195, 100, [2, 3], staff: 1);
        page.Curve(65, 147, 3.5);

        Assert.Contains("720:C5/240", page.Notes(), StringComparison.Ordinal);
    }
}