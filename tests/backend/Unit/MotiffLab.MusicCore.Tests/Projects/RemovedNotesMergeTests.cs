using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.OriginalOperationsTests;
using static MotiffLab.MusicCore.Tests.Projects.RemovedNotesTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Notes removed on one iPad while the other has them (#1435): the exchange neither brings them back nor loses what the other
/// did in them meanwhile, whichever copy was saved last (<see cref="RemovedNotesMerge"/>).
/// </summary>
public class RemovedNotesMergeTests
{
    private static readonly OwnPhrases s_later = OwnPhrases.Of([Span(0, 2), Span(2, 4), Span(5, 6)], [], [new PhraseName(new Tick(0), "Тема")], [], null);

    /// <summary>The two copies meet: <paramref name="here"/>, with the PDF, and <paramref name="online"/> as it was sent.</summary>
    private static SyncResolution Meet(Project here, Project online, Project? @base, bool hereLast)
    {
        SyncResolution met = ProjectSync.Resolve(here, s_removed.AddHours(hereLast ? 2 : 1), Sent(online), s_removed.AddHours(hereLast ? 1 : 2), "{0} (2)", "p_copy", HoldingDevice.Ipad, @base is null ? null : Sent(@base));
        Assert.True(met.Merged);
        // What is kept is a file that opens, here and once sent.
        Assert.Equal(ProjectFile.Write(met.Kept), ProjectFile.Write(RoundTrip(met.Kept)));
        Assert.Equal(met.Kept.HasNotes, Sent(met.Kept).HasNotes);
        return met;
    }

    private static Project Sent(Project project) => RoundTrip(project.ForOnline()!);

    /// <summary>What the other iPad did meanwhile in the notes: a phrase, a finger, a correction undone.</summary>
    private static Project Practised(Project project) => project with
    {
        Phrases = s_later,
        Edits = NoteEditLog.Empty,
        Marks = project.Marks with { Fingering = [.. project.Marks.Fingering, new Fingering("P1-1", 1)] },
    };

    [Theory]
    [InlineData(true, true)]
    [InlineData(true, false)]
    [InlineData(false, true)]
    [InlineData(false, false)]
    public void Notes_removed_here_stay_removed_with_what_the_other_ipad_did_in_them(bool removedHere, bool hereLast)
    {
        Project @base = RoundTrip(Worked());
        Project removed = @base.RemoveNotes("n_1", s_removed), practised = Practised(@base);

        SyncResolution met = removedHere ? Meet(removed, practised, @base, hereLast) : Meet(practised, removed, @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.False(met.Kept.HasNotes);
        Assert.Equal(s_pdf, met.Kept.Document);
        Assert.Equal(s_later, met.Kept.Phrases);
        Project back = met.Kept.WithNotesBack("n_1");
        Assert.Equal(practised.Source, back.Source);
        Assert.Equal((practised.Marks, practised.Edits), (back.Marks, back.Edits));
        Assert.Equal(@base.DocumentPages, back.DocumentPages);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Notes_removed_on_both_are_removed_once(bool hereLast)
    {
        Project @base = RoundTrip(Worked());

        SyncResolution met = Meet(@base.RemoveNotes("n_1", s_removed), Practised(@base).RemoveNotes("n_1", s_removed.AddMinutes(5)), @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.Equal(s_removed.AddMinutes(5), Assert.Single(met.Kept.Sources.RemovedNotes).At);
        Assert.Equal(s_later, met.Kept.WithNotesBack("n_1").Phrases);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Notes_brought_back_on_one_ipad_come_back_on_the_other(bool hereLast)
    {
        Project @base = RoundTrip(Worked().RemoveNotes("n_1", s_removed));
        Project marked = @base with { DocumentMarks = @base.DocumentMarks.AddBookmark(2, "Реприза", s_removed, IdSource.Numbered) };

        SyncResolution met = Meet(marked, @base.WithNotesBack("n_1"), @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.Equal(("n_1", 0), (met.Kept.NotesId, met.Kept.Sources.RemovedNotes.Count));
        Assert.True(met.Kept.HasNotes);
        Assert.Equal(Worked().Marks, met.Kept.Marks);
        Assert.Equal(2, met.Kept.DocumentMarks.Bookmarks.Count);
    }

    [Theory]
    [InlineData(true, true)]
    [InlineData(true, false)]
    [InlineData(false, true)]
    [InlineData(false, false)]
    public void Notes_read_again_after_a_removal_meet_the_work_done_in_the_ones_before(bool readHere, bool hereLast)
    {
        Project @base = RoundTrip(Worked());
        Project removed = @base.RemoveNotes("n_1", s_removed);
        Project again = RoundTrip(removed.ReadAgain(Read(removed, @base.Source)).Project), practised = Practised(@base);

        SyncResolution met = readHere ? Meet(again, practised, @base, hereLast) : Meet(practised, again, @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.Equal(("n_2", s_later), (met.Kept.NotesId, met.Kept.Phrases));
        RemovedNotes kept = Assert.Single(met.Kept.Sources.RemovedNotes);
        Assert.Equal((practised.Marks, practised.Edits), (kept.Notes.Marks, kept.Notes.Edits));
        Assert.Empty(met.Kept.Sources.Notes);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Without_a_common_copy_a_removal_stands_and_nothing_is_lost(bool hereLast)
    {
        Project project = RoundTrip(Worked());

        SyncResolution met = Meet(project.RemoveNotes("n_1", s_removed), project with { Phrases = s_later }, null, hereLast);

        Assert.False(met.Kept.HasNotes);
        Assert.Equal(s_later, met.Kept.WithNotesBack("n_1").Phrases);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void A_mark_both_changed_differently_keeps_the_other_copy_beside(bool hereLast)
    {
        Project @base = RoundTrip(Worked());
        string note = @base.Marks.Fingering[0].NoteId;
        Project Fingered(int finger) => @base with { Marks = @base.Marks with { Fingering = [new Fingering(note, finger)] } };

        SyncResolution met = Meet(Fingered(1).RemoveNotes("n_1", s_removed), Fingered(2), @base, hereLast);

        Assert.False(met.Kept.HasNotes);
        Assert.NotNull(met.PreviousCopy);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Other_notes_made_the_main_ones_meanwhile_stay_when_the_ones_before_were_removed(bool hereLast)
    {
        Project worked = Worked();
        Project @base = RoundTrip(worked.AddNotes(Read(worked, worked.Source)));

        SyncResolution met = Meet(@base.RemoveNotes("n_1", s_removed), @base.MakeWorking("n_2", out _), @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.Equal(("n_2", worked.Phrases), (met.Kept.NotesId, met.Kept.Phrases));
        Assert.Equal("n_1", Assert.Single(met.Kept.Sources.RemovedNotes).Notes.Id);
        Assert.Empty(met.Kept.Sources.Notes);
    }

    [Fact]
    public void A_piece_whose_other_notes_were_read_from_its_pdf_opens_without_it_and_keeps_their_pages_where_it_is()
    {
        Project worked = Worked();
        Project here = RoundTrip(worked.AddNotes(Read(worked, worked.Source)));

        Assert.Null(Assert.Single(Sent(here).Sources.Notes).Pages);
        Project pulled = ProjectSync.Pulled(Sent(here), here, HoldingDevice.Ipad);
        Assert.Equal(here.Sources.Notes[0].Pages, pulled.Sources.Notes[0].Pages);
        Assert.Equal(here.DocumentPages, pulled.DocumentPages);
    }

    [Fact]
    public void A_copy_with_removed_notes_of_its_own_adds_something()
    {
        Project project = RoundTrip(Worked()), removed = project.RemoveNotes("n_1", s_removed);

        Assert.False(SamePiece.AddsNothingTo(removed, project, joining: false));
        Assert.False(SamePiece.AddsNothingTo(project, removed, joining: false));
        Assert.True(SamePiece.AddsNothingTo(removed, RoundTrip(removed), joining: false));
    }
}
