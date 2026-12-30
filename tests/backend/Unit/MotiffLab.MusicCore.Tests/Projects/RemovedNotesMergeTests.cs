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

    /// <summary>#1496: what was drawn on the PDF's pages on one iPad stays, though the other removed the notes meanwhile.</summary>
    [Theory]
    [InlineData(true, true)]
    [InlineData(true, false)]
    [InlineData(false, true)]
    [InlineData(false, false)]
    public void Drawings_on_the_pages_meet_a_removal_of_the_notes(bool removedHere, bool hereLast)
    {
        Project @base = RoundTrip(Worked());
        InkStroke stroke = new("k1", InkTool.Pen, InkColour.Graphite, 0.16, new Tick(1), 0.25, 3, [0, 0, 0.5, 1, 1, 0.5], 0.5);
        Project removed = @base.RemoveNotes("n_1", s_removed), drawn = @base with { DocumentMarks = @base.DocumentMarks.WithInk([stroke]) };

        SyncResolution met = removedHere ? Meet(removed, drawn, @base, hereLast) : Meet(drawn, removed, @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.False(met.Kept.HasNotes);
        Assert.Equal(drawn.DocumentMarks, met.Kept.DocumentMarks);
        Assert.Equal(drawn.DocumentMarks, met.Kept.WithNotesBack("n_1").DocumentMarks);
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

    /// <summary>A piece of notes alone, or beside its PDF, with other notes: one iPad removed those, the other made them the main ones and worked in them.</summary>
    [Theory]
    [InlineData(true, true)]
    [InlineData(true, false)]
    [InlineData(false, true)]
    [InlineData(false, false)]
    public void Other_notes_removed_on_one_ipad_stay_where_the_other_made_them_the_main_ones(bool pdf, bool hereLast)
    {
        Project alone = Project.Create("p_1", "minuet.musicxml", Original(), s_now);
        Project project = pdf ? alone.WithDocument(s_pdf, Pages(Original())) : alone;
        Project @base = RoundTrip(project.AddNotes(new OtherNotes("n_2", "minuet.musicxml", Original(), new NotesProvenance(NotesProvenance.Import))));
        Project main = @base.MakeWorking("n_2", out _) with { Phrases = s_later };

        SyncResolution met = Meet(@base.RemoveNotes("n_2", s_removed), main, @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.Equal(("n_2", s_later), (met.Kept.NotesId, met.Kept.Phrases));
        Assert.True(met.Kept.HasNotes);
        Assert.Equal("n_1", Assert.Single(met.Kept.Sources.Notes).Id);
        Assert.Empty(met.Kept.Sources.RemovedNotes);

        // Made the main ones and then removed there too, they go.
        if (pdf)
        {
            Assert.Equal("n_2", Meet(@base.RemoveNotes("n_2", s_removed.AddMinutes(5)), main.RemoveNotes("n_2", s_removed), @base, hereLast).Kept.WaitedFor()?.Notes.Id);
        }
    }

    [Theory]
    [InlineData(true, true)]
    [InlineData(true, false)]
    [InlineData(false, true)]
    [InlineData(false, false)]
    public void Notes_removed_on_one_ipad_stay_where_the_other_took_the_pdf_away(bool removedHere, bool hereLast)
    {
        Project @base = RoundTrip(Worked());
        Project removed = @base.RemoveNotes("n_1", s_removed), bare = RoundTrip(@base.RemoveOriginal(PieceOriginal.DocumentId, s_removed));

        (Project here, Project online) = removedHere ? (removed, bare) : (bare, removed);
        SyncResolution met = ProjectSync.Resolve(here, s_removed.AddHours(hereLast ? 2 : 1), Sent(online), s_removed.AddHours(hereLast ? 1 : 2), "{0} (2)", "p_copy", HoldingDevice.Ipad, Sent(@base));

        // The piece opens whatever came of it, and its notes are in it or in the copy beside.
        Project kept = RoundTrip(met.Kept);
        Assert.Contains((Project[])[kept, .. met.PreviousCopy is { } beside ? [RoundTrip(beside)] : Array.Empty<Project>()],
            static piece => piece.Source.AsSpan().SequenceEqual(Worked().Source) || piece.WaitedFor()?.Notes.Music.AsSpan().SequenceEqual(Worked().Source) == true);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Notes_that_said_the_title_are_removed_beside_a_tag_given_on_the_other_ipad(bool hereLast)
    {
        Project @base = RoundTrip(Project.Create("p_1", "scan7.musicxml", Original(), s_now).WithDocument(s_pdf, Pages(Original())));
        Project tagged = @base with { Metadata = new PieceMetadata(null, null, ["этюд"], []) };

        SyncResolution met = Meet(@base.RemoveNotes("n_1", s_removed), tagged, @base, hereLast);

        Assert.Null(met.PreviousCopy);
        Assert.False(met.Kept.HasNotes);
        Assert.Equal(tagged.Metadata, met.Kept.Metadata);
        Assert.Equal(@base.Details.Title, met.Kept.Details.Title);
    }

    [Fact]
    public void One_pdf_read_on_two_ipads_is_joined_only_where_the_removed_notes_hold_the_same_work()
    {
        Project corrected = ScannedPdf(), plain = corrected with { Id = "p_2", CreatedAt = s_now.AddDays(1), Edits = NoteEditLog.Empty };
        Project other = plain with { Source = Original(), DocumentPages = Pages(Original()) };
        Assert.False(corrected.Edits.IsEmpty);
        static Project Gone(Project project) => RoundTrip(RoundTrip(project).RemoveNotes("n_1", s_removed));

        Assert.False(SamePiece.AddsNothingTo(Gone(corrected), Gone(plain)));
        Assert.True(SamePiece.AddsNothingTo(Gone(plain), Gone(corrected)));
        Assert.False(SamePiece.AddsNothingTo(Gone(other), Gone(plain)));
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