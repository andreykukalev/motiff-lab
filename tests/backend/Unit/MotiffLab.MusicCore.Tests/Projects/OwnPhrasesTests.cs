using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The musician's own phrases and parts (brief 4.3.4, 4.3.11, 4.3.12, 4.3.14, 4.3.18, 4.3.19; rule 4 of 7.1; decision
/// record 0043): only what the musician set, the numbers and letters counted, the parts one level inside a phrase.
/// </summary>
public class OwnPhrasesTests
{
    private const long Bar = 1920;

    private static Tick At(double bars) => new((long)(bars * Bar));

    private static TickSpan Bars(double from, double to) => TickSpan.FromBounds(At(from), At(to));

    /// <summary>Three phrases of four bars, the second divided in two parts.</summary>
    private static OwnPhrases Marked() => OwnPhrases.None.StartAt(At(4)).StartAt(At(8)).StartAt(At(12)).Split(At(6));

    private static string Shape(OwnPhrases phrases) => string.Join(" ", phrases.Phrases.Select(phrase =>
        $"{phrase.Number}:{phrase.Span.Onset.Value / Bar}-{phrase.Span.End.Value / Bar}"
        + (phrase.Name is null ? "" : $"«{phrase.Name}»")
        + string.Concat(phrase.Parts.Select(part => $"[{OwnPhrases.Letter(part.Index, russian: false)}{part.Span.Onset.Value / Bar}-{part.Span.End.Value / Bar}{(part.Name is null ? "" : $"«{part.Name}»")}]"))));

    [Fact]
    public void A_piece_has_no_phrases_until_the_musician_sets_a_boundary()
    {
        Assert.True(OwnPhrases.None.IsEmpty);
        Assert.Empty(OwnPhrases.None.Phrases);
        Assert.Null(OwnPhrases.None.PhraseAt(At(2)));
        Assert.Null(OwnPhrases.None.Neighbour(null, At(2), after: true));
    }

    [Fact]
    public void The_first_phrase_starts_with_the_piece_and_after_the_last_boundary_nothing_is_marked()
    {
        OwnPhrases phrases = OwnPhrases.None.StartAt(At(8)).StartAt(At(4));

        Assert.Equal("1:0-4 2:4-8", Shape(phrases));
        Assert.Equal(2, phrases.PhraseAt(At(5))!.Number);
        Assert.Null(phrases.PhraseAt(At(8)));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.StartAt(Tick.Zero));
    }

    [Fact]
    public void A_boundary_inside_a_phrase_divides_it_and_each_half_keeps_its_parts()
    {
        OwnPhrases phrases = OwnPhrases.None.StartAt(At(8)).Named(Tick.Zero, part: false, "  тема \n снова ").Split(At(2)).Split(At(6));

        Assert.Equal("1:0-8«тема снова»[a0-2][b2-6][c6-8]", Shape(phrases));
        Assert.Equal("1:0-4«тема снова»[a0-2][b2-4] 2:4-8[a4-6][b6-8]", Shape(phrases.StartAt(At(4))));
        // On a part's boundary the phrase's boundary takes its place.
        Assert.Equal("1:0-2«тема снова» 2:2-8[a2-6][b6-8]", Shape(phrases.StartAt(At(2))));
        Assert.Same(phrases, phrases.StartAt(At(8)));
    }

    [Fact]
    public void A_boundary_taken_away_joins_the_phrases_and_the_last_takes_its_phrase_with_it()
    {
        OwnPhrases phrases = Marked().Named(At(4), part: false, "ответ").Named(At(6), part: true, "конец");

        Assert.Equal("1:0-4 2:4-8«ответ»[a4-6][b6-8«конец»] 3:8-12", Shape(phrases));
        // The first has no name: the joined phrase takes the second's; its parts reach the new start.
        Assert.Equal("1:0-8«ответ»[a0-6][b6-8«конец»] 2:8-12", Shape(phrases.Remove(At(4))));
        Assert.Equal("1:0-4 2:4-12«ответ»[a4-6][b6-12«конец»]", Shape(phrases.Remove(At(8))));
        Assert.Equal("1:0-4 2:4-8«ответ»[a4-6][b6-8«конец»]", Shape(phrases.Remove(At(12))));
        OwnPhrases none = phrases.Remove(At(12)).Remove(At(8)).Remove(At(4));
        Assert.Empty(none.Phrases);
        Assert.True(none.IsEmpty);
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Remove(At(5)));
    }

    [Fact]
    public void A_moved_boundary_stays_between_its_neighbours_and_takes_the_name_with_it()
    {
        OwnPhrases phrases = Marked().Named(At(4), part: false, "ответ");

        Assert.Equal("1:0-5 2:5-8«ответ»[a5-6][b6-8] 3:8-12", Shape(phrases.Move(At(4), At(5))));
        Assert.Equal("1:0-4 2:4-8«ответ»[a4-6][b6-8] 3:8-20", Shape(phrases.Move(At(12), At(20))));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Move(At(4), At(8)));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Move(At(8), At(3)));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Move(At(5), At(6)));
    }

    [Fact]
    public void A_phrase_boundary_moved_past_a_parts_boundary_takes_that_part_away()
    {
        OwnPhrases phrases = Marked().Named(At(6), part: true, "конец");

        // Phrase 2 was 4–8 in parts 4–6 and 6–8; its start moved to bar 7 leaves it undivided, and phrase 1 is not divided by it.
        OwnPhrases moved = phrases.Move(At(4), At(7));
        Assert.Equal("1:0-7 2:7-8 3:8-12", Shape(moved));
        Assert.Empty(moved.Cuts);
        Assert.Empty(moved.PartNames);
    }

    [Fact]
    public void A_phrase_is_divided_into_parts_of_one_level_lettered_in_order()
    {
        OwnPhrases phrases = OwnPhrases.None.StartAt(At(16)).Split(At(8)).Split(At(4)).Split(At(12));

        Assert.Equal("1:0-16[a0-4][b4-8][c8-12][d12-16]", Shape(phrases));
        Assert.Equal(["а", "б", "в", "г"], phrases.Phrases[0].Parts.Select(part => OwnPhrases.Letter(part.Index, russian: true)));
        Assert.Same(phrases, phrases.Split(At(8)));
        // Outside every phrase, and on a phrase's own start, there is nothing to divide.
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Split(At(16)));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Split(Tick.Zero));
    }

    [Fact]
    public void A_parts_boundary_moves_within_its_phrase_and_goes_with_the_parts_joined()
    {
        OwnPhrases phrases = OwnPhrases.None.StartAt(At(16)).Split(At(4)).Split(At(8)).Named(At(8), part: true, "повтор");

        Assert.Equal("1:0-16[a0-4][b4-9][c9-16«повтор»]", Shape(phrases.Move(At(8), At(9))));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Move(At(8), At(4)));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Move(At(8), At(16)));
        // The part before has no name: the joined part takes the second's.
        Assert.Equal("1:0-16[a0-4][b4-16«повтор»]", Shape(phrases.Remove(At(8))));
        // One part is the phrase itself: no parts, and no part's name left behind.
        OwnPhrases whole = phrases.Remove(At(8)).Remove(At(4));
        Assert.Equal("1:0-16", Shape(whole));
        Assert.Empty(whole.PartNames);
    }

    [Fact]
    public void A_name_is_given_to_a_phrase_or_a_part_and_a_blank_one_takes_it_away()
    {
        OwnPhrases phrases = Marked().Named(At(4), part: false, "тема").Named(At(4), part: true, "вопрос");

        Assert.Equal("1:0-4 2:4-8«тема»[a4-6«вопрос»][b6-8] 3:8-12", Shape(phrases));
        Assert.Equal("1:0-4 2:4-8[a4-6«вопрос»][b6-8] 3:8-12", Shape(phrases.Named(At(4), part: false, "  ")));
        Assert.Equal("1:0-4 2:4-8«тема»[a4-6][b6-8] 3:8-12", Shape(phrases.Named(At(4), part: true, null)));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Named(At(5), part: false, "нет"));
        Assert.Throws<ArgumentOutOfRangeException>(() => phrases.Named(At(8), part: true, "нет"));
    }

    [Fact]
    public void The_place_stopped_at_is_remembered_as_a_phrase_and_its_part()
    {
        OwnPhrases phrases = Marked();

        Assert.Null(phrases.RememberedPlace);
        OwnPlace part = phrases.Remember(At(7)).RememberedPlace!;
        Assert.Equal((2, 1, Bars(6, 8)), (part.Phrase.Number, part.Part!.Index, part.Span));
        OwnPlace whole = phrases.Remember(At(7)).Remember(At(9)).RememberedPlace!;
        Assert.Equal((3, null, Bars(8, 12)), (whole.Phrase.Number, whole.Part, whole.Span));
        // Where nothing is marked the place kept before stays.
        Assert.Equal(At(8), phrases.Remember(At(9)).Remember(At(30)).Remembered);
        // The phrase goes: nothing to continue with; a boundary moved carries the place.
        Assert.Null(phrases.Remember(At(9)).Remove(At(12)).RememberedPlace);
        Assert.Equal(Bars(9, 12), phrases.Remember(At(9)).Move(At(8), At(9)).RememberedPlace!.Span);
    }

    [Theory]
    // No place: from the cursor, by whole phrases.
    [InlineData(-1, -1, 5.0, true, 8, 12)]
    [InlineData(-1, -1, 5.0, false, 4, 8)]
    [InlineData(-1, -1, 4.0, false, 0, 4)]
    [InlineData(-1, -1, 0.0, false, -1, -1)]
    [InlineData(-1, -1, 20.0, true, -1, -1)]
    // A phrase, or any other place: from its start, by whole phrases.
    [InlineData(4, 8, 0.0, true, 8, 12)]
    [InlineData(4, 8, 0.0, false, 0, 4)]
    [InlineData(5, 7, 0.0, true, 8, 12)]
    [InlineData(8, 12, 0.0, true, -1, -1)]
    // A part: by parts, and past the phrase's last part to the next phrase, whole when it is not divided.
    [InlineData(4, 6, 0.0, true, 6, 8)]
    [InlineData(6, 8, 0.0, true, 8, 12)]
    [InlineData(6, 8, 0.0, false, 4, 6)]
    [InlineData(4, 6, 0.0, false, 0, 4)]
    public void An_arrow_goes_to_the_neighbouring_phrase_and_by_parts_only_from_a_part(int first, int last, double cursor, bool after, int toFirst, int toLast)
    {
        TickSpan? place = first < 0 ? null : Bars(first, last);

        TickSpan? next = Marked().Neighbour(place, At(cursor), after);

        Assert.Equal(toFirst < 0 ? null : Bars(toFirst, toLast), next);
    }

    [Fact]
    public void A_chosen_place_is_a_phrase_or_a_part_only_when_it_is_one_exactly()
    {
        OwnPhrases phrases = Marked();

        Assert.Equal((2, null), (phrases.Matching(Bars(4, 8))!.Phrase.Number, phrases.Matching(Bars(4, 8))!.Part));
        Assert.Equal((2, 0), (phrases.Matching(Bars(4, 6))!.Phrase.Number, phrases.Matching(Bars(4, 6))!.Part!.Index));
        Assert.Null(phrases.Matching(Bars(4, 7)));
        Assert.Null(phrases.Matching(Bars(0, 8)));
    }

    [Fact]
    public void A_place_is_named_by_the_part_that_holds_it_whole_else_by_the_phrase()
    {
        // The second phrase, bars 4 to 8, is divided at bar 6.
        OwnPhrases phrases = Marked().Named(At(4), part: false, "ответ").Named(At(6), part: true, "конец");

        Assert.Equal("конец", phrases.NameOf(Bars(6, 7)));
        Assert.Equal("ответ", phrases.NameOf(Bars(4, 5)));
        Assert.Equal("ответ", phrases.NameOf(Bars(5, 7)));
        // The first phrase has no name, a place across two phrases is in neither, and nothing is marked after the last.
        Assert.Null(phrases.NameOf(Bars(0, 1)));
        Assert.Null(phrases.NameOf(Bars(3, 5)));
        Assert.Null(phrases.NameOf(Bars(40, 41)));
        Assert.Null(OwnPhrases.None.NameOf(Bars(0, 1)));
    }

    [Fact]
    public void Places_put_elsewhere_keep_their_names_and_what_lands_together_is_one()
    {
        OwnPhrases phrases = Marked().Named(Tick.Zero, part: false, "тема").Named(At(4), part: false, "ответ").Remember(At(5));

        // A page of four bars put in at bar 4: everything from there moves on, the first phrase takes the page in.
        OwnPhrases moved = phrases.Placed(PageAt4, PageAt4);
        static Tick PageAt4(Tick tick) => tick >= At(4) ? new Tick(tick.Value + (4 * Bar)) : tick;
        Assert.Equal("1:0-8«тема» 2:8-12«ответ»[a8-10][b10-12] 3:12-16", Shape(moved));
        Assert.Equal(Bars(8, 10), moved.RememberedPlace!.Span);

        // The music of bars 4–8 is gone: phrase 2 has no place, its boundaries are one.
        OwnPhrases shorter = phrases.Placed(Without5To8, Without5To8);
        static Tick Without5To8(Tick tick) => tick > At(4) && tick <= At(8) ? At(4) : tick;
        Assert.Equal("1:0-4«тема» 2:4-12«ответ»", Shape(shorter));
    }

    [Fact]
    public void What_a_merge_left_where_no_phrase_holds_it_reads_as_nothing_and_goes_with_the_next_edit()
    {
        OwnPhrases merged = OwnPhrases.Of(OwnPhrases.InRow([At(4)]), [At(2), At(4), At(9)], [new PhraseName(At(7), "нет")], [new PhraseName(At(9), "нет")], At(30));

        Assert.Equal("1:0-4[a0-2][b2-4]", Shape(merged));
        Assert.Equal([At(2), At(4), At(9)], merged.Cuts);
        Assert.Null(merged.RememberedPlace);

        OwnPhrases edited = merged.StartAt(At(8));
        Assert.Equal([At(2)], edited.Cuts);
        Assert.Empty(edited.Names);
        Assert.Empty(edited.PartNames);
    }

    [Fact]
    public void Phrases_past_the_end_of_a_shorter_piece_are_not_shown()
    {
        Assert.Equal([1, 2], Marked().Within(At(10)).Select(static phrase => phrase.Number));
    }

    /// <summary>
    /// Andrei's answer 2 of 22.12 (brief 4.3.11, 4.3.18): after the last boundary the piece is unmarked, and that rest is no
    /// phrase; the musician closes the last phrase with a boundary at the piece's end.
    /// </summary>
    [Fact]
    public void The_last_phrase_is_closed_only_by_a_boundary_at_the_pieces_end()
    {
        OwnPhrases open = Marked().In(At(16));
        OwnPhrases closed = Marked().StartAt(At(16)).In(At(16));

        Assert.False(open.ToEnd);
        Assert.Equal("1:0-4 2:4-8[a4-6][b6-8] 3:8-12", Shape(open));
        Assert.Null(open.PhraseAt(At(13)));
        Assert.True(closed.ToEnd);
        Assert.Equal("1:0-4 2:4-8[a4-6][b6-8] 3:8-12 4:12-16", Shape(closed));
        Assert.NotEqual(Marked().StartAt(At(16)), closed);
        Assert.False(OwnPhrases.Of([], [], [], [], null, toEnd: true).ToEnd);
    }

    [Theory]
    [InlineData(null, 13.0)]
    [InlineData(null, 16.0)]
    [InlineData(8, 0.0)]
    public void No_arrow_goes_into_the_unmarked_rest_after_the_last_boundary(int? first, double cursor)
    {
        TickSpan? place = first is int from ? Bars(from, 12) : null;

        Assert.Null(Marked().In(At(16)).Neighbour(place, At(cursor), after: true));
        // From inside the rest, back goes to the last phrase the musician set.
        Assert.Equal(Bars(8, 12), Marked().In(At(16)).Neighbour(null, At(14), after: false));
    }

    [Fact]
    public void A_closed_last_phrase_ends_where_the_piece_ends_now()
    {
        OwnPhrases closed = Marked().StartAt(At(16)).Split(At(14)).In(At(16));

        // The piece grew (a page put in) or shrank (its notes read again): the last phrase still runs to its end.
        Assert.Equal("1:0-4 2:4-8[a4-6][b6-8] 3:8-12 4:12-20[a12-14][b14-20]", Shape(closed.In(At(20))));
        Assert.True(closed.In(At(20)).ToEnd);
        Assert.Equal("1:0-4 2:4-8[a4-6][b6-8] 3:8-12 4:12-13", Shape(closed.In(At(13))));
        // An unmarked rest stays unmarked whatever the piece's end, and grows or shrinks with it.
        OwnPhrases open = Marked();
        Assert.Same(open, open.In(At(20)));
        // A piece that ends before the boundary before the last cannot hold the mark; one with no notes yet keeps it.
        Assert.False(closed.In(At(10)).ToEnd);
        Assert.Same(closed, closed.In(Tick.Zero));
    }

    [Fact]
    public void An_edit_that_takes_the_last_boundary_from_the_pieces_end_leaves_the_rest_unmarked()
    {
        OwnPhrases closed = Marked().StartAt(At(16)).In(At(16));

        Assert.False(closed.Remove(At(16)).ToEnd);
        Assert.Equal("1:0-4 2:4-8[a4-6][b6-8] 3:8-12", Shape(closed.Remove(At(16))));
        Assert.False(closed.Move(At(16), At(15)).ToEnd);
        Assert.Equal(At(15), closed.Move(At(16), At(15)).Phrases[^1].Span.End);
        // Every other edit keeps the last phrase closed: a boundary inside it, one before it moved or taken away, a part, a name, the place.
        Assert.All(
            (OwnPhrases[])[closed.StartAt(At(14)), closed.Move(At(12), At(13)), closed.Remove(At(12)), closed.Split(At(14)), closed.Named(At(12), part: false, "кода"), closed.Remember(At(13)), closed.Placed(static tick => tick, static tick => tick)],
            static edited => Assert.True(edited.ToEnd));
        Assert.Equal("1:0-4 2:4-8[a4-6][b6-8] 3:8-12 4:12-14 5:14-16", Shape(closed.StartAt(At(14))));
        Assert.Equal("1:0-4 2:4-8[a4-6][b6-8] 3:8-16", Shape(closed.Remove(At(12))));
    }

    [Fact]
    public void Equal_marks_are_equal_phrases()
    {
        Assert.Equal(Marked(), Marked());
        Assert.NotEqual(Marked(), Marked().Named(Tick.Zero, part: false, "тема"));
        Assert.Equal(OwnPhrases.None, Marked().Remove(At(12)).Remove(At(8)).Remove(At(4)));
    }
}