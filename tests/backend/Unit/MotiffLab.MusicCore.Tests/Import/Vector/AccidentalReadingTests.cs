using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>Accidentals older engraving prints side by side, on a drawn page (#1405).</summary>
public class AccidentalReadingTests
{
    [Theory]
    [InlineData("AccidentalDoubleSharp", "AccidentalSharp", "0:G4/240 240:F♯4/240")]
    [InlineData("AccidentalDoubleFlat", "AccidentalFlat", "0:D♯4/240 240:E4/240")]
    public void A_natural_before_a_sharp_or_a_flat_cancels_a_double_one_and_is_no_notes(string twice, string once, string notes)
    {
        DrawnPage page = DrawnPage.WithRests();
        page.Glyph(Enum.Parse<MusicGlyph>(twice), 72, 1);
        page.Beamed(80, 45, [1, 1]);
        page.Glyph(MusicGlyph.AccidentalNatural, 112, 1);
        page.Glyph(Enum.Parse<MusicGlyph>(once), 117, 1);

        Assert.Empty(page.Read().Doubtful);
        Assert.Equal(notes, page.Notes());
    }

    [Fact]
    public void A_cancelling_natural_is_not_given_to_the_next_note_at_its_height()
    {
        DrawnPage page = DrawnPage.WithRests();
        page.Glyph(MusicGlyph.AccidentalNatural, 67, 1);
        page.Glyph(MusicGlyph.AccidentalSharp, 72, 1);
        page.Beamed(80, 14, [1, 1]);

        Assert.Empty(page.Read().Doubtful);
        Assert.Equal("0:F♯4/240 240:F♯4/240", page.Notes());
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void A_natural_and_a_sharp_before_two_notes_struck_together_are_one_each(bool chord)
    {
        DrawnPage page = DrawnPage.WithRests();
        page.Glyph(MusicGlyph.AccidentalNatural, 68, 1);
        page.Glyph(MusicGlyph.AccidentalSharp, 73, 1);
        page.Note(80, up: true, [1]);
        if (chord)
        {
            page.Glyph(MusicGlyph.NoteheadBlack, 86, 1);
        }
        else
        {
            page.Note(87, up: false, [1]);
        }

        Assert.Equal("0:F4/480 0:F♯4/480", page.Notes());
    }

    [Theory]
    [InlineData("accidentals.2", "AccidentalSharp")]
    [InlineData("accidentals.M2", "AccidentalFlat")]
    [InlineData("accidentals.0", "AccidentalNatural")]
    [InlineData("accidentals.4", "AccidentalDoubleSharp")]
    [InlineData("accidentals.M4", "AccidentalDoubleFlat")]
    public void An_old_lilyponds_accidental_is_known_by_its_quarter_tones(string name, string glyph) =>
        Assert.Equal(glyph, MusicFonts.ByEmmentalerName(name).ToString());
}