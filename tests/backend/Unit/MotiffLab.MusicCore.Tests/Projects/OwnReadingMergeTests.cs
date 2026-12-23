using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.OwnReadingTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Two iPads' own chords, keys and sections merged (decision record 0046): place by place, what one device set, changed
/// or took away coming in; said differently of one place, or laid over each other, the copy that won keeps its own and
/// the other copy is kept beside, so nothing the musician set is lost silently.
/// </summary>
public class OwnReadingMergeTests
{
    private static readonly DateTimeOffset s_now = new(2026, 12, 23, 9, 0, 0, TimeSpan.Zero);

    private static readonly OwnKey s_minor = new(Tick.Zero, new MusicalKey(0, KeyMode.Minor));

    private static readonly OwnKey s_major = new(Tick.Zero, new MusicalKey(0, KeyMode.Major));

    private static Project Read(Func<OwnReading, OwnReading> set, Project? piece = null)
    {
        Project project = piece ?? ProjectMergeTests.Piece();
        return project with { OwnReading = set(project.OwnReading) };
    }

    /// <summary>The merge with <paramref name="winner"/> saved later.</summary>
    private static SyncResolution Resolve(Project winner, Project loser, Project? @base) =>
        ProjectSync.Resolve(winner, s_now.AddMinutes(30), loser, s_now, ProjectMergeTests.CopyTitle, "p_copy", null, @base);

    [Fact]
    public void What_two_devices_set_on_different_places_is_all_kept_and_the_same_said_on_both_is_one()
    {
        Project @base = Read(static own => own.WithChord(Chord(0, 1440, 'A', ChordQuality.Minor)));
        Project here = Read(static own => own.WithChord(Chord(1440, 2880, 'E')).WithKey(s_minor).WithSection(Section(0, 2880, "Тема")), @base);
        Project there = Read(static own => own.WithChord(Chord(1440, 2880, 'E') with { At = s_now.AddDays(1) }).WithChord(Chord(4320, 5760, 'C')).WithKey(s_minor).WithSection(Section(2880, 5760)), @base);

        foreach (Project? before in new[] { @base, null })
        {
            foreach ((Project winner, Project loser) in new[] { (here, there), (there, here) })
            {
                SyncResolution resolved = Resolve(winner, loser, before);

                Assert.True(resolved.Merged);
                Assert.Empty(resolved.Conflicts);
                Assert.Null(resolved.PreviousCopy);
                Assert.Equal(["Am", "E", "C"], resolved.Kept.OwnReading.Chords.Select(static chord => chord.Symbol));
                Assert.Equal([s_minor], resolved.Kept.OwnReading.Keys);
                Assert.Equal([Section(0, 2880, "Тема"), Section(2880, 5760)], resolved.Kept.OwnReading.Sections);
            }
        }
    }

    [Fact]
    public void What_one_device_took_away_or_changed_goes_or_changes_on_the_other()
    {
        Project @base = Read(static own => own.WithChord(Chord(0, 1440, 'A')).WithKey(s_minor).WithSection(Section(0, 2880, "Тема")));
        Project cleared = Read(static _ => OwnReading.None, @base);
        Project changed = Read(static own => own.WithChord(Chord(0, 1440, 'E')).WithKey(s_major).WithSection(Section(0, 2880, "Буря")), @base);

        foreach ((Project winner, Project loser) in new[] { (@base with { LargerNotes = 10 }, cleared), (cleared, @base with { LargerNotes = 10 }) })
        {
            SyncResolution resolved = Resolve(winner, loser, @base);
            Assert.Null(resolved.PreviousCopy);
            Assert.True(resolved.Kept.OwnReading.IsEmpty);
        }

        foreach ((Project winner, Project loser) in new[] { (@base with { LargerNotes = 10 }, changed), (changed, @base with { LargerNotes = 10 }) })
        {
            SyncResolution resolved = Resolve(winner, loser, @base);
            Assert.Null(resolved.PreviousCopy);
            Assert.Equal(changed.OwnReading, resolved.Kept.OwnReading);
        }

        // A chord laid over part of the one both had: the part left and the new one come in place of it.
        Project laid = Read(static own => own.WithChord(Chord(720, 1440, 'C')), @base);
        Assert.Equal(laid.OwnReading, Resolve(@base with { LargerNotes = 10 }, laid, @base).Kept.OwnReading);
    }

    [Fact]
    public void One_place_said_differently_on_two_devices_keeps_the_later_copys_word_and_the_other_copy_beside()
    {
        Project @base = ProjectMergeTests.Piece();
        Project here = Read(static own => own.WithChord(Chord(0, 1440, 'E')).WithKey(s_minor).WithSection(Section(0, 2880, "Тема")), @base);
        Project there = Read(static own => own.WithChord(Chord(0, 1440, 'A')).WithKey(s_major).WithSection(Section(0, 2880, "Рефрен")), @base);

        foreach ((Project winner, Project loser) in new[] { (here, there), (there, here) })
        {
            SyncResolution resolved = Resolve(winner, loser, @base);

            Assert.Equal(winner.OwnReading, resolved.Kept.OwnReading);
            Assert.Equal(loser.OwnReading, resolved.PreviousCopy!.OwnReading);
            Assert.Equal(
                ["workspace.ownReading.chords", "workspace.ownReading.keys", "workspace.ownReading.sections"],
                resolved.Conflicts.Select(static conflict => conflict.In).Order());
        }
    }

    [Fact]
    public void Places_that_lie_over_each_other_keep_the_later_copys_whole_and_the_other_copy_beside()
    {
        Project @base = ProjectMergeTests.Piece();
        Project here = Read(static own => own.WithChord(Chord(0, 1440, 'E')).WithSection(Section(0, 2880, "Тема")), @base);
        Project there = Read(static own => own.WithChord(Chord(720, 2160, 'A')).WithChord(Chord(2160, 2880, 'C')).WithSection(Section(2400, 5760)), @base);

        SyncResolution resolved = Resolve(here, there, @base);

        Assert.Equal([Chord(0, 1440, 'E'), Chord(2160, 2880, 'C')], resolved.Kept.OwnReading.Chords);
        Assert.Equal([Section(0, 2880, "Тема")], resolved.Kept.OwnReading.Sections);
        Assert.Equal(there.OwnReading, resolved.PreviousCopy!.OwnReading);
        Assert.Equal(2, resolved.Conflicts.Count);
    }

    [Fact]
    public void What_another_device_set_on_the_notes_until_now_is_found_in_the_new_working_notes_or_waits()
    {
        const int bar = 4 * 480;
        Project @base = FollowedWorkTests.Piece("C4 E4 G4 C5 | D4 F4 A4 D5 | B4 A4 G4 F4", "G4 G4 G4 G4 | C4 E4 G4 C5 | D4 F4 A4 D5") with
        {
            OwnReading = OwnReading.None.WithChord(Chord(bar, 2 * bar, 'D')).WithChord(Chord(2 * bar, 3 * bar, 'G')),
        };
        Project here = @base.MakeWorking("n_2", out _);
        Project there = Read(static own => own.WithChord(Chord(0, bar, 'C')).WithSection(Section(2 * bar, 3 * bar, "Coda")), @base);

        SyncResolution resolved = Resolve(here, there, @base);

        Assert.True(resolved.Merged);
        OwnReading own = resolved.Kept.OwnReading;
        Assert.Equal([Span(bar, 2 * bar), Span(2 * bar, 3 * bar)], own.Chords.Select(static chord => chord.Span));
        Assert.Equal(["C", "D"], own.Chords.Select(static chord => chord.Symbol));
        Assert.Equal(["G", "Coda"], own.Waiting.Select(static word => (word as OwnChord)?.Symbol ?? (word as OwnSection)?.Name));
        Assert.Equal(there.OwnReading, resolved.Kept.MakeWorking("n_1", out _).OwnReading);
        // One gone from what waits on one device is gone on both.
        Project taken = here with { OwnReading = here.OwnReading with { Waiting = [] } };
        Assert.Empty(Resolve(taken, Read(static each => each.WithoutKey(null), here), here).Kept.OwnReading.Waiting);
    }

    [Fact]
    public void What_another_device_set_on_notes_deleted_here_stays_where_it_is_found_and_else_keeps_that_copy_beside()
    {
        const int bar = 4 * 480;
        const string song = "C4 E4 G4 C5 | D4 F4 A4 D5 | B4 A4 G4 F4";
        Project @base = FollowedWorkTests.Piece(song, "C4 E4 G4 C5 | D4 F4 A4 D5") with { OwnReading = OwnReading.None.WithChord(Chord(2 * bar, 3 * bar, 'G')) };
        Project here = @base.MakeWorking("n_2", out _).DeleteNotes("n_1");

        SyncResolution found = Resolve(here, Read(static own => own.WithSection(Section(0, 2 * bar, "Тема")), @base), @base);

        // Said of the notes that are here from now on, with nothing that waits with notes the file has not.
        Assert.True(found.Merged);
        Assert.Equal(OwnReading.None.WithSection(Section(0, 2 * bar, "Тема")), found.Kept.OwnReading);
        Assert.Null(found.PreviousCopy);

        SyncResolution lost = Resolve(here, Read(static own => own.WithSection(Section(2 * bar, 3 * bar, "Coda")), @base), @base);

        Assert.True(lost.Kept.OwnReading.IsEmpty);
        Assert.Equal("Coda", Assert.Single(lost.PreviousCopy!.OwnReading.Sections).Name);
    }

    [Fact]
    public void Notes_deleted_on_the_other_device_leave_what_was_found_and_stay_while_something_set_since_waits_with_them()
    {
        const int bar = 4 * 480;
        Project @base = (FollowedWorkTests.Piece("C4 E4 G4 C5 | D4 F4 A4 D5 | B4 A4 G4 F4", "C4 E4 G4 C5 | D4 F4 A4 D5") with
        {
            OwnReading = OwnReading.None.WithChord(Chord(0, bar, 'C')).WithChord(Chord(2 * bar, 3 * bar, 'G')),
        }).MakeWorking("n_2", out _);
        Project there = Read(static own => own.WithSection(Section(0, bar, "Тема")), @base.DeleteNotes("n_1"));
        Project here = @base with { LastOpened = s_now.AddDays(1) };

        // The chord found stays, said of the notes that are left; the one that waited goes with its notes, as it did there.
        SyncResolution resolved = Resolve(here, there, @base);

        Assert.True(resolved.Merged);
        Assert.Null(resolved.PreviousCopy);
        Assert.Equal(OwnReading.None.WithChord(Chord(0, bar, 'C')).WithSection(Section(0, bar, "Тема")), resolved.Kept.OwnReading);
        Assert.Empty(resolved.Kept.Sources.Notes);

        // One set on those notes since is not lost with them.
        Project first = here.MakeWorking("n_1", out _);
        Project marked = (first with { OwnReading = first.OwnReading.WithSection(Section(2 * bar, 3 * bar, "Coda")) }).MakeWorking("n_2", out _);

        SyncResolution kept = Resolve(marked, there, @base);

        Assert.Equal("n_1", Assert.Single(kept.Kept.Sources.Notes).Id);
        Assert.Equal("Coda", Assert.Single(kept.Kept.OwnReading.Waiting.OfType<OwnSection>()).Name);
        Assert.Equal("Coda", Assert.Single(kept.Kept.MakeWorking("n_1", out _).OwnReading.Sections, static section => section.Name == "Coda").Name);
    }

    [Fact]
    public void The_reading_is_the_players_field_merged_on_the_project_and_compared_between_copies_of_one_piece()
    {
        Assert.Equal(FieldClass.Player, MergeRules.Class(MergeRules.OwnReadingPath));
        Assert.Equal("project", MergeRules.MergedBy(MergeRules.OwnChordsPath));
        Assert.Contains(MergeRules.OwnReadingPath, SamePiece.Compared);
        Project keeper = Read(static own => own.WithChord(Chord(0, 1440, 'E')));
        Assert.True(SamePiece.AddsNothingTo(ProjectMergeTests.Piece(), keeper));
        Assert.False(SamePiece.AddsNothingTo(Read(static own => own.WithChord(Chord(0, 1440, 'A'))), keeper));
    }
}