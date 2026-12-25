using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.PaperLayout.PrintedScore;

namespace MotiffLab.MusicCore.Tests.PaperLayout;

/// <summary>The lines and pages of the notes by tick (decision record 0047): what a score marks, and what a cut, a page put in or bars counted otherwise make of them.</summary>
public class ScoreLinesTests
{
    private static Tick[] At(params long[] bars) => [.. bars.Select(static bar => new Tick(bar * BarTicks))];

    private static ScoreLines? Marked(byte[] xml) => ScoreLines.OfPrints(ScorePrints.Of(xml), [.. Piece(xml).MusicXml!.Measures.Select(static measure => measure.Span.Onset)]);

    private static MeterMap Meter(int bars, bool pickup = false) => Piece(Xml(bars, [], pickup: pickup)).Meter;

    [Fact]
    public void A_scores_marks_are_its_lines_and_pages_with_the_first_of_each_at_the_beginning()
    {
        ScoreLines lines = Marked(Xml(12, [4, 10], [7]))!;

        Assert.Equal(At(0, 3, 6, 9), lines.Lines);
        Assert.Equal(At(0, 6), lines.Pages);
    }

    [Fact]
    public void A_score_that_marks_no_page_leaves_its_pages_to_be_told() =>
        Assert.Equal(new ScoreLines(At(0, 4), []), Marked(Xml(8, [5])));

    [Fact]
    public void A_score_that_marks_no_line_or_pages_alone_does_not_tell_its_lines()
    {
        Assert.Null(Marked(Xml(8, [])));
        Assert.Null(Marked(Xml(8, [], [5])));
        // Page 2 marks its lines, page 1 of eight bars none of its own.
        Assert.Null(Marked(Xml(16, [12, 14], [9])));
    }

    /// <summary>Most programs mark a page and not its first line, and a page may be one line; one longer than any line told may be lines not marked.</summary>
    [Fact]
    public void A_page_begins_a_line_whether_or_not_it_is_marked()
    {
        Assert.Equal(At(0, 3, 5), Marked(Xml(8, [4], [6]))!.Lines);
        Assert.Equal(At(0, 3, 7), Marked(Xml(11, [4], [8]))!.Lines);
        Assert.Null(Marked(Xml(12, [4], [8])));
    }

    /// <summary>Another program may mark only the breaks set by hand: a line of 17 bars says that some are missing.</summary>
    [Fact]
    public void A_line_longer_than_any_printed_one_says_that_not_every_break_is_marked()
    {
        Assert.NotNull(Marked(Xml(32, [17])));
        Assert.Null(Marked(Xml(33, [17])));
        // The app's own reading of a PDF marks its first line too and is taken as it is.
        Assert.NotNull(Marked(Xml(33, [1, 17])));
    }

    [Fact]
    public void The_size_of_the_notes_is_the_height_of_a_staff_and_the_length_of_a_line()
    {
        Assert.Equal(new NoteSize(7, 182), ScorePrints.Of(Xml(2, [], defaults: A4)).Size);
        Assert.Null(ScorePrints.Of(Xml(2, [], defaults: "<defaults/>")).Size);
        Assert.Null(ScorePrints.Of(Xml(2, [], defaults: "<defaults><scaling><millimeters>7</millimeters><tenths>40</tenths></scaling></defaults>")).Size);
    }

    [Fact]
    public void Lines_of_a_number_of_bars_are_counted_from_the_first_whole_bar()
    {
        Assert.Equal(At(0, 3, 6), ScoreLines.Of(Meter(8), new Tick(8 * BarTicks), 3).Lines);
        // The pickup of a quarter stands before the first line's three bars.
        Assert.Equal([0L, 480 + (3 * BarTicks)], ScoreLines.Of(Meter(6, pickup: true), new Tick(480 + (5 * BarTicks)), 3).Lines.Select(static at => at.Value));
    }

    [Fact]
    public void The_bars_given_by_number_come_back_by_number()
    {
        MeterMap meter = Meter(8);
        var end = new Tick(8 * BarTicks);

        ScoreLines lines = ScoreLines.From(meter, end, [1, 4, 6], [1, 6]);

        Assert.Equal([(1, true), (4, false), (6, true)], lines.In(meter, end));
    }

    [Theory]
    [InlineData(new[] { 2, 4 }, new int[0])]
    [InlineData(new[] { 1, 4, 3 }, new int[0])]
    [InlineData(new[] { 1, 9 }, new int[0])]
    [InlineData(new[] { 1, 4 }, new[] { 1, 5 })]
    [InlineData(new[] { 1, 4 }, new[] { 4 })]
    [InlineData(new int[0], new int[0])]
    public void Bars_that_are_no_lines_of_the_piece_are_refused(int[] lines, int[] pages) =>
        Assert.Throws<ArgumentException>(() => ScoreLines.From(Meter(8), new Tick(8 * BarTicks), lines, pages));

    /// <summary>A later engine that counts two bars as one leaves every line where it is but the one that began inside: its bar stays whole on the line where it began.</summary>
    [Fact]
    public void A_line_that_begins_inside_a_bar_begins_with_the_next_one()
    {
        var lines = new ScoreLines([Tick.Zero, new Tick((2 * BarTicks) + 960), .. At(5)], [Tick.Zero, new Tick((2 * BarTicks) + 960)]);

        Assert.Equal([(1, true), (4, true), (6, false)], lines.In(Meter(8), new Tick(8 * BarTicks)));
    }

    [Fact]
    public void Two_lines_of_one_bar_are_one_and_a_line_after_the_end_is_none()
    {
        var lines = new ScoreLines([Tick.Zero, new Tick(BarTicks + 480), new Tick(BarTicks + 960), .. At(8)], []);

        Assert.Equal([(1, false), (3, false)], lines.In(Meter(8), new Tick(8 * BarTicks)));
    }

    [Fact]
    public void A_page_put_in_moves_the_lines_after_it_and_stands_on_its_own()
    {
        var lines = new ScoreLines(At(0, 3, 6), At(0, 6));

        ScoreLines put = lines.WithPage(new Tick(6 * BarTicks), 4 * BarTicks, At(6, 8), new Tick(13 * BarTicks));

        Assert.Equal(At(0, 3, 6, 8, 10), put.Lines);
        Assert.Equal(At(0, 6, 10), put.Pages);
        Assert.Equal(At(0, 3, 6, 9), lines.WithPage(new Tick(9 * BarTicks), 2 * BarTicks, At(9), new Tick(11 * BarTicks)).Lines);
    }

    [Fact]
    public void A_cut_begins_with_the_rest_of_its_first_line()
    {
        var lines = new ScoreLines(At(0, 3, 6, 9), At(0, 6));

        Assert.Equal(new ScoreLines(At(0, 2, 5), At(0, 2)), lines.Of(new TickSpan(new Tick(4 * BarTicks), 6 * BarTicks)));
        Assert.Empty(new ScoreLines(At(0, 3), []).Of(new TickSpan(Tick.Zero, 6 * BarTicks)).Pages);
    }
}