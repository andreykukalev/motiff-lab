using MotiffLab.MusicCore.Import.Vector;

using UglyToad.PdfPig.Content;
using UglyToad.PdfPig.Core;
using UglyToad.PdfPig.Graphics.Colors;
using UglyToad.PdfPig.PdfFonts;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>
/// The legacy music fonts of Sibelius and Finale (Opus, Petrucci and their family): their characters in Maestro's layout,
/// also at the symbol font's 0xF0xx codes, only the dots of their fonts of special symbols, the right edge of the glyph
/// drawn rather than of its advance, and a tie that starts after a dotted note's dot. Synthetic glyphs, as the reader's own
/// page holds them.
/// </summary>
public class LegacyFontsTests
{
    private static readonly VectorStaff s_staff = new([100, 104, 108, 112, 116], 40, 300);

    [Fact]
    public void A_legacy_font_is_read_by_its_characters_and_by_its_symbol_codes()
    {
        Assert.Equal(MusicGlyph.NoteheadBlack, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 0xCF));
        Assert.Equal(MusicGlyph.NoteheadBlack, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 0xF0CF));
        Assert.Equal(MusicGlyph.NoteheadHalf, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 0xF0FA));
        Assert.Equal(MusicGlyph.ClefF, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 0xF03F));
        Assert.Equal(MusicGlyph.AugmentationDot, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 0x2122));
        // The symbol codes are a legacy font's only: a SMuFL font's character there is no notehead.
        Assert.Equal(MusicGlyph.Other, MusicFonts.ByCodePoint(MusicFonts.Family.Smufl, 0xF0CF));
    }

    [Fact]
    public void A_legacy_font_of_special_symbols_gives_only_its_dots()
    {
        Assert.Equal(MusicGlyph.AugmentationDot, MusicFonts.ByCodePoint(MusicFonts.Family.LegacySpecial, 0x2122));
        Assert.Equal(MusicGlyph.AugmentationDot, MusicFonts.ByCodePoint(MusicFonts.Family.LegacySpecial, 0xF02E));
        // Its characters where Maestro's layout has a notehead, a clef, a meter or an accidental are not those.
        Assert.All([0xCF, 0xF0CF, '&', '?', '4', 'C', 'b', '#'], code => Assert.Equal(MusicGlyph.Other, MusicFonts.ByCodePoint(MusicFonts.Family.LegacySpecial, code)));
    }

    [Fact]
    public void A_legacy_font_printed_on_a_mac_is_read_by_mac_romans_letters()
    {
        Assert.Equal(MusicGlyph.NoteheadBlack, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 'œ', macRoman: true));
        Assert.Equal(MusicGlyph.NoteheadHalf, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, '˙', macRoman: true));
        Assert.Equal(MusicGlyph.RestQuarter, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 'Œ', macRoman: true));
        // Latin-1 has this letter too, so only the font's other letters tell which it is.
        Assert.Equal(MusicGlyph.RestHalf, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 'Ó', macRoman: true));
        Assert.Equal(MusicGlyph.Other, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 'Ó'));
        // Mac Roman's own letter at another code, not Latin-1's at the notehead's, the rest's or the dot's.
        Assert.All(['Ï', 'Î', '¨', 'ú', 'ª'], letter => Assert.Equal(MusicGlyph.Other, MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, letter, macRoman: true)));
        Assert.True(LegacyCharacters.IsMacRoman('œ'));
        Assert.False(LegacyCharacters.IsMacRoman('Ó'));
    }

    [Fact]
    public void Fermatas_are_told_in_every_layout()
    {
        Assert.Equal((MusicGlyph.FermataAbove, MusicGlyph.FermataBelow), (MusicFonts.ByCodePoint(MusicFonts.Family.Smufl, 0xE4C0), MusicFonts.ByCodePoint(MusicFonts.Family.Smufl, 0xE4C1)));
        Assert.Equal((MusicGlyph.FermataAbove, MusicGlyph.FermataBelow), (MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 'U'), MusicFonts.ByCodePoint(MusicFonts.Family.Legacy, 0xF075)));
    }

    [Fact]
    public void A_metronome_marks_note_is_a_letter_of_a_music_font_and_no_letter_of_words()
    {
        Assert.Equal('\uECA5', MetronomeNotes.Of("Opus", MusicFonts.Family.Legacy, 'q'));
        Assert.Equal('\uECA3', MetronomeNotes.Of("ABCDEF+OpusText", MusicFonts.Family.None, 0xF068));
        // A SMuFL music font prints SMuFL's own note.
        Assert.Equal('\uECA7', MetronomeNotes.Of("Bravura", MusicFonts.Family.Smufl, 0xECA7));
        Assert.Null(MetronomeNotes.Of("Bravura", MusicFonts.Family.Smufl, 0xE0A4));
        Assert.Null(MetronomeNotes.Of("Times", MusicFonts.Family.None, 'q'));
        Assert.Null(MetronomeNotes.Of("Opus", MusicFonts.Family.Legacy, 'x'));
    }

    [Fact]
    public void An_octave_sign_drawn_as_a_glyph_is_read_as_what_it_shows()
    {
        Assert.Equal("8", OctaveSigns.Of(MusicFonts.Family.LegacySpecial, 0xF0D2, macRoman: false));
        Assert.Equal("va", OctaveSigns.Of(MusicFonts.Family.LegacySpecial, '”', macRoman: true));
        Assert.Equal("8vb", OctaveSigns.Of(MusicFonts.Family.Smufl, 0xE51C, macRoman: false));
        Assert.Null(OctaveSigns.Of(MusicFonts.Family.None, '8', macRoman: false));
    }

    [Fact]
    public void Musicnotes_font_has_its_own_clefs_and_rests()
    {
        Assert.Equal(MusicFonts.Family.Doremi, MusicFonts.Of("DAAAAA+Doremi"));
        Assert.Equal(MusicGlyph.ClefG, MusicFonts.ByCodePoint(MusicFonts.Family.Doremi, 'G'));
        Assert.Equal(MusicGlyph.ClefF, MusicFonts.ByCodePoint(MusicFonts.Family.Doremi, 'F'));
        Assert.Equal(MusicGlyph.Rest8th, MusicFonts.ByCodePoint(MusicFonts.Family.Doremi, 0xAB));
        Assert.Equal(MusicGlyph.NoteheadBlack, MusicFonts.ByCodePoint(MusicFonts.Family.Doremi, 0xCF));
    }

    [Fact]
    public void A_legacy_glyph_ends_where_it_is_drawn_and_another_where_its_advance_ends()
    {
        // An Opus notehead: drawn 6.2 pt wide, advancing 7.6 pt.
        Letter head = Letter("", "ABCDEF+Opus", left: 100, drawnRight: 106.2, advanceRight: 107.6);

        Assert.Equal(106.2, VectorPage.Placed(MusicGlyph.NoteheadBlack, MusicFonts.Family.Legacy, head, 842).Right, 3);
        Assert.Equal(106.2, VectorPage.Placed(MusicGlyph.AugmentationDot, MusicFonts.Family.LegacySpecial, head, 842).Right, 3);
        Assert.Equal(107.6, VectorPage.Placed(MusicGlyph.NoteheadBlack, MusicFonts.Family.Smufl, head, 842).Right, 3);
        Assert.Equal(842 - 700, VectorPage.Placed(MusicGlyph.NoteheadBlack, MusicFonts.Family.Legacy, head, 842).Y, 3);
    }

    [Fact]
    public void A_tie_from_a_dotted_note_starts_after_its_dot()
    {
        // Two whole notes on the middle line; the curve below them starts two spaces after the first head, past its dot.
        PlacedGlyph first = new(MusicGlyph.NoteheadWhole, 60, 108, 16, 66), second = new(MusicGlyph.NoteheadWhole, 120, 108, 16, 126);
        PlacedGlyph dot = new(MusicGlyph.AugmentationDot, 67.5, 106, 16, 68.7);
        Curve tie = new(Left: 71.5, Right: 121, Top: 110, Bottom: 113, Ends: 110, Rise: 3);

        Assert.Equal(first, TiesOf(tie, first, second, dot).Back.GetValueOrDefault(second));
        // The same curve from an undotted note starts too far from it to be its tie.
        Assert.Empty(TiesOf(tie, first, second, dot: null).Back);
    }

    private static TieMap TiesOf(Curve curve, PlacedGlyph first, PlacedGlyph second, PlacedGlyph? dot)
    {
        var page = new VectorPage { Number = 1, Width = 595, Height = 842, Curves = { curve } };
        List<PlacedGlyph> glyphs = [first, second, .. dot is null ? Array.Empty<PlacedGlyph>() : [dot]];
        List<VectorEvent> events = new Chords(page, s_staff, 0, [], 16).Read(glyphs);
        return Ties.Find(page, s_staff, [first, second], events, [40, 300], [new VectorMeter(4, 4)]);
    }

    private static Letter Letter(string value, string font, double left, double drawnRight, double advanceRight)
    {
        var drawn = new PdfRectangle(left, 698, drawnRight, 702);
        return new Letter(value, drawn, drawn, new PdfPoint(left, 700), new PdfPoint(advanceRight, 700), advanceRight - left, 1,
            new FontDetails(font, false, 400, false), TextRenderingMode.Fill, RGBColor.Black, RGBColor.Black, 18, 0);
    }
}