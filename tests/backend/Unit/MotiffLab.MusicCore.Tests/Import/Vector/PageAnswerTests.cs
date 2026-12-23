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