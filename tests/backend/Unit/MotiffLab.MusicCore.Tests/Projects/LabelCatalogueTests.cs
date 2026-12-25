using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The library's labels of приёмы (brief 4.11.10, 4.11.11, 6.8.2 item 10; decision record 0044; canvas T-01, T-03, T-04):
/// gathered from the pieces' files as the tags are, a label one whatever its spelling in each piece, only its places
/// counted, the last used first for a new mark, the search before «Создать», the places by pieces and bars or by date,
/// and the next place with no «N из M».
/// </summary>
public class LabelCatalogueTests
{
    private static readonly DateTimeOffset s_day = new(2026, 12, 14, 9, 0, 0, TimeSpan.Zero);

    private static TickSpan Bars(int first, int count) => new(new Tick((first - 1) * 1920L), count * 1920L);

    private static PlaceLabel Label(int bar, string name, int day) => new(Bars(bar, 4), name, s_day.AddDays(day));

    /// <summary>Three pieces in the library's order, as canvas T-03 lists them.</summary>
    private static LabelCatalogue Library(LabelWords? words = null) => LabelCatalogue.Of(
    [
        new("p_elise", [Label(27, "Перелет левой", 3), Label(10, "перелёт левой", 0), Label(10, "сексты", 1)]),
        new("p_minuet", [Label(9, "ПЕРЕЛЁТ ЛЕВОЙ", 5), Label(25, "перелёт левой", 6), Label(1, "трель", 2)]),
        new("p_unmarked", []),
        new("p_prelude", [Label(16, "перелёт левой", 6), Label(3, "сексты", 7)]),
    ], words ?? LabelWords.None);

    [Fact]
    public void The_labels_are_gathered_from_the_pieces_each_once_with_only_its_places_counted()
    {
        LabelCatalogue catalogue = Library();

        // The one on most places first; the spelling is that of the place marked first.
        Assert.Equal([("перелёт левой", 5), ("сексты", 2), ("трель", 1)], catalogue.Labels.Select(static label => (label.Name, label.Places.Count)));
        Assert.Empty(LabelCatalogue.Of([new("p_unmarked", [])], LabelWords.None).Labels);
        Assert.Equal("перелёт левой", catalogue.Find("ПЕРЕЛЕТ ЛЕВОЙ")?.Name);
        Assert.Null(catalogue.Find("скачки"));
    }

    [Fact]
    public void The_labels_put_last_come_first_for_a_new_mark()
    {
        Assert.Equal(["сексты", "перелёт левой", "трель"], Library().Recent.Select(static label => label.Name));
    }

    /// <summary>Brief 4.11.10: «метка без мест остаётся, пока музыкант её не удалит».</summary>
    [Fact]
    public void A_label_no_place_carries_stays_by_its_word_after_the_others()
    {
        LabelCatalogue catalogue = Library(LabelWords.None.With([new("скачки", s_day.AddDays(8)), new("ТРЕЛЬ", s_day.AddDays(2)), new("арпеджио", s_day)]));

        Assert.Equal([("перелёт левой", 5), ("сексты", 2), ("трель", 1), ("арпеджио", 0), ("скачки", 0)], catalogue.Labels.Select(static label => (label.Name, label.Places.Count)));
        Assert.Equal(["скачки", "сексты", "перелёт левой", "трель", "арпеджио"], catalogue.Recent.Select(static label => label.Name));
        Assert.Equal(["скачки"], catalogue.Search("скач").Select(static label => label.Name));
        Assert.Null(catalogue.NewName("Скачки"));
        Assert.Empty(catalogue.Places("скачки", LabelOrder.Date));
        Assert.Null(catalogue.Next("скачки", LabelOrder.Pieces, "p_elise", Bars(1, 4)));
    }

    [Fact]
    public void The_search_finds_the_labels_that_hold_what_is_typed_then_offers_to_create()
    {
        LabelCatalogue catalogue = Library();

        Assert.Equal(["перелёт левой", "трель"], catalogue.Search("ЁЛ").Select(static label => label.Name));
        // Those that start with what is typed come first.
        Assert.Equal(["трель", "перелёт левой", "сексты"], catalogue.Search("Т").Select(static label => label.Name));
        Assert.Equal("Ёл", catalogue.NewName("  Ёл "));
        // A label of that name is there, in any spelling: nothing to create.
        Assert.Equal(["перелёт левой"], catalogue.Search("перелет левой").Select(static label => label.Name));
        Assert.Null(catalogue.NewName("Перелет  Левой"));
        Assert.Empty(catalogue.Search("скачки"));
        Assert.Equal("скачки в басу", catalogue.NewName("скачки в  басу"));
        // Nothing typed: the labels put last, and nothing to create.
        Assert.Equal(catalogue.Recent, catalogue.Search(" "));
        Assert.Null(catalogue.NewName(" "));
    }

    [Fact]
    public void The_places_of_a_label_run_by_the_librarys_pieces_and_bars_or_by_the_date_marked()
    {
        LabelCatalogue catalogue = Library();

        Assert.Equal(
            [("p_elise", Bars(10, 4)), ("p_elise", Bars(27, 4)), ("p_minuet", Bars(9, 4)), ("p_minuet", Bars(25, 4)), ("p_prelude", Bars(16, 4))],
            catalogue.Places("Перелет левой", LabelOrder.Pieces).Select(static place => (place.Project, place.Span)));
        Assert.Equal(
            [("p_minuet", Bars(25, 4)), ("p_prelude", Bars(16, 4)), ("p_minuet", Bars(9, 4)), ("p_elise", Bars(27, 4)), ("p_elise", Bars(10, 4))],
            catalogue.Places("перелёт левой", LabelOrder.Date).Select(static place => (place.Project, place.Span)));
        Assert.Empty(catalogue.Places("скачки", LabelOrder.Pieces));
    }

    [Fact]
    public void The_next_place_follows_in_the_same_piece_then_in_the_next_and_after_the_last_there_is_none()
    {
        LabelCatalogue catalogue = Library();

        LabelledPlace? inPiece = catalogue.Next("перелёт левой", LabelOrder.Pieces, "p_elise", Bars(10, 4));
        LabelledPlace? other = catalogue.Next("перелёт левой", LabelOrder.Pieces, "p_elise", Bars(27, 4));

        Assert.Equal(("p_elise", Bars(27, 4)), (inPiece!.Project, inPiece.Span));
        Assert.Equal(("p_minuet", Bars(9, 4)), (other!.Project, other.Span));
        Assert.Null(catalogue.Next("перелёт левой", LabelOrder.Pieces, "p_prelude", Bars(16, 4)));
        Assert.Equal("p_elise", catalogue.Next("перелёт левой", LabelOrder.Date, "p_minuet", Bars(9, 4))!.Project);
        Assert.Null(catalogue.Next("перелёт левой", LabelOrder.Date, "p_elise", Bars(10, 4)));
    }

    [Fact]
    public void From_a_place_the_label_was_taken_off_the_next_is_the_first_place_after_where_it_stood()
    {
        LabelCatalogue catalogue = Library();

        // Bars 12–15 of the first piece carry the label no more; a piece with no place of it stands between two that have.
        Assert.Equal(("p_elise", Bars(27, 4)), Place(catalogue.Next("перелёт левой", LabelOrder.Pieces, "p_elise", Bars(12, 4))));
        Assert.Equal(("p_prelude", Bars(16, 4)), Place(catalogue.Next("перелёт левой", LabelOrder.Pieces, "p_unmarked", Bars(1, 4))));
        Assert.Null(catalogue.Next("перелёт левой", LabelOrder.Pieces, "p_gone", Bars(1, 4)));
        Assert.Null(catalogue.Next("перелёт левой", LabelOrder.Date, "p_elise", Bars(12, 4)));
        Assert.Null(catalogue.Next("скачки", LabelOrder.Pieces, "p_elise", Bars(10, 4)));
    }

    private static (string, TickSpan) Place(LabelledPlace? place) => (place!.Project, place.Span);
}