using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.Vector;

/// <summary>The lines of a PDF's page as the reader keeps them (decision record 0047), and a bar its engraver tore across two of them.</summary>
public class PaperLinesTests
{
    private static ScorePrints Prints(DrawnPage page) => ScorePrints.Of(page.Read().MusicXml!);

    /// <summary>Two systems of two bars of quarters in 4/4, the second bar of the first system torn after its second beat when <paramref name="torn"/>; <paramref name="more"/> is drawn on the second.</summary>
    private static DrawnPage TwoSystems(bool torn, Action<DrawnPage>? more = null)
    {
        var page = new DrawnPage(right: 440);
        page.BarLine(240);
        page.Quarters(80, 40, [0, 1, 2, 3]);
        page.Quarters(260, 40, torn ? [4, 5] : [4, 5, 6, 7]);
        if (!torn)
        {
            page.BarLine(440);
        }

        page.System();
        more?.Invoke(page);
        if (torn)
        {
            page.Quarters(60, 40, [6, 7]);
            page.BarLine(150);
        }

        page.Quarters(torn ? 170 : 80, 40, [0, 0, 0, 0]);
        page.BarLine(440);
        return page;
    }

    [Fact]
    public void Each_system_of_a_page_begins_a_line_and_the_size_is_the_papers()
    {
        ScorePrints prints = Prints(TwoSystems(torn: false));

        Assert.Equal([0, 2], prints.Lines);
        // Staves 20 points high and 400 long, 72 points an inch.
        Assert.Equal(new NoteSize(7.06m, 141.11m), prints.Size);
    }

    [Fact]
    public void Pages_joined_keep_their_lines_and_begin_a_page_each()
    {
        byte[] page = TwoSystems(torn: false).Read().MusicXml!;

        ScorePrints joined = ScorePrints.Of(ScanJoin.Join([page, page]));

        Assert.Equal([0, 2, 3, 5], joined.Lines);
        Assert.Equal([3], joined.Pages);
    }

    /// <summary>A bar begun on one line and finished on the next is one bar, whole on the line where it began: the next line begins with the bar after it.</summary>
    [Fact]
    public void A_bar_torn_across_two_lines_is_whole_on_the_line_where_it_began()
    {
        DrawnPage page = TwoSystems(torn: true);

        ImportedPiece piece = page.Piece();

        Assert.Equal([0L, 1920, 3840], piece.MusicXml!.Measures.Select(static measure => measure.Span.Onset.Value));
        Assert.Equal(TwoSystems(torn: false).Notes(), page.Notes());
        Assert.Equal([0, 2], Prints(page).Lines);
        Assert.Empty(page.Read().Doubtful);
    }

    /// <summary>Three lines of seven bars of a whole note under what is drawn: a page mostly of bars that do not add up is not read.</summary>
    private static DrawnPage WithWholeBars(DrawnPage page, double right)
    {
        for (int line = 0; line < 3; line++)
        {
            page.System();
            for (int bar = 0; bar < 7; bar++)
            {
                page.Whole(75 + (bar * 40), 2);
                page.BarLine(bar == 6 ? right : 100 + (bar * 40));
            }
        }

        return page;
    }

    /// <summary>
    /// Two lines whose last and first bar are short, the first closed by its bar line, with what <paramref name="after"/> puts
    /// after it: signs that warn of the next line's are no bar, so nothing is torn.
    /// </summary>
    private static DrawnPage Closed(Action<DrawnPage> after, Action<DrawnPage> next)
    {
        var page = new DrawnPage(right: 340);
        page.BarLine(200);
        page.Quarters(75, 30, [0, 1, 2, 3]);
        page.Quarters(220, 40, [4, 5]);
        page.BarLine(310);
        after(page);
        page.System();
        next(page);
        page.Quarters(80, 40, [6, 7]);
        page.BarLine(170);
        page.Quarters(190, 30, [0, 0, 0, 0]);
        page.BarLine(340);
        return WithWholeBars(page, 340);
    }

    [Fact]
    public void A_short_bar_closed_before_a_warning_of_the_next_lines_signs_is_not_torn()
    {
        DrawnPage key = Closed(page => page.Glyph(MusicGlyph.AccidentalSharp, 320, 8), page => page.Glyph(MusicGlyph.AccidentalSharp, 52, 8));
        DrawnPage clef = Closed(page => page.Glyph(MusicGlyph.ClefF, 320, 6), page => page.Glyph(MusicGlyph.ClefF, 46, 6));

        Assert.All([key, clef], page => Assert.Equal([0, 2, 4, 11, 18], Prints(page).Lines));
        Assert.All([key, clef], page => Assert.Equal(25, page.Piece().MusicXml!.Measures.Count));
    }

    /// <summary>A line that begins in another key begins a bar: the short bars around it are not two halves of one.</summary>
    [Fact]
    public void Bars_in_two_keys_are_not_one_torn_bar()
    {
        DrawnPage page = WithWholeBars(TwoSystems(torn: true, page => page.Glyph(MusicGlyph.AccidentalSharp, 42, 8)), 440);

        Assert.Equal([0, 2, 4, 11, 18], Prints(page).Lines);
        Assert.Equal(25, page.Piece().MusicXml!.Measures.Count);
    }

    /// <summary>What is doubted in the half on the next line is doubted in the whole bar.</summary>
    [Fact]
    public void A_doubt_in_the_second_half_of_a_torn_bar_is_the_bars()
    {
        DrawnPage page = TwoSystems(torn: true, page => page.Glyph(MusicGlyph.AccidentalSharp, 85, 14));

        Assert.Equal(3, page.Piece().MusicXml!.Measures.Count);
        Assert.Equal([2], page.Read().Doubtful);
    }

    /// <summary>A staff with neither a note nor a rest in one half is doubted as in a bar of one line.</summary>
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void A_staff_silent_in_one_half_of_a_torn_bar_is_doubted(bool first)
    {
        var page = new DrawnPage(right: 450, staves: 2);
        page.Quarters(80, 40, [0, 1]);
        page.Quarters(80, 40, first ? [] : [0, 1], staff: 1);
        page.System();
        page.Quarters(60, 40, [2, 3]);
        page.Quarters(60, 40, first ? [2, 3] : [], staff: 1);
        page.BarLine(150);
        for (int bar = 0; bar < 12; bar++)
        {
            page.Whole(158 + (bar * 25), 2);
            page.Whole(158 + (bar * 25), 2, staff: 1);
            page.BarLine(175 + (bar * 25));
        }

        Assert.Equal([1], page.Read().Doubtful);
    }

    /// <summary>A line that ends without a bar line after a whole bar is only drawn so: nothing is joined.</summary>
    [Fact]
    public void A_whole_bar_at_the_end_of_a_line_stays_one()
    {
        var page = new DrawnPage(right: 240);
        page.Quarters(80, 40, [0, 1, 2, 3]);
        page.System();
        page.Quarters(80, 40, [4, 5, 6, 7]);
        page.BarLine(240);

        Assert.Equal([0, 1], Prints(page).Lines);
        Assert.Equal(2, page.Piece().MusicXml!.Measures.Count);
    }
}