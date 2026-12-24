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
}