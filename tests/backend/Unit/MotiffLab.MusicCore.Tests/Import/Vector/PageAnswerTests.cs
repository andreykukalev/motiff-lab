using MotiffLab.MusicCore.Import.Vector;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>What the reader says of each page (#1133): read, with the bars to doubt, or not read and why.</summary>
public class PageAnswerTests
{
    private static DrawnPage FourBars()
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(140, 240, 340, 440);
        foreach (double x in new[] { 60.0, 160, 260, 360 })
        {
            page.Whole(x, 4);
        }

        return page;
    }

    [Fact]
    public void A_page_read_whole_has_nothing_to_doubt()
    {
        VectorPageReading read = FourBars().Read();

        Assert.Equal((VectorPageKind.Read, null, 4), (read.Kind, read.Reason, read.Bars));
        Assert.Empty(read.Doubtful);
    }

    [Fact]
    public void A_bar_with_a_sign_that_fits_no_note_is_doubtful()
    {
        DrawnPage page = FourBars();
        page.Glyph(MusicGlyph.AccidentalSharp, 210, 7);

        Assert.Equal([2], page.Read().Doubtful);
    }

    [Fact]
    public void A_bar_printed_longer_than_its_meter_is_doubtful()
    {
        var page = new DrawnPage(right: 440, staves: 2);
        page.BarLine(140, 440);
        foreach (int staff in new[] { 0, 1 })
        {
            page.Whole(60, 4, staff);
            page.Whole(160, 4, staff);
            page.Note(260, up: true, [4], staff: staff);
        }

        Assert.Equal([2], page.Read().Doubtful);
    }

    [Fact]
    public void A_bar_where_a_staff_is_silent_with_no_rest_is_doubtful()
    {
        // The upper staff's second quarter stands with its first, so its third beat has nothing: the sums alone would not tell.
        var page = new DrawnPage(right: 440, staves: 2);
        page.BarLine(140, 440);
        page.Whole(60, 4);
        page.Whole(60, 4, staff: 1);
        page.Quarters(160, 60, [2, 3, 4, 5], staff: 1);
        page.Note(160, up: true, [4]);
        page.Note(220, up: true, [4]);
        page.Note(340, up: true, [4]);

        Assert.Equal([2], page.Read().Doubtful);
    }

    [Theory]
    [InlineData(63, 123, true)]
    [InlineData(64, 122, false)]
    public void A_curve_from_middle_to_middle_of_two_like_notes_is_a_tie_to_doubt(double left, double right, bool doubtful)
    {
        var page = new DrawnPage(right: 300);
        page.BarLine(170, 300);
        page.Note(60, up: true, [2], MusicGlyph.NoteheadHalf);
        page.Note(120, up: true, [2], MusicGlyph.NoteheadHalf);
        page.Curve(left, right, 0);
        page.Whole(200, 4);

        Assert.Equal("0:G4/1920 1920:B4/1920", page.Notes());
        Assert.Equal(doubtful ? [1] : [], page.Read().Doubtful);
    }

    [Fact]
    public void Heads_left_out_are_counted_whatever_heads_two_voices_share()
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(140, 240, 340, 440);
        foreach (double x in new[] { 45.0, 145, 245, 345 })
        {
            // The first head hangs on a stem of each voice.
            page.Quarters(x, 24, [2, 3, 4, 5]);
            page.Page.Vertical.Add(new Stroke(x, page.Y(2), x, page.Y(-5)));
        }

        page.Glyph(MusicGlyph.NoteheadBlack, 55, -4);
        page.Glyph(MusicGlyph.NoteheadBlack, 80, -4);

        Assert.Equal(VectorPageReason.Unsure, page.Read().Reason);
    }

    [Fact]
    public void A_page_that_does_not_add_up_is_not_read_and_says_so()
    {
        DrawnPage page = FourBars();
        page.Note(90, up: true, [4]);
        page.Note(190, up: true, [4]);

        VectorPageReading read = page.Read();

        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Unsure), (read.Kind, read.Reason));
        Assert.Null(read.MusicXml);
        Assert.Empty(read.Doubtful);
    }

    [Fact]
    public void A_page_in_an_unknown_font_or_with_uneven_systems_says_why()
    {
        var font = new DrawnPage(right: 300);
        font.Page.UnknownMusicGlyphs = 20;
        var uneven = new DrawnPage(right: 300, staves: 2);
        uneven.Whole(60, 4);
        uneven.Page.Horizontal.AddRange(Enumerable.Range(0, 5).Select(line => new Stroke(40, 400 + (5 * line), 300, 400 + (5 * line))));

        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Font), (font.Read().Kind, font.Read().Reason));
        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Layout), (uneven.Read().Kind, uneven.Read().Reason));
    }

    [Fact]
    public void A_picture_is_a_scan_and_an_empty_page_has_no_music()
    {
        var picture = new VectorPage { Number = 1, Width = 595, Height = 842, Images = 1 };
        var empty = new VectorPage { Number = 2, Width = 595, Height = 842 };

        VectorPageReading scan = VectorReader.ReadPage(picture, new ReadingState()), blank = VectorReader.ReadPage(empty, new ReadingState());

        Assert.Equal((VectorPageKind.Scan, VectorPageReason.Image), (scan.Kind, scan.Reason));
        Assert.Equal((VectorPageKind.Blank, null), (blank.Kind, blank.Reason));
    }
}