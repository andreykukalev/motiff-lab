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
    private static Note[] Piece(params int[][] bars) =>
        [.. bars.SelectMany((pitches, bar) => pitches
            .Select((pitch, beat) => (pitch, beat))
            .Where(static entry => entry.pitch > 0)
            .Select(entry => ImportedNote.Of($"n{bar + 1}.{entry.beat + 1}", entry.pitch, (bar * Bar) + (entry.beat * Quarter), Quarter)))];

    private static OwnSection Section(double fromBar, double toBar, string? name = null) =>
        new(TickSpan.FromBounds(new Tick((long)((fromBar - 1) * Bar)), new Tick((long)((toBar - 1) * Bar))), name);

    private static (int Bars, int New, string? Repeats)[] Read(Note[] notes, params OwnSection[] sections) =>
        [.. SectionNovelty.Of(notes, MeterMap.Default, StructureAnalyzer.NewMaterialBars(notes, MeterMap.Default), sections).Select(static news => (news.Bars, news.New, news.Repeats?.Name))];

    [Fact]
    public void A_bar_is_new_once_in_the_piece_and_a_bar_moved_whole_is_a_repeat()
    {
        // A = C D E C; B says E G twice; then A a fourth higher.
        Note[] notes = Piece([60, 62, 64, 60], [64, 67, 64, 67], [64, 67, 64, 67], [65, 67, 69, 65]);

        Assert.Equal([(1, 1, null), (2, 1, null), (1, 0, "A")], Read(notes, Section(1, 2, "A"), Section(2, 4, "B"), Section(4, 5, "C")));
    }

    [Fact]
    public void A_repeat_is_told_by_the_earlier_section_it_shares_the_most_bars_with_the_first_of_equals()
    {
        int[] a = [60, 62, 64, 60], b = [64, 67, 60, 67], c = [71, 60, 71, 62];

        Assert.Equal("B", Read(Piece(a, b, c, a, b, c), Section(1, 2, "A"), Section(2, 4, "B"), Section(4, 7, "C"))[2].Repeats);
        Assert.Equal("A", Read(Piece(a, a, a), Section(1, 2, "A"), Section(2, 3, "B"), Section(3, 4, "C"))[2].Repeats);
    }

    [Fact]
    public void A_section_with_a_quarter_of_its_bars_new_is_a_repeat_with_more_it_is_new()
    {
        int[] a = [60, 62, 64, 60], x = [71, 60, 71, 62], y = [50, 80, 50, 81];

        Assert.Equal((4, 1, "A"), Read(Piece(a, a, a, a, x), Section(1, 2, "A"), Section(2, 6))[1]);
        Assert.Equal((4, 2, null), Read(Piece(a, a, a, x, y), Section(1, 2, "A"), Section(2, 6))[1]);
    }

    [Fact]
    public void Only_the_melody_is_compared()
    {
        Note[] notes = Piece([76, 75, 76, 75], [76, 75, 76, 75]);
        Note[] bass = [ImportedNote.Of("b", 45, Bar, Bar)];

        Assert.Equal((1, 0, "A"), Read([.. notes, .. bass], Section(1, 2, "A"), Section(2, 3, "B"))[1]);
    }

    [Fact]
    public void A_whole_bar_note_moved_is_another_note_not_a_repeat()
    {
        Assert.Equal((1, 1, null), Read(Piece([60, 0, 0, 0], [62, 0, 0, 0]), Section(1, 2), Section(2, 3))[1]);
    }

    [Fact]
    public void A_section_from_inside_a_bar_holds_the_bars_that_start_in_it_and_a_silent_one_holds_none()
    {
        // E-own-6, E-own-7: the middle of bar 2 on; bar 4 is silent.
        Note[] notes = Piece([60, 62, 64, 60], [64, 67, 60, 67], [71, 60, 71, 62], [0, 0, 0, 0]);

        Assert.Equal([(2, 2, null), (1, 1, null), (0, 0, null)], Read(notes, Section(1, 2.5), Section(2.5, 4), Section(4, 5)));
    }
}