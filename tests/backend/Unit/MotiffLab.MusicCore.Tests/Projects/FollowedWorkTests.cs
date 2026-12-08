using MotiffLab.MusicCore.Analysis.Phrasing;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Performance.ReadingCarryTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The player's work in ticks following the music when other Notes become the working ones (v1.5 c-11b; the v1.4 plan's
/// answer 5): bookmarks, phrase boundaries, resume points and ideas placed by bars, a place in a bar with no match kept where
/// the music before it went and told, the bars title of a bookmark, the versions compared, and the line of the toast in both
/// languages.
/// </summary>
public class FollowedWorkTests
{
    private static readonly DateTimeOffset s_now = new(2026, 11, 26, 9, 0, 0, TimeSpan.Zero);

    private const int Bar = 4 * 480;

    private static TickSpan Bars(int first, int last) => TickSpan.FromBounds(new Tick((first - 1) * Bar), new Tick(last * Bar));

    /// <summary>A piece read as <paramref name="working"/>, with other Notes "n_2" read as <paramref name="other"/>.</summary>
    private static Project Piece(string working, string other) =>
        Project.Create("p_1", "a.musicxml", ReadingXml(working), s_now)
            .AddNotes(new OtherNotes("n_2", "b.musicxml", ReadingXml(other), new NotesProvenance(NotesProvenance.Import)));

    private static Project Bookmarked(Project project, params TickSpan[] spans) => spans.Aggregate(project, static (marked, span) =>
        marked.AddBookmark(new Bookmark(marked.NextBookmarkId(IdSource.Numbered), "Mine", BookmarkCategory.PractiseId, span, FromPhrase: false, s_now)));

    [Fact]
    public void Bookmarks_phrase_boundaries_resume_points_and_ideas_move_with_their_bars_and_back()
    {
        Project project = Bookmarked(Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5"), Bars(2, 2)) with
        {
            Phrases = PhraseEdits.None.Adding([new Tick(Bar + 480)]).Removing([new Tick(Bar)]),
            ShortPhrases = PhraseEdits.None.Adding([new Tick(960)]),
            ResumePoints = [ResumePoint.Start("r_0001", s_now).Touch(new SavedPassage(Bars(2, 2), SelectionFilter.All), s_now)],
            Observations = [Observation.Create("o_0001", new SavedPassage(Bars(1, 1), SelectionFilter.All), null, "Idea", "Lighter here", s_now)],
        };

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Equal(Bars(3, 3), Assert.Single(swapped.Bookmarks).Span);
        Assert.Equal(PhraseEdits.None.Adding([new Tick(2 * Bar + 480)]).Removing([new Tick(2 * Bar)]), swapped.Phrases);
        Assert.Equal([new Tick(Bar + 960)], swapped.ShortPhrases.Added);
        ResumePoint point = Assert.Single(swapped.ResumePoints);
        Assert.Equal((new Tick(2 * Bar), Bars(3, 3)), (point.At, point.Passage!.Span));
        Assert.Equal(Bars(2, 2), Assert.Single(swapped.Observations).Phrase.Span);
        Assert.Equal((1, 2, 1, 0), (followed!.Bookmarks, followed.Phrases, followed.Ideas, followed.Near));
        Assert.Equal("moved with their bars: 1 bookmark, 2 phrase boundaries, 1 idea", followed.Text(Words.English));
        Assert.Equal("перенесено по тактам: 1 закладка, 2 границы фраз, 1 идея", followed.Text(Words.Russian));

        Project back = swapped.MakeWorking("n_1", out _);
        Assert.Equal(project.Bookmarks, back.Bookmarks);
        Assert.Equal((project.Phrases, project.ShortPhrases), (back.Phrases, back.ShortPhrases));
        Assert.Equal(project.ResumePoints, back.ResumePoints);
    }

    [Fact]
    public void The_places_of_the_path_move_with_their_bars_and_back_and_two_landing_on_one_span_are_one()
    {
        // Decision record 0040: the path memory follows the working notes as the bookmarks do, and tells nothing.
        Project project = Piece("E4 F4 G4 A4 | B4 C5 D5 E5 | F5 G5 A5 B5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | F5 G5 A5 B5")
            .WithPathStep(Bars(2, 3), PathDoor.Listen, s_now)
            .WithPathStep(Bars(2, 3), PathDoor.HowToPlay, s_now.AddMinutes(1));

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        PathPlace place = Assert.Single(swapped.PathPlaces);
        Assert.Equal((Bars(3, 4), PathDoor.HowToPlay), (place.Span, place.Last));
        Assert.Equal([PathDoor.Listen, PathDoor.HowToPlay], place.Doors);
        Assert.Null(followed!.Text(Words.English));
        Assert.Equal(project.PathPlaces, swapped.MakeWorking("n_1", out _).PathPlaces);

        Project two = Piece("E4 F4 G4 A4 | B4 C5 D5 E5 | F5 G5 A5 B5", "E4 F4 G4 A4 | F5 G5 A5 B5")
            .WithPathStep(Bars(2, 2), PathDoor.Listen, s_now)
            .WithPathStep(Bars(1, 1), PathDoor.Own, s_now.AddMinutes(2));
        IReadOnlyList<PathPlace> places = two.WithPathStep(Bars(3, 3), PathDoor.Understand, s_now.AddMinutes(1)).MakeWorking("n_2", out _).PathPlaces;
        Assert.Equal([Bars(1, 1), Bars(2, 2)], places.Select(static each => each.Span));
        Assert.Equal([PathDoor.Listen, PathDoor.Understand], places[1].Doors);
        Assert.Equal(PathDoor.Understand, places[1].Last);
    }

    [Fact]
    public void A_phrase_anchor_moves_with_its_bars_and_keeps_its_id_when_nothing_else_would_follow()
    {
        PhraseAnchor anchor = PhraseAnchor.Mint(Bars(2, 2), []);
        Project project = Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5") with
        {
            MintedAnchors = [anchor],
            ResumePoints = [ResumePoint.Start("r_0001", s_now) with { Anchor = anchor.Id }],
        };

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.NotNull(followed);
        Assert.Equal([anchor with { Span = Bars(3, 3) }], swapped.Anchors);
        Assert.Equal([anchor], swapped.MakeWorking("n_1", out _).Anchors);
    }

    [Fact]
    public void Two_phrase_anchors_placed_on_one_span_become_one_the_smaller_id_with_what_was_on_both()
    {
        PhraseAnchor second = PhraseAnchor.Mint(Bars(2, 2), []), third = PhraseAnchor.Mint(Bars(3, 3), []);
        string smaller = string.CompareOrdinal(second.Id, third.Id) < 0 ? second.Id : third.Id;
        Project project = Piece("E4 F4 G4 A4 | B4 C5 D5 E5 | F5 G5 A5 B5", "E4 F4 G4 A4 | F5 G5 A5 B5") with
        {
            MintedAnchors = [second, third],
            Observations =
            [
                Observation.Create("o_0001", new SavedPassage(Bars(2, 2), SelectionFilter.All), null, "Idea", "Here", s_now) with { Anchor = second.Id },
                Observation.Create("o_0002", new SavedPassage(Bars(3, 3), SelectionFilter.All), null, "Idea", "There", s_now) with { Anchor = third.Id },
            ],
        };

        Project swapped = project.MakeWorking("n_2", out _);

        Assert.Equal([new PhraseAnchor(smaller, Bars(2, 2))], swapped.Anchors);
        Assert.All(swapped.Observations, observation => Assert.Equal(smaller, observation.Anchor));
    }

    [Fact]
    public void A_bookmark_in_a_bar_the_new_notes_have_not_is_kept_by_the_music_before_it_and_told()
    {
        Project project = Bookmarked(Piece("E4 F4 G4 A4 | B4 C5 D5 E5 | F5 G5 A5 B5", "E4 F4 G4 A4 | F5 G5 A5 B5"), Bars(2, 2), Bars(3, 3));

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Equal([Bars(2, 2), Bars(2, 2)], swapped.Bookmarks.Select(static bookmark => bookmark.Span));
        Assert.Equal((1, 1), (followed!.Bookmarks, followed.Near));
        Assert.Equal([2], followed.NearBars);
        Assert.Equal("moved with their bars: 1 bookmark · in bars with no match, kept by the music before them: 1 (bar 2)", followed.Text(Words.English));
        Assert.Equal("перенесено по тактам: 1 закладка · в тактах без пары оставлено рядом: 1 (такт 2)", followed.Text(Words.Russian));
    }

    [Fact]
    public void Bars_that_stay_where_they_were_tell_nothing_and_no_work_follows_nothing()
    {
        Project same = Bookmarked(Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "E4 F4 G4 A4 | B4 C5 D5 D5"), Bars(2, 2));
        Project none = Piece("E4 F4 G4 A4", "C4 E4 F4 G4 A4") with { ResumePoints = [ResumePoint.Start("r_0001", s_now)] };

        Project kept = same.MakeWorking("n_2", out FollowedWork? followed);
        Project untouched = none.MakeWorking("n_2", out FollowedWork? nothing);

        Assert.Equal(Bars(2, 2), Assert.Single(kept.Bookmarks).Span);
        Assert.Null(followed!.Text(Words.English));
        Assert.Null(nothing);
        Assert.Equal(none.ResumePoints, untouched.ResumePoints);
    }

    [Fact]
    public void A_bookmark_still_titled_by_its_bars_is_titled_by_its_bars_now_in_its_language_and_one_the_player_named_stays()
    {
        Project project = Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5");
        project = new[] { ("bar 2", Bars(2, 2)), ("такты 1–2", Bars(1, 2)), ("bar 2 tricky", Bars(2, 2)), ("Section A, bars 1–2", Bars(1, 2)), ("Раздел A, такты 1–2", Bars(1, 2)) }.Aggregate(project, static (marked, each) =>
            marked.AddBookmark(new Bookmark(marked.NextBookmarkId(IdSource.Numbered), each.Item1, BookmarkCategory.PractiseId, each.Item2, FromPhrase: false, s_now)));

        Project swapped = project.MakeWorking("n_2", out _);

        Assert.Equal(["bar 3", "такты 2–3", "bar 2 tricky", "Section A, bars 2–3", "Раздел A, такты 2–3"], swapped.Bookmarks.Select(static bookmark => bookmark.Title));
    }

    [Fact]
    public void A_version_compared_keeps_its_anchors_dismissed_bars_and_check_flags_on_the_same_music()
    {
        var version = new SavedPerformance("perf_1", "Live", PerformanceSource.Midi, [0x4d], 0, [new Anchor(new Tick(0), 0), new Anchor(new Tick(Bar), 2_000_000)]) { Dismissed = [2] };
        Project project = Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5").AddPerformance(version)
            .WithPerformanceChecks([new CheckFlag(2, CheckSource.Performance, CheckReason.RecordingOctave, Resolved: true)]);

        Project swapped = project.MakeWorking("n_2", out _);

        SavedPerformance compared = Assert.Single(swapped.Performances);
        Assert.Equal([new Anchor(new Tick(Bar), 0), new Anchor(new Tick(2 * Bar), 2_000_000)], compared.Anchors);
        Assert.Equal([3], compared.Dismissed);
        Assert.Equal(new CheckFlag(3, CheckSource.Performance, CheckReason.RecordingOctave, Resolved: true), Assert.Single(swapped.Check!));
    }

    [Fact]
    public void Other_notes_opened_to_be_shown_show_the_work_moved_and_a_draft_reads_them_alone()
    {
        Project project = Bookmarked(Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5"), Bars(2, 2));

        Assert.Equal(Bars(3, 3), Assert.Single(project.ViewOf("n_2").Bookmarks).Span);
        Assert.Equal(Bars(2, 2), Assert.Single(project.ViewOf("n_2", followWork: false).Bookmarks).Span);
        Assert.Equal(Bars(2, 2), Assert.Single(project.Bookmarks).Span);
    }

    [Fact]
    public void Work_on_notes_that_do_not_open_stays_in_its_ticks()
    {
        Project project = Bookmarked(Project.Create("p_1", "a.musicxml", ReadingXml("E4 F4 G4 A4"), s_now)
            .AddNotes(new OtherNotes("n_2", "b.musicxml", "<not music/>"u8.ToArray(), new NotesProvenance(NotesProvenance.Import))), Bars(1, 1));

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Null(followed);
        Assert.Equal(Bars(1, 1), Assert.Single(swapped.Bookmarks).Span);
    }
}