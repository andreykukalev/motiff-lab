using System.Text;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// Another musician's layer of marks (project file 29) when two iPads meet: the notes it stands on and the PDF whose pages it
/// marks are still there, whichever copy was saved last.
/// </summary>
public class ReceivedMarksMergeTests
{
    private static readonly DateTimeOffset s_now = new(2027, 1, 12, 9, 0, 0, TimeSpan.Zero);

    private static readonly byte[] s_book = Encoding.ASCII.GetBytes("%PDF-1.4\n1 0 obj << /Type /Catalog /Lang (fr) >> endobj\n%%EOF\n");

    private static readonly DocumentMarks s_repeat = DocumentMarks.Empty with { Bookmarks = [new PageBookmark("pb_1", 1, "Реприза", s_now)] };

    private static SyncResolution Resolve(Project here, Project online, Project? @base, bool hereWins)
    {
        SyncResolution resolved = ProjectSync.Resolve(here, hereWins ? s_now.AddMinutes(5) : s_now, online, hereWins ? s_now : s_now.AddMinutes(5), ProjectMergeTests.CopyTitle, "p_copy", null, @base);
        Assert.True(resolved.Merged);
        Assert.Empty(resolved.Conflicts);
        return resolved with { Kept = ProjectFile.Read(ProjectFile.Write(resolved.Kept)) };
    }

    private static Project WithBook(Project project, string id) => project.AddOriginal(new PieceOriginal(id, OriginalKind.Pdf, "Henle.pdf", OriginalKept.File, s_now), s_book);

    private static Project Layered(Project project, string notes) => project with { Received = [ReceivedMarksTests.Layer(notes: notes)] };

    [Theory]
    [InlineData(true, true)]
    [InlineData(true, false)]
    [InlineData(false, true)]
    [InlineData(false, false)]
    public void Notes_deleted_on_one_iPad_stay_when_a_layer_came_on_them_on_the_other(bool layerHere, bool hereWins)
    {
        Project @base = ProjectMergeTests.WithOtherNotes(ProjectMergeTests.Piece());
        Project layered = Layered(@base, "n_2"), deleted = @base.DeleteNotes("n_2");

        Project kept = Resolve(layerHere ? layered : deleted, layerHere ? deleted : layered, @base, hereWins).Kept;

        Assert.Equal("n_2", Assert.Single(kept.Received).Notes);
        Assert.Equal("n_2", Assert.Single(kept.Sources.Notes).Id);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Working_notes_changed_for_others_and_deleted_on_one_iPad_stay_when_a_layer_came_on_them_on_the_other(bool layerWins)
    {
        Project @base = ProjectMergeTests.WithOtherNotes(ProjectMergeTests.Piece());
        Project layered = Layered(@base, @base.NotesId), deleted = @base.MakeWorking("n_2", out _).DeleteNotes(@base.NotesId);

        // Saved last, the copy with the layer is not merged, as without one: it stays as it is and the other goes beside.
        Project kept = ProjectSync.Resolve(layered, layerWins ? s_now.AddMinutes(5) : s_now, deleted, layerWins ? s_now : s_now.AddMinutes(5), ProjectMergeTests.CopyTitle, "p_copy", null, @base).Kept;

        Assert.Equal(@base.NotesId, Assert.Single(kept.Received).Notes);
        Assert.Contains(@base.NotesId, kept.Sources.Notes.Select(static notes => notes.Id).Append(kept.NotesId));
    }

    [Fact]
    public void Notes_deleted_on_one_iPad_go_with_a_layer_both_had()
    {
        Project @base = Layered(ProjectMergeTests.WithOtherNotes(ProjectMergeTests.Piece()), "n_2");

        Project kept = Resolve(ProjectMergeTests.WithIdeas(@base, ProjectMergeTests.Idea("o_1", "тише")), @base.DeleteNotes("n_2"), @base, hereWins: true).Kept;

        Assert.Empty(kept.Sources.Notes);
        Assert.Null(Assert.Single(kept.Received).Notes);
    }

    /// <summary>The same PDF added on two iPads before they met has an id of its own on each: the marks on its pages follow it, the musician's own too.</summary>
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Marks_on_a_PDF_both_iPads_added_stay_on_its_pages(bool hereWins)
    {
        static Project Added(string id) => WithBook(ProjectMergeTests.Piece(), id);
        Project here = Added("src_pdf_a").WithPageMarks("src_pdf_a", s_repeat) with
        {
            Received = [new ReceivedMarks("rm_1", "Ирина", s_now, null) { Pages = new Dictionary<string, DocumentMarks> { ["src_pdf_a"] = s_repeat } }],
        };

        Project kept = Resolve(here, Added("src_pdf_b").ForOnline()!, ProjectMergeTests.Piece(), hereWins).Kept;

        string id = Assert.Single(kept.Originals, static original => original.Kind == OriginalKind.Pdf).Id;
        Assert.Equal(s_repeat, kept.Received[0].Pages[id]);
        Assert.Equal(s_repeat, kept.PageMarksOf(id));
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Each_of_two_PDFs_of_one_file_keeps_its_own_marks(bool hereWins)
    {
        DocumentMarks coda = DocumentMarks.Empty with { Bookmarks = [new PageBookmark("pb_2", 2, "Кода", s_now)] };
        Project @base = WithBook(WithBook(ProjectMergeTests.Piece(), "src_pdf_a"), "src_pdf_b").WithPageMarks("src_pdf_a", s_repeat).WithPageMarks("src_pdf_b", coda);
        Project here = ProjectMergeTests.WithIdeas(@base, ProjectMergeTests.Idea("o_1", "тише"));
        Project online = @base.WithOriginal(@base.FindOriginal("src_pdf_b")! with { Name = "Второй" });

        Project kept = Resolve(here, online, @base, hereWins).Kept;

        Assert.Equal((s_repeat, coda), (kept.PageMarksOf("src_pdf_a"), kept.PageMarksOf("src_pdf_b")));
    }
}