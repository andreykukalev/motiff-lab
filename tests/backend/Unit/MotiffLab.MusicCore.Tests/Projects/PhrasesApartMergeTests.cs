using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.ProjectMergeTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Two iPads' phrases and trials brought together (docs/project-file.md, "Version 28"; test 34 of the assignment of
/// 2026-12-29): each is known by where it starts, and one that would lie over another is a conflict, never cut.
/// </summary>
public class PhrasesApartMergeTests
{
    private const long Bar = 1920;

    private static TickSpan Bars(int from, int to) => TickSpan.FromBounds(new Tick(from * Bar), new Tick(to * Bar));

    private static Project With(params (int From, int To)[] phrases) =>
        Piece() with { Phrases = OwnPhrases.Of(phrases.Select(static each => Bars(each.From, each.To)), [], [], [], null) };

    private static string Merged(Project here, Project online, Project? @base, params string[] conflicts)
    {
        MergedProject merged = Assert.IsType<MergedProject>(ProjectMerge.Merged(here, online, @base));
        Assert.Equal(conflicts.Select(static id => new MergeConflict("workspace.phrases.spans", id)), merged.Conflicts.Where(static each => each.In == "workspace.phrases.spans"));
        return string.Join(" ", merged.Project.Phrases.Spans.Select(static span => $"{span.Onset.Value / Bar}-{span.End.Value / Bar}"));
    }

    [Fact]
    public void Phrases_set_apart_on_two_ipads_are_both_there()
    {
        Assert.Equal("0-2 4-6", Merged(With((4, 6)), With((0, 2)), With()));
        // They may touch, and one the same on both is one.
        Assert.Equal("0-2 2-4 4-6", Merged(With((0, 2), (2, 4)), With((0, 2), (4, 6)), With((0, 2))));
        Assert.Equal("0-2 4-6", Merged(With((0, 2)), With((4, 6)), @base: null));
    }

    [Fact]
    public void One_over_a_kept_one_is_a_conflict_and_the_kept_one_stays_whole()
    {
        Assert.Equal("4-8", Merged(With((4, 8)), With((6, 10)), With(), "11520"));
        Assert.Equal("4-8", Merged(With((4, 8)), With((4, 6)), With(), "7680"));
        // Of two on the other side only the one with no room is left out.
        Assert.Equal("0-2 4-8", Merged(With((4, 8)), With((0, 2), (6, 10)), With(), "11520"));
    }

    [Fact]
    public void A_change_on_one_side_wins_over_what_both_agreed_on()
    {
        Project before = With((0, 2), (4, 6));

        Assert.Equal("0-2 4-8", Merged(before, With((0, 2), (4, 8)), before));
        Assert.Equal("0-2", Merged(before, With((0, 2)), before));
        Assert.Equal("4-6", Merged(With((4, 6)), before, before));
        // Taken away here and made longer there: the longer one stays, as a changed bookmark does.
        Assert.Equal("0-2 4-8", Merged(With((0, 2)), With((0, 2), (4, 8)), before));
        // Made longer there up to where another was set here: mine stays, and the phrase is as both had it.
        Assert.Equal("0-2 4-6 6-7", Merged(With((0, 2), (4, 6), (6, 7)), With((0, 2), (4, 8)), before, "7680"));
    }

    [Fact]
    public void A_shared_line_moved_on_one_side_moves_for_both_phrases()
    {
        Project before = With((0, 4), (4, 8));

        Assert.Equal("0-3 3-8", Merged(before, With((0, 3), (3, 8)), before));
        Assert.Equal("0-3 3-8 10-12", Merged(With((0, 4), (4, 8), (10, 12)), With((0, 3), (3, 8)), before));
    }

    [Fact]
    public void The_last_phrase_is_closed_at_the_pieces_end_when_the_copy_it_is_from_says_so()
    {
        Project before = With((0, 4));
        Project closed = before with { Phrases = OwnPhrases.Of([Bars(0, 4), Bars(12, 16)], [], [], [], null, toEnd: true) };

        Project merged = Assert.IsType<MergedProject>(ProjectMerge.Merged(With((0, 4), (6, 8)), closed, before)).Project;
        Assert.True(merged.Phrases.ToEnd);
        Assert.Equal(3, merged.Phrases.Spans.Count);
    }

    [Fact]
    public void Trials_come_together_by_their_place_the_same_way()
    {
        static PlaceTrial Trial(int from, int to, string variant) => new(Bars(from, to), $$"""{"onset":{{from * Bar}},"duration":{{(to - from) * Bar}},"draft":"d_1","variant":"{{variant}}"}""");
        Project before = Piece() with { Tries = [Trial(0, 2, "va_1")] };
        Project here = before with { Tries = [Trial(0, 2, "va_1"), Trial(4, 6, "va_2")] };
        Project online = before with { Tries = [Trial(0, 2, "va_3"), Trial(5, 7, "va_4")] };

        MergedProject merged = Assert.IsType<MergedProject>(ProjectMerge.Merged(here, online, before));

        Assert.Equal([Trial(0, 2, "va_3"), Trial(4, 6, "va_2")], merged.Project.Tries);
        Assert.Contains(new MergeConflict("workspace.tries", "9600"), merged.Conflicts);
    }

    /// <summary>What a musician called a phrase and how they cut it is never lost without a word: it goes with its phrase, whichever copy the phrase is from.</summary>
    [Fact]
    public void A_phrase_taken_away_on_one_side_and_made_longer_on_the_other_stays_with_its_name_and_parts()
    {
        Project before = Named("Тема", [5], (0, 2), (4, 6));
        Project longer = Named("Тема", [5], (0, 2), (4, 8));
        Project gone = With((0, 2));

        foreach ((Project here, Project online) in new[] { (longer, gone), (gone, longer) })
        {
            Assert.Equal("0-2 4-8", Merged(here, online, before));
            OwnPhrase kept = Assert.IsType<MergedProject>(ProjectMerge.Merged(here, online, before)).Project.Phrases.Phrases[1];
            Assert.Equal(("Тема", 2), (kept.Name, kept.Parts.Count));
        }
    }

    [Fact]
    public void A_phrase_taken_away_on_one_side_and_named_anew_on_the_other_stays()
    {
        Project before = Named("Тема", [], (0, 2), (4, 6));
        Project named = Named("Побочная", [], (0, 2), (4, 6));

        Assert.Equal("0-2 4-6", Merged(named, With((0, 2)), before));
        Assert.Equal("Побочная", Assert.IsType<MergedProject>(ProjectMerge.Merged(With((0, 2)), named, before)).Project.Phrases.Phrases[1].Name);
    }

    [Fact]
    public void The_phrase_kept_of_two_over_one_another_does_not_take_the_other_ones_name_and_parts()
    {
        MergedProject merged = Assert.IsType<MergedProject>(ProjectMerge.Merged(With((4, 8)), Named("Чужое", [5], (4, 6)), Piece()));

        OwnPhrase kept = Assert.Single(merged.Project.Phrases.Phrases);
        Assert.Equal((Bars(4, 8), null, 0), (kept.Span, kept.Name, kept.Parts.Count));
    }

    /// <summary>Phrases of which the last one is called <paramref name="name"/> and cut at the bars <paramref name="cuts"/>.</summary>
    private static Project Named(string name, int[] cuts, params (int From, int To)[] phrases) => With(phrases) with
    {
        Phrases = OwnPhrases.Of(
            phrases.Select(static each => Bars(each.From, each.To)),
            cuts.Select(static bar => new Tick(bar * Bar)),
            [new PhraseName(new Tick(phrases[^1].From * Bar), name)],
            [],
            null),
    };
}