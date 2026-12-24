using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>
/// How long the notes of a drawn page last and which start together: the cases the first PDFs players bought were misread
/// at (#1133), each drawn here on its own.
/// </summary>
public class RhythmReadingTests
{
    [Fact]
    public void A_head_two_voices_share_is_a_note_of_each()
    {
        var page = new DrawnPage(right: 240);
        page.BarLine(240);
        // B4 with a stem up, a quarter, and a stem down, its flag an eighth.
        Stroke down = page.Note(60, up: false, [4]);
        page.Page.Vertical.Add(new Stroke(66, page.Y(11), 66, page.Y(4)));
        page.Page.Glyphs.Add(new PlacedGlyph(MusicGlyph.Flag8thDown, down.X0, down.Y1, 20, down.X0 + 5));
        page.Glyph(MusicGlyph.Rest8th, 85, 0);
        page.Glyph(MusicGlyph.RestQuarter, 110, 4);
        page.Glyph(MusicGlyph.RestHalf, 160, 4);

        Assert.Equal("0:B4/240 0:B4/480", page.Notes());
    }

    [Fact]
    public void Two_heads_of_one_note_side_by_side_are_each_on_their_own_stem()
    {
        // As LilyPond prints a quaver and a dotted crotchet in unison: both stems stand between the heads.
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 25, [2, 4, 6]);
        page.Glyph(MusicGlyph.NoteheadBlack, 66.3, 2);
        page.Page.Vertical.Add(new Stroke(66.9, page.Y(2), 66.9, page.Y(-5)));
        page.Glyph(MusicGlyph.AugmentationDot, 75, 3);
        page.Glyph(MusicGlyph.Rest8th, 140, 4);
        page.Glyph(MusicGlyph.RestHalf, 180, 4);

        Assert.Equal("0:G4/240 0:G4/720 240:B4/240 480:D5/240", page.Notes());
    }

    [Fact]
    public void A_fingering_is_no_tuplet()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 25, [2, 3, 4], beams: 1);
        page.Note(140, up: true, [2]);
        page.Glyph(MusicGlyph.AugmentationDot, 148, 3);
        page.Glyph(MusicGlyph.RestQuarter, 200, 4);
        // Fingers 1 and 3 over the beam: the 1 tells the letters fingers are printed in.
        page.Figure("1", 60, 15);
        page.Figure("3", 86, 15);

        Assert.Equal("0:G4/240 240:A4/240 480:B4/240 720:G4/720", page.Notes());
    }

    [Fact]
    public void A_1_that_is_no_finger_leaves_the_tuplets_of_its_letters_tuplets()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 14, [2, 3, 4, 5, 4], beams: 2);
        page.Figure("5", 90, 15, "Italic");
        page.Quarters(180, 40, [2, 3, 4]);
        // "Tempo 1" over a note, and a page's number far from any.
        page.Page.Text.Add(new PlacedLetter('o', 176, page.Y(15) + (0.35 * 8)));
        page.Figure("1", 182, 15, "Italic");
        page.Figure("1", 45, 40, "Italic");

        Assert.StartsWith("0:G4/96 96:A4/96 192:B4/96 288:C5/96 384:B4/96 480:G4/480", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_voice_may_enter_inside_a_sextuplet_with_no_rest_before_it()
    {
        // The left hand in sextuplets, the melody's quaver on the fourth note of each: its rests are not printed.
        var page = new DrawnPage(right: 500, staves: 2);
        page.BarLine(500);
        for (int beat = 0; beat < 4; beat++)
        {
            double x = 60 + (beat * 105);
            page.Beamed(x, 15, [0, 2, 4, 7, 4, 2], beams: 2, staff: 1);
            page.Figure("6", x + 40, 17, "Italic", staff: 1);
            Stroke stem = page.Note(x + 45, up: true, [2 + beat]);
            page.Page.Glyphs.Add(new PlacedGlyph(MusicGlyph.Flag8thUp, stem.X0, stem.Y0, 20, stem.X0 + 5));
        }

        string notes = $" {page.Notes()} ";
        Assert.All(["240:G4/240", "720:A4/240", "1200:B4/240", "1680:C5/240"], note => Assert.Contains($" {note} ", notes, StringComparison.Ordinal));
    }

    [Fact]
    public void A_triplet_of_two_values_under_one_beam_is_all_of_it()
    {
        // A quaver and four semiquavers, the 3 at the middle of the beam.
        DrawnPage page = DrawnPage.WithRests();
        page.Beamed(60, 14, [2, 3, 4, 5, 4]);
        page.Page.Quads.Add(new Quad(80, 122, page.Y(10.5) - 1.25, page.Y(10.5) + 1.25, page.Y(10.5) - 1.25, page.Y(10.5) + 1.25));
        page.Figure("3", 92, 15, "Italic");

        Assert.Equal("0:G4/160 160:A4/80 240:B4/80 320:C5/80 400:B4/80", page.Notes());
    }

    [Fact]
    public void A_run_on_the_first_beat_against_four_is_timed_on_its_own_though_the_staves_come_out_alike()
    {
        // Seven in the right hand over four semiquavers in the left, crotchets after.
        var page = new DrawnPage(right: 400, staves: 2);
        page.BarLine(400);
        page.Beamed(60, 12, [2, 3, 4, 5, 4, 3, 2], beams: 2);
        page.Figure("7", 98, 15, "Italic");
        page.Beamed(60, 21, [2, 3, 4, 3], beams: 2, staff: 1);
        page.Quarters(160, 70, [2, 3, 4]);
        page.Quarters(160, 70, [2, 3, 4], staff: 1);

        Assert.Empty(page.Read().Doubtful);
        Assert.Contains("120:", page.Notes(), StringComparison.Ordinal);
        Assert.EndsWith("1440:D3/480 1440:B4/480", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void Seven_in_the_time_of_four_last_exactly_a_beat()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 14, [2, 3, 4, 5, 4, 3, 2], beams: 2);
        page.Figure("7", 104, 15, "Italic");
        page.Quarters(180, 40, [2, 3, 4]);

        Assert.Equal("0:G4/68 68:A4/69 137:B4/68 205:C5/69 274:B4/68 342:A4/69 411:G4/69 480:G4/480 960:A4/480 1440:B4/480", page.Notes());
    }

    [Fact]
    public void A_run_printed_small_with_its_number_is_played_in_the_time_the_bar_leaves_it()
    {
        // As in Chopin's waltz op. 69/1: thirteen small quavers in the time of two beats, over two quarters in the bass.
        var page = new DrawnPage(right: 400, staves: 2);
        page.BarLine(400);
        page.Note(60, up: true, [2], MusicGlyph.NoteheadHalf);
        page.Quarters(60, 60, [2, 3], staff: 1);
        page.Beamed(180, 12, [2, 3, 4, 5, 6, 7, 8, 7, 6, 5, 4, 3, 2], size: 0.7);
        page.Figure("13", 250, 17, "Italic");
        page.Quarters(180, 100, [2, 3], staff: 1);

        VectorPageReading read = page.Read();
        Assert.Empty(read.Doubtful);
        string[] notes = page.Notes().Split(' ');
        Assert.Equal(13, notes.Count(note => note.EndsWith("/73", StringComparison.Ordinal) || note.EndsWith("/74", StringComparison.Ordinal)));
        Assert.Equal("1846:G4/74", notes[^1]);
    }

    [Fact]
    public void Small_notes_under_a_beam_with_a_full_sized_one_are_played_in_time()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 25, [2, 3, 4, 5]);
        page.Page.Glyphs.RemoveAll(glyph => glyph.X > 60);
        foreach ((double x, int step) in new[] { (85.0, 3), (110.0, 4), (135.0, 5) })
        {
            // The small head's right edge stands at the stem, as in print.
            page.Glyph(MusicGlyph.NoteheadBlack, x + 1.8, step, size: 0.7);
        }

        page.Quarters(180, 40, [2, 3]);

        Assert.Equal("0:G4/240 240:A4/240 480:B4/240 720:C5/240 960:G4/480 1440:A4/480", page.Notes());
    }

    [Fact]
    public void A_voice_moved_aside_starts_with_the_other_and_the_next_note_of_a_beam_after_it()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        // Two beamed eighths up; a quarter of the lower voice stands between them, a head's width aside of the first.
        page.Beamed(60, 14, [4, 4]);
        page.Note(67, up: false, [3]);
        page.Quarters(130, 40, [2, 3, 4]);

        Assert.Equal("0:A4/480 0:B4/240 240:B4/240 480:G4/480 960:A4/480 1440:B4/480", page.Notes());
    }

    [Fact]
    public void An_inner_voice_set_aside_starts_with_the_two_outer_ones()
    {
        var page = new DrawnPage(right: 340);
        page.BarLine(340);
        page.Note(60, up: true, [9], MusicGlyph.NoteheadHalf);
        page.Note(60, up: false, [0], MusicGlyph.NoteheadHalf);
        page.Note(67.5, up: true, [4]);
        page.Note(140, up: true, [3]);
        page.Glyph(MusicGlyph.RestHalf, 220, 4);

        Assert.Equal("0:E4/960 0:B4/480 0:G5/960 480:A4/480", page.Notes());
    }

    [Fact]
    public void Voices_that_cross_start_together_though_their_heads_are_apart()
    {
        var page = new DrawnPage(right: 340);
        page.BarLine(340);
        page.Note(60, up: true, [2], MusicGlyph.NoteheadHalf);
        page.Note(67.5, up: false, [5]);
        page.Note(140, up: false, [5]);
        page.Glyph(MusicGlyph.RestHalf, 220, 4);

        Assert.Equal("0:G4/960 0:C5/480 480:C5/480", page.Notes());
    }

    [Fact]
    public void Two_voices_in_unison_start_together_and_not_with_the_note_before()
    {
        // As in Chopin's etude op. 25/9: the second beat's note has a stem of each voice, close after the first beat's last.
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 20, [4, 5, 6, 3], up: false, beams: 2);
        page.Beamed(129, 20, [3, 5, 6, 4], up: false, beams: 2);
        page.Glyph(MusicGlyph.NoteheadBlack, 129, 3);
        page.Page.Vertical.Add(new Stroke(135, page.Y(10), 135, page.Y(3)));
        page.Glyph(MusicGlyph.RestHalf, 240, 4);

        Assert.Equal("0:B4/120 120:C5/120 240:D5/120 360:A4/120 480:A4/120 480:A4/480 600:C5/120 720:D5/120 840:B4/120", page.Notes());
    }

    [Fact]
    public void A_beam_is_not_that_of_a_stem_reaching_into_it_from_the_other_staff()
    {
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(300);
        page.Beamed(80, 25, [2, 3], up: false);
        page.Quarters(140, 50, [2, 3, 4]);
        // The bass's first quarter, its stem up to the beam of the treble's eighths, beside the beam's first stem.
        page.Note(80, up: true, [6], staff: 1, tip: 27);
        page.Quarters(140, 50, [2, 3, 4], staff: 1);

        Assert.Contains(" 0:G4/240 ", $" {page.Notes()} ", StringComparison.Ordinal);
        Assert.Contains("0:F3/480", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_grace_note_against_the_bar_line_leaves_the_bar_line_a_bar_line()
    {
        var page = new DrawnPage(right: 300, staves: 2);
        page.BarLine(170, 300);
        page.Whole(60, 2);
        page.Whole(60, 2, staff: 1);
        page.Note(171, up: true, [5], size: 0.6);
        page.Whole(200, 4);
        page.Whole(200, 4, staff: 1);

        Assert.Equal(2, page.Read().Bars);
    }

    [Fact]
    public void A_grace_note_that_reaches_into_a_beam_stays_a_grace_note()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Beamed(60, 25, [2, 3, 2, 3]);
        Stroke stem = page.Note(104, up: true, [6], size: 0.65);
        page.Page.Glyphs.Add(new PlacedGlyph(MusicGlyph.Flag8thUp, stem.X0, stem.Y0, 13, stem.X0 + 3));
        page.Note(180, up: true, [2], MusicGlyph.NoteheadHalf);

        Assert.Empty(page.Read().Doubtful);
        Assert.Single(page.Piece().MusicXml!.GraceNotes);
    }

    [Fact]
    public void A_pickup_of_a_run_is_as_short_as_it_is_printed()
    {
        // One beat of 2/4; twice as slow, the run would fill the bar.
        DrawnPage page = DrawnPage.TwoBars();
        page.Glyph(MusicGlyph.TimeSig2, 50, 6);
        page.Glyph(MusicGlyph.TimeSig4, 50, 2);
        page.Beamed(75, 14, [2, 3, 4, 5, 4], beams: 2);
        page.Figure("5", 105, 15, "Italic");
        page.Note(200, up: true, [4], MusicGlyph.NoteheadHalf);

        Assert.Equal("0:G4/96 96:A4/96 192:B4/96 288:C5/96 384:B4/96 480:B4/960", page.Notes());
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_leap_between_two_beams_with_their_stems_apart_is_one_voice(bool upFirst)
    {
        var page = new DrawnPage(right: 340);
        page.BarLine(340);
        int[] low = [0, 1, 2, 1], high = [9, 8, 7, 9];
        page.Beamed(60, 9.5, upFirst ? low : high, up: upFirst, beams: 2);
        page.Beamed(98, 9.5, upFirst ? high : low, up: !upFirst, beams: 2);
        page.Glyph(MusicGlyph.RestHalf, 220, 4);

        Assert.Equal(["0", "120", "240", "360", "480", "600", "720", "840"], page.Notes().Split(' ').Select(note => note.Split(':')[0]));
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_beam_a_stem_of_the_other_staff_reaches_in_its_middle_is_that_of_its_other_notes(bool upper)
    {
        // Four quavers of one hand; a crotchet of the other on the third or the second, its stem to their beam.
        var page = new DrawnPage(right: 340, staves: 2);
        page.BarLine(340);
        (int own, int other) = upper ? (1, 0) : (0, 1);
        page.Beamed(80, 25, upper ? [6, 5, 4, 5] : [2, 3, 4, 3], up: upper, staff: own);
        page.Note(upper ? 105 : 130, up: !upper, [upper ? 2 : 6], staff: other, tip: upper ? -20 : 28);
        if (upper)
        {
            page.Glyph(MusicGlyph.Rest8th, 80, 4);
            page.Glyph(MusicGlyph.Rest8th, 155, 4);
        }
        else
        {
            page.Note(80, up: true, [4], staff: other);
        }

        page.Note(200, up: true, [4], MusicGlyph.NoteheadHalf);
        page.Note(200, up: true, [4], MusicGlyph.NoteheadHalf, staff: 1);

        Assert.Contains(upper ? "240:E3/240 240:G4/480" : "480:F3/480 480:B4/240", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_sextuplet_with_no_number_after_one_with_it_is_a_sextuplet_too()
    {
        var page = new DrawnPage(right: 400, staves: 2);
        page.BarLine(400);
        page.Beamed(60, 14, [2, 3, 4, 5, 4, 3], beams: 2);
        page.Figure("6", 98, 15, "Italic");
        page.Beamed(150, 14, [2, 3, 4, 5, 4, 3], beams: 2);
        page.Note(260, up: true, [4], MusicGlyph.NoteheadHalf);
        page.Note(60, up: true, [2], MusicGlyph.NoteheadHalf, staff: 1);
        page.Note(260, up: true, [2], MusicGlyph.NoteheadHalf, staff: 1);

        Assert.Contains("480:G4/80 560:A4/80", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_run_timed_in_half_its_usual_time_beside_a_group_that_may_have_lost_its_number_is_a_guess()
    {
        // A sextuplet with its 6, then one without, a rest and five notes; a minim after them.
        var page = new DrawnPage(right: 400, staves: 2);
        page.BarLine(400);
        page.Beamed(60, 14, [2, 3, 4, 5, 4, 3], beams: 2);
        page.Figure("6", 98, 15, "Italic");
        page.Glyph(MusicGlyph.Rest16th, 150, 4);
        page.Beamed(164, 14, [3, 4, 5, 4, 3], beams: 2);
        page.Note(260, up: true, [4], MusicGlyph.NoteheadHalf);
        page.Note(60, up: true, [2], MusicGlyph.NoteheadHalf, staff: 1);
        page.Note(260, up: true, [2], MusicGlyph.NoteheadHalf, staff: 1);

        Assert.Equal([1], page.Read().Doubtful);
    }

    [Fact]
    public void A_short_bar_is_not_filled_by_a_run_played_twice_as_slow()
    {
        // Three beats where the meter asks for four, a whole bar's rest under them.
        var page = new DrawnPage(right: 700, staves: 2);
        page.BarLine(130, 200, 270, 400, 470, 540, 610, 700);
        foreach (double x in new[] { 60.0, 140, 210, 410, 480, 550, 620 })
        {
            page.Whole(x, 4);
            page.Whole(x, 4, staff: 1);
        }

        page.Beamed(275, 12, [2, 3, 4, 5, 4], beams: 2);
        page.Figure("5", 301, 15, "Italic");
        page.Quarters(345, 25, [2, 3]);
        page.Glyph(MusicGlyph.RestWhole, 330, 5, staff: 1);

        Assert.Equal([4], page.Read().Doubtful);
        Assert.Contains("5760:G4/96 5856:A4/96", page.Notes(), StringComparison.Ordinal);
    }

    [Fact]
    public void A_run_never_lasts_into_the_next_notes_of_its_voice()
    {
        // Thirteen quavers in the time of a minim, then two crotchets; at their usual pace the run would fill the bar.
        var page = new DrawnPage(right: 460, staves: 2);
        page.BarLine(460);
        page.Beamed(60, 14, [2, 3, 4, 5, 6, 5, 4, 5, 6, 5, 4, 3, 2]);
        page.Figure("13", 145, 17, "Italic");
        page.Quarters(270, 90, [2, 3]);
        page.Quarters(60, 100, [2, 3], staff: 1);
        page.Quarters(270, 90, [2, 3], staff: 1);

        Assert.Equal("886:G4/74", page.Notes().Split(' ')[14]);
        Assert.Empty(page.Read().Doubtful);
    }
}