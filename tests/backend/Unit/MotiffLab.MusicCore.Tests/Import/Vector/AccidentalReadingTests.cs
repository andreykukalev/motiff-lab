using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>Accidentals older engraving prints side by side, on a drawn page (#1405).</summary>
public class AccidentalReadingTests
{
    [Fact]
    public void A_natural_before_a_sharp_cancels_a_double_sharp_and_is_no_notes()
    {
        DrawnPage page = DrawnPage.WithRests();
        page.Glyph(MusicGlyph.AccidentalDoubleSharp, 72, 1);
        page.Beamed(80, 45, [1, 1]);
        page.Glyph(MusicGlyph.AccidentalNatural, 112, 1);
        page.Glyph(MusicGlyph.AccidentalSharp, 117, 1);

        Assert.Empty(page.Read().Doubtful);
        Assert.Equal("0:G4/240 240:F♯4/240", page.Notes());
    }
}