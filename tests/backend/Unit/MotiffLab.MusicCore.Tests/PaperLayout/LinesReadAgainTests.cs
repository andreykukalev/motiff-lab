using System.Text;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.PaperLayout;

/// <summary>The lines of the paper put into notes read from it earlier (<see cref="LinesReadAgain"/>).</summary>
public class LinesReadAgainTests
{
    /// <summary>Twelve bars of four quarters, each unlike the others.</summary>
    private static readonly string[] s_bars = ["CDEF", "GABC", "EGEG", "FAFA", "DFDF", "BGDB", "CCEE", "AFDC", "GECG", "ABAG", "FEDC", "EEDD"];

    /// <summary>The bars as notes read from paper: "|" before one begins a line, "‖" a page; a bar with fewer than four quarters is a measure of its own, not counted.</summary>
    private static ImportedPiece Read(params string[] bars)
    {
        var xml = new StringBuilder("<score-partwise version=\"4.0\"><part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list><part id=\"P1\">");
        for (int bar = 0; bar < bars.Length; bar++)
        {
            string notes = bars[bar].TrimStart('|', '‖');
            xml.Append($"<measure number=\"{bar + 1}\">")
                .Append(bars[bar][0] switch { '|' => "<print new-system=\"yes\"/>", '‖' => "<print new-system=\"yes\" new-page=\"yes\"/>", _ => "" })
                .Append(bar == 0 ? "<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>G</sign><line>2</line></clef></attributes>" : "");
            foreach (char step in notes)
            {
                xml.Append($"<note><pitch><step>{step}</step><octave>5</octave></pitch><duration>1</duration><type>quarter</type></note>");
            }

            xml.Append("</measure>");
        }

        return PrintedScore.Piece(Encoding.UTF8.GetBytes(xml.Append("</part></score-partwise>").ToString()));
    }

    /// <summary>The paper: lines of three bars, the second page from the third line.</summary>
    private static ImportedPiece Paper(IEnumerable<string>? bars = null) =>
        Read([.. (bars ?? s_bars).Select(static (bar, index) => (index == 6 ? "‖" : index % 3 == 0 ? "|" : "") + bar)]);

    private static PieceLayout Now { get; } = new() { Choice = LineChoice.Now };

    /// <summary>The first bar of each line the paper gives the piece, a page's in brackets; "unread" when it gives none.</summary>
    private static string Lines(ImportedPiece piece, ImportedPiece? paper)
    {
        PieceLayout layout = Now.ReadAgain(piece, paper);
        Assert.Equal(LineChoice.Now, layout.Choice);
        return layout.KeptFor(LineChoice.Source) is not { } source
            ? layout.Unread ? "unread" : "nothing"
            : string.Join(" ", source.Lines.In(piece.Meter, piece.End).Select(static start => start.Page ? $"[{start.Bar}]" : $"{start.Bar}"));
    }

    [Fact]
    public void The_same_bars_stand_on_the_papers_lines_and_pages()
    {
        PieceLayout read = Now.ReadAgain(Read(s_bars), Paper());

        Assert.Equal("[1] 4 [7] 10", Lines(Read(s_bars), Paper()));
        Assert.Equal((LineSource.Pdf, false), (read.KeptFor(LineChoice.Source)!.From, read.Unread));
    }

    /// <summary>The first version counted a bar torn across two lines as two: its second half stays with the first, on the line where the bar began.</summary>
    [Fact]
    public void A_bar_the_piece_counts_as_two_is_on_the_line_where_it_begins()
    {
        ImportedPiece piece = Read([.. s_bars[..5], "BG", "DB", .. s_bars[6..]]);

        Assert.Equal(13, piece.MusicXml!.Measures.Count);
        Assert.Equal([0L, 3 * 1920, 6 * 1920, 9 * 1920], Now.ReadAgain(piece, Paper()).KeptFor(LineChoice.Source)!.Lines.Lines.Select(static at => at.Value));
    }

    /// <summary>Beside bars of the paper the piece has not: the torn bar is still one, or, when its halves could be two bars, a guess.</summary>
    [Fact]
    public void A_torn_bar_beside_bars_left_out_does_not_begin_a_line_in_the_middle()
    {
        ImportedPiece after = Read([.. s_bars[..4], "AF", "DC", .. s_bars[8..]]), beside = Read([.. s_bars[..5], "CC", "EE", .. s_bars[7..]]);

        Assert.Equal([0L, 3 * 1920, 4 * 1920, 6 * 1920], Now.ReadAgain(after, Paper()).KeptFor(LineChoice.Source)!.Lines.Lines.Select(static at => at.Value));
        Assert.Equal("unread", Lines(beside, Paper()));
    }

    [Fact]
    public void A_bar_or_two_read_otherwise_keep_their_places()
    {
        string[] other = [.. s_bars];
        (other[3], other[4], other[11]) = ("BBBB", "CGCG", "GGGG");

        Assert.Equal("[1] 4 [7] 10", Lines(Read(other), Paper()));
    }

    /// <summary>A piece that is a part of its PDF's pages stands on its own lines there: the rest of the paper's are not its.</summary>
    [Fact]
    public void A_part_of_the_papers_music_takes_the_lines_it_is_on() =>
        Assert.Equal("[1] 3 [6]", Lines(Read(s_bars[1..8]), Paper()));

    /// <summary>Bars that come back on the paper, as a repeat written out does: the piece is laid whole, not on the first place alike.</summary>
    [Fact]
    public void A_part_that_begins_with_a_repeat_stands_where_all_of_it_does()
    {
        string[] repeated = [.. s_bars[..4], .. s_bars[..4], .. s_bars[4..8]];

        Assert.Equal("[1] 3 6", Lines(Read(repeated[4..]), Read([.. repeated.Select(static (bar, index) => (index % 3 == 0 ? "|" : "") + bar)])));
    }

    /// <summary>Two places of the paper hold the piece's music and break their lines otherwise: neither is taken.</summary>
    [Fact]
    public void Two_places_with_other_lines_are_a_guess()
    {
        string[] twice = [.. s_bars[..4], .. s_bars[..4]];

        Assert.Equal("unread", Lines(Read(s_bars[..4]), Read([.. twice.Select(static (bar, index) => (index % 3 == 0 ? "|" : "") + bar)])));
        Assert.Equal("[1] 3", Lines(Read(s_bars[..4]), Read([.. twice.Select(static (bar, index) => (index % 2 == 0 ? "|" : "") + bar)])));
    }

    /// <summary>One bar of the paper is not in the piece and the bar beside it was read otherwise: nothing tells which of the two it is.</summary>
    [Fact]
    public void A_bar_that_may_end_a_line_or_begin_the_next_is_a_guess()
    {
        string[] lost = [.. s_bars[..5], "CACA", .. s_bars[7..]];

        Assert.Equal("unread", Lines(Read(lost), Read([.. s_bars.Select(static (bar, index) => (index % 6 == 0 ? "|" : "") + bar)])));
        Assert.Equal("[1] 5 8", Lines(Read(lost), Read([.. s_bars.Select(static (bar, index) => (index % 4 == 0 ? "|" : "") + bar)])));
    }

    /// <summary>Bars of other music at an end are not the paper's that stand there; between bars that are, they are counted.</summary>
    [Fact]
    public void Other_music_at_an_end_does_not_fit()
    {
        string[] other = ["CCCC", "GGFF", "BBAA", "DDAA"];

        Assert.Equal("unread", Lines(Read([.. s_bars[..9], .. other[..3]]), Paper()));
        Assert.Equal("unread", Lines(Read([.. other[..3], .. s_bars[3..]]), Paper()));
        Assert.Equal("[1] 4 [7] 10", Lines(Read([.. s_bars[..4], .. other[..3], .. s_bars[7..]]), Paper()));
        Assert.Equal("unread", Lines(Read([.. s_bars[..4], .. other, .. s_bars[8..]]), Paper()));
    }

    /// <summary>The piece has a page the paper was not read of, or is another piece, or the paper told nothing: the piece is marked unread and nothing else of it changes.</summary>
    [Fact]
    public void What_does_not_fit_the_bars_is_unread()
    {
        ImportedPiece piece = Read(s_bars);
        string[] another = [.. s_bars.Reverse().Select(static bar => string.Concat(bar.Reverse().Select(static step => (char)('A' + ((step - 'A' + 3) % 7)))))];

        Assert.Equal("unread", Lines(piece, Paper([.. s_bars[..3], .. s_bars[6..]])));
        Assert.Equal("unread", Lines(piece, Paper(s_bars[..8])));
        Assert.Equal("unread", Lines(piece, Paper(another)));
        Assert.Equal("unread", Lines(piece, Read(s_bars)));
        Assert.Equal("unread", Lines(piece, null));
        Assert.Equal(Now with { Unread = true }, Now.ReadAgain(piece, null));
    }

    [Fact]
    public void Lines_told_after_all_take_the_mark_away() =>
        Assert.False((Now with { Unread = true }).ReadAgain(Read(s_bars), Paper()).Unread);
}