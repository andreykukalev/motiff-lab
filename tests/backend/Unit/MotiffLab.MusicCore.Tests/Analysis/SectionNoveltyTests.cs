using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>What is new and what comes again by the musician's sections (decision record 0046, section 5; brief 4.7.8).</summary>
public class SectionNoveltyTests
{
    private const long Quarter = 480;
    private const long Bar = 4 * Quarter;

    /// <summary>Quarter notes in 4/4, one array per bar; a 0 pitch is a rest.</summary>
    private static Note[] Piece(Hand? hand, params int[][] bars) =>
        [.. bars.SelectMany((pitches, bar) => pitches
            .Select((pitch, beat) => (pitch, beat))
            .Where(static entry => entry.pitch > 0)
            .Select(entry => ImportedNote.Of($"{hand}{bar + 1}.{entry.beat + 1}", entry.pitch, (bar * Bar) + (entry.beat * Quarter), Quarter) with
            {
                Hand = hand is { } played ? new Attributed<Hand>(played, Attribution.Imported) : null,
            }))];

    private static OwnSection Section(double fromBar, double toBar, string? name = null) =>
        new(TickSpan.FromBounds(new Tick((long)((fromBar - 1) * Bar)), new Tick((long)((toBar - 1) * Bar))), name);

    private static (int Bars, int New, bool IsNew, string? Repeats)[] Read(Note[] notes, params OwnSection[] sections) =>
        [.. SectionNovelty.Of(notes, MeterMap.Default, sections).Select(static news => (news.Bars, news.New, news.IsNew, news.Repeats?.Name))];

    [Fact]
    public void A_figure_a_section_says_twice_is_new_in_it_and_a_bar_moved_whole_is_a_repeat()
    {
        // A = C D E C; B says E G twice; then A a fourth higher.
        Note[] notes = Piece(null, [60, 62, 64, 60], [64, 67, 64, 67], [64, 67, 64, 67], [65, 67, 69, 65]);

        Assert.Equal([(1, 1, false, null), (2, 2, true, null), (1, 0, false, "A")], Read(notes, Section(1, 2, "A"), Section(2, 4, "B"), Section(4, 5, "C")));
    }

    [Fact]
    public void A_repeat_is_told_by_the_earlier_section_it_shares_the_most_bars_with_the_first_of_equals()
    {
        int[] a = [60, 62, 64, 60], b = [64, 67, 60, 67], c = [71, 60, 71, 62];

        Assert.Equal("B", Read(Piece(null, a, b, c, a, b, c), Section(1, 2, "A"), Section(2, 4, "B"), Section(4, 7, "C"))[2].Repeats);
        Assert.Equal("A", Read(Piece(null, a, a, a), Section(1, 2, "A"), Section(2, 3, "B"), Section(3, 4, "C"))[2].Repeats);
    }

    [Fact]
    public void A_section_with_a_quarter_of_its_bars_new_is_a_repeat_with_more_it_is_new()
    {
        int[] a = [60, 62, 64, 60], x = [71, 60, 71, 62], y = [50, 80, 50, 81];

        Assert.False(Read(Piece(null, a, a, a, a, x), Section(1, 2), Section(2, 6))[1].IsNew);
        Assert.True(Read(Piece(null, a, a, a, x, y), Section(1, 2), Section(2, 6))[1].IsNew);
    }

    [Fact]
    public void The_same_notes_shared_out_between_the_hands_otherwise_are_no_repeat()
    {
        int[] turn = [76, 75, 76, 75];
        Note[] one = Piece(Hand.Right, turn), other = [.. Piece(Hand.Left, [0, 0, 0, 0], turn)];

        Assert.Equal((1, 1, true, null), Read([.. one, .. other], Section(1, 2, "A"), Section(2, 3, "B"))[1]);
    }

    [Fact]
    public void A_whole_bar_chord_moved_is_another_chord_not_a_repeat()
    {
        Assert.True(Read(Piece(null, [60, 0, 0, 0], [62, 0, 0, 0]), Section(1, 2), Section(2, 3))[1].IsNew);
    }

    [Fact]
    public void A_section_from_inside_a_bar_holds_the_bars_that_start_in_it_and_a_silent_one_holds_none()
    {
        // E-own-6, E-own-7: the middle of bar 2 on; bar 4 is silent.
        Note[] notes = Piece(null, [60, 62, 64, 60], [64, 67, 60, 67], [71, 60, 71, 62], [0, 0, 0, 0]);

        Assert.Equal([(2, 2, false, null), (1, 1, true, null), (0, 0, false, null)], Read(notes, Section(1, 2.5), Section(2.5, 4), Section(4, 5)));
    }

    [Fact]
    public void A_pickup_before_the_first_section_is_not_music_before_it()
    {
        // E-own-6: one quarter before bar 1.
        Note[] notes = [.. new[] { 60, 62, 64, 60, 62, 64, 60, 62, 64 }.Select((pitch, index) => ImportedNote.Of($"n{index}", pitch, index * Quarter, Quarter))];
        var meter = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(4, 4))], Quarter);
        OwnSection[] sections = [new(TickSpan.FromBounds(new Tick(Quarter), new Tick(Quarter + Bar)), "A"), new(TickSpan.FromBounds(new Tick(Quarter + Bar), new Tick(Quarter + (2 * Bar))), "B")];

        Assert.True(SectionNovelty.Of(notes, meter, sections)[0].Opening);
    }
}