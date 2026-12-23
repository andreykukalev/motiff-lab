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
    public void A_grace_note_read_from_print_is_no_reason_to_doubt_the_bar()
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(300);
        page.Note(52, up: true, [5], size: 0.6);
        page.Quarters(80, 45, [4, 3, 2, 1]);

        ScanCheck check = ScanCheck.Of(page.Piece());

        Assert.NotEmpty(page.Piece().MusicXml!.GraceNotes);
        Assert.Empty(check.Flagged);
    }
}