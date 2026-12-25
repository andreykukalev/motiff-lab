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

    /// <summary>Two systems of two bars of quarters in 4/4, the second bar of the first system torn after its second beat when <paramref name="torn"/>.</summary>
    private static DrawnPage TwoSystems(bool torn)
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
