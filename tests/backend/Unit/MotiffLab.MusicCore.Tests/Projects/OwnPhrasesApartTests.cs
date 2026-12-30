using System.Text;

using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.PageInsertTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Phrases anywhere in the piece (assignment of 2026-12-29, F-14 to F-16, #1430 to #1432): a place made a phrase as it is,
/// one taken away with those beside it unchanged, the numbers counted by the place in the piece, and a boundary that is
/// one phrase's alone or shared by the two that touch there.
/// </summary>
public class OwnPhrasesApartTests
{
    private const long Bar = 1920;

    private static Tick At(int bar) => new(bar * Bar);

    private static TickSpan Bars(int from, int to) => TickSpan.FromBounds(At(from), At(to));

    private static OwnPhrases Of(params (int From, int To)[] phrases) => OwnPhrases.Of(phrases.Select(static each => Bars(each.From, each.To)), [], [], [], null);

    private static string Shape(OwnPhrases phrases) => string.Join(" ", phrases.Phrases.Select(static phrase =>
        $"{phrase.Number}:{phrase.Span.Onset.Value / Bar}-{phrase.Span.End.Value / Bar}{(phrase.Name is null ? "" : $"«{phrase.Name}»")}"
        + string.Concat(phrase.Parts.Select(static part => $"[{part.Span.Onset.Value / Bar}-{part.Span.End.Value / Bar}]"))));

    [Fact]
    public void A_place_in_the_middle_is_the_first_phrase_and_one_before_it_makes_it_the_second_with_its_name()
    {
        OwnPhrases middle = OwnPhrases.None.Made(Bars(8, 12), "Ответ");

        Assert.Equal("1:8-12«Ответ»", Shape(middle));
        Assert.Null(middle.PhraseAt(At(7)));
        Assert.Null(middle.PhraseAt(At(12)));
        Assert.Equal("1:2-4 2:8-12«Ответ»", Shape(middle.Made(Bars(2, 4), null)));
        // It may touch one on either side: the line between them is then one.
        Assert.Equal("1:4-8 2:8-12«Ответ» 3:12-13", Shape(middle.Made(Bars(4, 8), null).Made(Bars(12, 13), null)));
    }

    [Theory]
    [InlineData(6, 9)]
    [InlineData(9, 10)]
    [InlineData(11, 14)]
    [InlineData(0, 20)]
    [InlineData(8, 12)]
    public void A_place_over_a_phrase_is_refused_and_nothing_is_cut(int from, int to)
    {
        OwnPhrases own = Of((8, 12));

        Assert.Throws<ArgumentOutOfRangeException>(() => own.Made(Bars(from, to), null));
        Assert.Throws<ArgumentException>(() => Of((8, 12), (from, to)));
    }

    [Fact]
    public void A_phrase_taken_away_leaves_its_neighbours_as_they_were_and_its_place_empty()
    {
        OwnPhrases three = Of((0, 4), (4, 8), (8, 12)).Named(At(4), part: false, "Ответ").Named(At(8), part: false, "Кода").Split(At(6)).Split(At(10)).Remember(At(6));

        OwnPhrases two = three.Unmade(At(4));

        Assert.Equal("1:0-4 2:8-12«Кода»[8-10][10-12]", Shape(two));
        Assert.Equal([At(10)], two.Cuts);
        Assert.Null(two.RememberedPlace);
        Assert.Throws<ArgumentOutOfRangeException>(() => two.Unmade(At(4)));
        Assert.True(Of((8, 12)).Unmade(At(8)).IsEmpty);
    }

    [Fact]
    public void The_last_phrase_stays_closed_at_the_pieces_end_unless_it_is_the_one_taken_away()
    {
        OwnPhrases own = Of((0, 4), (12, 16)).In(At(16));
        OwnPhrases closed = OwnPhrases.Of(own.Spans, [], [], [], null, toEnd: true);

        Assert.True(closed.Unmade(At(0)).ToEnd);
        Assert.True(closed.Made(Bars(4, 6), null).ToEnd);
        Assert.False(closed.Unmade(At(12)).ToEnd);
    }

    /// <summary>A comma by pencil: in music no phrase holds it closes the phrase that starts where the one before ended.</summary>
    [Theory]
    [InlineData(6, "1:0-4 2:4-6 3:8-12 4:14-16")]
    [InlineData(8, "1:0-4 2:4-8 3:8-12 4:14-16")]
    [InlineData(10, "1:0-4 2:8-10 3:10-12 4:14-16")]
    [InlineData(20, "1:0-4 2:8-12 3:14-16 4:16-20")]
    [InlineData(12, "1:0-4 2:8-12 3:14-16")]
    public void A_boundary_set_divides_a_phrase_or_closes_one_from_where_the_last_ended(int at, string shape) =>
        Assert.Equal(shape, Shape(Of((0, 4), (8, 12), (14, 16)).StartAt(At(at))));

    [Theory]
    [InlineData(4, "1:0-8 2:10-12")]
    [InlineData(8, "1:0-4 2:10-12")]
    [InlineData(10, "1:0-4 2:4-8")]
    [InlineData(12, "1:0-4 2:4-8")]
    public void A_shared_boundary_taken_away_joins_two_phrases_and_a_free_one_takes_its_phrase(int at, string shape) =>
        Assert.Equal(shape, Shape(Of((0, 4), (4, 8), (10, 12)).Remove(At(at))));

    [Theory]
    [InlineData(4, 5, "1:0-5 2:5-8 3:10-12")]
    [InlineData(8, 10, "1:0-4 2:4-10 3:10-12")]
    [InlineData(10, 9, "1:0-4 2:4-8 3:9-12")]
    [InlineData(10, 8, "1:0-4 2:4-8 3:8-12")]
    [InlineData(12, 30, "1:0-4 2:4-8 3:10-30")]
    public void A_shared_boundary_moves_both_phrases_and_a_free_one_its_own_as_far_as_the_next(int from, int to, string shape) =>
        Assert.Equal(shape, Shape(Of((0, 4), (4, 8), (10, 12)).Move(At(from), At(to))));

    [Theory]
    [InlineData(4, 0)]
    [InlineData(4, 8)]
    [InlineData(8, 11)]
    [InlineData(10, 7)]
    [InlineData(10, 12)]
    [InlineData(12, 10)]
    public void A_boundary_never_passes_the_next_nor_goes_into_another_phrase(int from, int to) =>
        Assert.Throws<ArgumentOutOfRangeException>(() => Of((0, 4), (4, 8), (10, 12)).Move(At(from), At(to)));

    [Fact]
    public void A_free_start_moved_keeps_the_phrases_name_and_the_one_moved_boundary_is_told()
    {
        OwnPhrases own = Of((0, 4), (10, 12)).Named(At(10), part: false, "Ответ").Remember(At(10));

        OwnPhrases moved = own.Move(At(10), At(6));

        Assert.Equal("1:0-4 2:6-12«Ответ»", Shape(moved));
        Assert.Equal(Bars(6, 12), moved.RememberedPlace!.Span);
        Assert.Equal([(Bars(10, 12), Bars(6, 12))], own.MovedTo(moved));
        Assert.Equal([(Bars(0, 4), Bars(0, 5)), (Bars(4, 8), Bars(5, 8))], Of((0, 4), (4, 8)).MovedTo(Of((0, 5), (5, 8))));
        // One made and one taken away move nothing.
        Assert.Empty(own.MovedTo(own.Unmade(At(10)).Made(Bars(5, 7), null)));
        Assert.Empty(own.MovedTo(own.Unmade(At(10))));
    }

    /// <summary>«Стрелки между фразами ведут к ближайшим» (#1430): from the music between two phrases, to each side's nearest.</summary>
    [Fact]
    public void From_between_two_phrases_the_arrows_go_to_the_nearest_on_each_side()
    {
        OwnPhrases own = Of((2, 4), (8, 12));

        Assert.Equal(Bars(2, 4), own.Neighbour(null, At(6), after: false));
        Assert.Equal(Bars(8, 12), own.Neighbour(null, At(6), after: true));
        Assert.Equal(Bars(8, 12), own.Neighbour(Bars(2, 4), At(2), after: true));
        Assert.Equal(Bars(2, 4), own.Neighbour(null, At(0), after: true));
        Assert.Null(own.Neighbour(null, At(0), after: false));
        Assert.Null(own.Neighbour(null, At(20), after: true));
    }

    [Fact]
    public void Notes_read_again_keep_the_music_between_the_phrases()
    {
        OwnPhrases own = Of((0, 4), (6, 8), (12, 16));

        // A page of two bars put in at bar 6: what starts there moves on, what ends there does not.
        OwnPhrases put = own.Placed(static tick => tick >= At(6) ? new Tick(tick.Value + (2 * Bar)) : tick, static tick => tick > At(6) ? new Tick(tick.Value + (2 * Bar)) : tick);
        Assert.Equal("1:0-4 2:8-10 3:14-18", Shape(put));

        // The music of bars 6 to 8 is gone: the phrase there goes, those beside it stay apart.
        static Tick Gone(Tick tick) => tick > At(6) && tick <= At(8) ? At(6) : tick;
        Assert.Equal("1:0-4 2:12-16", Shape(own.Placed(Gone, Gone)));
    }

    /// <summary>The notes read again put a phrase's start into the one before it: it starts where that one ends, and stays the musician's with its name, part's name and the place left off.</summary>
    [Fact]
    public void A_phrase_put_over_the_one_before_it_keeps_its_name_where_it_starts_now()
    {
        OwnPhrases phrases = Of((0, 4), (6, 9)).Named(At(6), part: false, "Ответ").Split(At(7)).Named(At(6), part: true, "вопрос").Remember(At(6));

        OwnPhrases placed = phrases.Placed(static tick => tick == At(6) ? At(3) : tick, static tick => tick);

        Assert.Equal("1:0-4 2:4-9«Ответ»[4-7][7-9]", Shape(placed));
        Assert.Equal("вопрос", placed.Phrases[1].Parts[0].Name);
        Assert.Equal(At(4), placed.Remembered);
    }

    [Fact]
    public void The_last_bar_chosen_past_the_pieces_end_is_the_phrase_that_ends_with_the_piece()
    {
        var pieceEnd = new Tick((8 * Bar) - 480);
        OwnPhrases closed = OwnPhrases.Of([Bars(0, 4), TickSpan.FromBounds(At(7), pieceEnd)], [], [new PhraseName(At(7), "Кода")], [], null, toEnd: true);

        Assert.Equal(2, closed.Matching(Bars(7, 8))?.Phrase.Number);
        Assert.Equal("Кода", closed.NameOf(Bars(7, 8)));
        Assert.Null(Of((0, 4), (6, 7)).Matching(Bars(6, 8)));
    }

    /// <summary>A phrase that starts the piece is on its music like any other mark: a page put in before it moves it, and does not make it longer (decision record 0048).</summary>
    [Fact]
    public void A_page_put_in_before_the_first_moves_the_first_phrase_with_its_name_as_it_moves_a_bookmark()
    {
        var opening = TickSpan.FromBounds(Tick.Zero, new Tick(3840));
        Project worked = ProjectFile.Read(Encoding.UTF8.GetBytes(Read(3, Page("C"), Page("E")))) with
        {
            Phrases = OwnPhrases.Of([opening, TickSpan.FromBounds(new Tick(5760), new Tick(7680))], [new Tick(1920)], [new PhraseName(Tick.Zero, "Тема")], [], null),
        };
        worked = worked.AddBookmark(new Bookmark("b_0001", "Mine", BookmarkCategory.PractiseId, opening, FromPhrase: false, new DateTimeOffset(2026, 12, 30, 9, 0, 0, TimeSpan.Zero)));

        Project inserted = ScanPageInsert.Into(worked, 1, Encoding.UTF8.GetBytes(Page("G")), null, 3).Project!;

        OwnPhrase first = inserted.Phrases.Phrases[0];
        Assert.Equal(TickSpan.FromBounds(new Tick(3840), new Tick(7680)), first.Span);
        Assert.Equal(("Тема", 2), (first.Name, first.Parts.Count));
        Assert.Equal(first.Span, Assert.Single(inserted.Bookmarks).Span);
        Assert.Equal(2, inserted.Phrases.Phrases.Count);
    }
}